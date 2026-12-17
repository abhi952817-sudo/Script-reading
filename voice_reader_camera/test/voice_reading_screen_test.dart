import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/ui/screens/voice_reading_screen.dart';

class _FakeLanguageIdentifier implements LanguageIdentificationClient {
  @override
  Future<String> identifyLanguage(String text) async => 'en';

  @override
  Future<void> close() async {}
}

class _FakeSpeechControllerService extends SpeechControllerService {
  int stopCalls = 0;

  @override
  Future<void> stopListening() async {
    stopCalls++;
  }
}


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReaderSessionController session;

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    session = ReaderSessionController(
      localStorage: LocalAppStorage(),
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: _FakeLanguageIdentifier.new,
      ),
    );
    await session.initialize();
    await session.loadScriptFromText(
      'This script is shared with Simple Reading and Camera Reading.\n'
      'Audio Only must use the same saved words.',
    );
  });

  tearDown(() {
    session.dispose();
  });

  testWidgets('Audio Only opens the shared script without requesting microphone',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: VoiceReadingScreen(session: session)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final editor = find.byType(TextField).first;
    expect(find.text('Audio Only'), findsOneWidget);
    expect(tester.widget<TextField>(editor).controller!.text,
        session.lastScriptText);
    expect(find.text('Start voice match'), findsOneWidget);
    expect(find.text('This'), findsOneWidget);
    expect(find.text('Audio Only'), findsOneWidget);
    expect(session.isListening, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only uses and updates the shared persisted highlight style',
      (tester) async {
    final speech = _FakeSpeechControllerService();
    await tester.pumpWidget(
      MaterialApp(home: VoiceReadingScreen(session: session, speech: speech)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(session.settings.highlightStyle, ReaderHighlightStyle.line);
    expect(find.text('Style 1 · Line'), findsOneWidget);
    expect(find.text('Style 2 · Word'), findsOneWidget);

    await tester.tap(find.text('Style 2 · Word'));
    await tester.pumpAndSettle();

    expect(session.settings.highlightStyle, ReaderHighlightStyle.word);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only stops speech on background and does not auto-resume',
      (tester) async {
    final speech = _FakeSpeechControllerService();
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceReadingScreen(session: session, speech: speech),
      ),
    );
    await tester.pump();
    session.setListeningState(true, status: 'Test listening');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(session.isListening, isFalse);
    expect(speech.stopCalls, 1);

    // Android transitions paused -> hidden -> inactive -> resumed.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(session.isListening, isFalse);
    expect(speech.stopCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only releases its speech owner when the route closes',
      (tester) async {
    final speech = _FakeSpeechControllerService();
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceReadingScreen(session: session, speech: speech),
      ),
    );
    await tester.pump();
    session.setListeningState(true, status: 'Test listening');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(speech.stopCalls, 1);
    expect(session.isListening, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only edits the shared script and route disposal keeps it alive',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: VoiceReadingScreen(session: session)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final editor = find.byType(TextField).first;
    await tester.enterText(editor, 'Updated from Audio Only. Shared with every mode.');
    // Close immediately, before the 450ms editor debounce can fire.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(
      session.lastScriptText,
      'Updated from Audio Only. Shared with every mode.',
    );

    await session.loadScriptFromText('The shared controller survived route close.');
    expect(
      session.lastScriptText,
      'The shared controller survived route close.',
    );
    expect(tester.takeException(), isNull);
  });
}
