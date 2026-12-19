import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';
import 'package:voice_reader_camera/services/speech_controller_service.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';

class _FakeLanguageIdentifier implements LanguageIdentificationClient {
  @override
  Future<String> identifyLanguage(String text) async => 'hi';

  @override
  Future<void> close() async {}
}

class _FakeSpeechControllerService extends SpeechControllerService {
  bool listening = false;
  int starts = 0;
  int stops = 0;
  bool? networkRecognitionAllowed;
  void Function(String text, bool isFinal)? resultCallback;

  @override
  Future<bool> startListening({
    required String localeId,
    required bool allowNetworkRecognition,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
  }) async {
    starts++;
    networkRecognitionAllowed = allowNetworkRecognition;
    resultCallback = onResult;
    listening = true;
    return true;
  }

  @override
  Future<void> stopListening() async {
    stops++;
    listening = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReaderSessionController session;
  late bool recorderStarted;
  late bool recorderSaved;
  late Directory recordingDirectory;
  late File recordingFile;
  late _FakeSpeechControllerService speechService;

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    session = ReaderSessionController(
      localStorage: LocalAppStorage(),
      languageDetectionService: ScriptLanguageDetectionService(
        clientFactory: _FakeLanguageIdentifier.new,
      ),
    );
    recorderStarted = false;
    recorderSaved = false;
    recordingDirectory = await Directory.systemTemp.createTemp('simple-reading-test-');
    recordingFile = File('${recordingDirectory.path}/voice.m4a');
    speechService = _FakeSpeechControllerService();
    await session.initialize();
    await session.updateSettings(
      session.settings.copyWith(
        autoScrollEnabled: false,
        readingSpeedWpm: 140,
        progressionMode: ReaderProgressionMode.speedAutoScroll,
      ),
    );
    await session.loadScriptFromText(
      'आज हम इस ऐप के बारे में बात करेंगे।\n'
      'यह एक ऑटोमैटिक टेलीप्रॉम्प्टर है।\n'
      'आपकी आवाज़ के साथ शब्द आगे बढ़ेंगे।',
    );
  });

  tearDown(() async {
    session.dispose();
    if (await recordingDirectory.exists()) {
      await recordingDirectory.delete(recursive: true);
    }
  });

  Widget buildScreen({
    double width = 360,
    double height = 720,
    double scale = 1,
    Future<String?> Function()? pickTextFile,
    Future<bool> Function()? microphonePermissionRequest,
  }) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(scale),
        ),
        child: SimpleReadingScreen(
          session: session,
          startVoiceRecording: () async {
            recorderStarted = true;
          },
          stopAndSaveVoiceRecording: () async {
            recorderSaved = true;
            await recordingFile.writeAsBytes([1, 2, 3], flush: true);
            return recordingFile;
          },
          speechService: speechService,
          pickTextFile: pickTextFile,
          showBannerAd: false,
          microphonePermissionRequest:
              microphonePermissionRequest ?? () async => true,
        ),
      ),
    );
  }

  testWidgets('matches the approved Simple Reading compact control structure', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Teleprompter\nRecorder'), findsOneWidget);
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
    expect(find.text('Style 2 (Phrase)'), findsOneWidget);
    expect(find.text('Style 3 (Word)'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-style-phrase')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad-up')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad-down')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad-left')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad-right')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-record-button')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-voice-match')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-auto-play')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Voice Match is in the header and footer has only Recorder plus D-pad',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final voiceMatch = find.byKey(
      const ValueKey('simple-reading-voice-match'),
    );
    final record = find.byKey(
      const ValueKey('simple-reading-record-button'),
    );
    final dpad = find.byKey(const ValueKey('simple-reading-dpad'));

    expect(voiceMatch, findsOneWidget);
    expect(record, findsOneWidget);
    expect(dpad, findsOneWidget);
    expect(tester.getCenter(voiceMatch).dy, lessThan(tester.getCenter(record).dy));
    expect(find.text('Voice Match'), findsNothing);
    expect(find.text('Auto Play'), findsNothing);
    expect(find.byKey(const ValueKey('simple-reading-speed-up')), findsNothing);
    expect(find.byKey(const ValueKey('simple-reading-speed-down')), findsNothing);

    final dpadRect = tester.getRect(dpad);
    expect(dpadRect.width, 136);
    expect(dpadRect.height, 136);
    for (final key in <String>[
      'simple-reading-dpad-up',
      'simple-reading-dpad-down',
      'simple-reading-dpad-left',
      'simple-reading-dpad-right',
    ]) {
      final target = tester.getRect(find.byKey(ValueKey(key)));
      expect(target.width, 48);
      expect(target.height, 48);
      expect(target.left >= dpadRect.left, isTrue);
      expect(target.top >= dpadRect.top, isTrue);
      expect(target.right <= dpadRect.right, isTrue);
      expect(target.bottom <= dpadRect.bottom, isTrue);
    }
    final autoPlay = find.byKey(const ValueKey('simple-reading-auto-play'));
    final autoPlayRect = tester.getRect(autoPlay);
    expect(autoPlayRect.width, 40);
    expect(autoPlayRect.height, 40);
    for (final key in <String>[
      'simple-reading-dpad-up',
      'simple-reading-dpad-down',
      'simple-reading-dpad-left',
      'simple-reading-dpad-right',
    ]) {
      final target = tester.getRect(find.byKey(ValueKey(key)));
      final distance = (target.center - dpadRect.center).distance;
      expect(distance + target.width / 2, lessThanOrEqualTo(68.01));
      expect(
        (target.center - autoPlayRect.center).distance,
        greaterThanOrEqualTo(target.width / 2 + autoPlayRect.width / 2 - 0.01),
      );
    }
    // The two diagonal 48dp rectangles overlap visually at their corners,
    // but ClipOval keeps those corners outside the active touch targets.
    final beforeCornerTapSpeed = session.settings.readingSpeedWpm;
    final beforeCornerTapFont = session.settings.fontSize;
    await tester.tapAt(dpadRect.topLeft + const Offset(45, 45));
    await tester.pump();
    expect(session.settings.readingSpeedWpm, beforeCornerTapSpeed);
    expect(session.settings.fontSize, beforeCornerTapFont);
    await tester.tap(autoPlay);
    await tester.pump();
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    await tester.tap(autoPlay);
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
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
    expect(session.lastScriptText, 'नया परीक्षण पाठ स्क्रीन पर पढ़ा जाएगा।');
    expect(find.text('नया'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editor input enables formatting and Load to Screen actions',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final editor = find.byKey(const ValueKey('simple-reading-script-editor'));
    await tester.enterText(editor, '');
    await tester.pump();
    OutlinedButton actionButton(String key) => tester.widget<OutlinedButton>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(OutlinedButton),
          ),
        );
    expect(actionButton('simple-reading-format-script').onPressed, isNull);
    expect(actionButton('simple-reading-load-script').onPressed, isNull);

    await tester.enterText(editor, 'नई स्क्रिप्ट पढ़ने के लिए तैयार है।');
    await tester.pump();
    expect(actionButton('simple-reading-format-script').onPressed, isNotNull);
    expect(actionButton('simple-reading-load-script').onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gallery Text imports a selected UTF-8 text file', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final importedFile = File('${recordingDirectory.path}/imported-script.txt');
    await importedFile.writeAsString('आयात की गई स्क्रिप्ट सही तरह पढ़ी जाएगी।');

    await tester.pumpWidget(
      buildScreen(pickTextFile: () async => importedFile.path),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('simple-reading-gallery-text')));
    // File IO and SharedPreferencesAsync use real asynchronous work. Fake
    // widget-clock pumps cannot complete a pending filesystem read.
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!session.lastScriptText.contains('आयात की गई') &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(session.lastScriptText, contains('आयात की गई स्क्रिप्ट'));
    expect(find.text('Gallery Text'), findsNothing);
    expect(find.byKey(const ValueKey('simple-reading-dpad')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ag Format opens the formatter and applies its result',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.enterText(
      find.byKey(const ValueKey('simple-reading-script-editor')),
      'आज का विषय है टेक्नोलॉजी और उसका उपयोग।',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-format-script')));
    await tester.pumpAndSettle();
    expect(find.text('Format script for speaking'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Format script for speaking'), findsNothing);
    expect(session.tokens, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading settings update live controls without stopping Auto Play',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final autoPlay = find.byKey(const ValueKey('simple-reading-auto-play'));
    await tester.tap(autoPlay);
    await tester.pump();
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('simple-reading-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Simple Reading Settings'), findsOneWidget);
    expect(find.text('Presenter profile'), findsNothing);
    expect(find.text('Fixed Highlight Scroll'), findsNothing);
    expect(find.text('Analyzed timing profile'), findsNothing);
    expect(find.text('Highlight'), findsNothing);
    expect(find.text('1 line'), findsNothing);
    expect(find.textContaining('Auto-scroll speed'), findsNothing);

    tester.widget<Slider>(
      find.byKey(const ValueKey('simple-reading-settings-wpm')),
    ).onChanged!(160);
    await tester.pump();
    expect(session.settings.readingSpeedWpm, 160);
    // The modal settings sheet covers the underlying Auto Play icon.
    // Continuity is verified by cursor progression below, then the sheet is
    // closed before asserting the visible control state.

    tester.widget<Slider>(
      find.byKey(const ValueKey('reading-settings-font-size')),
    ).onChanged!(30);
    await tester.pump();
    expect(session.settings.fontSize, 30);

    tester.widget<DropdownButtonFormField<ReaderFontWeight>>(
      find.byKey(const ValueKey('reading-settings-font-weight')),
    ).onChanged!(ReaderFontWeight.bold);
    await tester.pump();
    expect(session.settings.fontWeight, ReaderFontWeight.bold);

    tester.widget<Slider>(
      find.byKey(const ValueKey('reading-settings-line-spacing')),
    ).onChanged!(1.8);
    await tester.pump();
    expect(session.settings.lineHeight, 1.8);

    expect(find.text('Position · Auto'), findsOneWidget);
    tester.widget<Slider>(
      find.byKey(const ValueKey('simple-reading-settings-focus-position')),
    ).onChanged!(0.65);
    await tester.pump();
    expect(session.settings.focusAnchorAuto, isFalse);
    expect(session.settings.focusAnchorPosition, 0.65);
    await tester.tap(
      find.byKey(const ValueKey('simple-reading-settings-focus-auto')),
    );
    await tester.pump();
    expect(session.settings.focusAnchorAuto, isTrue);

    tester.widget<SwitchListTile>(
      find.byKey(const ValueKey('reading-settings-auto-start')),
    ).onChanged!(false);
    await tester.pump();
    expect(session.settings.autoScrollEnabled, isFalse);

    tester.widget<SwitchListTile>(
      find.byKey(const ValueKey('reading-settings-network-recognition')),
    ).onChanged!(true);
    await tester.pump();
    expect(session.settings.allowNetworkRecognition, isTrue);

    await tester.pump(const Duration(seconds: 2));
    expect(session.currentIndex, greaterThan(0));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Simple Reading Settings'), findsNothing);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back icon returns to the previous route', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SimpleReadingScreen(
                      session: session,
                      startVoiceRecording: () async => recorderStarted = true,
                      stopAndSaveVoiceRecording: () async {
                        recorderSaved = true;
                        await recordingFile.writeAsBytes([1, 2, 3], flush: true);
                        return recordingFile;
                      },
                      speechService: speechService,
                      showBannerAd: false,
                      microphonePermissionRequest: () async => true,
                    ),
                  ),
                ),
                child: const Text('Previous page'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Previous page'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('simple-reading-back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('simple-reading-record-button')));
    await tester.pump();
    expect(recorderStarted, isTrue);
    await tester.tap(find.byKey(const ValueKey('simple-reading-back')));
    // Recorder UI owns a periodic ticker, and the injected save callback
    // performs real filesystem IO. Wait for that IO outside FakeAsync, then
    // pump the bounded route transition rather than pumpAndSettle().
    await tester.pump();
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!await recordingFile.exists() &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(recorderSaved, isTrue,
        reason: 'Back must finalise and save an active take before leaving.');
    expect(find.text('Previous page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('microphone permission denial keeps Voice Match and Recorder idle',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildScreen(microphonePermissionRequest: () async => false),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-voice-match')));
    await tester.pumpAndSettle();
    expect(session.isListening, isFalse);
    expect(speechService.starts, 0);
    expect(
      find.text('Microphone permission is required for Voice Match.'),
      findsOneWidget,
    );

    ScaffoldMessenger.of(
      tester.element(find.byKey(const ValueKey('simple-reading-voice-match'))),
    ).hideCurrentSnackBar();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('simple-reading-record-button')));
    await tester.pump();
    expect(recorderStarted, isFalse);
    expect(
      find.text('Microphone permission is needed to record your voice. Allow access to continue.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('rotation collapses the loader and keeps Line Highlight stable',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen(width: 360, height: 720));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('simple-reading-style-line')));
    await tester.pump();

    session.jumpToIndex(5);
    await tester.pump();

    tester.view.physicalSize = const Size(720, 360);
    await tester.pumpWidget(buildScreen(width: 720, height: 360));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Gallery Text'), findsNothing);
    expect(find.byKey(const ValueKey('simple-reading-style-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-dpad')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded landscape loader overlays reader without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 360);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen(width: 720, height: 360));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-loader-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Gallery Text'), findsOneWidget);
    final loaderViewport = find.byKey(
      const ValueKey('simple-reading-landscape-loader-viewport'),
    );
    expect(loaderViewport, findsOneWidget);
    expect(tester.getRect(loaderViewport).height, lessThanOrEqualTo(136));
    expect(find.byKey(const ValueKey('simple-reading-dpad')), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-script-surface')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loader starts collapsed on short-height screens', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 620);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen(width: 360, height: 620));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Gallery Text'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('simple-reading-loader-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Gallery Text'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Line, Phrase and Word modes can be selected without losing the script',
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
    final phraseStyle = find.byKey(
      const ValueKey('simple-reading-style-phrase'),
    );
    final wordStyle = find.byKey(
      const ValueKey('simple-reading-style-word'),
    );
    expect(lineStyle, findsOneWidget);
    expect(phraseStyle, findsOneWidget);
    expect(wordStyle, findsOneWidget);

    ButtonStyle styleOf(Finder finder) =>
        tester.widget<OutlinedButton>(finder).style!;
    final selectedColor = const Color(0x553B321C);
    expect(styleOf(wordStyle).backgroundColor?.resolve({}), selectedColor);
    expect(styleOf(lineStyle).backgroundColor?.resolve({}), Colors.transparent);

    await tester.tap(lineStyle);
    await tester.pump();
    expect(styleOf(lineStyle).backgroundColor?.resolve({}), selectedColor);
    session.jumpToIndex(session.tokens.length - 1);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(styleOf(wordStyle).backgroundColor?.resolve({}), Colors.transparent);
    expect(session.lastScriptText, contains('आज हम इस ऐप'));

    await tester.tap(phraseStyle);
    await tester.pump();
    expect(session.lastScriptText, contains('आज हम इस ऐप'));

    await tester.tap(wordStyle);
    await tester.pump();
    expect(styleOf(wordStyle).backgroundColor?.resolve({}), selectedColor);
    expect(session.lastScriptText, contains('आज हम इस ऐप'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Line Highlight follows the configured focus position',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final longScript = List<String>.generate(
      32,
      (index) => 'Line $index has enough words for scrolling focus position testing.',
    ).join('\n');
    await session.loadScriptFromText(longScript);
    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey('simple-reading-style-line')));
    await tester.pump();

    session.jumpToIndex(135);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('simple-reading-line-scroll-view')),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    final before = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(before, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('simple-reading-settings')));
    await tester.pumpAndSettle();
    tester.widget<Slider>(
      find.byKey(const ValueKey('simple-reading-settings-focus-position')),
    ).onChanged!(0.70);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final after = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(session.settings.focusAnchorPosition, 0.70);
    expect(after, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading a script resets Line Highlight scroll position',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-style-line')));
    await tester.pump();

    final longScript = List<String>.generate(
      40,
      (index) => 'नई स्क्रिप्ट की पंक्ति संख्या $index पढ़ी जाएगी।',
    ).join('\n');
    var editor = tester.widget<TextField>(
      find.byKey(const ValueKey('simple-reading-script-editor')),
    );
    editor.controller!.text = longScript;
    await tester.tap(find.text('Load to Screen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.drag(
      find.byKey(const ValueKey('simple-reading-script-surface')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('simple-reading-script-surface')),
      matching: find.byType(Scrollable),
    ).first;
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(0),
    );

    await tester.tap(find.byKey(const ValueKey('simple-reading-loader-toggle')));
    await tester.pumpAndSettle();
    editor = tester.widget<TextField>(
      find.byKey(const ValueKey('simple-reading-script-editor')),
    );
    editor.controller!.text = longScript.replaceFirst('पंक्ति संख्या 0', 'नई शुरुआत');
    await tester.tap(find.text('Load to Screen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);
    expect(session.currentIndex, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('D-pad up and down change speed within the supported range',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-up')));
    await tester.pumpAndSettle();
    expect(session.settings.readingSpeedWpm, 145);

    await session.updateSettings(
      session.settings.copyWith(readingSpeedWpm: 190),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-up')));
    await tester.pumpAndSettle();
    expect(session.settings.readingSpeedWpm, 190);

    await session.updateSettings(
      session.settings.copyWith(readingSpeedWpm: 80),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-down')));
    await tester.pumpAndSettle();
    expect(session.settings.readingSpeedWpm, 80);
  });


  testWidgets('D-pad left and right change font size within bounds',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final initialSize = session.settings.fontSize;
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-right')));
    await tester.pumpAndSettle();
    expect(session.settings.fontSize, initialSize + 1);

    await session.updateSettings(session.settings.copyWith(fontSize: 42));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-right')));
    await tester.pumpAndSettle();
    expect(session.settings.fontSize, 42);

    await session.updateSettings(session.settings.copyWith(fontSize: 16));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-left')));
    await tester.pumpAndSettle();
    expect(session.settings.fontSize, 16);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Phrase Auto Play holds three words for their combined WPM interval',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const ValueKey('simple-reading-style-phrase')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('simple-reading-auto-play')));
    await tester.pump();

    expect(session.currentIndex, 0);
    await tester.pump(const Duration(milliseconds: 1286));
    expect(session.currentIndex, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(session.currentIndex, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Auto Play advances words and can be paused', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await session.updateSettings(
      session.settings.copyWith(readingSpeedWpm: 185),
    );
    await tester.pump();

    final autoPlay = find.byKey(
      const ValueKey('simple-reading-auto-play'),
    );
    await tester.tap(autoPlay);
    await tester.pump();
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Auto Play is a manual action, so changing speed must not stop it even
    // when the auto-start-after-load preference is disabled.
    await tester.tap(find.byKey(const ValueKey('simple-reading-dpad-up')));
    await tester.pumpAndSettle();
    expect(session.settings.readingSpeedWpm, 190);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(session.currentIndex, greaterThan(0));

    await tester.tap(autoPlay);
    await tester.pump();
    final pausedIndex = session.currentIndex;
    await tester.pump(const Duration(seconds: 2));
    expect(session.currentIndex, pausedIndex);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Voice Match starts and stops through the shared speech service',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final voiceMatch = find.byKey(
      const ValueKey('simple-reading-voice-match'),
    );
    const draftScript = 'आज हम नई स्क्रिप्ट पढ़ेंगे। यह पूरी हिंदी पंक्ति Voice Match की जाँच के लिए लिखी गई है।';
    final editor = tester.widget<TextField>(
      find.byKey(const ValueKey('simple-reading-script-editor')),
    );
    editor.controller!.text = draftScript;
    await tester.tap(voiceMatch);

    // Keep this inside the widget-test clock. The controller already owns the
    // detection Future; awaiting it again inside runAsync can deadlock the
    // FakeAsync zone and block every following widget test.
    for (var attempt = 0; attempt < 40 && speechService.starts == 0; attempt++) {
      await tester.pump(const Duration(milliseconds: 25));
      await tester.idle();
    }
    expect(session.resolvedSpeechLocaleId, isNotNull, reason: session.statusMessage);
    expect(speechService.starts, 1, reason: session.statusMessage);
    expect(speechService.networkRecognitionAllowed, isFalse);
    expect(session.isListening, isTrue);
    expect(session.lastScriptText, contains('नई स्क्रिप्ट'));
    expect(find.text('Gallery Text'), findsNothing);

    final recordInkWell = tester.widget<InkWell>(
      find.descendant(
        of: find.byKey(const ValueKey('simple-reading-record-button')),
        matching: find.byType(InkWell),
      ),
    );
    expect(recordInkWell.onTap, isNull);

    final beforeInterim = session.confirmedIndex;
    speechService.resultCallback?.call('आज हम', false);
    await tester.pump();
    expect(session.confirmedIndex, beforeInterim);
    expect(session.isLiveMatchPreview, isTrue);
    speechService.resultCallback?.call('आज हम', true);
    await tester.pump();
    expect(session.confirmedIndex, greaterThan(beforeInterim));
    expect(session.isLiveMatchPreview, isFalse);

    await tester.tap(voiceMatch);
    await tester.pumpAndSettle();
    expect(speechService.stops, 1);
    expect(session.isListening, isFalse);
    expect(tester.takeException(), isNull);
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
    expect(recorderStarted, isTrue);
    expect(
      tester.widget<IconButton>(
        find.byKey(const ValueKey('simple-reading-voice-match')),
      ).onPressed,
      isNull,
    );

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:01'), findsOneWidget);

    await tester.tap(record);
    await tester.pump();
    await tester.pump();
    expect(recorderSaved, isTrue);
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
        'simple-reading-dpad',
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
