import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/services/speech_recognition_capability_service.dart';
import 'package:voice_reader_camera/utils/speech_locale_resolver.dart';


class FakeSpeechRecognizerAdapter implements SpeechRecognizerAdapter {
  bool listening = false;
  bool failInitialize = false;
  bool failListen = false;
  int initializeCalls = 0;
  int stopCalls = 0;
  bool? lastOnDevice;
  String? lastLocaleId;
  SpeechRecognizerErrorCallback? errorHandler;
  void Function(String)? statusHandler;
  final List<SpeechRecognizerResultCallback> resultHandlers = [];

  @override
  bool get isListening => listening;

  @override
  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  }) async {
    initializeCalls++;
    errorHandler = onError;
    statusHandler = onStatus;
    if (failInitialize) throw StateError('fake initialize failure');
    return true;
  }

  @override
  Future<List<String>> locales() async => ['hi_IN', 'en_IN'];

  @override
  Future<String?> systemLocale() async => 'hi_IN';

  @override
  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  }) async {
    if (failListen) {
      failListen = false;
      throw StateError('fake listen failure');
    }
    lastLocaleId = localeId;
    lastOnDevice = onDevice;
    listening = true;
    resultHandlers.add(onResult);
    statusHandler?.call('listening');
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    listening = false;
    statusHandler?.call('notListening');
  }

  void emitResult(int handlerIndex, String text, bool isFinal) {
    resultHandlers[handlerIndex](text, isFinal);
  }

  void emitError(String message, bool permanent) {
    errorHandler?.call(message, permanent);
  }
}

class FakeSoundLevelSpeechRecognizerAdapter extends FakeSpeechRecognizerAdapter
    implements SpeechSoundLevelRecognizerAdapter {
  SpeechRecognizerSoundLevelCallback? soundLevelHandler;

  @override
  Future<void> listenWithSoundLevel({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
    required SpeechRecognizerSoundLevelCallback onSoundLevelChange,
  }) async {
    if (failListen) {
      failListen = false;
      throw StateError('fake listen failure');
    }
    lastLocaleId = localeId;
    lastOnDevice = onDevice;
    listening = true;
    resultHandlers.add(onResult);
    soundLevelHandler = onSoundLevelChange;
    statusHandler?.call('listening');
  }

  void emitSoundLevel(double level) => soundLevelHandler?.call(level);
}

class FakeSpeechCapabilityReader implements SpeechRecognitionCapabilityReader {
  FakeSpeechCapabilityReader({
    required this.isAndroid,
    required this.capabilities,
  });

  @override
  final bool isAndroid;
  SpeechRecognitionCapabilities? capabilities;
  Completer<SpeechRecognitionCapabilities?>? pendingResponse;
  bool? lastCheckOfflineLanguage;
  int calls = 0;

  @override
  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  }) async {
    calls++;
    lastCheckOfflineLanguage = checkOfflineLanguage;
    final pending = pendingResponse;
    if (pending != null) return pending.future;
    return capabilities;
  }
}

SpeechRecognitionCapabilities fakeCapabilities({
  bool isLowMemory = false,
  bool lowRamDevice = false,
  String offlineLanguageStatus = 'installed',
  String? matchedOfflineLocale = 'hi-IN',
  bool defaultRecognizerAvailable = true,
  bool onDeviceRecognizerAvailable = true,
}) {
  return SpeechRecognitionCapabilities.fromPlatformMap({
    'apiLevel': 34,
    'defaultRecognizerAvailable': defaultRecognizerAvailable,
    'onDeviceRecognizerAvailable': onDeviceRecognizerAvailable,
    'offlineLanguageStatus': offlineLanguageStatus,
    'matchedOfflineLocale': matchedOfflineLocale,
    'lowRamDevice': lowRamDevice,
    'isLowMemory': isLowMemory,
    'memoryInfoAvailable': true,
    'availableMemoryBytes': isLowMemory ? 64 * 1024 * 1024 : 1024 * 1024 * 1024,
    'memoryThresholdBytes': 256 * 1024 * 1024,
  });
}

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

    test('matches speech error codes only at complete token boundaries', () {
      expect(
        SpeechControllerService.isRecoverableSessionWarning('error_no_match'),
        isTrue,
      );
      expect(
        SpeechControllerService.isRecoverableSessionWarning(
          'Speech warning: error_speech_timeout.',
        ),
        isTrue,
      );
      expect(
        SpeechControllerService.isProviderFailure('error_server_disconnected'),
        isTrue,
      );
      expect(
        SpeechControllerService.isProviderFailure(
          'error_server_disconnected_extra',
        ),
        isFalse,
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
        isTrue,
      );
      expect(
        SpeechControllerService.isProviderFailure(
          'Speech warning: error_server_disconnected',
        ),
        isTrue,
      );
    });

    test('explains a speech client crash more clearly on Android low-RAM devices', () {
      final message = SpeechControllerService.explainError(
        'error_client',
        allowNetworkRecognition: false,
        lowRamDevice: true,
      );

      expect(message, contains('classified as low-RAM'));
      expect(message, contains('Available memory may be insufficient'));
      expect(message, contains('Simple Reading'));
    });

    test('does not label an ordinary phone as low-RAM after a speech client crash', () {
      final message = SpeechControllerService.explainError(
        'error_client',
        allowNetworkRecognition: false,
      );

      expect(message, contains('stopped unexpectedly'));
      expect(message, isNot(contains('classified as low-RAM')));
      expect(message, isNot(contains('Simple Reading')));
    });

    test('re-checks Android memory when the speech service reports a client failure', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final reader = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(lowRamDevice: false),
      );
      final statuses = <String>[];
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: reader,
      );

      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
          onStatus: statuses.add,
        ),
        isTrue,
      );
      expect(reader.calls, 1);

      // Memory pressure may start after Voice Matching has already begun.
      reader.capabilities = fakeCapabilities(isLowMemory: true);
      adapter.emitError('error_client', true);
      await Future<void>.delayed(Duration.zero);

      expect(reader.calls, 2);
      expect(reader.lastCheckOfflineLanguage, isFalse);
      expect(statuses.join(' '), contains('critically low available memory'));
      expect(statuses.join(' '), contains('Simple Reading'));
      await service.stopListening();
    });

    test('does not re-check capability or route network for ordinary provider errors', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final reader = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(),
      );
      final statuses = <String>[];
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: reader,
      );

      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
          onStatus: statuses.add,
        ),
        isTrue,
      );
      adapter.emitError('error_server', true);
      await Future<void>.delayed(Duration.zero);

      expect(reader.calls, 1);
      expect(statuses.join(' '), contains('offline language pack'));
      await service.stopListening();
    });

    test('explains explicit memory/resource exhaustion without retrying it', () {
      for (final code in [
        'error_low_memory',
        'error_out_of_memory',
        'error_resource_exhausted',
      ]) {
        final message = SpeechControllerService.explainError(
          code,
          allowNetworkRecognition: false,
        );
        expect(message, contains('insufficient memory'));
        expect(
          SpeechControllerService.isRecoverableError(
            errorMessage: code,
            permanent: false,
          ),
          isFalse,
        );
      }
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

    test('does not retry unknown errors only because Android marks them non-permanent', () {
      expect(
        SpeechControllerService.isRecoverableError(
          errorMessage: 'error_retry',
          permanent: false,
        ),
        isFalse,
      );
    });
  });

  group('Injectable recognizer session coordinator', () {
    test('requests on-device recognition for the default offline setting', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: FakeSpeechCapabilityReader(
          isAndroid: false,
          capabilities: null,
        ),
      );

      final started = await service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
      );

      expect(started, isTrue);
      expect(adapter.lastOnDevice, isTrue);
      expect(adapter.lastLocaleId, 'hi_IN');
      await service.stopListening();
      expect(adapter.listening, isFalse);
    });

    test('uses a non-local request only after explicit network opt-in', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final capabilities = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(offlineLanguageStatus: 'not_checked'),
      );
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: capabilities,
      );

      final started = await service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: true,
        onResult: (text, isFinal) {},
      );

      expect(started, isTrue);
      expect(capabilities.lastCheckOfflineLanguage, isFalse);
      expect(adapter.lastOnDevice, isFalse);
      await service.stopListening();
    });

    test('blocks low-memory pressure in explicit network mode too', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final capabilities = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(
          isLowMemory: true,
          offlineLanguageStatus: 'not_checked',
        ),
      );
      final statuses = <String>[];
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: capabilities,
      );

      final started = await service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: true,
        onResult: (text, isFinal) {},
        onStatus: statuses.add,
      );

      expect(started, isFalse);
      expect(capabilities.lastCheckOfflineLanguage, isFalse);
      expect(adapter.initializeCalls, 0);
      expect(statuses.join(' '), contains('Close other apps'));
    });

    test('allows a low-RAM phone with a warning when current memory pressure is absent', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final capabilities = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(lowRamDevice: true),
      );
      final statuses = <String>[];
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: capabilities,
      );

      final started = await service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
        onStatus: statuses.add,
      );

      expect(started, isTrue);
      expect(statuses.join(' '), contains('low-RAM device'));
      await service.stopListening();
    });

    test('blocks current low-memory pressure before initializing the recognizer', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final capabilities = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(isLowMemory: true),
      );
      final statuses = <String>[];
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: capabilities,
      );

      final started = await service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
        onStatus: statuses.add,
      );

      expect(started, isFalse);
      expect(capabilities.lastCheckOfflineLanguage, isTrue);
      expect(adapter.initializeCalls, 0);
      expect(adapter.listening, isFalse);
      expect(statuses.join(' '), contains('Close other apps'));
      expect(statuses.join(' '), contains('permanently unsupported'));
    });

    test('a new screen takes ownership and stale results cannot reach the old screen', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final coordinator = SpeechRecognitionSessionCoordinator(adapter);
      final capabilities = FakeSpeechCapabilityReader(
        isAndroid: false,
        capabilities: null,
      );
      final first = SpeechControllerService(
        coordinator: coordinator,
        capabilityReader: capabilities,
      );
      final second = SpeechControllerService(
        coordinator: coordinator,
        capabilityReader: capabilities,
      );
      final firstResults = <String>[];
      final secondResults = <String>[];
      final firstStatuses = <String>[];
      final secondStatuses = <String>[];

      expect(
        await first.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) => firstResults.add(text),
          onStatus: firstStatuses.add,
        ),
        isTrue,
      );
      expect(
        await second.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) => secondResults.add(text),
          onStatus: secondStatuses.add,
        ),
        isTrue,
      );

      expect(firstStatuses.join(' '), contains('another screen'));
      adapter.emitError('error_server', true);
      expect(firstStatuses.join(' '), isNot(contains('server error')));
      expect(secondStatuses.join(' '), contains('server error'));
      expect(adapter.stopCalls, 1);
      adapter.emitResult(0, 'पुराना परिणाम', true);
      adapter.emitResult(1, 'नया परिणाम', true);
      expect(firstResults, isEmpty);
      expect(secondResults, ['नया परिणाम']);

      // An old screen cannot stop the microphone after the second screen owns it.
      await first.stopListening();
      expect(adapter.listening, isTrue);
      expect(adapter.stopCalls, 1);
      await second.stopListening();
      expect(adapter.listening, isFalse);
      expect(adapter.stopCalls, 2);
    });

    test('coalesces a duplicate start while capability inspection is pending', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final pending = Completer<SpeechRecognitionCapabilities?>();
      final reader = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(),
      )..pendingResponse = pending;
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: reader,
      );

      final firstStart = service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
      );
      await Future<void>.delayed(Duration.zero);
      expect(reader.calls, 1);

      final duplicateStart = service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
      );
      expect(identical(firstStart, duplicateStart), isTrue);
      expect(reader.calls, 1);

      var firstSettled = false;
      var duplicateSettled = false;
      unawaited(firstStart.then((_) => firstSettled = true));
      unawaited(duplicateStart.then((_) => duplicateSettled = true));
      await Future<void>.delayed(Duration.zero);
      expect(firstSettled, isFalse);
      expect(duplicateSettled, isFalse);

      reader.pendingResponse = null;
      pending.complete(fakeCapabilities());
      expect(await firstStart, isTrue);
      expect(await duplicateStart, isTrue);
      expect(adapter.resultHandlers.length, 1);
      await service.stopListening();
    });

    test('pause cancels a pending capability check before the microphone opens', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final pending = Completer<SpeechRecognitionCapabilities?>();
      final reader = FakeSpeechCapabilityReader(
        isAndroid: true,
        capabilities: fakeCapabilities(),
      )..pendingResponse = pending;
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: reader,
      );

      final start = service.startListening(
        localeId: 'hi_IN',
        allowNetworkRecognition: false,
        onResult: (text, isFinal) {},
      );
      await Future<void>.delayed(Duration.zero);
      expect(reader.calls, 1);

      await service.stopListening();

      // Resolve the fake platform response after Stop has invalidated the
      // request token; the continuation must not open the microphone.
      reader.pendingResponse = null;
      pending.complete(fakeCapabilities());
      expect(await start, isFalse);

      expect(adapter.resultHandlers, isEmpty);
      expect(adapter.listening, isFalse);
    });

    test('a duplicate start while already listening does not reset the active session', () async {
      final adapter = FakeSpeechRecognizerAdapter();
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: FakeSpeechCapabilityReader(
          isAndroid: false,
          capabilities: null,
        ),
      );

      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
        ),
        isTrue,
      );
      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
        ),
        isTrue,
      );
      expect(adapter.resultHandlers.length, 1);
      expect(adapter.stopCalls, 0);
      await service.stopListening();
    });

    test('initialization and listen failures are returned as actionable statuses', () async {
      final adapter = FakeSpeechRecognizerAdapter()..failInitialize = true;
      final service = SpeechControllerService(
        coordinator: SpeechRecognitionSessionCoordinator(adapter),
        capabilityReader: FakeSpeechCapabilityReader(
          isAndroid: false,
          capabilities: null,
        ),
      );
      final statuses = <String>[];

      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
          onStatus: statuses.add,
        ),
        isFalse,
      );
      expect(statuses.join(' '), contains('initialization failed'));

      adapter.failInitialize = false;
      adapter.failListen = true;
      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
          onStatus: statuses.add,
        ),
        isFalse,
      );
      expect(statuses.join(' '), contains('fake listen failure'));
      expect(adapter.listening, isFalse);
      expect(adapter.resultHandlers, isEmpty);

      // The serialized queue remains usable after a thrown listen operation,
      // and the failure must not leave a stale "listening" guard behind.
      expect(
        await service.startListening(
          localeId: 'hi_IN',
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {},
          onStatus: statuses.add,
        ),
        isTrue,
      );
      expect(adapter.listening, isTrue);
      expect(adapter.resultHandlers.length, 1);
      await service.stopListening();
    });
  });

  group('Shared bounded speech recovery policy', () {
    test('deduplicates no-match plus a following done status', () {
      final tracker = SpeechSessionRecoveryTracker()..beginWindow();

      expect(
        tracker.handleStatus('Speech warning: error_no_match'),
        SpeechRecoveryAction.restart,
      );
      expect(
        tracker.handleStatus('done'),
        SpeechRecoveryAction.ignore,
      );
      expect(tracker.consecutiveEmptyWindows, 1);
    });

    test('only a non-empty final result resets empty windows and provider retries', () {
      final tracker = SpeechSessionRecoveryTracker();
      tracker.beginWindow();
      tracker.handleStatus('done');
      tracker.beginWindow();
      tracker.recordResult('interim transcript', isFinal: false);
      tracker.handleStatus('done');
      expect(tracker.consecutiveEmptyWindows, 2);

      tracker.beginWindow();
      tracker.recordResult('नमस्ते दुनिया', isFinal: true);
      expect(tracker.handleStatus('done'), SpeechRecoveryAction.restart);
      expect(tracker.consecutiveEmptyWindows, 0);
      expect(tracker.consecutiveProviderFailures, 0);
    });

    test('pauses after eight consecutive windows without final speech', () {
      final tracker = SpeechSessionRecoveryTracker();
      for (var index = 0;
          index < SpeechSessionRecoveryTracker.maxConsecutiveEmptyWindows;
          index++) {
        tracker.beginWindow();
        final decision = tracker.handleStatus('done');
        if (index < 7) {
          expect(decision, SpeechRecoveryAction.restart);
        } else {
          expect(decision, SpeechRecoveryAction.pause);
        }
      }
      expect(tracker.pauseMessage, contains('8 listening windows'));
    });

    test('provider failures are separately bounded and deduplicated', () {
      final tracker = SpeechSessionRecoveryTracker();
      tracker.beginWindow();
      expect(
        tracker.handleStatus('Speech warning: error_server'),
        SpeechRecoveryAction.restart,
      );
      expect(tracker.handleStatus('done'), SpeechRecoveryAction.ignore);

      tracker.beginWindow();
      expect(
        tracker.handleStatus('Speech warning: error_network_timeout'),
        SpeechRecoveryAction.restart,
      );
      tracker.beginWindow();
      expect(
        tracker.handleStatus('Speech warning: error_server_disconnected'),
        SpeechRecoveryAction.pause,
      );
      expect(tracker.consecutiveProviderFailures, 3);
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
  test('forwards microphone sound levels only to the active recognition owner',
      () async {
    final adapter = FakeSoundLevelSpeechRecognizerAdapter();
    final service = SpeechControllerService(
      coordinator: SpeechRecognitionSessionCoordinator(adapter),
      capabilityReader: FakeSpeechCapabilityReader(
        isAndroid: false,
        capabilities: null,
      ),
    );
    final levels = <double>[];

    final started = await service.startListening(
      localeId: 'hi_IN',
      allowNetworkRecognition: false,
      onResult: (text, isFinal) {},
      onSoundLevelChange: levels.add,
    );

    expect(started, isTrue);
    adapter.emitSoundLevel(2.5);
    adapter.emitSoundLevel(7.0);
    expect(levels, [2.5, 7.0]);

    await service.stopListening();
    adapter.emitSoundLevel(9.0);
    expect(levels, [2.5, 7.0]);
  });


}
