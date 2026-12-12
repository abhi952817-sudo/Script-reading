import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

import '../utils/speech_locale_resolver.dart';
import 'speech_recognition_capability_service.dart';

typedef SpeechRecognizerResultCallback = void Function(
  String text,
  bool isFinal,
);
typedef SpeechRecognizerErrorCallback = void Function(
  String message,
  bool permanent,
);
typedef SpeechRecognizerSoundLevelCallback = void Function(double level);

/// Narrow adapter around speech_to_text. Tests can replace the Android/iOS
/// plugin with a deterministic fake without changing production recognition.
abstract interface class SpeechRecognizerAdapter {
  bool get isListening;

  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  });

  Future<List<String>> locales();

  Future<String?> systemLocale();

  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  });

  Future<void> stop();
}

/// Optional capability implemented by recognizers that expose microphone
/// input-level updates. Kept separate so existing injected recognizer fakes
/// and adapters do not need a second microphone or a new required API.
abstract interface class SpeechSoundLevelRecognizerAdapter {
  Future<void> listenWithSoundLevel({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
    required SpeechRecognizerSoundLevelCallback onSoundLevelChange,
  });
}

/// Production adapter. The app creates one instance inside the shared
/// coordinator so the process-wide plugin has exactly one owner.
class SpeechToTextRecognizerAdapter
    implements SpeechRecognizerAdapter, SpeechSoundLevelRecognizerAdapter {
  SpeechToTextRecognizerAdapter(this._speech);

  final SpeechToText _speech;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  }) {
    return _speech.initialize(
      onError: (error) => onError(error.errorMsg, error.permanent),
      onStatus: onStatus,
    );
  }

  @override
  Future<List<String>> locales() async {
    final available = await _speech.locales();
    return available.map((locale) => locale.localeId).toList(growable: false);
  }

  @override
  Future<String?> systemLocale() async {
    final locale = await _speech.systemLocale();
    return locale?.localeId;
  }

  @override
  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  }) =>
      _listen(
        localeId: localeId,
        onDevice: onDevice,
        onResult: onResult,
      );

  @override
  Future<void> listenWithSoundLevel({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
    required SpeechRecognizerSoundLevelCallback onSoundLevelChange,
  }) =>
      _listen(
        localeId: localeId,
        onDevice: onDevice,
        onResult: onResult,
        onSoundLevelChange: onSoundLevelChange,
      );

  Future<void> _listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
    SpeechRecognizerSoundLevelCallback? onSoundLevelChange,
  }) async {
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        onDevice: onDevice,
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      onSoundLevelChange: onSoundLevelChange,
    );
  }

  @override
  Future<void> stop() => _speech.stop();
}

/// Owns the single process-wide recognizer and serializes every operation.
/// Each screen receives an owner ID; a new screen revokes and stops the old
/// owner before its own listener can start.
class SpeechRecognitionSessionCoordinator {
  SpeechRecognitionSessionCoordinator(this._recognizer);

  final SpeechRecognizerAdapter _recognizer;

  bool _initialized = false;
  Future<bool>? _initializing;
  int _generation = 0;
  int? _activeOwnerId;
  void Function(String status)? _ownerStatus;
  bool _activeAllowNetworkRecognition = false;
  bool _activeLowRamDevice = false;
  bool _listenAttemptInFlight = false;
  bool _startRequestInFlight = false;
  int _startRequestGeneration = 0;
  int? _startRequestOwnerId;
  Completer<bool>? _pendingStartCompleter;
  SpeechRecognitionCapabilityReader? _activeCapabilityReader;
  String? _activeLocaleId;
  bool _hasListeningStatus = false;
  Future<void> _operationQueue = Future<void>.value();

  bool get hasActiveOwner => _activeOwnerId != null;

  bool _owns(int ownerId, int generation) =>
      _activeOwnerId == ownerId && _generation == generation;

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final completer = Completer<T>();
    _operationQueue = _operationQueue.then((_) async {
      try {
        completer.complete(await operation());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<bool> _claimOwner(int ownerId) async {
    final previousOwner = _activeOwnerId;
    if (previousOwner == null) return true;

    final previousStatus = _ownerStatus;
    // Revoke callbacks before native stop. Any asynchronous work still
    // resolving a locale/capability is now stale and cannot open the mic.
    _generation++;
    _activeOwnerId = null;
    _ownerStatus = null;
    _listenAttemptInFlight = false;
    _hasListeningStatus = false;
    _activeCapabilityReader = null;
    _activeLocaleId = null;

    if (previousOwner != ownerId) {
      previousStatus?.call(
        'Speech recognition unavailable: another screen requested microphone access. The previous Voice Matching session was stopped.',
      );
    }

    try {
      await _serialize(() async {
        if (_recognizer.isListening) {
          await _recognizer.stop();
        }
      });
      return true;
    } catch (error) {
      previousStatus?.call(
        'Speech recognition could not be handed over safely. Close the previous reading screen and try again: $error',
      );
      return false;
    }
  }

  Future<bool> _initialize() {
    if (_initialized) return Future<bool>.value(true);
    return _initializing ??= _recognizer
        .initialize(
          onError: _handlePlatformError,
          onStatus: _handlePlatformStatus,
        )
        .then((ready) {
          _initialized = ready;
          return ready;
        })
        .whenComplete(() => _initializing = null);
  }

  void _handlePlatformError(String errorMessage, bool permanent) {
    // This plugin callback has no session ID. Route it to the current owner,
    // then refresh Android's memory snapshot for resource/client errors.
    final ownerId = _activeOwnerId;
    if (ownerId == null || !_listenAttemptInFlight) return;
    unawaited(_reportPlatformError(
      ownerId: ownerId,
      generation: _generation,
      errorMessage: errorMessage,
      permanent: permanent,
    ));
  }

  Future<void> _reportPlatformError({
    required int ownerId,
    required int generation,
    required String errorMessage,
    required bool permanent,
  }) async {
    var lowRamDevice = _activeLowRamDevice;
    var currentLowMemory = false;
    final capabilityReader = _activeCapabilityReader;
    final localeId = _activeLocaleId;

    if (SpeechControllerService.isMemoryRelatedError(errorMessage) &&
        capabilityReader?.isAndroid == true &&
        localeId != null) {
      try {
        final currentCapabilities = await capabilityReader!.inspect(
          localeId: localeId,
          checkOfflineLanguage: false,
        );
        if (!_owns(ownerId, generation)) return;
        if (currentCapabilities != null) {
          lowRamDevice = currentCapabilities.lowRamDevice;
          currentLowMemory =
              currentCapabilities.resourceBlockReason != null;
          _activeLowRamDevice = lowRamDevice;
        }
      } catch (_) {
        if (!_owns(ownerId, generation)) return;
        // Retain the preflight classification if the live memory query fails.
      }
    }
    if (!_owns(ownerId, generation)) return;

    final recoverable = SpeechControllerService.isRecoverableError(
      errorMessage: errorMessage,
      permanent: permanent,
    );
    final details = SpeechControllerService.explainError(
      errorMessage,
      allowNetworkRecognition: _activeAllowNetworkRecognition,
      lowRamDevice: lowRamDevice,
      currentLowMemory: currentLowMemory,
    );
    _listenAttemptInFlight = false;
    _hasListeningStatus = false;
    _ownerStatus?.call(
      (recoverable ? 'Speech warning: ' : 'Speech error: ') + details,
    );
  }

  void _handlePlatformStatus(String status) {
    if (_activeOwnerId == null) return;
    final normalized = status.trim().toLowerCase();
    if (normalized == 'listening') {
      _hasListeningStatus = true;
    } else if ((normalized == 'done' ||
            normalized == 'notlistening' ||
            normalized == 'not_listening') &&
        !_hasListeningStatus) {
      // Ignore a completion/status event delivered before this owner's
      // recognizer actually entered its listening window.
      return;
    }
    if (!_listenAttemptInFlight && normalized != 'listening') return;
    if (normalized == 'done') {
      _listenAttemptInFlight = false;
      _hasListeningStatus = false;
    }
    _ownerStatus?.call(status);
  }

  Future<String?> _resolveAvailableLocale(
    String preferredLocaleId, {
    required bool allowNetworkRecognition,
  }) async {
    try {
      final availableLocaleIds = await _recognizer.locales();
      final systemLocaleId = await _recognizer.systemLocale();
      return SpeechLocaleResolver.resolve(
        preferredLocaleId: preferredLocaleId,
        availableLocaleIds: availableLocaleIds,
        systemLocaleId: systemLocaleId,
        allowUnlistedPreferredLocale: allowNetworkRecognition,
      );
    } catch (_) {
      // Android's locale enumeration can expose only installed on-device
      // models. In explicit network mode the provider may still support the
      // requested language, so retain that requested locale.
      return allowNetworkRecognition ? preferredLocaleId.trim() : null;
    }
  }

  Future<bool> initializeForOwner({
    required int ownerId,
    void Function(String status)? onStatus,
  }) async {
    if (!await _claimOwner(ownerId)) return false;
    final generation = ++_generation;
    _activeOwnerId = ownerId;
    _ownerStatus = onStatus;
    try {
      final ready = await _initialize();
      if (!_owns(ownerId, generation)) return false;
      if (!ready) {
        _ownerStatus?.call(
          'Speech recognition unavailable: check microphone permission and the Android speech service.',
        );
      }
      return ready;
    } catch (error) {
      if (_owns(ownerId, generation)) {
        _ownerStatus?.call(
          'Speech error: service initialization failed: $error',
        );
      }
      return false;
    }
  }

  Future<bool> startListening({
    required int ownerId,
    required SpeechRecognitionCapabilityReader capabilityReader,
    required String localeId,
    required bool allowNetworkRecognition,
    required SpeechRecognizerResultCallback onResult,
    void Function(String status)? onStatus,
    SpeechRecognizerSoundLevelCallback? onSoundLevelChange,
  }) {
    if (_startRequestInFlight && _startRequestOwnerId == ownerId) {
      final pending = _pendingStartCompleter;
      if (pending != null) return pending.future;
    }
    if (_activeOwnerId == ownerId &&
        (_listenAttemptInFlight || _recognizer.isListening)) {
      return Future<bool>.value(true);
    }

    // A new screen or changed session supersedes the old pending request.
    // Its Future resolves false immediately; its stale token cannot open mic.
    if (_startRequestInFlight) {
      _startRequestGeneration++;
      _startRequestInFlight = false;
      _startRequestOwnerId = null;
      final previous = _pendingStartCompleter;
      _pendingStartCompleter = null;
      if (previous != null && !previous.isCompleted) {
        previous.complete(false);
      }
    }

    final requestGeneration = ++_startRequestGeneration;
    final completer = Completer<bool>();
    _startRequestInFlight = true;
    _startRequestOwnerId = ownerId;
    _pendingStartCompleter = completer;

    final operation = _startListeningInternal(
      ownerId: ownerId,
      capabilityReader: capabilityReader,
      localeId: localeId,
      allowNetworkRecognition: allowNetworkRecognition,
      onResult: onResult,
      onStatus: onStatus,
      onSoundLevelChange: onSoundLevelChange,
      requestGeneration: requestGeneration,
    );
    unawaited(operation.then(
      (started) {
        if (!completer.isCompleted) completer.complete(started);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    ));
    return completer.future;
  }

  Future<bool> _startListeningInternal({
    required int ownerId,
    required SpeechRecognitionCapabilityReader capabilityReader,
    required String localeId,
    required bool allowNetworkRecognition,
    required SpeechRecognizerResultCallback onResult,
    void Function(String status)? onStatus,
    SpeechRecognizerSoundLevelCallback? onSoundLevelChange,
    required int requestGeneration,
  }) async {
    try {
      final claimed = await _claimOwner(ownerId);
      if (requestGeneration != _startRequestGeneration) return false;
      if (!claimed) {
        onStatus?.call(
          'Speech recognition could not safely stop the previous session. Close the other reading screen and try again.',
        );
        return false;
      }

      final generation = ++_generation;
    _activeOwnerId = ownerId;
    _ownerStatus = onStatus;
    _activeAllowNetworkRecognition = allowNetworkRecognition;
    _activeLowRamDevice = false;
    _activeCapabilityReader = capabilityReader;
    _activeLocaleId = localeId;
    _listenAttemptInFlight = false;
    _hasListeningStatus = false;

    void reportStatus(String status) {
      if (requestGeneration == _startRequestGeneration &&
          _owns(ownerId, generation)) {
        onStatus?.call(status);
      }
    }

    if (!SpeechLocaleResolver.isResolvedLocaleId(localeId)) {
      reportStatus(
        'Speech recognition unavailable: automatic script language detection must finish before recognition starts.',
      );
      return false;
    }

    SpeechRecognitionCapabilities? capabilities;
    SpeechRecognitionCapabilities? verifiedOfflineCapabilities;
    if (capabilityReader.isAndroid) {
      try {
        capabilities = await capabilityReader.inspect(
          localeId: localeId,
          checkOfflineLanguage: !allowNetworkRecognition,
        );
      } catch (error) {
        if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
        reportStatus(
          'Speech recognition unavailable: Android speech capability and memory status could not be checked. Update or enable the Android speech service, then try again. No fallback was started. Details: $error',
        );
        return false;
      }
      if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
      if (capabilities == null) {
        reportStatus(
          'Speech recognition unavailable: this phone did not return its speech-service and memory capability information. Recognition was not started; no network fallback was attempted.',
        );
        return false;
      }

      _activeLowRamDevice = capabilities.lowRamDevice;
      final resourceBlock = capabilities.resourceBlockReason;
      if (resourceBlock != null) {
        reportStatus('Speech recognition unavailable: ' + resourceBlock);
        return false;
      }

      if (allowNetworkRecognition) {
        if (!capabilities.defaultRecognizerAvailable) {
          reportStatus(
            'Speech recognition unavailable: Android does not report an installed default speech-recognition service. Install or enable one in Android Settings.',
          );
          return false;
        }
      } else {
        final blockReason = capabilities.offlineBlockReason(localeId);
        if (blockReason != null) {
          reportStatus('Speech recognition unavailable: ' + blockReason);
          return false;
        }
        verifiedOfflineCapabilities = capabilities;
      }
    }

    bool ready;
    try {
      ready = await _initialize();
    } catch (error) {
      if (_owns(ownerId, generation)) {
        reportStatus('Speech error: service initialization failed: $error');
      }
      return false;
    }
    if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
    if (!ready) {
      reportStatus(
        'Speech recognition unavailable: check microphone permission and the device speech service.',
      );
      return false;
    }

    try {
      final resolvedLocale = capabilityReader.isAndroid &&
              !allowNetworkRecognition &&
              verifiedOfflineCapabilities != null
          ? (verifiedOfflineCapabilities.matchedOfflineLocale
                  ?.replaceAll('-', '_') ??
              localeId.trim())
          : await _resolveAvailableLocale(
              localeId,
              allowNetworkRecognition: allowNetworkRecognition,
            );
      if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
      if (resolvedLocale == null) {
        reportStatus(
          'Speech recognition unavailable: the detected language (' +
              localeId +
              ') is not available in the installed speech service. Install that language pack or explicitly enable network recognition; the app will not switch to a different language.',
        );
        return false;
      }

      final started = await _serialize(() async {
        if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
        if (_recognizer.isListening) {
          await _recognizer.stop();
        }
        if (requestGeneration != _startRequestGeneration || !_owns(ownerId, generation)) return false;
        _listenAttemptInFlight = true;
        _hasListeningStatus = false;
        final guardedResult = (String text, bool isFinal) {
          if (_owns(ownerId, generation)) onResult(text, isFinal);
        };
        final recognizer = _recognizer;
        if (onSoundLevelChange != null &&
            recognizer is SpeechSoundLevelRecognizerAdapter) {
          final soundLevelRecognizer =
              recognizer as SpeechSoundLevelRecognizerAdapter;
          await soundLevelRecognizer.listenWithSoundLevel(
            localeId: resolvedLocale,
            onDevice: !allowNetworkRecognition,
            onResult: guardedResult,
            onSoundLevelChange: (level) {
              if (_owns(ownerId, generation) && level.isFinite) {
                onSoundLevelChange(level);
              }
            },
          );
        } else {
          await recognizer.listen(
            localeId: resolvedLocale,
            // Local-only remains the default. A false value is used only after
            // the explicit network-recognition setting has been enabled.
            onDevice: !allowNetworkRecognition,
            onResult: guardedResult,
          );
        }
        return true;
      });

      if (requestGeneration != _startRequestGeneration ||
          !started ||
          !_owns(ownerId, generation)) {
        return false;
      }
      final localStatus = verifiedOfflineCapabilities != null &&
              verifiedOfflineCapabilities.apiLevel < 33
          ? 'Voice recognition started (on-device service available; language support will be confirmed by the provider)'
          : 'Voice recognition started (verified on-device mode)';
      final startedMessage = allowNetworkRecognition
          ? 'Voice recognition started (network recognition is allowed; provider routing may vary)'
          : localStatus;
      final resourceWarning = capabilities?.resourceWarning;
      reportStatus(
        resourceWarning == null
            ? startedMessage
            : startedMessage + '. ' + resourceWarning,
      );
      return true;
    } catch (error) {
      if (requestGeneration == _startRequestGeneration &&
          _owns(ownerId, generation)) {
        // listen() may fail after a provider has partially opened the mic.
        // Clear the active-window flags and release that partial session
        // before allowing a user retry.
        _listenAttemptInFlight = false;
        _hasListeningStatus = false;
        try {
          await _serialize(() async {
            if (_owns(ownerId, generation) && _recognizer.isListening) {
              await _recognizer.stop();
            }
          });
        } catch (_) {
          // Keep the original startup error for the user-facing status.
        }
        reportStatus(
          allowNetworkRecognition
              ? 'Speech recognition could not start: $error'
              : 'On-device recognition could not start for ' +
                  localeId +
                  '. No network fallback was used; check the installed language pack and microphone access. Details: $error',
        );
      }
      return false;
    }
    } finally {
      if (requestGeneration == _startRequestGeneration) {
        _startRequestInFlight = false;
        _startRequestOwnerId = null;
        _pendingStartCompleter = null;
      }
    }
  }

  Future<void> stopListening(int ownerId) async {
    final hasPendingStart =
        _startRequestInFlight && _startRequestOwnerId == ownerId;
    if (_activeOwnerId != ownerId && !hasPendingStart) return;

    if (hasPendingStart) {
      _startRequestGeneration++;
      _startRequestInFlight = false;
      _startRequestOwnerId = null;
      final pending = _pendingStartCompleter;
      _pendingStartCompleter = null;
      if (pending != null && !pending.isCompleted) {
        pending.complete(false);
      }
    }
    if (_activeOwnerId != ownerId) return;

    _generation++;
    _activeOwnerId = null;
    _ownerStatus = null;
    _activeLowRamDevice = false;
    _activeCapabilityReader = null;
    _activeLocaleId = null;
    _listenAttemptInFlight = false;
    _hasListeningStatus = false;
    await _serialize(() async {
      if (_recognizer.isListening) {
        await _recognizer.stop();
      }
    });
  }
}

class SpeechControllerService {
  SpeechControllerService({
    SpeechRecognitionCapabilityReader? capabilityReader,
    SpeechRecognitionSessionCoordinator? coordinator,
  })  : _capabilityReader =
            capabilityReader ?? SpeechRecognitionCapabilityService(),
        _coordinator = coordinator ?? _sharedCoordinator,
        _ownerId = ++_nextOwnerId;

  static int _nextOwnerId = 0;
  static const int maxProviderFailureRetries = 3;
  static final SpeechRecognitionSessionCoordinator _sharedCoordinator =
      SpeechRecognitionSessionCoordinator(
    SpeechToTextRecognizerAdapter(SpeechToText()),
  );

  final SpeechRecognitionCapabilityReader _capabilityReader;
  final SpeechRecognitionSessionCoordinator _coordinator;
  final int _ownerId;

  static bool isSessionCompletedStatus(String status) =>
      status.trim().toLowerCase() == 'done';

  static bool isRecoverableSessionWarning(String status) {
    final value = status.trim().toLowerCase();
    return _containsErrorCode(value, 'error_no_match') ||
        _containsErrorCode(value, 'error_speech_timeout');
  }

  static bool _containsErrorCode(String message, String code) {
    // Underscores are code-name characters; this avoids classifying
    // error_server_disconnected as a generic error_server by accident.
    final pattern = RegExp(
      '(^|[^a-z0-9_])' + RegExp.escape(code) + r'($|[^a-z0-9_])',
    );
    return pattern.hasMatch(message);
  }

  static bool isMemoryRelatedError(String message) {
    final value = message.toLowerCase();
    return _containsErrorCode(value, 'error_client') ||
        _containsErrorCode(value, 'error_low_memory') ||
        _containsErrorCode(value, 'error_out_of_memory') ||
        _containsErrorCode(value, 'error_resource_exhausted');
  }

  static bool isRecoverableError({
    required String errorMessage,
    required bool permanent,
  }) {
    // Do not treat every provider-marked non-permanent error as recoverable.
    // Retry only known session endings and explicitly classified provider
    // failures; permission/language/client errors remain fatal.
    return isRecoverableSessionWarning(errorMessage) ||
        isProviderFailure(errorMessage);
  }

  static bool isProviderFailure(String message) {
    final value = message.toLowerCase();
    return _containsErrorCode(value, 'error_server_disconnected') ||
        _containsErrorCode(value, 'error_server') ||
        value.contains('server error') ||
        _containsErrorCode(value, 'error_network_timeout') ||
        _containsErrorCode(value, 'error_network') ||
        value.contains('network timeout') ||
        _containsErrorCode(value, 'error_busy') ||
        _containsErrorCode(value, 'error_recognizer_busy');
  }

  static bool shouldRetryProviderFailure(int consecutiveFailures) =>
      consecutiveFailures > 0 &&
      consecutiveFailures < maxProviderFailureRetries;

  static String explainError(
    String errorMessage, {
    required bool allowNetworkRecognition,
    bool lowRamDevice = false,
    bool currentLowMemory = false,
  }) {
    final value = errorMessage.trim().toLowerCase();
    if (_containsErrorCode(value, 'error_server_disconnected')) {
      return 'The Android speech service disconnected. Check the selected speech service and connection, then retry.';
    }
    if (_containsErrorCode(value, 'error_server')) {
      final guidance = allowNetworkRecognition
          ? 'Check the internet connection and update the installed speech service.'
          : 'Check that the offline language pack for the selected language is installed. Network recognition remains disabled.';
      return 'The Android speech provider returned a server error. ' + guidance;
    }
    if (_containsErrorCode(value, 'error_network_timeout') ||
        _containsErrorCode(value, 'error_network')) {
      return allowNetworkRecognition
          ? 'The speech provider could not complete the network request. Check connectivity and retry.'
          : 'The speech provider reported a network error, but network recognition is disabled. Check the installed offline speech service; no online fallback was used.';
    }
    if (_containsErrorCode(value, 'error_busy') ||
        _containsErrorCode(value, 'error_recognizer_busy')) {
      return 'The Android speech service is busy. The app will retry a limited number of times.';
    }
    if (_containsErrorCode(value, 'error_language_not_supported') ||
        _containsErrorCode(value, 'error_language_unavailable')) {
      return 'The selected script language is not available in the active speech service. Install its offline language model or explicitly enable network recognition; the app will not switch to a different language.';
    }
    if (_containsErrorCode(value, 'error_permission') ||
        _containsErrorCode(value, 'error_insufficient_permissions')) {
      return 'Microphone permission is unavailable. Allow microphone access in Android Settings, then try again.';
    }
    if (_containsErrorCode(value, 'error_audio')) {
      return 'Android could not capture microphone audio. Check microphone permission and close any other app using the microphone.';
    }
    if (_containsErrorCode(value, 'error_low_memory') ||
        _containsErrorCode(value, 'error_out_of_memory') ||
        _containsErrorCode(value, 'error_resource_exhausted')) {
      return 'The Android speech provider reported insufficient memory. Close other apps and try again. If the error repeats, Voice Matching may not run reliably on this phone; Simple Reading does not require speech recognition.';
    }
    if (_containsErrorCode(value, 'error_client')) {
      if (currentLowMemory) {
        return 'Android reports critically low available memory while the speech service is running. Voice Matching was stopped safely. Close other apps and try again. If this repeats, Voice Matching may not run reliably on this device; Simple Reading does not require speech recognition.';
      }
      if (lowRamDevice) {
        return 'The Android speech service stopped unexpectedly on a phone classified as low-RAM. Available memory may be insufficient for Voice Matching. Close other apps and try again. If this repeats, Voice Matching may not run reliably on this device; Simple Reading does not require speech recognition.';
      }
      return 'The Android speech client stopped unexpectedly. Close background apps, check the installed speech service and retry.';
    }
    if (_containsErrorCode(value, 'error_too_many_requests')) {
      return 'The speech provider is temporarily limiting requests. Wait briefly, then tap Start to retry.';
    }
    if (_containsErrorCode(value, 'error_no_match') ||
        _containsErrorCode(value, 'error_speech_timeout')) {
      return errorMessage +
          ' — no clear speech was received in this listening window.';
    }
    return errorMessage;
  }

  Future<bool> initialize() => _coordinator.initializeForOwner(
        ownerId: _ownerId,
      );

  Future<bool> startListening({
    required String localeId,
    required bool allowNetworkRecognition,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
    SpeechRecognizerSoundLevelCallback? onSoundLevelChange,
  }) =>
      _coordinator.startListening(
        ownerId: _ownerId,
        capabilityReader: _capabilityReader,
        localeId: localeId,
        allowNetworkRecognition: allowNetworkRecognition,
        onResult: onResult,
        onStatus: onStatus,
        onSoundLevelChange: onSoundLevelChange,
      );

  Future<void> stopListening() => _coordinator.stopListening(_ownerId);
}

enum SpeechRecoveryAction { ignore, restart, pause }

/// Same recovery policy is consumed by Camera and Voice Reading. A provider
/// error followed by "done" is one failed window, not two retries.
class SpeechSessionRecoveryTracker {
  /// Late platform callbacks are ignored after a route is disposed, the app
  /// leaves the foreground, or the owner stops Voice Matching.
  static bool shouldAcceptCallback({
    required bool mounted,
    required bool appIsActive,
    required bool isListening,
  }) =>
      mounted && appIsActive && isListening;

  static const int maxConsecutiveEmptyWindows = 8;
  static const int maxProviderFailureRetries =
      SpeechControllerService.maxProviderFailureRetries;

  int _emptyWindowCount = 0;
  int _providerFailureCount = 0;
  bool _finalResultSeen = false;
  bool _windowEndHandled = false;

  int get consecutiveEmptyWindows => _emptyWindowCount;
  int get consecutiveProviderFailures => _providerFailureCount;

  String get pauseMessage {
    if (_providerFailureCount >= maxProviderFailureRetries) {
      return 'Voice Matching paused after repeated speech-service failures. Check the Android speech service, internet setting and installed language pack, then tap Start to retry.';
    }
    return 'Voice Matching paused after ' +
        maxConsecutiveEmptyWindows.toString() +
        ' listening windows without a final speech result. Check microphone access, background noise and the selected language, then tap Start to resume.';
  }

  Duration get retryDelay {
    if (_providerFailureCount > 0) {
      return Duration(milliseconds: 500 * _providerFailureCount);
    }
    final delay = _emptyWindowCount <= 1 ? 250 : 250 + 250 * _emptyWindowCount;
    return Duration(milliseconds: delay.clamp(250, 2000).toInt());
  }

  void beginWindow() {
    _finalResultSeen = false;
    _windowEndHandled = false;
  }

  void recordResult(String text, {required bool isFinal}) {
    if (!isFinal || text.trim().isEmpty) return;
    _finalResultSeen = true;
    _emptyWindowCount = 0;
    _providerFailureCount = 0;
  }

  SpeechRecoveryAction handleStatus(String status) {
    final providerFailure =
        SpeechControllerService.isProviderFailure(status);
    final sessionEnded =
        SpeechControllerService.isRecoverableSessionWarning(status) ||
            SpeechControllerService.isSessionCompletedStatus(status);
    if (!providerFailure && !sessionEnded) {
      return SpeechRecoveryAction.ignore;
    }
    if (_windowEndHandled) return SpeechRecoveryAction.ignore;
    _windowEndHandled = true;

    if (providerFailure) {
      _providerFailureCount++;
      return _providerFailureCount >= maxProviderFailureRetries
          ? SpeechRecoveryAction.pause
          : SpeechRecoveryAction.restart;
    }

    if (!_finalResultSeen) _emptyWindowCount++;
    return _emptyWindowCount >= maxConsecutiveEmptyWindows
        ? SpeechRecoveryAction.pause
        : SpeechRecoveryAction.restart;
  }

  void reset() {
    _emptyWindowCount = 0;
    _providerFailureCount = 0;
    _finalResultSeen = false;
    _windowEndHandled = false;
  }
}
