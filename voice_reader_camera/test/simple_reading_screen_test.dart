import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';
import 'package:voice_reader_camera/ui/widgets/simple_reading_script_view.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
  });

  Future<void> pumpScreen(WidgetTester tester, {Size size = const Size(393, 845), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: const SimpleReadingScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Simple Reading exposes both reference scrolling styles and local controls',
      (tester) async {
    await pumpScreen(tester);

    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.text('Style 1 · Fade'), findsOneWidget);
    expect(find.text('Style 2 · Word Highlight'), findsOneWidget);
    expect(find.text('Script Editor / स्क्रिप्ट डालें'), findsOneWidget);
    expect(find.text('Open text'), findsOneWidget);
    expect(find.text('Format'), findsOneWidget);
    expect(find.text('Load to Screen'), findsOneWidget);
    expect(find.text('Auto Play'), findsOneWidget);
    expect(find.text('Record Voice'), findsOneWidget);
    expect(
      tester.getSize(
        find.byKey(const ValueKey('simple-reading-fadeLine-selector')),
      ).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(
        find.byKey(const ValueKey('simple-reading-wordHighlight-selector')),
      ).height,
      greaterThanOrEqualTo(48),
    );
    expect(find.byType(SimpleReadingScriptView), findsOneWidget);
    expect(find.text('Camera'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('style selector changes presentation without starting playback',
      (tester) async {
    await pumpScreen(tester);

    await tester.tap(
      find.byKey(const ValueKey('simple-reading-wordHighlight-selector')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Auto Play'), findsOneWidget);
    expect(find.text('Pause'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading settings expose text and pacing options only',
      (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();

    expect(find.text('Simple Reading Settings'), findsOneWidget);
    expect(find.text('Text size'), findsOneWidget);
    expect(find.text('Line spacing'), findsOneWidget);
    expect(find.text('Auto-play after loading'), findsOneWidget);
    expect(find.text('Reading pace profile'), findsOneWidget);
    expect(find.text('Fixed Highlight Scroll'), findsNothing);
    expect(find.text('Voice Matching'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loads local editor text into the two-style reading viewport',
      (tester) async {
    await pumpScreen(tester);

    await tester.enterText(
      find.byKey(const ValueKey('simple-reading-script-editor')),
      'आज हम सरल कहानी पढ़ेंगे।\nअगली पंक्ति यहाँ है।',
    );
    await tester.tap(
      find.byKey(const ValueKey('simple-reading-load')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('आज'), findsOneWidget);
    expect(find.text('पढ़ेंगे।'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('simple-reading-active-line')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching styles while auto-play runs preserves the active cursor',
      (tester) async {
    await pumpScreen(tester);
    await tester.enterText(
      find.byKey(const ValueKey('simple-reading-script-editor')),
      'आज हम एक सरल कहानी पढ़ेंगे। अगली पंक्ति यहाँ है।',
    );
    await tester.tap(find.byKey(const ValueKey('simple-reading-load')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Pause'), findsOneWidget);
    final before = tester.widget<SimpleReadingScriptView>(
      find.byType(SimpleReadingScriptView),
    );
    final cursorBefore = before.currentIndex;

    await tester.tap(
      find.byKey(const ValueKey('simple-reading-wordHighlight-selector')),
    );
    await tester.pump(const Duration(milliseconds: 80));

    final after = tester.widget<SimpleReadingScriptView>(
      find.byType(SimpleReadingScriptView),
    );
    expect(after.currentIndex, cursorBefore);
    expect(after.highlightStyle, SimpleReadingHighlightStyle.wordHighlight);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Auto Play'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('screen keeps controls usable across narrow and scaled layouts',
      (tester) async {
    for (final size in [
      const Size(320, 700),
      const Size(360, 780),
      const Size(393, 845),
    ]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        await pumpScreen(tester, size: size, textScale: scale);
        expect(find.text('Auto Play'), findsOneWidget);
        expect(find.text('Record Voice'), findsOneWidget);
        expect(tester.takeException(), isNull,
            reason: 'screen size $size, text scale $scale');
      }
    }
  });
}
