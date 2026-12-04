import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/utils/speech_locale_resolver.dart';

void main() {
  group('SpeechLocaleResolver', () {
    test('detects Hindi and English scripts for Auto mode', () {
      expect(SpeechLocaleResolver.detectLocaleId('नमस्ते दुनिया'), 'hi_IN');
      expect(SpeechLocaleResolver.detectLocaleId('Hello world'), 'en_IN');
    });

    test('detects other supported writing systems for Auto mode', () {
      expect(SpeechLocaleResolver.detectLocaleId('வணக்கம் உலகம்'), 'ta_IN');
      expect(SpeechLocaleResolver.detectLocaleId('বাংলা ভাষা'), 'bn_IN');
      expect(SpeechLocaleResolver.detectLocaleId('こんにちは'), 'ja_JP');
    });

    test('explicit language selection overrides automatic script detection', () {
      expect(
        SpeechLocaleResolver.preferredLocaleForText(
          selectedLocaleId: 'en_US',
          scriptText: 'नमस्ते दुनिया',
        ),
        'en_US',
      );
      expect(
        SpeechLocaleResolver.preferredLocaleForText(
          selectedLocaleId: 'auto',
          scriptText: 'नमस्ते दुनिया',
        ),
        'hi_IN',
      );
    });

    test('recognizer locale guard rejects unresolved Auto sentinels', () {
      expect(SpeechLocaleResolver.isResolvedLocaleId('hi_IN'), isTrue);
      expect(SpeechLocaleResolver.isResolvedLocaleId('fr-FR'), isTrue);
      expect(SpeechLocaleResolver.isResolvedLocaleId('auto'), isFalse);
      expect(SpeechLocaleResolver.isResolvedLocaleId('und'), isFalse);
      expect(SpeechLocaleResolver.isResolvedLocaleId(''), isFalse);
    });

    test('maps ML Kit language tags to matching speech locale regions', () {
      expect(SpeechLocaleResolver.localeIdForLanguageTag('hi'), 'hi_IN');
      expect(SpeechLocaleResolver.localeIdForLanguageTag('en'), 'en_IN');
      expect(SpeechLocaleResolver.localeIdForLanguageTag('fr'), 'fr_FR');
      expect(SpeechLocaleResolver.localeIdForLanguageTag('pt'), 'pt_BR');
      expect(SpeechLocaleResolver.localeIdForLanguageTag('pt-PT'), 'pt_PT');
      expect(SpeechLocaleResolver.localeIdForLanguageTag('und'), isNull);
      expect(SpeechLocaleResolver.localeIdForLanguageTag(''), isNull);
    });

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

  test('refuses to start speech recognition with Auto or undetermined locale', () async {
    final statuses = <String>[];
    final started = await SpeechControllerService().startListening(
      localeId: 'auto',
      allowNetworkRecognition: false,
      onResult: (text, isFinal) {},
      onStatus: statuses.add,
    );

    expect(started, isFalse);
    expect(statuses.single, contains('language detection must finish'));
  });

  group('Recoverable speech errors', () {
    test('treats no-match and speech timeout as recoverable Android session errors', () {
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_no_match',
          permanent: true,
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_speech_timeout',
          permanent: true,
        ),
        isTrue,
      );
    });

    test('allows bounded retry for temporary Android provider failures', () {
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_network_timeout',
          permanent: true,
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_busy',
          permanent: true,
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_server',
          permanent: true,
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isProviderFailure('Speech warning: error_server'),
        isTrue,
      );
      expect(
        SpeechControllerService.isProviderFailure('Speech warning: error_no_match'),
        isFalse,
      );
      expect(
        SpeechControllerService.shouldRetryProviderFailure(1),
        isTrue,
      );
      expect(
        SpeechControllerService.shouldRetryProviderFailure(2),
        isTrue,
      );
      expect(
        SpeechControllerService.shouldRetryProviderFailure(3),
        isFalse,
      );
      expect(
        SpeechControllerService.explainError(
          'error_server',
          allowNetworkRecognition: false,
        ),
        contains('offline language pack'),
      );
      expect(
        SpeechControllerService.explainError(
          'error_server',
          allowNetworkRecognition: true,
        ),
        contains('internet connection'),
      );
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_server_disconnected',
          permanent: true,
        ),
        isFalse,
      );
      expect(
        SpeechControllerService.isProviderFailure(
          'Speech error: error_server_disconnected',
        ),
        isFalse,
      );
    });

    test('keeps permission and unsupported-language errors fatal', () {
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_permission',
          permanent: true,
        ),
        isFalse,
      );
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_language_unavailable',
          permanent: true,
        ),
        isFalse,
      );
    });

    test('honors a platform-marked transient error', () {
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_retry',
          permanent: false,
        ),
        isTrue,
      );
    });
  });

  group('Speech session completion status', () {
    test('recognizes the plugin completion status after final results', () {
      expect(SpeechControllerService.isSessionCompletedStatus('done'), isTrue);
      expect(SpeechControllerService.isSessionCompletedStatus('DONE'), isTrue);
    });

    test('restarts recoverable no-match and speech-timeout windows', () {
      expect(
        SpeechControllerService.isRecoverableSessionWarning(
          'Speech warning: error_no_match',
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableSessionWarning(
          'Speech warning: error_speech_timeout',
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableSessionWarning(
          'Speech warning: error_permission',
        ),
        isFalse,
      );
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
