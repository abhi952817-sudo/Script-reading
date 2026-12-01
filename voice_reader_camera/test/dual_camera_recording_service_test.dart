import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/dual_camera_recording_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('DualCameraRecordingService state guards', () {
    test('pause and resume reject invalid state transitions', () async {
      final service = DualCameraRecordingService();

      expect(service.isActive, isFalse);
      expect(service.isPaused, isFalse);
      await expectLater(service.pauseRecording(), throwsStateError);
      await expectLater(service.resumeRecording(), throwsStateError);
      await expectLater(service.stopRecording(), throwsStateError);
    });

    test('pause and resume call native methods and preserve one recording session', () async {
      const channel = MethodChannel('com.voicereader/dual_camera');
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'startRecording') {
          return <String, Object>{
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
          };
        }
        if (call.method == 'stopRecording') {
          return <String, Object>{
            'path': '/private/recordings/dual.mp4',
            'durationMs': 12000,
            'width': 1280,
            'height': 720,
            'frameCount': 360,
            'layout': 'split',
            'hasAudio': false,
          };
        }
        return null;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      final service = DualCameraRecordingService();
      await service.startRecording(outputPath: '/private/recordings/dual.mp4');
      expect(service.isActive, isTrue);
      await service.pauseRecording();
      expect(service.isPaused, isTrue);
      await service.resumeRecording();
      expect(service.isPaused, isFalse);
      final result = await service.stopRecording();

      expect(result.path, '/private/recordings/dual.mp4');
      expect(service.isActive, isFalse);
      expect(calls, <String>[
        'startRecording',
        'pauseRecording',
        'resumeRecording',
        'stopRecording',
      ]);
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
