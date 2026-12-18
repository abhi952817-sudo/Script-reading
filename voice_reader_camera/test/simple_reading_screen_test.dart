import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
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
  int startCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;
  File? savedFile;
  bool failNextStop = false;

  @override
  Future<void> start() async {
    startCalls++;
  }

  @override
  Future<File> stopAndSave() async {
    stopCalls++;
    if (failNextStop) {
      failNextStop = false;
      throw StateError('Temporary storage failure');
    }
    final file = savedFile;
    if (file == null) throw StateError('No output file was configured.');
    return file;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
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

    expect(find.text('Import TXT'), findsOneWidget);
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

    ButtonStyle styleOf(Finder finder) =>
        tester.widget<OutlinedButton>(finder).style!;

    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);

    await tester.ensureVisible(wordFinder);
    await tester.tap(wordFinder);
    await tester.pumpAndSettle();
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), selectedColor);
    expect(session.settings.highlightStyle, ReaderHighlightStyle.word);
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), isNull);

    final styleSelector = find.byKey(
      const ValueKey('simple-reading-style-selector'),
    );
    await tester.ensureVisible(styleSelector);
    // Start on the swipe hint instead of either button; this exercises the
    // parent horizontal-drag recognizer without competing with button taps.
    await tester.fling(
      find.text('← Swipe to Switch →'),
      const Offset(240, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(styleOf(fadeFinder).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(wordFinder).backgroundColor?.resolve({}), isNull);
    expect(session.settings.highlightStyle, ReaderHighlightStyle.line);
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

    expect(find.text('Import TXT'), findsOneWidget);
    expect(find.text('Ag Format'), findsOneWidget);
    expect(find.text('Load to Screen'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-style-selector')),
        findsOneWidget);
    expect(find.text('Voice Match'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Simple Reading does not start voice recording when microphone permission is denied',
      (tester) async {
    final recorder = _FakeSimpleVoiceRecorder();

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          showBannerAd: false,
          voiceRecorder: recorder,
          requestMicrophonePermission: () async => PermissionStatus.denied,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.text('Record'));
    await tester.tap(find.text('Record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(recorder.startCalls, 0);
    expect(find.text('Record'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(recorder.disposeCalls, 1);
  });

  testWidgets('Simple Reading retries a failed voice save and releases the recorder',
      (tester) async {
    final recorder = _FakeSimpleVoiceRecorder()
      ..savedFile = File('/tmp/voice_take_test.m4a')
      ..failNextStop = true;

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleReadingScreen(
          session: session,
          showBannerAd: false,
          voiceRecorder: recorder,
          requestMicrophonePermission: () async => PermissionStatus.granted,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.text('Record'));
    await tester.tap(find.text('Record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(recorder.startCalls, 1);
    expect(find.text('Stop & Save'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop & Save'));
    await tester.tap(find.text('Stop & Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(recorder.stopCalls, 1);
    expect(find.textContaining('Could not save voice recording'), findsOneWidget);
    expect(find.text('Stop & Save'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop & Save'));
    await tester.tap(find.text('Stop & Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(recorder.stopCalls, 2);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Stop & Save'), findsNothing);
    expect(find.textContaining('Voice recording saved: voice_take_test.m4a'),
        findsOneWidget);
    expect(find.textContaining('Could not save voice recording'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(recorder.disposeCalls, 1);
  });


}
