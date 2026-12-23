import 'dart:ui' show Offset;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/live_camera2_recording_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('retries Camera2 start until deferred native cleanup completes', () async {
    const channel = MethodChannel('com.voicereader/live_camera2');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var startAttempts = 0;

    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startRecording') {
        startAttempts += 1;
        if (startAttempts < 3) {
          throw PlatformException(code: 'CAMERA2_CLEANUP_PENDING');
        }
        return <String, Object>{
          'textureId': 7,
          'width': 1920,
          'height': 1080,
          'videoStartElapsedRealtimeNanos': 123456789,
          'minimumZoom': 1,
          'maximumZoom': 4,
          'minimumExposure': -2,
          'maximumExposure': 2,
          'exposureStep': 0.5,
          'hasFlash': true,
          'rotationDegrees': 90,
          'isFrontFacing': false,
        };
      }
      if (call.method == 'stopRecording') {
        return <String, Object>{
          'videoStartElapsedRealtimeNanos': 123456789,
          'durationMs': 1000,
          'segments': <Map<String, Object>>[
            <String, Object>{
              'path': '/private/segments/segment_001.mp4',
              'startMs': 0,
              'endMs': 1000,
              'committed': true,
            },
          ],
        };
      }
      throw PlatformException(
        code: 'UNEXPECTED_METHOD',
        message: call.method,
      );
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final service = LiveCamera2RecordingService();
    final capabilities = await service.startRecording(
      useFrontCamera: false,
      segmentsDirectory: '/private/segments',
      retainOriginal: true,
    );

    expect(startAttempts, 3);
    expect(service.isActive, isTrue);
    expect(capabilities.textureId, 7);
    expect(capabilities.maximumZoom, 4);

    final result = await service.stopRecording();
    expect(service.isActive, isFalse);
    expect(result.durationMs, 1000);
    expect(result.segments, hasLength(1));
  });

  test('does not retry permanent Camera2 start errors', () async {
    const channel = MethodChannel('com.voicereader/live_camera2');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var startAttempts = 0;

    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startRecording') {
        startAttempts += 1;
        throw PlatformException(code: 'CAMERA_PERMISSION_REQUIRED');
      }
      throw PlatformException(
        code: 'UNEXPECTED_METHOD',
        message: call.method,
      );
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final service = LiveCamera2RecordingService();
    await expectLater(
      service.startRecording(
        useFrontCamera: false,
        segmentsDirectory: '/private/segments',
        retainOriginal: true,
      ),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'CAMERA_PERMISSION_REQUIRED',
        ),
      ),
    );
    expect(startAttempts, 1);
    expect(service.isActive, isFalse);
  });

  group('LiveVideoSegment', () {
    test('parses a valid pinned segment', () {
      final segment = LiveVideoSegment.fromMap({
        'path': '/private/segments/segment_001.mp4',
        'startMs': 2000,
        'endMs': 4000,
        'committed': true,
      });

      expect(segment.startMs, 2000);
      expect(segment.endMs, 4000);
      expect(segment.committed, isTrue);
      expect(segment.toMap()['path'], '/private/segments/segment_001.mp4');
    });

    test('rejects invalid and zero-length segment timing', () {
      expect(
        () => LiveVideoSegment.fromMap({
          'path': '/private/segments/missing.mp4',
          'startMs': 2000,
          'endMs': 2000,
        }),
        throwsFormatException,
      );
      expect(
        () => LiveVideoSegment.fromMap({
          'path': '',
          'startMs': 0,
          'endMs': 1000,
        }),
        throwsFormatException,
      );
    });
  });

  group('LiveCamera2Capabilities', () {
    test('reports the portrait preview aspect after a quarter-turn rotation', () {
      const capabilities = LiveCamera2Capabilities(
        textureId: 7,
        width: 1920,
        height: 1080,
        minimumZoom: 1,
        maximumZoom: 4,
        minimumExposure: -2,
        maximumExposure: 2,
        exposureStep: 0.5,
        hasFlash: true,
        rotationDegrees: 90,
        isFrontFacing: false,
        videoStartElapsedRealtimeNanos: 123456789,
      );

      expect(capabilities.aspectRatio, closeTo(1080 / 1920, 0.0001));
      expect(capabilities.swapsPreviewAxes, isTrue);
      expect(capabilities.supportsZoom, isTrue);
      expect(capabilities.supportsExposure, isTrue);
    });

    test('maps rotated preview taps back to Camera2 sensor coordinates', () {
      const point = Offset(0.2, 0.7);
      const portrait = LiveCamera2Capabilities(
        textureId: 1, width: 1920, height: 1080,
        minimumZoom: 1, maximumZoom: 1,
        minimumExposure: 0, maximumExposure: 0, exposureStep: 0,
        hasFlash: false, rotationDegrees: 90, isFrontFacing: false,
        videoStartElapsedRealtimeNanos: 1,
      );
      const upsideDown = LiveCamera2Capabilities(
        textureId: 1, width: 1920, height: 1080,
        minimumZoom: 1, maximumZoom: 1,
        minimumExposure: 0, maximumExposure: 0, exposureStep: 0,
        hasFlash: false, rotationDegrees: 180, isFrontFacing: false,
        videoStartElapsedRealtimeNanos: 1,
      );
      const landscapeReverse = LiveCamera2Capabilities(
        textureId: 1, width: 1920, height: 1080,
        minimumZoom: 1, maximumZoom: 1,
        minimumExposure: 0, maximumExposure: 0, exposureStep: 0,
        hasFlash: false, rotationDegrees: 270, isFrontFacing: false,
        videoStartElapsedRealtimeNanos: 1,
      );

      final portraitPoint = portrait.sensorPointForPreview(point);
      expect(portraitPoint.dx, closeTo(0.7, 1e-9));
      expect(portraitPoint.dy, closeTo(0.8, 1e-9));

      final upsideDownPoint = upsideDown.sensorPointForPreview(point);
      expect(upsideDownPoint.dx, closeTo(0.8, 1e-9));
      expect(upsideDownPoint.dy, closeTo(0.3, 1e-9));

      final landscapeReversePoint = landscapeReverse.sensorPointForPreview(point);
      expect(landscapeReversePoint.dx, closeTo(0.3, 1e-9));
      expect(landscapeReversePoint.dy, closeTo(0.2, 1e-9));
    });

    test('does not claim unavailable hardware controls', () {
      const capabilities = LiveCamera2Capabilities(
        textureId: 1,
        width: 1280,
        height: 720,
        minimumZoom: 1,
        maximumZoom: 1,
        minimumExposure: 0,
        maximumExposure: 0,
        exposureStep: 0,
        hasFlash: false,
        rotationDegrees: 0,
        isFrontFacing: true,
        videoStartElapsedRealtimeNanos: 1,
      );

      expect(capabilities.supportsZoom, isFalse);
      expect(capabilities.supportsExposure, isFalse);
      expect(capabilities.hasFlash, isFalse);
    });
  });
}
