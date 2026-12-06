import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
