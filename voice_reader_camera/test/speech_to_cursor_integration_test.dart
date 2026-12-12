import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/services/speech_recognition_capability_service.dart';

class _MemoryStorage implements LocalAppStorage {
  String? script;
  ReaderSettings settings = const ReaderSettings();

  @override
  Future<String?> loadLastScript() async => script;

  @override
  Future<void> saveLastScript(String value) async {
    script = value;
  }

  @override
  Future<ReaderSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(ReaderSettings value) async {
    settings = value;
  }
}

class _FakeLanguageClient implements LanguageIdentificationClient {
  @override
  Future<String> identifyLanguage(String text) async => 'en';

  @override
  Future<void> close() async {}
}

class _NonAndroidCapabilityReader
    implements SpeechRecognitionCapabilityReader {
  @override
  bool get isAndroid => false;

  @override
  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  }) async =>
      null;
}

class _FakeRecognizerAdapter implements SpeechRecognizerAdapter {
  bool _listening = false;
  SpeechRecognizerErrorCallback? _errorHandler;
  void Function(String)? _statusHandler;
  final List<SpeechRecognizerResultCallback> resultHandlers = [];
  final List<String> requestedLocales = [];
  final List<bool> requestedOnDeviceModes = [];

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  }) async {
    _errorHandler = onError;
    _statusHandler = onStatus;
    return true;
  }

  @override
  Future<List<String>> locales() async => ['en_IN'];

  @override
  Future<String?> systemLocale() async => 'en_IN';

  @override
  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  }) async {
    _listening = true;
    requestedLocales.add(localeId);
    requestedOnDeviceModes.add(onDevice);
    resultHandlers.add(onResult);
    _statusHandler?.call('listening');
  }

  @override
  Future<void> stop() async {
    _listening = false;
    _statusHandler?.call('notListening');
  }

  void emitResult(int sessionIndex, String text, bool isFinal) {
    resultHandlers[sessionIndex](text, isFinal);
  }

  void emitError(String message, bool permanent) {
    _errorHandler?.call(message, permanent);
  }
}

ReaderSessionController _createController(_MemoryStorage storage) {
  return ReaderSessionController(
    localStorage: storage,
    languageDetectionService: ScriptLanguageDetectionService(
      clientFactory: _FakeLanguageClient.new,
    ),
  );
}

SpeechControllerService _createSpeechService(_FakeRecognizerAdapter adapter) {
  return SpeechControllerService(
    coordinator: SpeechRecognitionSessionCoordinator(adapter),
    capabilityReader: _NonAndroidCapabilityReader(),
  );
}

Future<bool> _startVoiceMatching({
  required SpeechControllerService speech,
  required ReaderSessionController reader,
}) {
  return speech.startListening(
    localeId: 'en_IN',
    allowNetworkRecognition: false,
    onResult: (text, isFinal) {
      reader.onSpeechTranscript(text, isFinal: isFinal);
    },
  );
}

void main() {
  group('Speech recognizer to reader cursor integration', () {
    test('interim corrections preview only and final callback confirms matched words once',
        () async {
      final reader = _createController(_MemoryStorage());
      final adapter = _FakeRecognizerAdapter();
      final speech = _createSpeechService(adapter);

      await reader.updateSettings(
        const ReaderSettings(
          progressionMode: ReaderProgressionMode.voiceMatching,
        ),
      );
      await reader.loadScriptFromText('Welcome to the presentation');
      reader.setRecordingState(true);

      expect(await _startVoiceMatching(speech: speech, reader: reader), isTrue);
      expect(adapter.requestedLocales, ['en_IN']);
      expect(adapter.requestedOnDeviceModes, [true]);

      adapter.emitResult(0, 'Welcome to the presentation', false);
      expect(reader.currentIndex, 3);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      // A corrected provider hypothesis may retreat to an earlier word. The
      // preview follows it, but the confirmed cursor must remain unchanged.
      adapter.emitResult(0, 'Welcome', false);
      expect(reader.currentIndex, 0);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      adapter.emitResult(0, 'Welcome to the presentation', false);
      expect(reader.currentIndex, 3);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      adapter.emitResult(0, 'Welcome to the presentation', true);
      expect(reader.confirmedIndex, 4);
      expect(
        reader.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
        [0, 1, 2, 3],
      );

      // A duplicate final delivery cannot double-advance or duplicate logs.
      adapter.emitResult(0, 'Welcome to the presentation', true);
      expect(reader.confirmedIndex, 4);
      expect(
        reader.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
        [0, 1, 2, 3],
      );

      await speech.stopListening();
      reader.dispose();
    });

    test('callbacks from a stopped generation cannot match a replaced script',
        () async {
      final reader = _createController(_MemoryStorage());
      final adapter = _FakeRecognizerAdapter();
      final speech = _createSpeechService(adapter);

      await reader.updateSettings(
        const ReaderSettings(
          progressionMode: ReaderProgressionMode.voiceMatching,
        ),
      );
      await reader.loadScriptFromText('alpha beta gamma');
      reader.setRecordingState(true);

      expect(await _startVoiceMatching(speech: speech, reader: reader), isTrue);
      adapter.emitResult(0, 'alpha', false);
      expect(reader.confirmedIndex, 0);

      reader.setListeningState(false, status: 'Voice Matching paused');
      await speech.stopListening();
      await reader.loadScriptFromText('delta epsilon zeta');
      final transcriptAfterScriptReplacement = reader.liveTranscript;
      reader.setRecordingState(true);

      // The provider may still deliver a callback captured by the old native
      // window. The session coordinator must suppress that revoked generation.
      adapter.emitResult(0, 'alpha beta gamma', true);
      expect(reader.confirmedIndex, 0);
      expect(reader.currentIndex, 0);
      expect(reader.liveTranscript, transcriptAfterScriptReplacement);

      reader.setListeningState(true, status: 'Restarting Voice Matching');
      expect(await _startVoiceMatching(speech: speech, reader: reader), isTrue);
      expect(adapter.resultHandlers, hasLength(2));

      // The old closure remains stale even after a new session owns the same
      // service instance and screen owner ID.
      adapter.emitResult(0, 'delta epsilon', true);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      adapter.emitResult(1, 'delta', true);
      expect(reader.confirmedIndex, 1);
      expect(reader.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
          [0]);

      await speech.stopListening();
      reader.dispose();
    });
  });
}
