import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

import '../utils/speech_locale_resolver.dart';
import 'speech_recognition_capability_service.dart';

class SpeechControllerService {
  SpeechControllerService({
    SpeechRecognitionCapabilityReader? capabilityReader,
  }) : _capabilityReader =
           capabilityReader ?? SpeechRecognitionCapabilityService();

  final SpeechRecognitionCapabilityReader _capabilityReader;
  // speech_to_text exposes a process-wide singleton. All screens must share
  // its initialization, request generation and operation queue as well.
  static final SpeechToText _speech = SpeechToText();
  static bool _initialized = false;
  static Future<bool>? _initializing;
  static int _requestGeneration = 0;
  static Future<void> _operationQueue = Future<void>.value();
  static void Function(String status)? _statusListener;
  static bool _activeAllowNetworkRecognition = false;
  static const int maxProviderFailureRetries = 3;

  /// The speech_to_text plugin emits 'done' only after final results have
  /// been delivered. 'notListening' can arrive before the final transcript.
  static bool isSessionCompletedStatus(String status) =>
      status.trim().toLowerCase() == 'done';

  /// Android may end a short recognition window without emitting 'done'.
  /// These errors are recoverable session endings, not fatal app errors.
  static bool isRecoverableSessionWarning(String status) {
    final value = status.trim().toLowerCase();
    return _containsErrorCode(value, 'error_no_match') ||
        _containsErrorCode(value, 'error_speech_timeout');
  }

  /// Android's speech plugin currently marks some session-level failures as
  /// permanent even when the next recognition session can recover.
  static bool _containsErrorCode(String message, String code) {
    // Underscores are part of error-code names. This prevents
    // error_server_disconnected from matching error_server.
    final pattern = RegExp(
      '(^|[^a-z0-9_])' + RegExp.escape(code) + r'($|[^a-z0-9_])',
    );
    return pattern.hasMatch(message);
  }

  static bool isRecoverableError({
    required String errorMessage,
    required bool permanent,
  }) {
    if (!permanent) return true;
    final message = errorMessage.trim().toLowerCase();
    return const {
      'error_no_match',
      'error_speech_timeout',
      'error_server',
      'error_network_timeout',
      'error_busy',
    }.any((code) => _containsErrorCode(message, code));
  }

  static bool isProviderFailure(String message) {
    final value = message.toLowerCase();
    return _containsErrorCode(value, 'error_server') ||
        value.contains('server error') ||
        _containsErrorCode(value, 'error_network_timeout') ||
        value.contains('network timeout') ||
        _containsErrorCode(value, 'error_busy');
  }

  static bool shouldRetryProviderFailure(int consecutiveFailures) =>
      consecutiveFailures > 0 &&
      consecutiveFailures < maxProviderFailureRetries;

  static String explainError(
    String errorMessage, {
    required bool allowNetworkRecognition,
  }) {
    final value = errorMessage.trim().toLowerCase();
    if (_containsErrorCode(value, 'error_server_disconnected')) {
      return 'error_server_disconnected — the Android speech service disconnected. Reopen voice matching and check the selected speech provider.';
    }
    if (_containsErrorCode(value, 'error_server')) {
      final guidance = allowNetworkRecognition
          ? 'Check the internet connection and update the installed speech service.'
          : 'Check that the offline language pack for the selected language is installed. Network recognition remains disabled.';
      return 'error_server — the Android speech provider returned a server error. ' + guidance;
    }
    if (_containsErrorCode(value, 'error_network_timeout')) {
      return 'error_network_timeout — speech recognition timed out. Check connectivity or turn off network recognition.';
    }
    if (_containsErrorCode(value, 'error_busy')) {
      return 'error_busy — Android speech service is busy. The app will retry a limited number of times.';
    }
    if (_containsErrorCode(value, 'error_language_not_supported') ||
        _containsErrorCode(value, 'error_language_unavailable')) {
      return '$errorMessage — the selected language is not available in the active speech service. Check the installed offline language model; network recognition remains off unless enabled in settings.';
    }
    if (_containsErrorCode(value, 'error_no_match') ||
        _containsErrorCode(value, 'error_speech_timeout')) {
      return errorMessage + ' — no clear speech was received in this listening window.';
    }
    return errorMessage;
  }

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

  Future<bool> initialize() {
    if (_initialized) return Future<bool>.value(true);
    return _initializing ??= _speech
        .initialize(
          onError: (error) {
            final recoverable = isRecoverableError(
              errorMessage: error.errorMsg,
              permanent: error.permanent,
            );
            final details = explainError(
              error.errorMsg,
              allowNetworkRecognition: _activeAllowNetworkRecognition,
            );
            _statusListener?.call(
              '${recoverable ? 'Speech warning' : 'Speech error'}: $details',
            );
          },
          onStatus: (status) => _statusListener?.call(status),
        )
        .then((ready) {
          _initialized = ready;
          return ready;
        })
        .whenComplete(() => _initializing = null);
  }

  Future<String?> _resolveAvailableLocale(
    String preferredLocaleId, {
    required bool allowNetworkRecognition,
  }) async {
    try {
      final locales = await _speech.locales();
      final systemLocale = await _speech.systemLocale();
      return SpeechLocaleResolver.resolve(
        preferredLocaleId: preferredLocaleId,
        availableLocaleIds: locales.map((locale) => locale.localeId).toList(),
        systemLocaleId: systemLocale?.localeId,
        allowUnlistedPreferredLocale: allowNetworkRecognition,
      );
    } catch (_) {
      // Locale enumeration is based on on-device recognition on Android and
      // may not describe network locales. Do not block an explicitly enabled
      // network mode solely because that optional lookup failed.
      return allowNetworkRecognition ? preferredLocaleId.trim() : null;
    }
  }

  Future<bool> startListening({
    required String localeId,
    required bool allowNetworkRecognition,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
  }) async {
    final generation = ++_requestGeneration;
    _activeAllowNetworkRecognition = allowNetworkRecognition;
    _statusListener = onStatus;
    if (!SpeechLocaleResolver.isResolvedLocaleId(localeId)) {
      _statusListener?.call(
        'Speech recognition unavailable: automatic script language detection must finish before recognition starts.',
      );
      return false;
    }

    SpeechRecognitionCapabilities? verifiedCapabilities;
    if (_capabilityReader.isAndroid && !allowNetworkRecognition) {
      final capabilities = await _capabilityReader.inspect(localeId: localeId);
      if (generation != _requestGeneration) return false;
      if (capabilities == null) {
        _statusListener?.call(
          'Speech recognition unavailable: offline capability could not be verified. The app will not silently use network recognition.',
        );
        return false;
      }
      final blockReason = capabilities.offlineBlockReason(localeId);
      if (blockReason != null) {
        _statusListener?.call('Speech recognition unavailable: $blockReason');
        return false;
      }
      verifiedCapabilities = capabilities;
    }

    bool ready;
    try {
      ready = await initialize();
    } catch (error) {
      if (generation == _requestGeneration) {
        _statusListener?.call('Speech error: service initialization failed: $error');
      }
      return false;
    }
    if (generation != _requestGeneration) return false;
    if (!ready) {
      _statusListener?.call(
        'Speech recognition unavailable: check microphone permission and the device speech service.',
      );
      return false;
    }

    try {
      final resolvedLocale = _capabilityReader.isAndroid &&
              !allowNetworkRecognition
          ? (verifiedCapabilities?.matchedOfflineLocale
                  ?.replaceAll('-', '_') ??
              localeId.trim())
          : await _resolveAvailableLocale(
              localeId,
              allowNetworkRecognition: allowNetworkRecognition,
            );
      if (generation != _requestGeneration) return false;
      if (resolvedLocale == null) {
        _statusListener?.call(
          'Speech recognition unavailable: the detected language ($localeId) is not available in the installed speech service. Install that language pack or explicitly enable network recognition; the app will not switch to a different language.',
        );
        return false;
      }

      final started = await _serialize(() async {
        if (generation != _requestGeneration) return false;
        await _speech.listen(
          listenOptions: SpeechListenOptions(
            localeId: resolvedLocale,
            // Local-only is the privacy-preserving default. When the user
            // explicitly enables network recognition, the provider may use
            // its network-backed recognizer if available.
            onDevice: !allowNetworkRecognition,
            partialResults: true,
            listenMode: ListenMode.dictation,
          ),
          onResult: (result) {
            if (generation == _requestGeneration) {
              onResult(result.recognizedWords, result.finalResult);
            }
          },
        );
        return true;
      });
      if (!started || generation != _requestGeneration) return false;
      final localStatus = verifiedCapabilities != null &&
              verifiedCapabilities.apiLevel < 33
          ? 'Voice recognition started (on-device service available; language support will be confirmed by the provider)'
          : 'Voice recognition started (verified on-device mode)';
      _statusListener?.call(
        allowNetworkRecognition
            ? 'Voice recognition started (network use allowed by setting)'
            : localStatus,
      );
      return true;
    } catch (error) {
      if (generation == _requestGeneration) {
        _statusListener?.call(
          allowNetworkRecognition
              ? 'Speech recognition could not start: $error'
              : 'On-device recognition could not start for $localeId. No network fallback was used; check the installed language pack.',
        );
      }
      return false;
    }
  }

  Future<void> stopListening() async {
    _requestGeneration++;
    _statusListener = null;
    await _serialize(() async {
      if (_speech.isListening) {
        await _speech.stop();
      }
    });
  }
}
