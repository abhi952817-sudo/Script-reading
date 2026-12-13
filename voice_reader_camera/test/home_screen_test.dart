import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/services/script_library_service.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';
import 'package:voice_reader_camera/ui/screens/voice_reading_screen.dart';

Future<void> pumpUi(WidgetTester tester) async {
  // Home has decorative animations that intentionally remain active.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> tapHomeCard(WidgetTester tester, String key) async {
  final card = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(card);
  await tester.pump();
  await tester.tap(card);
}

Future<void> pumpDialogExit(WidgetTester tester) async {
  // Allow the dialog reverse transition and overlay removal to finish before
  // starting a second scroll gesture on the underlying Home Info ListView.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

class _MemoryScriptLibrary extends ScriptLibraryService {
  _MemoryScriptLibrary({this.reportMissingDelete = false});

  final bool reportMissingDelete;
  final Map<String, SavedScript> _scripts = {};
  final Map<String, String> _bodies = {};
  int _sequence = 0;

  @override
  Future<List<SavedScript>> listScripts() async {
    final scripts = _scripts.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(scripts);
  }

  @override
  Future<SavedScript> saveScript(String text, {String? title, String? id}) async {
    if (text.trim().isEmpty) {
      throw ArgumentError.value(text, 'text', 'Script text cannot be empty.');
    }
    final existing = id == null ? null : _scripts[id];
    if (id != null && existing == null) {
      throw ArgumentError.value(id, 'id', 'Saved script does not exist.');
    }
    final sequence = _sequence++;
    final now = DateTime.utc(2026, 12, 13).add(Duration(seconds: sequence));
    final effectiveId = id ?? 'script_test_$sequence';
    final firstLine = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => 'Untitled Script');
    final requestedTitle = title?.trim();
    final effectiveTitle = requestedTitle == null || requestedTitle.isEmpty
        ? (existing?.title ?? firstLine)
        : requestedTitle;
    final saved = SavedScript(
      id: effectiveId,
      title: effectiveTitle,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      wordCount: RegExp(r'\S+').allMatches(text).length,
      lineCount: text
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .length,
    );
    _scripts[effectiveId] = saved;
    _bodies[effectiveId] = text;
    return saved;
  }

  @override
  Future<String> loadScript(String id) async {
    final body = _bodies[id];
    if (body == null) throw StateError('Saved script is unavailable.');
    return body;
  }

  @override
  Future<bool> deleteScript(String id) async {
    final removed = _scripts.remove(id);
    _bodies.remove(id);
    if (removed == null) return false;
    return !reportMissingDelete;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('home renders the PDF page-one content and navigation',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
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
    expect(find.text('Saved Videos'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad-icon')), findsOneWidget);
    expect(find.text('Sponsored Ad'), findsOneWidget);
    expect(find.text('[Ad text goes here]'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-bottom-navigation')), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('banner placement is limited to Home and Script Book tabs',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('script-book-sponsored-ad')), findsNothing);

    final lastHomeCardFinder =
        find.byKey(const ValueKey<String>('home-card-library'));
    await tester.ensureVisible(lastHomeCardFinder);
    await tester.pump();

    final homeBannerRect = tester.getRect(
      find.byKey(const ValueKey<String>('home-sponsored-ad')),
    );
    final homeNavigationRect = tester.getRect(
      find.byKey(const ValueKey<String>('home-bottom-navigation')),
    );
    final lastHomeCardRect = tester.getRect(lastHomeCardFinder);
    expect(homeBannerRect.top, greaterThan(lastHomeCardRect.bottom));
    expect(homeBannerRect.bottom, lessThanOrEqualTo(homeNavigationRect.top));

    await tester.tap(find.text('Script Book'));
    await pumpUi(tester);

    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsNothing);
    expect(find.byKey(const ValueKey<String>('script-book-sponsored-ad')), findsOneWidget);
    final scriptBannerRect = tester.getRect(
      find.byKey(const ValueKey<String>('script-book-sponsored-ad')),
    );
    final scriptNavigationRect = tester.getRect(
      find.byKey(const ValueKey<String>('home-bottom-navigation')),
    );
    expect(scriptBannerRect.bottom, lessThanOrEqualTo(scriptNavigationRect.top));

    await tester.tap(find.text('Info'));
    await pumpUi(tester);

    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsNothing);
    expect(find.byKey(const ValueKey<String>('script-book-sponsored-ad')), findsNothing);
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
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Settings gear opens the Settings screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('home-settings-control')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.text('Settings'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading Home card opens the reading screen directly',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );

    await tapHomeCard(tester, 'home-card-simple');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(SimpleReadingScreen), findsOneWidget);
    expect(find.text('Reading workspace'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SimpleReadingScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Camera Home card opens its configured destination',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          showBannerAd: false,
          cameraScreenBuilder: (_) => const Scaffold(
            body: Text('Camera route test destination'),
          ),
        ),
      ),
    );

    await tapHomeCard(tester, 'home-card-camera');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.text('Camera route test destination'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Camera route test destination'), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only Home card opens Voice Reading directly',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );

    await tapHomeCard(tester, 'home-card-audio');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(VoiceReadingScreen), findsOneWidget);
    expect(find.text('Reading workspace'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(VoiceReadingScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Final Library Home card opens Saved Recordings directly',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );

    await tapHomeCard(tester, 'home-card-library');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(SavedRecordingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SavedRecordingsScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script Book reports a text picker failure without crashing', (tester) async {
    final library = _MemoryScriptLibrary();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: library,
          showBannerAd: false,
          pickTxtFile: () async => throw StateError('picker unavailable'),
        ),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const ValueKey('script-book-import')));
    await pumpUi(tester);

    expect(
      find.text('Could not open the selected text file.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script Book imports a selected TXT file into the local library',
      (tester) async {
    final library = _MemoryScriptLibrary();
    final bytes = Uint8List.fromList(utf8.encode('One two three four.'));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          scriptLibrary: library,
          showBannerAd: false,
          pickTxtFile: () async => FilePickerResult([
            PlatformFile(
              name: 'Imported.txt',
              size: bytes.length,
              bytes: bytes,
            ),
          ]),
        ),
      ),
    );
    await tester.tap(find.text('Script Book'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const ValueKey('script-book-import')));
    await pumpUi(tester);

    expect((await library.listScripts()).single.title, 'Imported');
    expect(find.text('Imported'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script Book saves, edits and deletes local scripts', (tester) async {
    final library = _MemoryScriptLibrary();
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

  testWidgets('Script Book reports when a selected script is already missing',
      (tester) async {
    final library = _MemoryScriptLibrary(reportMissingDelete: true);
    await library.saveScript('Saved body', title: 'Missing Later');

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(scriptLibrary: library, showBannerAd: false)),
    );
    await tester.tap(find.text('Script Book'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byTooltip('Delete Missing Later'));
    await pumpUi(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpUi(tester);

    expect(find.text('This script was already unavailable.'), findsOneWidget);
    expect(await library.listScripts(), isEmpty);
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
    final library = _MemoryScriptLibrary();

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



  testWidgets('selected Home navigation pill matches the PDF gold tint',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(showBannerAd: false)),
    );

    final selectedPill = find.ancestor(
      of: find.text('Home'),
      matching: find.byType(AnimatedContainer),
    ).first;
    final decoration = tester.widget<AnimatedContainer>(selectedPill).decoration
        as BoxDecoration;

    expect(decoration.color, const Color(0xFFF2E6CB).withValues(alpha: 0.92));
    expect(tester.takeException(), isNull);
  });

}
