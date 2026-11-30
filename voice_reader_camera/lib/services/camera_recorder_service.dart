import 'dart:io';

import 'package:camera/camera.dart';
import 'recording_file_store.dart';

import '../models/reader_settings.dart';
import 'video_filter_export_service.dart';

class CameraRecorderService {
  CameraController? _controller;
  bool _isRecordingVideo = false;
  bool _enableAudio = false;
  String? lastFilterWarning;
  final VideoFilterExportService _videoFilterExportService =
      VideoFilterExportService();
  final RecordingFileStore _recordingFileStore = RecordingFileStore();

  CameraController? get controller => _controller;
  bool get isRecordingVideo => _isRecordingVideo;

  Future<void> initCamera({required bool useFrontCamera, bool enableAudio = false}) async {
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

    final selected = cameras.firstWhere(
      (camera) => camera.lensDirection == lensDirection,
      orElse: () => cameras.first,
    );

    await _controller?.dispose();
    _controller = CameraController(
      selected,
      ResolutionPreset.high,
      enableAudio: enableAudio,
    );
    _enableAudio = enableAudio;
    await _controller!.initialize();
  }

  Future<void> startVideoRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isRecordingVideo) return;
    if (!_enableAudio) {
      throw StateError('Microphone permission and audio-enabled camera initialization are required');
    }
    await ctrl.startVideoRecording();
    _isRecordingVideo = true;
  }

  Future<String?> stopVideoRecording({
    CameraFilterPreset filterPreset = CameraFilterPreset.none,
  }) async {
    lastFilterWarning = null;
    final ctrl = _controller;
    if (ctrl == null || !_isRecordingVideo) return null;

    late final XFile video;
    try {
      video = await ctrl.stopVideoRecording();
    } catch (_) {
      _isRecordingVideo = false;
      rethrow;
    }
    _isRecordingVideo = false;

    // Persist and verify the cache output before any filter/export work.
    // The library only lists files from this app-private documents directory.
    final savedFile = await _recordingFileStore.persistRecording(File(video.path));
    final destination = savedFile.path;
    if (filterPreset == CameraFilterPreset.none) return destination;

    final filteredPath = '$destination.filtered.mp4';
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
  }) async {
    if (_isRecordingVideo) {
      try {
        await stopVideoRecording(filterPreset: filterPreset);
      } catch (_) {
        _isRecordingVideo = false;
      }
    }
    await _controller?.dispose();
    _controller = null;
  }
}
