import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/ui/screens/voice_reading_screen.dart';

class _FakeLanguageIdentifier implements LanguageIdentificationClient {
  @override
  Future<String> identifyLanguage(String text) async => 'en';

  @override
  Future<void> close() async {}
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

  testWidgets('Audio Only reports a file picker failure without crashing',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceReadingScreen(
          session: session,
          pickTxtFile: () async => throw StateError('picker unavailable'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('Open text'));
    await tester.pump();

    expect(
      find.text('Could not open the selected text file.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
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
