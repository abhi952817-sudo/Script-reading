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

class _FakeSimpleVoiceRecorder extends SimpleVoiceRecordingService {
  bool started = false;
  bool saved = false;

  @override
  Future<void> start() async {
    started = true;
  }

  @override
  Future<File> stopAndSave() async {
    saved = true;
    return File('/tmp/simple-reading-test.m4a');
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReaderSessionController session;
  late _FakeSimpleVoiceRecorder recorder;

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    session = ReaderSessionController(
      localStorage: LocalAppStorage(),
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: _FakeLanguageIdentifier.new,
      ),
    );
    recorder = _FakeSimpleVoiceRecorder();
    await session.initialize();
    await session.updateSettings(
      session.settings.copyWith(
        autoScrollEnabled: false,
        autoScrollSpeed: 30,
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

  Widget buildScreen({double width = 360, double height = 720, double scale = 1}) {
    return MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        textScaler: TextScaler.linear(scale),
      ),
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: SimpleReadingScreen(
          session: session,
          voiceRecorder: recorder,
          showBannerAd: false,
          microphonePermissionRequest: () async => true,
        ),
      ),
    );
  }

  testWidgets('matches the PDF Simple Reading control structure', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Teleprompter Recorder'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-recording-timer')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-loader-toggle')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-script-editor')),
        findsOneWidget);
    expect(find.text('Gallery Text'), findsOneWidget);
    expect(find.text('Ag Format'), findsOneWidget);
    expect(find.text('Load to Screen'), findsOneWidget);
    expect(find.text('Style 1 (Line)'), findsOneWidget);
    expect(find.text('Style 2 (Word Highlight)'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-speed-up')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-speed-down')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-record-button')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-voice-match')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-auto-play')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loader chevron collapses and loading a script closes it',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final toggle = find.byKey(
      const ValueKey('simple-reading-loader-toggle'),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Gallery Text'), findsNothing);
    expect(find.byKey(const ValueKey('simple-reading-script-editor')),
        findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Gallery Text'), findsOneWidget);

    final editor = tester.widget<TextField>(
      find.byKey(const ValueKey('simple-reading-script-editor')),
    );
    editor.controller!.text = 'नया परीक्षण पाठ स्क्रीन पर पढ़ा जाएगा।';
    await tester.tap(find.text('Load to Screen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Gallery Text'), findsNothing);
    expect(find.text('नया परीक्षण पाठ स्क्रीन पर पढ़ा जाएगा।'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Style 1 and Style 2 can be selected without losing the script',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final lineStyle = find.byKey(
      const ValueKey('simple-reading-style-line'),
    );
    final wordStyle = find.byKey(
      const ValueKey('simple-reading-style-word'),
    );
    expect(lineStyle, findsOneWidget);
    expect(wordStyle, findsOneWidget);

    await tester.tap(wordStyle);
    await tester.pump();
    expect(find.text('आज हम इस ऐप के बारे में बात करेंगे।'), findsOneWidget);

    await tester.tap(lineStyle);
    await tester.pump();
    expect(find.text('आज हम इस ऐप के बारे में बात करेंगे।'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('speed arrows change speed within the supported range',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-speed-up')));
    await tester.pump();
    expect(session.settings.autoScrollSpeed, 32);

    await session.updateSettings(
      session.settings.copyWith(autoScrollSpeed: 100),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-speed-up')));
    await tester.pump();
    expect(session.settings.autoScrollSpeed, 100);

    await session.updateSettings(
      session.settings.copyWith(autoScrollSpeed: 5),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-speed-down')));
    await tester.pump();
    expect(session.settings.autoScrollSpeed, 5);
  });

  testWidgets('circular recording action starts, shows timer, then saves',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final record = find.byKey(
      const ValueKey('simple-reading-record-button'),
    );
    await tester.tap(record);
    await tester.pump();
    expect(recorder.started, isTrue);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:01'), findsOneWidget);

    await tester.tap(record);
    await tester.pump();
    await tester.pump();
    expect(recorder.saved, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('footer controls stay within screen bounds at phone widths',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in <double>[240, 320, 360, 393]) {
      tester.view.physicalSize = Size(width, 720);
      await tester.pumpWidget(
        buildScreen(width: width, scale: width == 240 ? 1.7 : 1),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final screenBounds = Rect.fromLTWH(0, 0, width, 720);
      for (final key in <String>[
        'simple-reading-speed-controls',
        'simple-reading-record-button',
        'simple-reading-voice-match',
        'simple-reading-auto-play',
      ]) {
        final finder = find.byKey(ValueKey(key));
        expect(finder, findsOneWidget, reason: 'Missing $key at ' + width.toString() + 'dp');
        expect(
          screenBounds.contains(tester.getRect(finder).topLeft) &&
              screenBounds.contains(tester.getRect(finder).bottomRight),
          isTrue,
          reason: '$key exceeds ' + width.toString() + 'dp screen bounds',
        );
      }
      expect(tester.takeException(), isNull, reason: 'Overflow at ' + width.toString() + 'dp');
    }
  });
}
