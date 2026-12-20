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
          showBannerAd: false,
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
    expect(find.byKey(const ValueKey('simple-reading-viewport-panel')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-auto-play')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-voice-match')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-record-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-wpm-label')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-style-selector')),
        findsOneWidget);
    expect(find.text('No voice matching'), findsNothing);

    final voiceMatchButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('simple-reading-voice-match')),
    );
    expect(voiceMatchButton.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading editor collapses and releases reading viewport space',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          showBannerAd: false,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('simple-reading-recording-timer')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-editor-toggle')), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    final expandedViewport = tester.getSize(find.byKey(const ValueKey('simple-reading-viewport-panel')));

    await tester.tap(find.byKey(const ValueKey('simple-reading-editor-toggle')));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    final collapsedViewport = tester.getSize(find.byKey(const ValueKey('simple-reading-viewport-panel')));
    expect(collapsedViewport.height, greaterThan(expandedViewport.height));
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
          showBannerAd: false,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final fadeFinder = find.byKey(const ValueKey('simple-reading-style-fade'));
    final wordFinder = find.byKey(const ValueKey('simple-reading-style-word'));
    final selectedColor = const Color(0x334A3B22);
    final autoPlayFinder = find.byKey(const ValueKey('simple-reading-auto-play'));
    await tester.ensureVisible(autoPlayFinder);
    await tester.tap(autoPlayFinder);
    await tester.pump();
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    final cursorBeforeStyleChange = session.currentIndex;
    final speedBeforeStyleChange = session.settings.autoScrollSpeed;
    final timingProfileBeforeStyleChange = session.settings.timingProfileId;

    ButtonStyle styleOf(Finder finder) =>
        tester.widget<OutlinedButton>(finder).style!;

    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);

    await tester.ensureVisible(wordFinder);
    await tester.tap(wordFinder);
    await tester.pump();
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), isNull);
    expect(session.settings.highlightStyle, ScrollingHighlightStyle.wordHighlight);
    expect(session.currentIndex, cursorBeforeStyleChange);
    expect(session.settings.autoScrollSpeed, speedBeforeStyleChange);
    expect(session.settings.timingProfileId, timingProfileBeforeStyleChange);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget,
        reason: 'changing highlight style must not pause auto scroll');
    final persisted = await LocalAppStorage().loadSettings();
    expect(persisted.highlightStyle, ScrollingHighlightStyle.wordHighlight);

    final styleSelector = find.byKey(
      const ValueKey('simple-reading-style-selector'),
    );
    await tester.ensureVisible(styleSelector);
    final swipeHint = find.text('← Swipe to Switch →');
    await tester.flingFrom(
      tester.getCenter(swipeHint),
      const Offset(120, 0),
      1000,
    );
    await tester.pump();
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);
    expect(session.settings.highlightStyle, ScrollingHighlightStyle.fadeLine);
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
            showBannerAd: false,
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
    expect(find.byKey(const ValueKey('simple-reading-voice-match')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });



  testWidgets('D-pad changes WPM and font size within their limits',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          showBannerAd: false,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-up')));
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 145);
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-down')));
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 140);
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-left')));
    await tester.pump();
    expect(session.settings.fontSize, 23);
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-right')));
    await tester.pump();
    expect(session.settings.fontSize, 24);

    await session.updateSettings(session.settings.copyWith(readingSpeedWpm: 190));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-up')));
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 190);
    await session.updateSettings(session.settings.copyWith(readingSpeedWpm: 80));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-down')));
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading WPM setting updates while Auto Play is active',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          showBannerAd: false,
          voiceRecorder: _FakeSimpleVoiceRecorder(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-auto-play')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final slider = find.byKey(const ValueKey('simple-reading-settings-wpm'));
    expect(slider, findsOneWidget);
    tester.widget<Slider>(slider).onChanged!(160);
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 160);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    expect(session.currentIndex, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

}
