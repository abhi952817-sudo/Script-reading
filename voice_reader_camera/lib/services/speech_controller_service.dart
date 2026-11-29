import 'package:speech_to_text/speech_to_text.dart';

class SpeechControllerService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  void Function(String status)? _statusListener;

  Future<bool> initialize({required String localeId}) async {
    if (_initialized) return true;

    // Refuse cloud/default recognition: this app requests on-device mode only.
    final supportsOffline = await _speech.hasOnDeviceSupport(localeId: localeId);
    if (!supportsOffline) {
      _statusListener?.call(
        'Offline speech recognition is unavailable for $localeId on this phone. '
        'Install the Hindi offline speech pack in Android language/voice settings.',
      );
      return false;
    }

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
    final ok = await initialize(localeId: localeId);
    if (!ok) return false;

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
  }

  Future<void> stopListening() async {
    _statusListener = null;
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
