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

    test('does not silently switch to a different language in on-device mode', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: ['en_US', 'fr_FR'],
        ),
        isNull,
      );
    });

    test('keeps the requested locale for network mode when the on-device list omits its language', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: ['en_US', 'fr_FR'],
          allowUnlistedPreferredLocale: true,
        ),
        'hi_IN',
      );
    });

    test('keeps the requested locale for network mode when locale enumeration is empty', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'en_IN',
          availableLocaleIds: [],
          allowUnlistedPreferredLocale: true,
        ),
        'en_IN',
      );
    });

    test('requires an advertised locale in on-device mode when enumeration is empty', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: 'hi_IN',
          availableLocaleIds: [],
        ),
        isNull,
      );
    });

    test('rejects a blank preferred locale', () {
      expect(
        SpeechLocaleResolver.resolve(
          preferredLocaleId: ' ',
          availableLocaleIds: ['hi_IN'],
        ),
        isNull,
      );
    });
  });

  group('Speech session completion status', () {
    test('recognizes the plugin completion status after final results', () {
      expect(SpeechControllerService.isSessionCompletedStatus('done'), isTrue);
      expect(SpeechControllerService.isSessionCompletedStatus('DONE'), isTrue);
    });

    test('does not restart on notListening because final results may still be pending', () {
      expect(SpeechControllerService.isSessionCompletedStatus('notListening'), isFalse);
      expect(SpeechControllerService.isSessionCompletedStatus('not_listening'), isFalse);
    });

    test('does not treat active or unrelated statuses as complete', () {
      expect(SpeechControllerService.isSessionCompletedStatus('listening'), isFalse);
      expect(SpeechControllerService.isSessionCompletedStatus('completed'), isFalse);
      expect(SpeechControllerService.isSessionCompletedStatus(''), isFalse);
    });
  });
}
