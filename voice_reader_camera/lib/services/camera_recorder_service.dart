import 'dart:async';
import 'dart:io';
import 'dart:ui' show Offset;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import '../models/reader_settings.dart';
import 'camera_lens_selection.dart';
import 'recording_file_store.dart';
import 'video_filter_export_service.dart';

class CameraRecordingCapabilities {
  const CameraRecordingCapabilities({
    required this.supportedFrameRates,
    required this.reason,
  });

  final List<int> supportedFrameRates;
  final String reason;

  factory CameraRecordingCapabilities.fromMap(Map<Object?, Object?> map) {
    final rawRates = map['supportedFrameRates'];
    final rates = rawRates is List
        ? rawRates.whereType<num>().map((value) => value.toInt()).toSet().toList()
        : <int>[];
    rates.sort();
    return CameraRecordingCapabilities(
      supportedFrameRates: List.unmodifiable(
        rates.where((value) => const {24, 30, 60}.contains(value)),
      ),
      reason: map['reason']?.toString() ?? 'Camera capabilities are unavailable.',
    );
  }

  static const unavailable = CameraRecordingCapabilities(
    supportedFrameRates: [],
    reason: 'Camera frame-rate capability inspection is unavailable; Auto will be used.',
  );
}

class CameraRecordingCapabilityService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/camera_recording_capabilities');

  Future<CameraRecordingCapabilities> inspect(String cameraId) async {
    if (cameraId.trim().isEmpty) return CameraRecordingCapabilities.unavailable;
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'inspectCameraRecording',
        {'cameraId': cameraId},
      );
      if (result == null) return CameraRecordingCapabilities.unavailable;
      return CameraRecordingCapabilities.fromMap(result);
    } on MissingPluginException {
      return CameraRecordingCapabilities.unavailable;
    } on PlatformException {
      return CameraRecordingCapabilities.unavailable;
    }
  }
}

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
  CameraRecorderService() : _recordingFileStore = RecordingFileStore();

  @visibleForTesting
  CameraRecorderService.forTesting({
    required CameraController controller,
    required bool isRecordingVideo,
    required bool enableAudio,
    required RecordingFileStore recordingFileStore,
  })  : _controller = controller,
        _isRecordingVideo = isRecordingVideo,
        _enableAudio = enableAudio,
        _recordingFileStore = recordingFileStore;

  CameraController? _controller;
  bool _isRecordingVideo = false;
  bool _enableAudio = false;
  // Keep one capture orientation across CameraX segments when the user
  // switches lenses during a single logical recording.
  DeviceOrientation? _lockedRecordingOrientation;
  double _minimumZoomLevel = 1.0;
  double _maximumZoomLevel = 1.0;
  double _zoomLevel = 1.0;
  CameraExposureRange _exposureRange =
      const CameraExposureRange(min: 0, max: 0, step: -1);
  double _exposureOffset = 0;
  List<int> _supportedFrameRates = const [];
  List<VideoStabilizationMode> _pluginStabilizationModes = const [
    VideoStabilizationMode.off,
  ];
  String? _lastConfigurationWarning;
  String? lastFilterWarning;
  String? lastPhotoProcessingWarning;
  final CameraRecordingCapabilityService _recordingCapabilityService =
      CameraRecordingCapabilityService();
  Future<void> _operationQueue = Future<void>.value();

  final VideoFilterExportService _videoFilterExportService =
      VideoFilterExportService();
  final RecordingFileStore _recordingFileStore;

  CameraController? get controller => _controller;
  bool? get activeLensIsFront => _controller == null
      ? null
      : _controller!.description.lensDirection == CameraLensDirection.front;
  bool get isRecordingVideo => _isRecordingVideo;
  bool get canTakePhoto {
    final active = _controller;
    return active != null && active.value.isInitialized && !_isRecordingVideo;
  }
  bool get isRecordingPaused => _controller?.value.isRecordingPaused ?? false;
  double get minimumZoomLevel => _minimumZoomLevel;
  double get maximumZoomLevel => _maximumZoomLevel;
  double get zoomLevel => _zoomLevel;
  CameraExposureRange get exposureRange => _exposureRange;
  double get exposureOffset => _exposureOffset;
  List<int> get supportedFrameRates => List.unmodifiable(_supportedFrameRates);
  List<CameraStabilizationMode> get supportedStabilizationModes =>
      _pluginStabilizationModes.map(_fromPluginStabilizationMode).toSet().toList();
  String? get lastConfigurationWarning => _lastConfigurationWarning;
  String? get previewStreamSizeLabel {
    final size = _controller?.value.previewSize;
    if (size == null) return null;
    return '${size.width.round()} × ${size.height.round()}';
  }

  static ResolutionPreset _resolutionPresetFor(CameraVideoQuality quality) =>
      switch (quality) {
        CameraVideoQuality.p480 => ResolutionPreset.medium,
        CameraVideoQuality.p720 => ResolutionPreset.high,
        CameraVideoQuality.p1080 => ResolutionPreset.veryHigh,
        CameraVideoQuality.p2160 => ResolutionPreset.ultraHigh,
        CameraVideoQuality.maxAvailable => ResolutionPreset.max,
      };

  static VideoStabilizationMode _toPluginStabilizationMode(
    CameraStabilizationMode mode,
  ) => switch (mode) {
        CameraStabilizationMode.off => VideoStabilizationMode.off,
        CameraStabilizationMode.level1 => VideoStabilizationMode.level1,
        CameraStabilizationMode.level2 => VideoStabilizationMode.level2,
        CameraStabilizationMode.level3 => VideoStabilizationMode.level3,
      };

  static CameraStabilizationMode _fromPluginStabilizationMode(
    VideoStabilizationMode mode,
  ) => switch (mode) {
        VideoStabilizationMode.off => CameraStabilizationMode.off,
        VideoStabilizationMode.level1 => CameraStabilizationMode.level1,
        VideoStabilizationMode.level2 => CameraStabilizationMode.level2,
        VideoStabilizationMode.level3 => CameraStabilizationMode.level3,
      };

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
    ReaderSettings settings = const ReaderSettings(),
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

      final captureCapabilities =
          await _recordingCapabilityService.inspect(selected.name);
      _supportedFrameRates = captureCapabilities.supportedFrameRates;
      _lastConfigurationWarning = null;
      final requestedFps = settings.frameRate.framesPerSecond;
      final effectiveFps = requestedFps != null &&
              _supportedFrameRates.contains(requestedFps)
          ? requestedFps
          : null;
      if (requestedFps != null && effectiveFps == null) {
        _lastConfigurationWarning =
            'The selected ${requestedFps} FPS is not advertised by this camera; Auto frame rate is being used.';
      }

      final previous = _controller;
      _controller = null;
      _enableAudio = false;
      await previous?.dispose();

      final next = CameraController(
        selected,
        _resolutionPresetFor(settings.videoQuality),
        enableAudio: enableAudio,
        fps: effectiveFps,
      );
      _controller = next;
      try {
        await next.initialize();
        _enableAudio = enableAudio;
        final lockedOrientation = _lockedRecordingOrientation;
        if (lockedOrientation != null) {
          try {
            await next.lockCaptureOrientation(lockedOrientation);
          } catch (_) {
            _appendConfigurationWarning(
              'The camera could not preserve the original recording orientation after switching lenses.',
            );
          }
        }

        try {
          _pluginStabilizationModes =
              (await next.getSupportedVideoStabilizationModes()).toList();
          if (_pluginStabilizationModes.isEmpty) {
            _pluginStabilizationModes = const [VideoStabilizationMode.off];
          }
          final requestedStabilization =
              _toPluginStabilizationMode(settings.stabilizationMode);
          if (_pluginStabilizationModes.contains(requestedStabilization)) {
            await next.setVideoStabilizationMode(
              requestedStabilization,
              allowFallback: false,
            );
          } else if (requestedStabilization != VideoStabilizationMode.off) {
            _appendConfigurationWarning(
              'The selected stabilization mode is not supported by this camera; stabilization is off.',
            );
          }
        } catch (_) {
          _pluginStabilizationModes = const [VideoStabilizationMode.off];
          if (settings.stabilizationMode != CameraStabilizationMode.off) {
            _appendConfigurationWarning(
              'Video stabilization controls are unavailable on this camera; stabilization is off.',
            );
          }
        }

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

  void _appendConfigurationWarning(String warning) {
    _lastConfigurationWarning = _lastConfigurationWarning == null
        ? warning
        : '$_lastConfigurationWarning $warning';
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

  /// Captures a still image and applies the selected output frame before it
  /// enters the visible recordings library. If processing fails, preserve the
  /// original photo and expose a warning instead of silently losing the image.
  Future<String> takePhoto({
    CameraAspectRatio aspectRatio = CameraAspectRatio.source,
    CameraCropMode cropMode = CameraCropMode.fit,
  }) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw UnsupportedError(
          'Photo capture is unavailable in the active camera mode. Return to the standard camera preview and try again.',
        );
      }
      if (_isRecordingVideo || ctrl.value.isRecordingVideo) {
        throw StateError('Stop video recording before taking a photo.');
      }

      lastPhotoProcessingWarning = null;
      final captured = await ctrl.takePicture();
      final source = File(captured.path);
      if (aspectRatio == CameraAspectRatio.source) {
        final saved = await _recordingFileStore.persistPhoto(source);
        return saved.path;
      }

      File? output;
      try {
        final outputPath = await _recordingFileStore.createProcessingFilePath(
          prefix: 'photo_frame',
          extension: 'jpg',
        );
        output = File(outputPath);
        final processedPath = await _videoFilterExportService.applyPhotoFrame(
          inputPath: source.path,
          outputPath: outputPath,
          aspectRatio: aspectRatio,
          cropMode: cropMode,
        );
        final processed = File(processedPath);
        if (!await processed.exists() || await processed.length() <= 0) {
          throw StateError('Photo frame processing produced no usable JPEG.');
        }
        final saved = await _recordingFileStore.persistPhoto(processed);
        await _deleteTemporaryPhoto(source);
        return saved.path;
      } catch (error) {
        lastPhotoProcessingWarning =
            'Selected frame could not be applied; the original photo was saved instead: $error';
        final saved = await _recordingFileStore.persistPhoto(source);
        return saved.path;
      } finally {
        if (output != null) await _deleteTemporaryPhoto(output);
      }
    });
  }

  Future<void> _deleteTemporaryPhoto(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // A verified library copy already exists; temporary cleanup is best effort.
    }
  }

  Future<void> startVideoRecording({bool requireAudio = true}) {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !ctrl.value.isInitialized) {
        throw StateError(
          'Video recording could not start because the camera controller is not initialized. Return to the live camera preview and try again.',
        );
      }
      if (_isRecordingVideo || ctrl.value.isRecordingVideo) {
        throw StateError('A video recording is already active.');
      }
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
      if (_lockedRecordingOrientation == null) {
        final orientation = ctrl.value.deviceOrientation;
        try {
          await ctrl.lockCaptureOrientation(orientation);
          _lockedRecordingOrientation = orientation;
        } catch (_) {
          _appendConfigurationWarning(
            'Capture orientation could not be locked; this device may change video orientation while recording.',
          );
        }
      } else if (!ctrl.value.isCaptureOrientationLocked) {
        try {
          await ctrl.lockCaptureOrientation(_lockedRecordingOrientation!);
        } catch (_) {
          _appendConfigurationWarning(
            'The saved recording orientation could not be restored on the active camera.',
          );
        }
      }
      try {
        await ctrl.startVideoRecording();
        _isRecordingVideo = true;
      } catch (_) {
        await _unlockRecordingOrientation(ctrl);
        rethrow;
      }
    });
  }

  /// Pauses an active Normal Video CameraX recording without finalizing the MP4.
  /// Camera plugin support requires Android API 24 or newer.
  Future<void> pauseVideoRecording() {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !_isRecordingVideo) {
        throw StateError('No Normal Video recording is active');
      }
      if (ctrl.value.isRecordingPaused) return;
      await ctrl.pauseVideoRecording();
    });
  }

  /// Resumes a paused Normal Video CameraX recording on the same output file.
  Future<void> resumeVideoRecording() {
    return _serialize(() async {
      final ctrl = _controller;
      if (ctrl == null || !_isRecordingVideo) {
        throw StateError('No Normal Video recording is active');
      }
      if (!ctrl.value.isRecordingPaused) return;
      await ctrl.resumeVideoRecording();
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
        // Keep the controller's configured audio mode until it is replaced or disposed.
        rethrow;
      }
      _isRecordingVideo = false;
      // A segment stop keeps this CameraController alive for the next segment.
      // _enableAudio describes that controller's configuration, not recording activity.
      final saved = await _recordingFileStore.persistRecordingToDirectory(
        File(video.path),
        Directory(segmentDirectoryPath),
      );
      return saved.path;
    });
  }

  Future<void> _unlockRecordingOrientation(CameraController ctrl) async {
    if (_lockedRecordingOrientation == null) return;
    try {
      if (ctrl.value.isCaptureOrientationLocked) {
        await ctrl.unlockCaptureOrientation();
      }
    } catch (_) {
      _appendConfigurationWarning(
        'The camera capture orientation could not be unlocked cleanly.',
      );
    } finally {
      _lockedRecordingOrientation = null;
    }
  }

  Future<String?> stopVideoRecording({
    CameraFilterPreset filterPreset = CameraFilterPreset.none,
    CameraAspectRatio aspectRatio = CameraAspectRatio.source,
    CameraCropMode cropMode = CameraCropMode.fit,
  }) {
    return _serialize(() => _stopVideoRecording(
      filterPreset: filterPreset,
      aspectRatio: aspectRatio,
      cropMode: cropMode,
    ));
  }

  Future<String?> _stopVideoRecording({
    required CameraFilterPreset filterPreset,
    CameraAspectRatio aspectRatio = CameraAspectRatio.source,
    CameraCropMode cropMode = CameraCropMode.fit,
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
      await _unlockRecordingOrientation(ctrl);
      rethrow;
    }
    _isRecordingVideo = false;
    _enableAudio = false;
    await _unlockRecordingOrientation(ctrl);

    // Persist and verify the cache output before any filter/export work.
    // The library only lists files from this app-private documents directory.
    final savedFile = await _recordingFileStore.persistRecording(File(video.path));
    final destination = savedFile.path;
    if (filterPreset == CameraFilterPreset.none && aspectRatio == CameraAspectRatio.source) return destination;

    // Keep in-progress exports outside the library's top-level scan so a
    // process interruption cannot make an incomplete MP4 look like a saved video.
    final processingDirectory = Directory('${savedFile.parent.path}/.processing');
    await processingDirectory.create(recursive: true);
    final filteredPath =
        '${processingDirectory.path}/${savedFile.uri.pathSegments.last}.filtered.mp4';
    final backupPath = '$destination.original.tmp';
    try {
      await _videoFilterExportService.applyCaptureProfile(
        inputPath: savedFile.path,
        outputPath: filteredPath,
        preset: filterPreset,
        aspectRatio: aspectRatio,
        cropMode: cropMode,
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
          'Video crop/filter export failed; the original recording was saved instead: $error';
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
      if (current != null) {
        await _unlockRecordingOrientation(current);
      }
      _controller = null;
      _enableAudio = false;
      await current?.dispose();
    });
  }
}
