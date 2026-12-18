import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_library_service.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';
import 'package:voice_reader_camera/ui/screens/teleprompter_camera_screen.dart';
import 'package:voice_reader_camera/ui/screens/voice_reading_screen.dart';
import 'package:voice_reader_camera/ui/screens/reading_modes_screen.dart';

class _HomeRouteObserver extends NavigatorObserver {
  Route<dynamic>? lastPushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushed = route;
  }
}

class _FakeScriptLibrary extends ScriptLibraryService {
  _FakeScriptLibrary([
    List<SavedScript> initialScripts = const [],
    Map<String, String> initialTexts = const {},
  ])  : _scripts = [...initialScripts],
        _texts = {...initialTexts};

  final List<SavedScript> _scripts;
  final Map<String, String> _texts;
  int _nextId = 0;

  @override
  Future<List<SavedScript>> listScripts() async {
    final scripts = [..._scripts]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(scripts);
  }

  @override
  Future<String> loadScript(String id) async {
    final text = _texts[id];
    if (text == null) {
      throw ArgumentError.value(id, 'id', 'Unknown test script.');
    }
    return text;
  }

  @override
  Future<SavedScript> saveScript(
    String text, {
    String? title,
    String? id,
  }) async {
    if (text.trim().isEmpty) {
      throw ArgumentError.value(text, 'text', 'Script text cannot be empty.');
    }
    final existingIndex = id == null
        ? -1
        : _scripts.indexWhere((script) => script.id == id);
    if (id != null && existingIndex < 0) {
      throw ArgumentError.value(id, 'id', 'Saved script does not exist.');
    }
    final existing = existingIndex < 0 ? null : _scripts[existingIndex];
    final firstLine = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => 'Untitled Script');
    final requestedTitle = title?.trim();
    final effectiveTitle = requestedTitle == null || requestedTitle.isEmpty
        ? (existing?.title ?? firstLine)
        : requestedTitle;
    final now = DateTime.utc(2026, 12, 17).add(Duration(seconds: _nextId));
    final savedId = id ?? ('script_test_' + _nextId.toString());
    _nextId++;
    final saved = SavedScript(
      id: savedId,
      title: effectiveTitle.length <= 48
          ? effectiveTitle
          : effectiveTitle.substring(0, 45).trimRight() + '…',
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      wordCount: RegExp(r'\S+').allMatches(text).length,
      lineCount: text
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .length,
    );
    if (existingIndex >= 0) _scripts.removeAt(existingIndex);
    _scripts.insert(0, saved);
    _texts[saved.id] = text;
    return saved;
  }

  @override
  Future<bool> deleteScript(String id) async {
    final removed = _scripts.where((script) => script.id == id).length;
    _scripts.removeWhere((script) => script.id == id);
    _texts.remove(id);
    return removed > 0;
  }
}

class _FailingScriptLibrary extends _FakeScriptLibrary {
  @override
  Future<List<SavedScript>> listScripts() async {
    throw StateError('Simulated local library read failure.');
  }
}

Future<void> pumpUi(WidgetTester tester) async {
  // Home has decorative animations that intentionally remain active.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> pumpDialogExit(WidgetTester tester) async {
  // Allow the dialog reverse transition and overlay removal to finish before
  // starting a second scroll gesture on the underlying Home Info ListView.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'AK TELEPROMP RECORDER',
      packageName: 'com.voicereader.voice_reader_camera',
      version: '9.8.7',
      buildNumber: '42',
      buildSignature: 'test-signature',
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('Script Book Play loads its saved text and opens the mode chooser',
      (tester) async {
    const scriptText =
        'This saved script must remain available in both reading modes.\n'
        'The second line is part of the same script.';
    final saved = SavedScript(
      id: 'script_246810_0',
      title: 'Shared Script',
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 17),
      wordCount: 19,
      lineCount: 2,
    );
    final library = _FakeScriptLibrary([saved], {saved.id: scriptText});

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(scriptLibrary: library, showBannerAd: false),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(ValueKey('script-play-${saved.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(ReadingModesScreen), findsOneWidget);
    expect(find.text('Choose your reading mode'), findsOneWidget);
    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.text('Create Video'), findsOneWidget);
    expect(
      ReaderSessionController.shared.lastScriptText,
      contains('This saved script must remain available in both reading modes.'),
    );
    expect(tester.takeException(), isNull);

    // Resolve Home's awaited Navigator.push before disposing the test tree.
    await Future<void>.sync(() => Navigator.of(tester.element(find.byType(ReadingModesScreen))).pop());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  testWidgets(
      'Script Book modes keep the shared script through back and reopen',
      (tester) async {
    const scriptText =
        'The same saved script must survive the chooser and both mode routes.';
    final saved = SavedScript(
      id: 'script_back_reopen_01',
      title: 'Back and Reopen Script',
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 18),
      wordCount: 13,
      lineCount: 1,
    );
    final library = _FakeScriptLibrary([saved], {saved.id: scriptText});
    final observer = _HomeRouteObserver();

    await ReaderSessionController.shared.clearScript();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: HomeScreen(scriptLibrary: library, showBannerAd: false),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    await tester.tap(find.byKey(ValueKey('script-play-${saved.id}')));
    await pumpUi(tester);

    expect(find.byType(ReadingModesScreen), findsOneWidget);
    expect(ReaderSessionController.shared.lastScriptText, scriptText);

    await tester.tap(find.text('Simple Reading'));
    await pumpUi(tester);
    expect(find.byType(SimpleReadingScreen), findsOneWidget);
    expect(find.text(scriptText).last, findsOneWidget);
    expect(ReaderSessionController.shared.lastScriptText, scriptText);

    Navigator.of(tester.element(find.byType(SimpleReadingScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ReadingModesScreen), findsOneWidget);
    expect(ReaderSessionController.shared.lastScriptText, scriptText);

    final createVideo = find.text('Create Video');
    await tester.ensureVisible(createVideo);
    await tester.pumpAndSettle();
    expect(createVideo.hitTestable(), findsOneWidget);
    observer.lastPushed = null;
    await tester.tap(createVideo);
    await pumpUi(tester);
    final cameraRoute = observer.lastPushed;
    expect(cameraRoute, isA<MaterialPageRoute<void>>());
    final chooserContext = tester.element(find.byType(ReadingModesScreen));
    expect(
      (cameraRoute! as MaterialPageRoute<void>).builder(chooserContext),
      isA<TeleprompterCameraScreen>(),
    );
    expect(ReaderSessionController.shared.lastScriptText, scriptText);

    Navigator.of(tester.element(find.byType(TeleprompterCameraScreen))).pop();
    await pumpUi(tester);
    expect(find.byType(ReadingModesScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(ReadingModesScreen))).pop();
    await pumpUi(tester);
    expect(find.text('My Scripts'), findsOneWidget);
    expect(find.text('Back and Reopen Script'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await ReaderSessionController.shared.clearScript();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Home Simple Reading card opens Simple Reading directly',
      (tester) async {
    final observer = _HomeRouteObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const HomeScreen(showBannerAd: false),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('home-card-simple')));
    await tester.pump();

    final route = observer.lastPushed;
    expect(route, isA<MaterialPageRoute<void>>());
    final context = tester.element(find.byType(HomeScreen));
    expect(
      (route! as MaterialPageRoute<void>).builder(context),
      isA<SimpleReadingScreen>(),
    );
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Home Camera, Audio and Library cards open their named screens',
      (tester) async {
    final observer = _HomeRouteObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const HomeScreen(showBannerAd: false),
      ),
    );

    Future<Widget> openCard(Finder card) async {
      // Home cards are below the header on a vertically scrolling page.
      // Scroll the actual Home scrollable until the card is on-screen rather
      // than relying on ensureVisible, which can leave a nested target outside
      // the test viewport on smaller widget-test surfaces.
      await tester.scrollUntilVisible(
        card,
        240,
        scrollable: find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(card.hitTestable(), findsOneWidget);

      // A failed tap must not reuse the previous card's route observation.
      observer.lastPushed = null;
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final route = observer.lastPushed;
      expect(route, isA<MaterialPageRoute<void>>());
      final homeContext = tester.element(find.byType(HomeScreen));
      final destination =
          (route! as MaterialPageRoute<void>).builder(homeContext);
      Navigator.of(homeContext).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      return destination;
    }

    expect(
      await openCard(find.byKey(const ValueKey('home-card-camera'))),
      isA<TeleprompterCameraScreen>(),
    );
    expect(
      await openCard(find.byKey(const ValueKey('home-card-audio'))),
      isA<VoiceReadingScreen>(),
    );
    expect(
      await openCard(find.byKey(const ValueKey('home-card-library'))),
      isA<SavedRecordingsScreen>(),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('home renders the PDF page-one content and navigation',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('AK TELEPROMP RECORDER'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-settings-control')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-settings-gear')), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey<String>('home-settings-gear'))),
      const Size(64, 64),
    );
    expect(find.byKey(const ValueKey<String>('home-artwork-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-library')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-library')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad-icon')), findsOneWidget);
    expect(find.text('Sponsored Ad'), findsOneWidget);
    expect(find.text('Ad text goes here'), findsNothing);
    expect(find.byKey(const ValueKey<String>('home-bottom-navigation')), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home navigation remains within the viewport on compact width',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen(showBannerAd: false)));
    await tester.pump();

    final nav = tester.getRect(
      find.byKey(const ValueKey<String>('home-bottom-navigation')),
    );
    expect(nav.left, greaterThanOrEqualTo(0));
    expect(nav.right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('home bottom navigation opens the Info tab and returns Home',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen(showBannerAd: false)));

    await tester.tap(find.text('Info'));
    await pumpUi(tester);
    expect(find.text('App Info'), findsOneWidget);
    expect(find.text('Script History'), findsNothing);

    await tester.tap(find.text('Home'));
    await pumpUi(tester);
    expect(find.text('AK TELEPROMP RECORDER'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('bottom navigation revisits Script Book without losing its list',
      (tester) async {
    final saved = SavedScript(
      id: 'script_navigation_01',
      title: 'Saved across tabs',
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 18),
      wordCount: 5,
      lineCount: 1,
    );
    final library = _FakeScriptLibrary(
      [saved],
      {saved.id: 'This script remains available after tab changes.'},
    );
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(scriptLibrary: library, showBannerAd: false)),
    );

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    expect(find.text('My Scripts'), findsOneWidget);
    expect(find.text('Saved across tabs'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('home-title')), findsOneWidget);

    await tester.tap(find.text('Info'));
    await pumpUi(tester);
    expect(find.text('App Info'), findsOneWidget);

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    expect(find.text('My Scripts'), findsOneWidget);
    expect(find.text('Saved across tabs'), findsOneWidget);
    expect(
      find.byKey(ValueKey('script-play-${saved.id}')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Script Book shows its empty state and input actions',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: _FakeScriptLibrary(),
          showBannerAd: false,
        ),
      ),
    );

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);

    expect(find.text('No saved scripts yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-paste')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-type')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-import')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Script Book reports a saved-list load error without crashing',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: _FailingScriptLibrary(),
          showBannerAd: false,
        ),
      ),
    );

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);

    expect(
      find.text('Saved scripts could not be loaded from this device.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('script-book-paste')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-type')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-import')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Script Book rejects an empty TXT file', (tester) async {
    final library = _FakeScriptLibrary();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: library,
          showBannerAd: false,
          pickTextFile: () async => FilePickerResult([
            PlatformFile(
              name: 'empty.txt',
              size: 0,
              bytes: Uint8List(0),
            ),
          ]),
        ),
      ),
    );

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    await tester.tap(find.byKey(const ValueKey('script-book-import')));
    await pumpUi(tester);

    expect(await library.listScripts(), isEmpty);
    expect(find.text('The selected text file is empty.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Script Book saves, edits and deletes local scripts', (tester) async {
    final library = _FakeScriptLibrary();
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(scriptLibrary: library, showBannerAd: false)),
    );

    await tester.tap(find.text('Script Book'));
    // Home contains persistent decorative animations; pump the tab transition
    // and allow the asynchronous local file refresh to complete without
    // waiting for every unrelated animation to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('My Scripts'), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-paste')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-type')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-book-import')), findsOneWidget);
    expect(find.text('PDF files are not allowed. Use .txt only.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('script-book-paste')));
    await pumpUi(tester);
    final saveButton = find.byKey(const ValueKey('script-editor-save'));
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(0), 'Morning News');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Good morning team.\nToday we discuss progress.',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
    await tester.tap(saveButton);
    await pumpUi(tester);

    final saved = (await library.listScripts()).single;
    expect(saved.title, 'Morning News');
    expect(saved.wordCount, 7);
    expect(saved.lineCount, 2);
    expect(find.text('Morning News'), findsOneWidget);
    expect(find.text('7 words · 2 lines'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit Morning News'));
    await pumpUi(tester);
    await tester.enterText(find.byType(TextField).at(0), 'Updated News');
    await tester.enterText(
      find.byType(TextField).at(1),
      'A revised script is ready.',
    );
    await tester.tap(find.byKey(const ValueKey('script-editor-save')));
    await pumpUi(tester);

    expect((await library.listScripts()).single.title, 'Updated News');
    expect(find.text('Updated News'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Updated News'));
    await pumpUi(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpUi(tester);

    expect(await library.listScripts(), isEmpty);
    expect(find.text('Updated News'), findsNothing);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Script Book Type Script saves typed text', (tester) async {
    final library = _FakeScriptLibrary();
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(scriptLibrary: library, showBannerAd: false)),
    );

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    await tester.tap(find.byKey(const ValueKey('script-book-type')));
    await pumpUi(tester);

    await tester.enterText(find.byType(TextField).at(0), 'Typed Draft');
    await tester.enterText(
      find.byType(TextField).at(1),
      'This was typed into Script Book.',
    );
    await tester.pump();
    final saveButton = find.byKey(const ValueKey('script-editor-save'));
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await pumpUi(tester);

    final saved = (await library.listScripts()).single;
    expect(saved.title, 'Typed Draft');
    expect(
      await library.loadScript(saved.id),
      'This was typed into Script Book.',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Info tab displays installed app version and build number',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );
    await tester.tap(find.text('Info'));
    await pumpUi(tester);

    expect(find.text('Version 9.8.7 • Build 42'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Info tab opens the guide and FAQ content', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen(showBannerAd: false)));
    await tester.tap(find.text('Info'));
    await pumpUi(tester);

    expect(find.byKey(const ValueKey('info-whats-new')), findsOneWidget);
    expect(find.text("What's New"), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('info-user-guide')),
      260,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('home-info-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('info-user-guide')));
    await pumpUi(tester);
    expect(find.text('User Guide'), findsOneWidget);
    expect(find.textContaining('PDF files are not supported for script import'),
        findsOneWidget);
    await tester.tap(find.text('Close'));
    await pumpDialogExit(tester);
    expect(find.text('User Guide'), findsNothing);

    final faqAction = find.byKey(const ValueKey('info-faq'));
    await tester.ensureVisible(faqAction);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('info-faq')));
    await pumpUi(tester);
    expect(find.text('Frequently Asked Questions'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await pumpDialogExit(tester);
    expect(find.text('Frequently Asked Questions'), findsNothing);
    expect(tester.takeException(), isNull);
  });


  testWidgets('legacy last script migrates once and stays deleted from Script Book',
      (tester) async {
    final storage = LocalAppStorage();
    await storage.saveLastScript(
      'Legacy one-time script migration text.',
    );
    final library = _FakeScriptLibrary();

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(scriptLibrary: library, showBannerAd: false)),
    );
    await tester.tap(find.text('Script Book'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final migrated = (await library.listScripts()).single;
    expect(migrated.title, 'Legacy one-time script migration text.');
    expect(
      await library.loadScript(migrated.id),
      'Legacy one-time script migration text.',
    );
    expect(await storage.loadLastScript(), isNull);

    await tester.tap(find.byTooltip('Delete Legacy one-time script migration text.'));
    await pumpUi(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(await library.listScripts(), isEmpty);
    expect(await storage.loadLastScript(), isNull);
    expect(tester.takeException(), isNull);
  });


  testWidgets('connected HID key events route into the shared reader session',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );
    await pumpUi(tester);

    final shared = ReaderSessionController.shared;
    final initialRevision = shared.remoteCommandRevision;

    // A paired keyboard/remote is ignored until Connect is enabled.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(shared.remoteCommandRevision, initialRevision);

    await tester.tap(find.byKey(const ValueKey('home-settings-control')));
    await pumpUi(tester);
    await tester.tap(find.byKey(const ValueKey('remote-control-connect')));
    await pumpUi(tester);
    expect(find.text('Listening'), findsOneWidget);

    const expected = <(LogicalKeyboardKey, ReaderRemoteCommand)>[
      (LogicalKeyboardKey.mediaPlayPause, ReaderRemoteCommand.togglePlayback),
      (LogicalKeyboardKey.space, ReaderRemoteCommand.togglePlayback),
      (LogicalKeyboardKey.mediaPlay, ReaderRemoteCommand.play),
      (LogicalKeyboardKey.mediaPause, ReaderRemoteCommand.pause),
      (LogicalKeyboardKey.arrowUp, ReaderRemoteCommand.scrollUp),
      (LogicalKeyboardKey.pageUp, ReaderRemoteCommand.scrollUp),
      (LogicalKeyboardKey.arrowDown, ReaderRemoteCommand.scrollDown),
      (LogicalKeyboardKey.pageDown, ReaderRemoteCommand.scrollDown),
    ];
    for (final (key, command) in expected) {
      await tester.sendKeyEvent(key);
      expect(shared.lastRemoteCommand, command);
    }

    expect(shared.remoteCommandRevision, initialRevision + expected.length);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });


  testWidgets('Info feedback enables copy after text entry', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );
    await tester.tap(find.text('Info'));
    await pumpUi(tester);

    final feedbackAction = find.byKey(const ValueKey('info-contact-support'));
    await tester.scrollUntilVisible(
      feedbackAction,
      260,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('home-info-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(feedbackAction);
    await pumpUi(tester);

    final copyButton =
        find.widgetWithText(FilledButton, 'Copy Feedback');
    expect(tester.widget<FilledButton>(copyButton).onPressed, isNull);

    await tester.enterText(
      find.byType(TextField),
      'The camera screen needs a clearer recording status.',
    );
    await tester.pump();

    expect(tester.widget<FilledButton>(copyButton).onPressed, isNotNull);
    await tester.tap(copyButton);
    await pumpUi(tester);
    expect(find.text('Feedback copied to clipboard.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Close'));
    await pumpDialogExit(tester);
  });


  testWidgets('Script Book imports UTF-8 TXT and calculates its counts',
      (tester) async {
    final library = _FakeScriptLibrary();
    final picked = FilePickerResult([
      PlatformFile(
        name: 'Morning News.txt',
        size: 19,
        bytes: Uint8List.fromList(utf8.encode('Morning news is ready.')),
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: library,
          showBannerAd: false,
          pickTextFile: () async => picked,
        ),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    await tester.tap(find.byKey(const ValueKey('script-book-import')));
    await pumpUi(tester);

    final scripts = await library.listScripts();
    expect(scripts.single.title, 'Morning News');
    expect(scripts.single.wordCount, 4);
    expect(scripts.single.lineCount, 1);
    expect(await library.loadScript(scripts.single.id), 'Morning news is ready.');
    expect(find.text('4 words · 1 line'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script Book rejects a picked non-TXT file', (tester) async {
    final library = _FakeScriptLibrary();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: library,
          showBannerAd: false,
          pickTextFile: () async => FilePickerResult([
            PlatformFile(
              name: 'Brief.pdf',
              size: 4,
              bytes: Uint8List.fromList([1, 2, 3, 4]),
            ),
          ]),
        ),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);
    await tester.tap(find.byKey(const ValueKey('script-book-import')));
    await pumpUi(tester);

    expect(await library.listScripts(), isEmpty);
    expect(find.text('Only .txt files can be imported.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });



  testWidgets('Home cards and navigation fit compact phone widths', (tester) async {
    const sizes = <Size>[
      Size(320, 720),
      Size(360, 800),
      Size(393, 852),
    ];
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in sizes) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(home: HomeScreen(showBannerAd: false)),
      );
      await tester.pump();

      for (final key in const [
        ValueKey('home-card-simple'),
        ValueKey('home-card-camera'),
        ValueKey('home-card-audio'),
        ValueKey('home-card-library'),
        ValueKey('home-bottom-navigation'),
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$key at $size');
        expect(rect.right, lessThanOrEqualTo(size.width), reason: '$key at $size');
      }
      expect(tester.takeException(), isNull, reason: 'layout at $size');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

}
