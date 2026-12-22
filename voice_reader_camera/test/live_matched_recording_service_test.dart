import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/services/live_matched_recording_service.dart';

void main() {
  group('describeStrictLiveStartupError', () {
    test('explains Android low-memory startup failure and available alternatives', () {
      final message = describeStrictLiveStartupError(
        PlatformException(
          code: 'DEVICE_LOW_MEMORY',
          message: 'Android reports critically low available memory.',
        ),
      );

      expect(message, contains('critically low free memory'));
      expect(message, contains('Close other apps'));
      expect(message, contains('Normal Video'));
      expect(message, contains('Simple Reading'));
    });

    test('explains missing on-device recognition without promising network fallback', () {
      final message = describeStrictLiveStartupError(
        PlatformException(
          code: 'ON_DEVICE_RECOGNITION_UNAVAILABLE',
          message: 'No on-device speech recognizer is available.',
        ),
      );

      expect(message, contains('installed Android on-device speech recognizer'));
      expect(message, contains('No network fallback was used'));
      expect(message, contains('Normal Video'));
    });

    test('explains an unsupported live word-timing API', () {
      final message = describeStrictLiveStartupError(
        PlatformException(
          code: 'LIVE_WORD_TIMING_UNAVAILABLE',
          message: 'Unsupported API.',
        ),
      );

      expect(message, contains('Android 14 or newer'));
      expect(message, contains('Normal Video'));
    });

    test('preserves useful details for unrelated platform errors', () {
      final message = describeStrictLiveStartupError(
        PlatformException(code: 'CAMERA_BUSY', message: 'Camera is in use.'),
      );

      expect(message, 'Camera is in use.');
    });

    test('preserves non-platform exception details', () {
      expect(
        describeStrictLiveStartupError(StateError('timestamp unavailable')),
        contains('timestamp unavailable'),
      );
    });
  });

  test('releases local session after native OOM finalization failure and allows retry', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    const channel = MethodChannel('test/live_matched_audio_failure_recovery');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final nativeEvents = StreamController<dynamic>.broadcast();
    var failFirstStop = true;

    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'startCapture':
          return <String, Object>{
            'audioStartElapsedRealtimeNanos': 1000000000,
            'recognitionSessionStartElapsedRealtimeNanos': 1000000000,
          };
        case 'stopCapture':
          if (failFirstStop) {
            failFirstStop = false;
            throw PlatformException(
              code: 'LIVE_AUDIO_CAPTURE_FAILED',
              message: 'Android ran out of memory during Strict Live audio capture.',
            );
          }
          return <String, Object>{
            'audioPath': '/private/processing/strict-live.m4a',
            'durationMs': 1000,
            'audioStartElapsedRealtimeNanos': 1000000000,
            'recognitionSessionStartElapsedRealtimeNanos': 1000000000,
            'recognitionComplete': true,
            'capturedFrames': 48000,
          };
        default:
          throw MissingPluginException('Unexpected test method: ${call.method}');
      }
    });

    final service = LiveMatchedRecordingService(
      methodChannel: channel,
      eventStreamFactory: () => nativeEvents.stream,
    );

    addTearDown(() async {
      await service.dispose();
      await nativeEvents.close();
      messenger.setMockMethodCallHandler(channel, null);
    });

    Future<void> startSession() => service.start(
          scriptTokens: const [
            ScriptToken(
              index: 0,
              rawText: 'नमस्ते',
              normalized: 'नमस्ते',
            ),
          ],
          localeId: 'hi_IN',
          audioPath: '/private/processing/strict-live.m4a',
          estimatedVideoStartElapsedRealtimeNanos: 500000000,
        );

    await startSession();
    expect(service.isActive, isTrue);

    await expectLater(
      service.stop(),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'LIVE_AUDIO_CAPTURE_FAILED',
        ),
      ),
    );
    expect(service.isActive, isFalse);

    // A native OOM closes its active slot before returning PlatformException.
    // The same screen/service instance must be able to start a fresh session.
    await startSession();
    expect(service.isActive, isTrue);

    final recovered = await service.stop();
    expect(recovered.audioPath, '/private/processing/strict-live.m4a');
    expect(recovered.captureError, isNull);
    expect(service.isActive, isFalse);
  });
}
