import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/services/simple_voice_recording_service.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';
import 'package:voice_reader_camera/ui/widgets/scrolling_script_view.dart';

class _FakeLanguageIdentifier implements LanguageIdentificationClient {
  @override
  Future<String> identifyLanguage(String text) async => 'hi';

  @override
  Future<void> close() async {}
}

class _FakeSimpleVoiceRecorder implements SimpleVoiceRecordingClient {
  @override
  Future<void> start() async {}

  @override
  Future<File> stopAndSave() async =>
      throw StateError('No recording is expected in this widget test.');

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}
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
    await session.updateSettings(
      session.settings.copyWith(
        autoScrollEnabled: false,
        progressionMode: ReaderProgressionMode.speedAutoScroll,
      ),
    );
    await session.loadScriptFromText(
      'आज हम इस ऐप के बारे में बात करेंगे।\n'
      'यह एक ऑटोमैटिक टेलीप्रॉम्प्टर है।\n'
      'आपकी आवाज़ के साथ शब्द आगे बढ़ेंगे।',
    );
  });

  tearDown(() {
    session.dispose();
  });

  testWidgets('Simple Reading shows the PDF script and reading controls',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Gallery Text'), findsOneWidget);
    expect(find.text('Ag Format'), findsOneWidget);
    expect(find.text('Load to Screen'), findsOneWidget);
    expect(find.text('Style 1 · Line'), findsOneWidget);
    expect(find.text('Style 2 · Word'), findsOneWidget);
    expect(find.text('Auto Play'), findsOneWidget);
    expect(find.text('Voice Match'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-style-selector')),
        findsOneWidget);
    expect(find.text('No voice matching'), findsNothing);

    final voiceMatchButton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Voice Match'),
        matching: find.byType(FilledButton),
      ).first,
    );
    expect(voiceMatchButton.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading style buttons and swipe switch the shared style',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final fadeFinder = find.byKey(const ValueKey('simple-reading-style-fade'));
    final wordFinder = find.byKey(const ValueKey('simple-reading-style-word'));
    final selectedColor = const Color(0x334A3B22);

    ButtonStyle styleOf(Finder finder) =>
        tester.widget<OutlinedButton>(finder).style!;

    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);

    await tester.ensureVisible(wordFinder);
    await tester.tap(wordFinder);
    await tester.pump();
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), isNull);

    final styleSelector = find.byKey(
      const ValueKey('simple-reading-style-selector'),
    );
    await tester.ensureVisible(styleSelector);
    await tester.fling(styleSelector, const Offset(180, 0), 1000);
    await tester.pump();
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Simple Reading remains usable at 240px with large text and long Hindi/English tokens',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 720);
    tester.view.devicePixelRatio = 1;

    await session.loadScriptFromText(
      'असाधारणरूपसेलंबाहिंदीशब्दजिसेछोटीस्क्रीनपरभीदिखनाचाहिए।\n'
      'EnglishInteroperabilityLongIdentifierWithoutSpacesForWrapping.\n'
      'आज हम स्क्रिप्ट पढ़ते समय फोन की स्क्रीन पर पूरा नियंत्रण रखेंगे।',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 720),
            textScaler: TextScaler.linear(2),
          ),
          child: SimpleReadingScreen(
            session: session,
            ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Gallery Text'), findsOneWidget);
    expect(find.text('Ag Format'), findsOneWidget);
    expect(find.text('Load to Screen'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-style-selector')),
        findsOneWidget);
    expect(find.text('Voice Match'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('short script remains active for its word dwell in timed focus mode',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await session.loadScriptFromText('A short script.');
    await session.updateSettings(
      session.settings.copyWith(autoScrollEnabled: false),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('Auto Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Default Simple Reading uses timed focus mode, so the short script
    // must remain active for the current word's dwell instead of completing
    // immediately on the first frame.
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Auto Play'), findsNothing);
    expect(session.currentIndex, 0);
    expect(session.statusMessage, isNot('Script completed.'));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });


  testWidgets(
    'short script fitting the viewport stops auto-scroll without false completion',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await session.loadScriptFromText('A short script.');
      await session.updateSettings(
        session.settings.copyWith(
          autoScrollEnabled: false,
          focusLineMode: false,
          progressionMode: ReaderProgressionMode.speedAutoScroll,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SimpleReadingScreen(
            session: session,
            voiceRecorder: _FakeSimpleVoiceRecorder(),
            initialHighlightStyle: ScrollingHighlightStyle.standard,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final playButton = find.widgetWithText(FilledButton, 'Auto Play');
      await tester.ensureVisible(playButton);
      await tester.tap(playButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Auto Play'), findsOneWidget);
      expect(find.text('Pause'), findsNothing);
      expect(session.statusMessage, isNot('Script completed.'));
      expect(tester.takeException(), isNull);
    },
  );

}
