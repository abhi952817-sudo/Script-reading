import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/services/speech_recognition_capability_service.dart';

class _FakeRecognizer implements SpeechRecognizerAdapter {
  bool listening = false;
  bool? lastOnDevice;
  String? lastLocaleId;
  SpeechRecognizerErrorCallback? _onError;
  void Function(String)? _onStatus;
  final List<SpeechRecognizerResultCallback> _resultHandlers = [];

  @override
  bool get isListening => listening;

  @override
  Future<bool> initialize({
    required SpeechRecognizerErrorCallback onError,
    required void Function(String status) onStatus,
  }) async {
    _onError = onError;
    _onStatus = onStatus;
    return true;
  }

  @override
  Future<List<String>> locales() async => const ['en_IN', 'hi_IN'];

  @override
  Future<String?> systemLocale() async => 'en_IN';

  @override
  Future<void> listen({
    required String localeId,
    required bool onDevice,
    required SpeechRecognizerResultCallback onResult,
  }) async {
    lastLocaleId = localeId;
    lastOnDevice = onDevice;
    _resultHandlers.add(onResult);
    listening = true;
    _onStatus?.call('listening');
  }

  @override
  Future<void> stop() async {
    listening = false;
    _onStatus?.call('notListening');
  }

  void emitResult(int session, String text, bool isFinal) {
    _resultHandlers[session](text, isFinal);
  }

  void emitError(String message, bool permanent) {
    _onError?.call(message, permanent);
  }
}

class _FakeCapabilityReader implements SpeechRecognitionCapabilityReader {
  @override
  bool get isAndroid => false;

  @override
  Future<SpeechRecognitionCapabilities?> inspect({
    required String localeId,
    bool checkOfflineLanguage = true,
  }) async =>
      null;
}

class _FakeStorage implements LocalAppStorage {
  _FakeStorage()
      : settings = const ReaderSettings(
          progressionMode: ReaderProgressionMode.voiceMatching,
        );

  String? script;
  ReaderSettings settings;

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

void main() {
  test(
    'recognizer callbacks preview interim words, confirm final words, and ignore stale results after stop',
    () async {
      final languageDetector = ScriptLanguageDetectionService(
        clientFactory: () => _FakeLanguageClient(),
      );
      final reader = ReaderSessionController(
        localStorage: _FakeStorage(),
        languageDetectionService: languageDetector,
      );
      await reader.loadScriptFromText('Welcome to the presentation');
      final localeId = await reader.ensureSpeechLocaleResolved();
      expect(localeId, 'en_IN');

      reader.setRecordingState(true);
      final recognizer = _FakeRecognizer();
      final speech = SpeechControllerService(
        capabilityReader: _FakeCapabilityReader(),
        coordinator: SpeechRecognitionSessionCoordinator(recognizer),
      );

      expect(await speech.initialize(), isTrue);
      expect(
        await speech.startListening(
          localeId: localeId!,
          allowNetworkRecognition: false,
          onResult: (text, isFinal) {
            reader.onSpeechTranscript(text, isFinal: isFinal);
          },
          onStatus: reader.setStatusMessage,
        ),
        isTrue,
      );
      expect(recognizer.lastLocaleId, 'en_IN');
      expect(recognizer.lastOnDevice, isTrue);

      recognizer.emitResult(0, 'Welcome to', false);
      expect(reader.currentIndex, 1);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      recognizer.emitResult(0, 'Welcome to the', false);
      expect(reader.currentIndex, 2);
      expect(reader.confirmedIndex, 0);
      expect(reader.activeSession!.logs, isEmpty);

      recognizer.emitResult(0, 'Welcome to the', true);
      expect(reader.currentIndex, 2);
      expect(reader.confirmedIndex, 3);
      expect(
        reader.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
        [0, 1, 2],
      );

      await speech.stopListening();
      expect(recognizer.listening, isFalse);

      // A provider callback captured by the previous native listen window
      // must not move the cursor or add logs after stop revoked its generation.
      recognizer.emitResult(0, 'presentation', true);
      expect(reader.confirmedIndex, 3);
      expect(
        reader.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
        [0, 1, 2],
      );

      reader.dispose();
    },
  );
}
