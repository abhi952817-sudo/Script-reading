import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/speech_recognition_capability_service.dart';

void main() {
  group('SpeechRecognitionCapabilities offline policy', () {
    test('does not claim offline verification on Android 11 and earlier', () {
      final capabilities = SpeechRecognitionCapabilities(
        apiLevel: 30,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: false,
        offlineLocaleStatus: OfflineSpeechLocaleStatus.notVerifiable,
      );

      expect(capabilities.offlineBlockReason('hi_IN'), isNotNull);
    });

    test('allows an on-device service on API 31-32 with runtime locale validation', () {
      final capabilities = SpeechRecognitionCapabilities(
        apiLevel: 32,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: true,
        offlineLocaleStatus:
            OfflineSpeechLocaleStatus.languageCheckUnavailable,
      );

      expect(capabilities.offlineBlockReason('hi_IN'), isNull);
    });

    test('rejects API 31-32 when no on-device recognizer exists', () {
      final capabilities = SpeechRecognitionCapabilities(
        apiLevel: 31,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: false,
        offlineLocaleStatus: OfflineSpeechLocaleStatus.unavailable,
      );

      expect(capabilities.offlineBlockReason('hi_IN'), isNotNull);
    });

    test('accepts only an installed matching offline locale on API 33+', () {
      final installed = SpeechRecognitionCapabilities(
        apiLevel: 33,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: true,
        offlineLocaleStatus: OfflineSpeechLocaleStatus.installed,
        matchedOfflineLocale: 'hi-IN',
      );
      final downloadable = SpeechRecognitionCapabilities(
        apiLevel: 33,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: true,
        offlineLocaleStatus: OfflineSpeechLocaleStatus.downloadable,
      );

      expect(installed.offlineBlockReason('hi_IN'), isNull);
      expect(downloadable.offlineBlockReason('hi_IN'), isNotNull);
    });

    test('does not treat pending, unsupported or failed checks as installed', () {
      for (final status in [
        OfflineSpeechLocaleStatus.pending,
        OfflineSpeechLocaleStatus.unsupported,
        OfflineSpeechLocaleStatus.checkFailed,
        OfflineSpeechLocaleStatus.unknown,
      ]) {
        final capabilities = SpeechRecognitionCapabilities(
          apiLevel: 34,
          defaultRecognizerAvailable: true,
          onDeviceRecognizerAvailable: true,
          offlineLocaleStatus: status,
        );

        expect(
          capabilities.offlineBlockReason('en_IN'),
          isNotNull,
          reason: '$status must not enable local-only recognition',
        );
      }
    });

    test('API availability is not mistaken for provider feature support', () {
      final capabilities = SpeechRecognitionCapabilities(
        apiLevel: 34,
        defaultRecognizerAvailable: true,
        onDeviceRecognizerAvailable: true,
        offlineLocaleStatus: OfflineSpeechLocaleStatus.installed,
        segmentedApiAvailable: true,
        wordTimingApiAvailable: true,
      );

      expect(capabilities.segmentedApiAvailable, isTrue);
      expect(capabilities.wordTimingApiAvailable, isTrue);
      expect(capabilities.segmentedProviderSupport, 'runtime_only');
      expect(capabilities.wordTimingProviderSupport, 'runtime_only');
    });

    test('parses native capability responses conservatively', () {
      final capabilities =
          SpeechRecognitionCapabilities.fromPlatformMap({
        'apiLevel': 33,
        'defaultRecognizerAvailable': true,
        'onDeviceRecognizerAvailable': true,
        'offlineLanguageStatus': 'installed',
        'matchedOfflineLocale': 'hi-IN',
        'segmentedApiAvailable': true,
        'wordTimingApiAvailable': false,
      });

      expect(capabilities.apiLevel, 33);
      expect(capabilities.offlineLocaleStatus,
          OfflineSpeechLocaleStatus.installed);
      expect(capabilities.matchedOfflineLocale, 'hi-IN');
      expect(capabilities.segmentedProviderSupport, 'runtime_only');
    });

    test('missing native fields never default to on-device support', () {
      final capabilities =
          SpeechRecognitionCapabilities.fromPlatformMap(const {});

      expect(capabilities.apiLevel, 0);
      expect(capabilities.onDeviceRecognizerAvailable, isFalse);
      expect(capabilities.offlineBlockReason('hi_IN'), isNotNull);
    });
  });
}
