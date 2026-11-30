import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';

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

class DelayedSettingsStorage extends FakeLocalAppStorage {
  final Completer<ReaderSettings> pendingSettings = Completer<ReaderSettings>();

  @override
  Future<ReaderSettings> loadSettings() => pendingSettings.future;
}

void main() {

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

  test('saves a pasted script before completing the load', () async {
    final storage = FakeLocalAppStorage();
    final controller = ReaderSessionController(localStorage: storage);

    await controller.loadScriptFromText('Hello world');

    expect(storage.script, 'Hello world');
    expect(controller.tokens.length, 2);
    controller.dispose();
  });

  test('logs only speech-matched words when voice matching skips a token', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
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
    await controller.loadScriptFromText('presentation');

    controller.onSpeechTranscript('pre', isFinal: true);

    expect(controller.confirmedIndex, 0);
    expect(controller.activeSession, isNull);
    controller.dispose();
  });

  test('interim English corrections preview without double-advancing the confirmed cursor', () async {
    final controller = ReaderSessionController(localStorage: FakeLocalAppStorage());
    await controller.loadScriptFromText('Welcome to the presentation');

    controller.onSpeechTranscript('Welcome to', isFinal: false);
    expect(controller.currentIndex, 1);
    expect(controller.confirmedIndex, 0);
    controller.onSpeechTranscript('Welcome to the', isFinal: true);
    expect(controller.currentIndex, 2);
    expect(controller.confirmedIndex, 3);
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
      ),
    );

    final nextLaunch = ReaderSessionController(localStorage: storage);
    await nextLaunch.initialize();

    expect(nextLaunch.settings.fontSize, 32);
    expect(nextLaunch.settings.localeId, 'en_US');
    expect(nextLaunch.settings.lookAheadWindow, 12);
    expect(nextLaunch.settings.autoScrollEnabled, false);
    expect(nextLaunch.settings.autoScrollSpeed, 55);
    expect(nextLaunch.settings.focusLineMode, true);
    controller.dispose();
    nextLaunch.dispose();
  });
}
