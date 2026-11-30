import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/live_matched_recording_service.dart';

void main() {
  group('LiveRecognitionTimestampValidator', () {
    test('accepts the first zero-offset word and later increasing timestamps', () {
      final validator = LiveRecognitionTimestampValidator();

      expect(validator.validate(0), 0);
      expect(validator.validate(125), 125);
      expect(validator.validate(260), 260);
    });

    test('rejects repeated zero timestamps when word timing is unsupported', () {
      final validator = LiveRecognitionTimestampValidator();

      expect(validator.validate(0), 0);
      expect(() => validator.validate(0), throwsStateError);
    });

    test('rejects repeated and out-of-order word timestamps', () {
      final validator = LiveRecognitionTimestampValidator();

      validator.validate(100);
      expect(() => validator.validate(100), throwsStateError);
      expect(() => validator.validate(90), throwsStateError);
    });

    test('rejects negative timestamps', () {
      final validator = LiveRecognitionTimestampValidator();

      expect(() => validator.validate(-1), throwsRangeError);
    });

    test('can be reset between recording sessions', () {
      final validator = LiveRecognitionTimestampValidator();

      validator.validate(50);
      validator.reset();

      expect(validator.validate(0), 0);
    });
  });
}
