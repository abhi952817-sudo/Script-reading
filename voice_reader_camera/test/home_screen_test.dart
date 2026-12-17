import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

Future<T> _withStageTimeout<T>(String stage, Future<T> action) async {
  print('[ScriptBookPlay] $stage:start');
  try {
    final result = await action.timeout(const Duration(seconds: 20));
    print('[ScriptBookPlay] $stage:done');
    return result;
  } catch (error) {
    print('[ScriptBookPlay] $stage:error=$error');
    rethrow;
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

  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ak_home_script_book_test_',
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  testWidgets('Script Book Play loads its saved text and opens the mode chooser',
      (tester) async {
    const scriptText =
        'This saved script must remain available in both reading modes.\n'
        'The second line is part of the same script.';
    final library = ScriptLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
      timestampProvider: () => 246810,
    );
    final saved = await _withStageTimeout('save script', library.saveScript(scriptText, title: 'Shared Script'));

    await _withStageTimeout('clear shared session', ReaderSessionController.shared.clearScript());
    await _withStageTimeout('mount Home', tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(scriptLibrary: library, showBannerAd: false),
      ),
    ));
    await _withStageTimeout('tap Script Book', tester.tap(find.text('Script Book')));
    await _withStageTimeout('pump Script Book route', tester.pump());
    await _withStageTimeout('settle Script Book frame', tester.pump(const Duration(milliseconds: 350)));

    await _withStageTimeout('tap saved script Play', tester.tap(find.byKey(ValueKey('script-play-${saved.id}'))));
    await _withStageTimeout('pump Play route', tester.pump());
    await _withStageTimeout('settle mode chooser frame', tester.pump(const Duration(milliseconds: 350)));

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
    await _withStageTimeout('pop chooser', Future.sync(() => Navigator.of(tester.element(find.byType(ReadingModesScreen))).pop()));
    await _withStageTimeout('pump chooser pop', tester.pump());
    await _withStageTimeout('settle chooser pop', tester.pump(const Duration(milliseconds: 350)));
    await _withStageTimeout('dispose Home', tester.pumpWidget(const SizedBox.shrink()));
    await _withStageTimeout('pump test disposal', tester.pump());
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
      await tester.tap(card);
      await tester.pump();
      final route = observer.lastPushed;
      expect(route, isA<MaterialPageRoute<void>>());
      final homeContext = tester.element(find.byType(HomeScreen));
      final destination = (route! as MaterialPageRoute<void>).builder(homeContext);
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
  testWidgets('Script Book saves, edits and deletes local scripts', (tester) async {
    final library = ScriptLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
      timestampProvider: () => 123456,
    );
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
    await tester.enterText(find.byType(TextField).at(0), 'Morning News');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Good morning team.\nToday we discuss progress.',
    );
    await tester.tap(find.byKey(const ValueKey('script-editor-save')));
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
    final library = ScriptLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
      timestampProvider: () => 654321,
    );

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


}
