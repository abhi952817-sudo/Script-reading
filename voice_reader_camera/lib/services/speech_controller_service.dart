import 'package:speech_to_text/speech_to_text.dart';

class SpeechControllerService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  void Function(String status)? _statusListener;

  Future<bool> initialize() async {
    if (_initialized) return true;

    // onDevice: true below is strict: unsupported local recognition fails
    // rather than falling back to network recognition.
    _initialized = await _speech.initialize(
      onError: (error) => _statusListener?.call('Speech error: ${error.errorMsg}'),
      onStatus: (status) => _statusListener?.call(status),
    );
    return _initialized;
  }

  Future<bool> startListening({
    required String localeId,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
  }) async {
    _statusListener = onStatus;
    final ok = await initialize();
    if (!ok) return false;

    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          onDevice: true,
          partialResults: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
      return true;
    } catch (error) {
      // Offline recognition can be unavailable even after initialize succeeds
      // (for example, when the Hindi on-device language pack is missing).
      _statusListener?.call('Offline speech unavailable: $error');
      return false;
    }
  }

  Future<void> stopListening() async {
    _statusListener = null;
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
