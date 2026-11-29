import 'package:camera/camera.dart';

class CameraRecorderService {
  CameraController? _controller;
  bool _isRecordingVideo = false;

  CameraController? get controller => _controller;
  bool get isRecordingVideo => _isRecordingVideo;

  Future<void> initCamera({required bool useFrontCamera}) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    final lensDirection = useFrontCamera
        ? CameraLensDirection.front
        : CameraLensDirection.back;

    final selected = cameras.firstWhere(
      (cam) => cam.lensDirection == lensDirection,
      orElse: () => cameras.first,
    );

    await _controller?.dispose();
    _controller = CameraController(
      selected,
      ResolutionPreset.high,
      enableAudio: true,
    );
    await _controller!.initialize();
  }

  Future<void> startVideoRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isRecordingVideo) return;
    await ctrl.startVideoRecording();
    _isRecordingVideo = true;
  }

  Future<String?> stopVideoRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !_isRecordingVideo) return null;
    final file = await ctrl.stopVideoRecording();
    _isRecordingVideo = false;
    return file.path;
  }

  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
