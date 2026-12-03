import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

class SpeechControllerService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  Future<bool>? _initializing;
  int _requestGeneration = 0;
  Future<void> _operationQueue = Future<void>.value();
  void Function(String status)? _statusListener;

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
          onError: (error) => _statusListener?.call('Speech error: ${error.errorMsg}'),
          onStatus: (status) => _statusListener?.call(status),
        )
        .then((ready) {
          _initialized = ready;
          return ready;
        })
        .whenComplete(() => _initializing = null);
  }

  Future<bool> startListening({
    required String localeId,
    required bool allowNetworkRecognition,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
  }) async {
    // A newer start/stop request invalidates any older asynchronous startup.
    final generation = ++_requestGeneration;
    _statusListener = onStatus;
    final ready = await initialize();
    if (generation != _requestGeneration) return false;
    if (!ready) {
      _statusListener?.call(
        'Speech service unavailable. Check that Google Speech Services is enabled.',
      );
      return false;
    }

    try {
      final started = await _serialize(() async {
        if (generation != _requestGeneration) return false;
        await _speech.listen(
          listenOptions: SpeechListenOptions(
            localeId: localeId,
            // Local-only is the privacy-preserving default. When the user
            // explicitly enables this setting, Android's speech provider may
            // use its network-backed recognizer when local recognition is absent.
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
      _statusListener?.call(
        allowNetworkRecognition
            ? 'Voice recognition started (network use allowed by setting)'
            : 'Voice recognition started (on-device mode)',
      );
      return true;
    } catch (error) {
      if (generation == _requestGeneration) {
        _statusListener?.call(
          allowNetworkRecognition
              ? 'Speech recognition could not start: $error'
              : 'On-device recognition unavailable. Enable network recognition or install the Hindi offline language pack.',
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
