import 'dart:io';

import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';

class CameraRecorderService {
  CameraController? _controller;
  bool _isRecordingVideo = false;
  bool _enableAudio = false;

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

  Future<String?> stopVideoRecording() async {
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

    // Camera plugins may place recordings in temporary cache storage.
    // Copy the result into the app's documents directory so it survives
    // cache cleanup and remains available to the app after a restart.
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final recordingsDirectory = Directory(
      '${documentsDirectory.path}/recordings',
    );
    await recordingsDirectory.create(recursive: true);

    final extension = video.path.contains('.')
        ? video.path.substring(video.path.lastIndexOf('.'))
        : '.mp4';
    final timestamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-');
    final destination = '${recordingsDirectory.path}/recording_$timestamp$extension';

    final savedFile = await File(video.path).copy(destination);
    try {
      await File(video.path).delete();
    } catch (_) {
      // Keep the successfully saved recording even if temporary cleanup fails.
    }
    return savedFile.path;
  }

  Future<void> dispose() async {
    if (_isRecordingVideo) {
      try {
        await stopVideoRecording();
      } catch (_) {
        _isRecordingVideo = false;
      }
    }
    await _controller?.dispose();
    _controller = null;
  }
}
