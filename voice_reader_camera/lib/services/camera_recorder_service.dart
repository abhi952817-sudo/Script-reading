import 'dart:async';
import 'dart:io';
import 'dart:ui' show Offset;

import 'package:camera/camera.dart';
import '../models/reader_settings.dart';
import 'camera_lens_selection.dart';
import 'recording_file_store.dart';
import 'video_filter_export_service.dart';

class CameraMeteringResult {
  const CameraMeteringResult({
    required this.focusApplied,
    required this.exposureApplied,
  });

  final bool focusApplied;
  final bool exposureApplied;
}

class CameraExposureRange {
  const CameraExposureRange({
    required this.min,
    required this.max,
    required this.step,
  });

  final double min;
  final double max;
  final double step;

  bool get isAdjustable =>
      min.isFinite &&
      max.isFinite &&
      step.isFinite &&
      max > min &&
      step >= 0;

  double get neutral => clamp(0);

  int? get divisions {
    if (!isAdjustable || step <= 0) return null;
    final count = ((max - min) / step).round();
    return count > 0 && count <= 1000 ? count : null;
  }

  double clamp(double offset) {
    if (!isAdjustable || !offset.isFinite) return 0;
    return offset.clamp(min, max).toDouble();
  }
}

class CameraRecorderService {
  CameraController? _controller;
  bool _isRecordingVideo = false;
  bool _enableAudio = false;
  double _minimumZoomLevel = 1.0;
  double _maximumZoomLevel = 1.0;
  double _zoomLevel = 1.0;
  CameraExposureRange _exposureRange =
      const CameraExposureRange(min: 0, max: 0, step: -1);
  double _exposureOffset = 0;
  String? lastFilterWarning;
  Future<void> _operationQueue = Future<void>.value();

  final VideoFilterExportService _videoFilterExportService =
      VideoFilterExportService();
  final RecordingFileStore _recordingFileStore = RecordingFileStore();

  CameraController? get controller => _controller;
  bool? get activeLensIsFront => _controller == null
      ? null
      : _controller!.description.lensDirection == CameraLensDirection.front;
  bool get isRecordingVideo => _isRecordingVideo;
  double get minimumZoomLevel => _minimumZoomLevel;
  double get maximumZoomLevel => _maximumZoomLevel;
  double get zoomLevel => _zoomLevel;
  CameraExposureRange get exposureRange => _exposureRange;
  double get exposureOffset => _exposureOffset;

  /// Serializes camera plugin operations so lifecycle callbacks and user
  /// actions cannot initialize, stop, or dispose the same camera concurrently.
  Future<T> _serialize<T>(Future<T> Function() operation) {
    final completer = Completer<T>();
    _operationQueue = _operationQueue.then((_) async {
      try {
        completer.complete(await operation());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<void> initCamera({
    required bool useFrontCamera,
    bool enableAudio = false,
  }) {
    return _serialize(() async {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('No camera is available on this device');
      }
      if (_isRecordingVideo) {
        throw StateError('Stop recording before switching cameras');
      }

      final lensDirection = useFrontCamera
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final selectedDirection = selectRequestedCameraLens(
        cameras.map((camera) => camera.lensDirection),
        lensDirection,
      );
      if (selectedDirection == null) {
        final requestedName = useFrontCamera ? 'front' : 'rear';
        final availableNames = cameras
            .map((camera) => camera.lensDirection.name)
            .toSet()
            .join(', ');
        throw StateError(
          'The requested $requestedName camera is unavailable. '
          'Available camera direction(s): ${availableNames.isEmpty ? 'none' : availableNames}. '
          'The active camera preference was not changed.',
        );
      }
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == selectedDirection,
      );

      final previous = _controller;
      _controller = null;
      _enableAudio = false;
      await previous?.dispose();

      final next = CameraController(
        selected,
        ResolutionPreset.high,
        enableAudio: enableAudio,
      );
      _controller = next;
      try {
        await next.initialize();
        _enableAudio = enableAudio;

        // CameraX exposes the supported zoom range per active lens. Some
        // devices return a range of exactly 1x; keep those devices usable
        // without showing a non-functional zoom control.
        try {
          _minimumZoomLevel = await next.getMinZoomLevel();
          _maximumZoomLevel = await next.getMaxZoomLevel();
          if (!_minimumZoomLevel.isFinite || _minimumZoomLevel <= 0) {
            _minimumZoomLevel = 1.0;
          }
          if (!_maximumZoomLevel.isFinite ||
              _maximumZoomLevel < _minimumZoomLevel) {
            _maximumZoomLevel = _minimumZoomLevel;
          }
          _zoomLevel = _minimumZoomLevel;
        } catch (_) {
          _minimumZoomLevel = 1.0;
          _maximumZoomLevel = 1.0;
          _zoomLevel = 1.0;
        }

        // CameraX exposes exposure compensation in EV steps when supported.
        // A -1 step size means the active camera does not support this control.
        try {
          final minExposure = await next.getMinExposureOffset();
          final maxExposure = await next.getMaxExposureOffset();
          final step = await next.getExposureOffsetStepSize();
          final range = CameraExposureRange(
            min: minExposure,
            max: maxExposure,
            step: step,
          );
          _exposureRange = range.isAdjustable
              ? range
              : const CameraExposureRange(min: 0, max: 0, step: -1);
          _exposureOffset = _exposureRange.neutral;
        } catch (_) {
          _exposureRange =
              const CameraExposureRange(min: 0, max: 0, step: -1);
          _exposureOffset = 0;
        }
      } catch (_) {
        if (identical(_controller, next)) _controller = null;
        await next.dispose();
        rethrow;
      }
    });
  }

  /// Applies a bounded zoom level supported by the active camera lens.
  /// The caller should update the preview slider only after this completes.
  Future<void> setZoomLevel(double level) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw StateError('Camera is not initialized');
      }
      if (!level.isFinite) {
        throw ArgumentError.value(level, 'level', 'Zoom must be finite');
      }
      final bounded = level
          .clamp(_minimumZoomLevel, _maximumZoomLevel)
          .toDouble();
      await ctrl.setZoomLevel(bounded);
      _zoomLevel = bounded;
    });
  }

  /// Applies a camera-supported exposure compensation value in EV.
  Future<void> setExposureOffset(double offset) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw StateError('Camera is not initialized');
      }
      if (!offset.isFinite) {
        throw ArgumentError.value(offset, 'offset', 'Exposure must be finite');
      }
      if (!_exposureRange.isAdjustable) {
        throw UnsupportedError('Exposure compensation is not supported by this camera');
      }
      final bounded = _exposureRange.clamp(offset);
      final applied = await ctrl.setExposureOffset(bounded);
      _exposureOffset = applied.isFinite ? applied : bounded;
    });
  }

  /// Converts preview coordinates into CameraX's normalized metering space.
  /// Values outside the preview are bounded; non-finite coordinates are rejected.
  static Offset normalizeMeteringPoint(Offset point) {
    if (!point.dx.isFinite || !point.dy.isFinite) {
      throw ArgumentError.value(point, 'point', 'Metering coordinates must be finite');
    }
    return Offset(
      point.dx.clamp(0.0, 1.0).toDouble(),
      point.dy.clamp(0.0, 1.0).toDouble(),
    );
  }

  /// Attempts autofocus and auto-exposure metering at a normalized preview point.
  /// The CameraX backend initializes these modes as auto; only metering points
  /// are changed here, avoiding unnecessary mode switches on device-specific AF.
  Future<CameraMeteringResult> focusAndExposeAt(Offset point) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw StateError('Camera is not initialized');
      }
      final normalized = normalizeMeteringPoint(point);
      var focusApplied = false;
      var exposureApplied = false;
      try {
        await ctrl.setFocusPoint(normalized);
        focusApplied = true;
      } catch (_) {
        // Some devices do not expose AF metering through the active camera.
      }
      try {
        await ctrl.setExposurePoint(normalized);
        exposureApplied = true;
      } catch (_) {
        // Some devices do not expose AE metering through the active camera.
      }
      return CameraMeteringResult(
        focusApplied: focusApplied,
        exposureApplied: exposureApplied,
      );
    });
  }

  /// Enables or disables the device torch when the active camera supports it.
  /// Unsupported cameras report an error to the caller without changing state.
  Future<void> setTorchEnabled(bool enabled) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw StateError('Camera is not initialized');
      }
      await ctrl.setFlashMode(enabled ? FlashMode.torch : FlashMode.off);
    });
  }

  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) {
    return _recordingFileStore.createProcessingFilePath(
      prefix: prefix,
      extension: extension,
    );
  }

  Future<void> startVideoRecording({bool requireAudio = true}) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized || _isRecordingVideo) return;
      if (requireAudio && !_enableAudio) {
        throw StateError(
          'Microphone permission and audio-enabled camera initialization are required',
        );
      }
      if (!requireAudio && _enableAudio) {
        throw StateError(
          'Strict live capture must initialize the camera with audio disabled so AudioRecord remains the only microphone owner.',
        );
      }
      await ctrl.startVideoRecording();
      _isRecordingVideo = true;
    });
  }

  /// Stops the current CameraX clip and stores it in a private segment folder.
  /// This is used only when the user switches lenses during Normal Video mode.
  Future<String?> stopVideoRecordingSegment({
    required String segmentDirectoryPath,
  }) {
    if (segmentDirectoryPath.trim().isEmpty) {
      throw ArgumentError('A private segment directory is required.');
    }
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !_isRecordingVideo) return null;

      late final XFile video;
      try {
        video = await ctrl.stopVideoRecording();
      } catch (_) {
        _isRecordingVideo = false;
        _enableAudio = false;
        rethrow;
      }
      _isRecordingVideo = false;
      _enableAudio = false;
      final saved = await _recordingFileStore.persistRecordingToDirectory(
        File(video.path),
        Directory(segmentDirectoryPath),
      );
      return saved.path;
    });
  }

  Future<String?> stopVideoRecording({
    CameraFilterPreset filterPreset = CameraFilterPreset.none,
  }) {
    return _serialize(() => _stopVideoRecording(filterPreset: filterPreset));
  }

  Future<String?> _stopVideoRecording({
    required CameraFilterPreset filterPreset,
  }) async {
    lastFilterWarning = null;
    final ctrl = _controller;
    if (ctrl == null || !_isRecordingVideo) return null;

    late final XFile video;
    try {
      video = await ctrl.stopVideoRecording();
    } catch (_) {
      _isRecordingVideo = false;
      _enableAudio = false;
      rethrow;
    }
    _isRecordingVideo = false;
    _enableAudio = false;

    // Persist and verify the cache output before any filter/export work.
    // The library only lists files from this app-private documents directory.
    final savedFile = await _recordingFileStore.persistRecording(File(video.path));
    final destination = savedFile.path;
    if (filterPreset == CameraFilterPreset.none) return destination;

    // Keep in-progress exports outside the library's top-level scan so a
    // process interruption cannot make an incomplete MP4 look like a saved video.
    final processingDirectory = Directory('${savedFile.parent.path}/.processing');
    await processingDirectory.create(recursive: true);
    final filteredPath =
        '${processingDirectory.path}/${savedFile.uri.pathSegments.last}.filtered.mp4';
    final backupPath = '$destination.original.tmp';
    try {
      await _videoFilterExportService.applyFilter(
        inputPath: savedFile.path,
        outputPath: filteredPath,
        preset: filterPreset,
      );
      final filteredFile = File(filteredPath);
      if (!await filteredFile.exists() || await filteredFile.length() == 0) {
        throw StateError('Filtered video export produced no usable output');
      }

      // Keep the original until the filtered export is complete and ready.
      await savedFile.rename(backupPath);
      try {
        await File(filteredPath).rename(destination);
      } catch (_) {
        await File(backupPath).rename(destination);
        rethrow;
      }
      try {
        await File(backupPath).delete();
      } catch (_) {
        // The filtered recording is already safely saved.
      }
      return destination;
    } catch (error) {
      lastFilterWarning =
          'Filter export failed; the original recording was saved instead: $error';
      final backup = File(backupPath);
      var fallbackPath = savedFile.path;
      if (!await File(destination).exists() && await backup.exists()) {
        await backup.rename(destination);
        fallbackPath = destination;
      } else if (await File(destination).exists()) {
        fallbackPath = destination;
      }
      final filtered = File(filteredPath);
      if (await filtered.exists()) {
        try {
          await filtered.delete();
        } catch (_) {}
      }
      return fallbackPath;
    }
  }

  Future<void> dispose({
    CameraFilterPreset filterPreset = CameraFilterPreset.none,
  }) {
    return _serialize(() async {
      if (_isRecordingVideo) {
        try {
          await _stopVideoRecording(filterPreset: filterPreset);
        } catch (_) {
          _isRecordingVideo = false;
          _enableAudio = false;
        }
      }
      final current = _controller;
      _controller = null;
      _enableAudio = false;
      await current?.dispose();
    });
  }
}
