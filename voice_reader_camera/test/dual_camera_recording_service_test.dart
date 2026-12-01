import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/dual_camera_recording_service.dart';

void main() {
  group('DualCameraRecordingService state guards', () {
    test('pause and resume reject invalid state transitions', () async {
      final service = DualCameraRecordingService();

      expect(service.isActive, isFalse);
      expect(service.isPaused, isFalse);
      await expectLater(service.pauseRecording(), throwsStateError);
      await expectLater(service.resumeRecording(), throwsStateError);
      await expectLater(service.stopRecording(), throwsStateError);
    });
  });

  group('DualCameraPreview', () {
    test('parses the shared preview texture and both stream configurations', () {
      final preview = DualCameraPreview.fromMap({
        'textureId': 7,
        'width': 1280,
        'height': 720,
        'frontCameraId': '1',
        'backCameraId': '0',
        'frontStreamWidth': 1280,
        'frontStreamHeight': 720,
        'backStreamWidth': 1280,
        'backStreamHeight': 720,
        'layout': 'split',
        'hasAudio': false,
        'videoStartElapsedRealtimeNanos': 9000000,
      });

      expect(preview.textureId, 7);
      expect(preview.frontCameraId, '1');
      expect(preview.backCameraId, '0');
      expect(preview.layout, DualCameraLayout.split);
      expect(preview.hasAudio, isFalse);
    });

    test('rejects a response that falsely reports an audio track', () {
      expect(
        () => DualCameraPreview.fromMap({
          'textureId': 7,
          'width': 1280,
          'height': 720,
          'frontCameraId': '1',
          'backCameraId': '0',
          'frontStreamWidth': 1280,
          'frontStreamHeight': 720,
          'backStreamWidth': 1280,
          'backStreamHeight': 720,
          'layout': 'pip',
          'hasAudio': true,
          'videoStartElapsedRealtimeNanos': 9000000,
        }),
        throwsFormatException,
      );
    });

    test('rejects invalid texture and unsupported layout values', () {
      expect(
        () => DualCameraPreview.fromMap({
          'textureId': -1,
          'width': 1280,
          'height': 720,
          'frontCameraId': '1',
          'backCameraId': '0',
          'frontStreamWidth': 1280,
          'frontStreamHeight': 720,
          'backStreamWidth': 1280,
          'backStreamHeight': 720,
          'layout': 'diagonal',
          'hasAudio': false,
          'videoStartElapsedRealtimeNanos': 9000000,
        }),
        throwsFormatException,
      );
    });
  });

  group('DualCameraRecordingResult', () {
    test('accepts only complete silent MP4 results', () {
      final result = DualCameraRecordingResult.fromMap({
        'path': '/private/recordings/dual.mp4',
        'durationMs': 12000,
        'width': 1280,
        'height': 720,
        'frameCount': 360,
        'layout': 'pip',
        'hasAudio': false,
      });

      expect(result.path, '/private/recordings/dual.mp4');
      expect(result.frameCount, 360);
      expect(result.layout, DualCameraLayout.pictureInPicture);
      expect(result.hasAudio, isFalse);
    });
  });
}
