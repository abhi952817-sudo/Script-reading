import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/strict_line_matcher_service.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';

class FakeLocalAppStorage implements LocalAppStorage {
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


class FakeLanguageIdentificationClient implements LanguageIdentificationClient {
  FakeLanguageIdentificationClient(this.result, {this.onIdentify});

  final String result;
  final Future<String> Function(String text)? onIdentify;
  int calls = 0;
  bool closed = false;

  @override
  Future<String> identifyLanguage(String text) async {
    calls++;
    return onIdentify == null ? result : onIdentify!(text);
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

class DelayedSettingsStorage extends FakeLocalAppStorage {
  final Completer<ReaderSettings> pendingSettings = Completer<ReaderSettings>();

  @override
  Future<ReaderSettings> loadSettings() => pendingSettings.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('Simple Reading and Camera use one shared reader session', () {
    final simpleReadingSession = ReaderSessionController.shared;
    final cameraReadingSession = ReaderSessionController.shared;

    expect(identical(simpleReadingSession, cameraReadingSession), isTrue);
  });

  test('does not notify after the controller is disposed during initialization', () async {
    final storage = DelayedSettingsStorage();
    final controller = ReaderSessionController(localStorage: storage);
    final initialization = controller.initialize();

    controller.dispose();
    storage.pendingSettings.complete(const ReaderSettings());

    await expectLater(initialization, completes);
  });

  test('restores the last script into the session controller', () async {
    final storage = FakeLocalAppStorage()..script = 'नमस्ते दुनिया';
    final controller = ReaderSessionController(localStorage: storage);
    await controller.initialize();

    expect(controller.lastScriptText, 'नमस्ते दुनिया');
    expect(
      controller.tokens.map((token) => token.rawText).toList(),
      ['नमस्ते', 'दुनिया'],
    );
    controller.dispose();
  });

  test('detects language after restoring the last saved script', () async {
    final client = FakeLanguageIdentificationClient('hi');
    final storage = FakeLocalAppStorage()..script = 'नमस्ते दुनिया आज मिलते हैं';
    final controller = ReaderSessionController(
      localStorage: storage,
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: () => client,
      ),
    );

    await controller.initialize();

    expect(await controller.ensureSpeechLocaleResolved(), 'hi_IN');
    expect(controller.resolvedSpeechLocaleId, 'hi_IN');
    controller.dispose();
  });

  test('detects language after importing a text file', () async {
    final directory = await Directory.systemTemp.createTemp('voice_reader_lang_');
    try {
      final file = File('${directory.path}/script.txt');
      await file.writeAsString('bonjour tout le monde nous parlons français');
      final controller = ReaderSessionController(
        localStorage: FakeLocalAppStorage(),
        languageDetectionService: ScriptLanguageDetectionService(
          clientFactory: () => FakeLanguageIdentificationClient('fr'),
        ),
      );

      expect(await controller.loadScriptFromPath(file.path), isTrue);

      expect(await controller.ensureSpeechLocaleResolved(), 'fr_FR');
      expect(controller.lastScriptText, contains('bonjour'));
      controller.dispose();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('rejects an empty text file without replacing the current script', () async {
    final directory = await Directory.systemTemp.createTemp('voice_reader_empty_');
    try {
      final file = File('${directory.path}/empty.txt');
      await file.writeAsString(' \n\t ');
      final storage = FakeLocalAppStorage()..script = 'keep this script';
      final controller = ReaderSessionController(localStorage: storage);
      await controller.initialize();

      expect(await controller.loadScriptFromPath(file.path), isFalse);
      expect(controller.lastScriptText, 'keep this script');

      controller.dispose();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('rechecks the script mutation lock after reading the selected file', () async {
    final directory = await Directory.systemTemp.createTemp('voice_reader_locked_');
    try {
      final file = File('${directory.path}/selected.txt');
      await file.writeAsString('new imported script');
      final storage = FakeLocalAppStorage()..script = 'keep this script';
      final controller = ReaderSessionController(localStorage: storage);
      await controller.initialize();

      expect(
        await controller.loadScriptFromPath(file.path, canCommit: () => false),
        isFalse,
      );
      expect(controller.lastScriptText, 'keep this script');

      controller.dispose();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('reports a missing script file as an unsuccessful import without replacing the current script', () async {
    final storage = FakeLocalAppStorage()..script = 'keep this script';
    final controller = ReaderSessionController(localStorage: storage);
    await controller.initialize();
    final missingPath =
        '${Directory.systemTemp.path}/missing_script_${DateTime.now().microsecondsSinceEpoch}.txt';

    expect(await controller.loadScriptFromPath(missingPath), isFalse);
    expect(controller.lastScriptText, 'keep this script');

    controller.dispose();
  });

  test('saves a pasted script before completing the load', () async {
    final storage = FakeLocalAppStorage();
    final controller = ReaderSessionController(localStorage: storage);

    await controller.loadScriptFromText('Hello world');

    expect(storage.script, 'Hello world');
    expect(controller.tokens.length, 2);
    controller.dispose();
  });

  test('detects script language automatically after pasted text loads', () async {
    final client = FakeLanguageIdentificationClient('hi');
    final detector = ScriptLanguageDetectionService(
      clientFactory: () => client,
    );
    final controller = ReaderSessionController(
      localStorage: FakeLocalAppStorage(),
      languageDetectionService: detector,
    );

    await controller.loadScriptFromText('namaste dosto aaj hum padh rahe hain');
    expect(await controller.ensureSpeechLocaleResolved(), 'hi_IN');
    expect(controller.resolvedSpeechLocaleId, 'hi_IN');
    expect(controller.statusMessage, contains('Hindi'));
    controller.dispose();
  });

  test('does not guess a locale for an undetermined script language', () async {
    final client = FakeLanguageIdentificationClient('und');
    final controller = ReaderSessionController(
      localStorage: FakeLocalAppStorage(),
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: () => client,
      ),
    );

    await controller.loadScriptFromText('abcdefghijklmno');
    expect(await controller.ensureSpeechLocaleResolved(), isNull);
    expect(controller.resolvedSpeechLocaleId, isNull);
    expect(controller.statusMessage, contains('will not guess'));
    controller.dispose();
  });

  test('a slower old language result cannot overwrite a newer loaded script', () async {
    final firstResult = Completer<String>();
    final client = FakeLanguageIdentificationClient(
      'unused',
      onIdentify: (text) => text.startsWith('first')
          ? firstResult.future
          : Future<String>.value('fr'),
    );
    final controller = ReaderSessionController(
      localStorage: FakeLocalAppStorage(),
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: () => client,
      ),
    );

    await controller.loadScriptFromText(
      'first script contains enough words for language detection',
    );
    await Future<void>.delayed(Duration.zero);
    await controller.loadScriptFromText(
      'bonjour tout le monde nous parlons français aujourd’hui',
    );
    final latestResolution = controller.ensureSpeechLocaleResolved();
    firstResult.complete('hi');

    expect(await latestResolution, 'fr_FR');
    expect(controller.resolvedSpeechLocaleId, 'fr_FR');
    expect(controller.lastScriptText, startsWith('bonjour'));
    controller.dispose();
  });

  test('speed auto-scroll advances one word and stops at the end', () async {
    final storage = FakeLocalAppStorage()
      ..settings = const ReaderSettings(
        progressionMode: ReaderProgressionMode.speedAutoScroll,
      );
    final controller = ReaderSessionController(localStorage: storage);
    await controller.loadScriptFromText('one two three');

    expect(controller.advanceByAutoScroll(), isTrue);
    expect(controller.currentIndex, 1);
    expect(controller.confirmedIndex, 1);
    expect(controller.advanceByAutoScroll(), isTrue);
    expect(controller.currentIndex, 2);
    expect(controller.advanceByAutoScroll(), isFalse);
    expect(controller.currentIndex, 2);
    controller.dispose();
  });

  test('speed auto-scroll cannot advance in voice matching mode', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('one two three');

    expect(controller.advanceByAutoScroll(), isFalse);
    expect(controller.currentIndex, 0);
    controller.dispose();
  });

  test('speech results cannot advance the cursor in speed auto-scroll mode', () async {
    final storage = FakeLocalAppStorage()
      ..settings = const ReaderSettings(
        progressionMode: ReaderProgressionMode.speedAutoScroll,
      );
    final controller = ReaderSessionController(localStorage: storage);
    await controller.loadScriptFromText('one two three');

    controller.onSpeechTranscript('one two', isFinal: true);

    expect(controller.confirmedIndex, 0);
    expect(controller.currentIndex, 0);
    expect(controller.advanceByAutoScroll(), isTrue);
    expect(controller.confirmedIndex, 1);
    controller.dispose();
  });

  test('logs only speech-matched words when voice matching skips a token', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('alpha beta gamma delta');
    controller.setRecordingState(true);
    controller.onSpeechTranscript('alpha gamma');

    expect(controller.currentIndex, 2);
    expect(controller.confirmedIndex, 3);
    expect(
      controller.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
      [0, 2],
    );
    controller.dispose();
  });


  test('interim Hindi speech previews the match before final confirmation', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('नमस्ते दुनिया भारत');

    controller.onSpeechTranscript('नमस्ते', isFinal: false);
    expect(controller.liveTranscript, 'नमस्ते');
    expect(controller.currentIndex, 0);
    expect(controller.confirmedIndex, 0);

    controller.onSpeechTranscript('नमस्ते', isFinal: true);
    expect(controller.currentIndex, 0);
    expect(controller.confirmedIndex, 1);
    controller.dispose();
  });

  test('does not confirm a partial word from a final speech result', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('presentation');

    controller.onSpeechTranscript('pre', isFinal: true);

    expect(controller.confirmedIndex, 0);
    expect(controller.activeSession, isNull);
    controller.dispose();
  });

  test('duplicate final results and empty final results cannot advance the cursor twice', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('alpha beta gamma delta');
    controller.setRecordingState(true);

    controller.onSpeechTranscript('alpha beta', isFinal: true);
    final confirmedAfterFirstResult = controller.confirmedIndex;
    final logCountAfterFirstResult = controller.activeSession!.logs.length;

    controller.onSpeechTranscript('alpha beta', isFinal: true);
    controller.onSpeechTranscript('   ', isFinal: true);

    expect(confirmedAfterFirstResult, 2);
    expect(controller.confirmedIndex, confirmedAfterFirstResult);
    expect(controller.activeSession!.logs.length, logCountAfterFirstResult);
    controller.dispose();
  });

  test('interim English corrections preview without double-advancing the confirmed cursor', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.updateSettings(
      const ReaderSettings(progressionMode: ReaderProgressionMode.voiceMatching),
    );
    await controller.loadScriptFromText('Welcome to the presentation');

    controller.onSpeechTranscript('Welcome to', isFinal: false);
    expect(controller.currentIndex, 1);
    expect(controller.confirmedIndex, 0);
    controller.onSpeechTranscript('Welcome to the', isFinal: true);
    expect(controller.currentIndex, 2);
    expect(controller.confirmedIndex, 3);
    controller.dispose();
  });


  test('fixed highlight reflow never changes strict matched-recording line boundaries', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.loadScriptFromText('first line\nsecond line\n\nthird paragraph');
    await controller.updateSettings(
      const ReaderSettings(
        focusLineMode: true,
        progressionMode: ReaderProgressionMode.speedAutoScroll,
        matchedRecordingMode: MatchedRecordingMode.strictMatchedClips,
      ),
    );

    expect(
      controller.tokens.map((token) => token.lineBreaksBefore).toList(),
      [0, 0, 1, 0, 2, 0],
    );
    controller.dispose();
  });

  test('strict recording mode advances only after a full final line match', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.loadScriptFromText('alpha beta gamma\ndelta epsilon');
    controller.setRecordingState(true);

    final interim = controller.onStrictLineTranscript('alpha beta', isFinal: false);
    expect(interim.status, StrictLineMatchStatus.pending);
    expect(controller.confirmedIndex, 0);
    expect(controller.activeSession!.logs, isEmpty);

    final rejected = controller.onStrictLineTranscript(
      'alpha beta wrong', isFinal: true,
    );
    expect(rejected.status, StrictLineMatchStatus.rejected);
    expect(controller.confirmedIndex, 0);
    expect(controller.activeSession!.logs, isEmpty);

    final accepted = controller.onStrictLineTranscript(
      'alpha beta gamma', isFinal: true,
    );
    expect(accepted.status, StrictLineMatchStatus.accepted);
    expect(controller.confirmedIndex, 3);
    expect(
      controller.activeSession!.logs.map((entry) => entry.wordIndex).toList(),
      [0, 1, 2],
    );
    controller.dispose();
  });

  test('strict recording mode rejects extra words and leaves the cursor stationary', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.loadScriptFromText('एक पूरा वाक्य');
    final result = controller.onStrictLineTranscript(
      'एक पूरा वाक्य अतिरिक्त', isFinal: true,
    );
    expect(result.status, StrictLineMatchStatus.rejected);
    expect(controller.confirmedIndex, 0);
    controller.dispose();
  });

  test('flushes pending editor text without notifying disposed listeners', () async {
    final storage = FakeLocalAppStorage();
    final controller = ReaderSessionController(localStorage: storage);
    await controller.initialize();
    await controller.persistScriptText('latest unsent edit');
    final nextLaunch = ReaderSessionController(localStorage: storage);
    await nextLaunch.initialize();
    expect(nextLaunch.lastScriptText, 'latest unsent edit');
    controller.dispose();
    nextLaunch.dispose();
  });

  test('persists reader settings through the storage abstraction', () async {
    final storage = FakeLocalAppStorage();
    final controller = ReaderSessionController(localStorage: storage);
    await controller.initialize();
    await controller.updateSettings(
      const ReaderSettings(
        fontSize: 32,
        localeId: 'en_US',
        lookAheadWindow: 12,
        autoScrollEnabled: false,
        autoScrollSpeed: 55,
        focusLineMode: true,
        focusWordCount: 8,
        fontWeight: ReaderFontWeight.bold,
        progressionMode: ReaderProgressionMode.voiceMatching,
      ),
    );

    final nextLaunch = ReaderSessionController(localStorage: storage);
    await nextLaunch.initialize();

    expect(nextLaunch.settings.fontSize, 32);
    expect(nextLaunch.settings.localeId, 'auto');
    expect(nextLaunch.settings.lookAheadWindow, 12);
    expect(nextLaunch.settings.autoScrollEnabled, false);
    expect(nextLaunch.settings.autoScrollSpeed, 55);
    expect(nextLaunch.settings.focusLineMode, true);
    expect(nextLaunch.settings.focusWordCount, 8);
    expect(nextLaunch.settings.fontWeight, ReaderFontWeight.bold);
    expect(nextLaunch.settings.progressionMode, ReaderProgressionMode.voiceMatching);
    controller.dispose();
    nextLaunch.dispose();
  });
  test('remote commands update the shared reader cursor and command revision', () async {
    final controller = ReaderSessionController(
      localStorage: FakeLocalAppStorage(),
    );
    await controller.loadScriptFromText('alpha beta gamma');

    expect(controller.currentIndex, 0);
    final initialRevision = controller.remoteCommandRevision;

    controller.dispatchRemoteCommand(ReaderRemoteCommand.scrollDown);
    expect(controller.currentIndex, 1);
    expect(controller.lastRemoteCommand, ReaderRemoteCommand.scrollDown);
    expect(controller.remoteCommandRevision, initialRevision + 1);

    controller.dispatchRemoteCommand(ReaderRemoteCommand.scrollUp);
    expect(controller.currentIndex, 0);

    controller.dispatchRemoteCommand(ReaderRemoteCommand.play);
    expect(controller.lastRemoteCommand, ReaderRemoteCommand.play);
    expect(controller.remoteCommandRevision, initialRevision + 3);

    controller.dispatchRemoteCommand(ReaderRemoteCommand.pause);
    expect(controller.lastRemoteCommand, ReaderRemoteCommand.pause);
    controller.dispose();
  });


}
