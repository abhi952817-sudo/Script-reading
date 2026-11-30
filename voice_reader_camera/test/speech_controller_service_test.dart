import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/utils/speech_locale_resolver.dart';

void main() {
  group('SpeechLocaleResolver', () {
    test('uses the exact locale exposed by the provider', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: ['en_US', 'hi-IN'],
        ),
        'hi-IN',
      );
    });

    test('uses a same-language regional variant when exact locale is absent', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'en_IN',
          availableLocaleIds: ['en_US', 'fr_FR'],
        ),
        'en_US',
      );
    });

    test('prefers the system regional variant for the selected language', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'en_IN',
          availableLocaleIds: ['en_US', 'en_GB'],
          systemLocaleId: 'en_GB',
        ),
        'en_GB',
      );
    });

    test('does not silently switch to a different language', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: ['en_US', 'fr_FR'],
        ),
        isNull,
      );
    });

    test('returns null when the provider exposes no locales', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: [],
        ),
        isNull,
      );
    });
  });

  group('Speech session status normalization', () {
    test('recognizes terminal statuses without case or separator sensitivity', () {
      expect(SpeechControllerService.isSessionEndedStatus('done'), isTrue);
      expect(SpeechControllerService.isSessionEndedStatus('DONE'), isTrue);
      expect(SpeechControllerService.isSessionEndedStatus('notListening'), isTrue);
      expect(SpeechControllerService.isSessionEndedStatus('not_listening'), isTrue);
      expect(SpeechControllerService.isSessionEndedStatus('session-ended'), isTrue);
      expect(SpeechControllerService.isSessionEndedStatus('completed'), isTrue);
    });

    test('does not treat active or transient statuses as terminal', () {
      expect(SpeechControllerService.isSessionEndedStatus('listening'), isFalse);
      expect(SpeechControllerService.isSessionEndedStatus('notListeningNow'), isFalse);
      expect(SpeechControllerService.isSessionEndedStatus(''), isFalse);
    });
  });
}
