import 'package:speech_to_text/speech_to_text.dart';

class SpeechControllerService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  Future<bool>? _initializing;
  int _requestGeneration = 0;
  void Function(String status)? _statusListener;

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
      if (generation != _requestGeneration) {
        if (_speech.isListening) await _speech.stop();
        return false;
      }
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
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
