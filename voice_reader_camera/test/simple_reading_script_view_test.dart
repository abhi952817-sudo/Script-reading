import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/ui/widgets/simple_reading_script_view.dart';

const sampleTokens = <ScriptToken>[
  ScriptToken(index: 0, rawText: 'आज', normalized: 'आज'),
  ScriptToken(index: 1, rawText: 'हम', normalized: 'हम'),
  ScriptToken(index: 2, rawText: 'एक', normalized: 'एक'),
  ScriptToken(index: 3, rawText: 'सरल', normalized: 'सरल'),
  ScriptToken(index: 4, rawText: 'कहानी', normalized: 'कहानी'),
  ScriptToken(
    index: 5,
    rawText: 'पढ़ेंगे।',
    normalized: 'पढ़ेंगे',
    lineBreaksBefore: 1,
  ),
  ScriptToken(index: 6, rawText: 'अगली', normalized: 'अगली'),
  ScriptToken(index: 7, rawText: 'पंक्ति', normalized: 'पंक्ति'),
  ScriptToken(index: 8, rawText: 'यहाँ', normalized: 'यहाँ'),
  ScriptToken(
    index: 9,
    rawText: 'है।',
    normalized: 'है',
    lineBreaksBefore: 1,
  ),
  ScriptToken(index: 10, rawText: 'Thank', normalized: 'thank'),
  ScriptToken(index: 11, rawText: 'you.', normalized: 'you'),
];

Widget buildView({
  required SimpleReadingHighlightStyle style,
  int currentIndex = 5,
  List<ScriptToken> tokens = sampleTokens,
  double width = 360,
  double height = 620,
  double textScale = 1,
  ValueChanged<int>? onTapWord,
  ValueChanged<SimpleReadingHighlightStyle>? onSwipeStyle,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, height + 120),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF11141C),
        body: SizedBox(
          width: width,
          height: height,
          child: SimpleReadingScriptView(
            key: const ValueKey('test-simple-reading-viewport'),
            tokens: tokens,
            currentIndex: currentIndex,
            settings: const ReaderSettings(
              fontSize: 24,
              lineHeight: 1.6,
            ),
            highlightStyle: style,
            onTapWord: onTapWord,
            onSwipeStyle: onSwipeStyle,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('Style 1 keeps the active line in a distinct fade focus lane',
      (tester) async {
    await tester.pumpWidget(
      buildView(style: SimpleReadingHighlightStyle.fadeLine),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('simple-reading-active-line')),
        findsOneWidget);
    expect(find.text('धन्यवाद'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-scroll-list')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Style 2 highlights the active word without a full-line band',
      (tester) async {
    await tester.pumpWidget(
      buildView(style: SimpleReadingHighlightStyle.wordHighlight),
    );
    await tester.pumpAndSettle();

    final activeWord =
        find.byKey(const ValueKey('simple-reading-active-word'));
    expect(activeWord, findsOneWidget);
    expect(
      find.descendant(of: activeWord, matching: find.text('पढ़ेंगे।')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('simple-reading-active-line')),
        findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('style switching preserves the current token index and script',
      (tester) async {
    Widget build(SimpleReadingHighlightStyle style) => MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 620,
              child: SimpleReadingScriptView(
                key: const ValueKey('stable-reader'),
                tokens: sampleTokens,
                currentIndex: 5,
                settings: const ReaderSettings(fontSize: 24),
                highlightStyle: style,
              ),
            ),
          ),
        );

    await tester.pumpWidget(build(SimpleReadingHighlightStyle.fadeLine));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      build(SimpleReadingHighlightStyle.wordHighlight),
    );
    await tester.pumpAndSettle();

    final currentView = tester.widget<SimpleReadingScriptView>(
      find.byKey(const ValueKey('stable-reader')),
    );
    expect(currentView.currentIndex, 5);
    final activeWord =
        find.byKey(const ValueKey('simple-reading-active-word'));
    expect(
      find.descendant(of: activeWord, matching: find.text('पढ़ेंगे।')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual word tap reports its exact token index', (tester) async {
    int? tappedIndex;
    await tester.pumpWidget(
      buildView(
        style: SimpleReadingHighlightStyle.wordHighlight,
        currentIndex: 5,
        onTapWord: (index) => tappedIndex = index,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('अगली'));
    expect(tappedIndex, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('horizontal swipe switches from Fade to Word Highlight',
      (tester) async {
    var selected = SimpleReadingHighlightStyle.fadeLine;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MaterialApp(
          home: Scaffold(
            body: SimpleReadingScriptView(
              tokens: sampleTokens,
              currentIndex: 5,
              settings: const ReaderSettings(fontSize: 24),
              highlightStyle: selected,
              onSwipeStyle: (style) => setState(() => selected = style),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('simple-reading-scroll-list')),
      const Offset(-190, 0),
    );
    await tester.pumpAndSettle();

    expect(selected, SimpleReadingHighlightStyle.wordHighlight);
    expect(find.byKey(const ValueKey('simple-reading-active-word')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long scripts stay lazy-rendered on the small-device viewport',
      (tester) async {
    final longTokens = List<ScriptToken>.generate(
      900,
      (index) => ScriptToken(
        index: index,
        rawText: index % 2 == 0 ? 'शब्द' : 'word-$index',
        normalized: index % 2 == 0 ? 'शब्द' : 'word-$index',
        lineBreaksBefore: index > 0 && index % 6 == 0 ? 1 : 0,
      ),
    );

    await tester.pumpWidget(
      buildView(
        style: SimpleReadingHighlightStyle.wordHighlight,
        tokens: longTokens,
        currentIndex: 0,
        width: 320,
        height: 600,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Text).evaluate().length, lessThan(150));
    expect(find.text('word-899'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('both reading styles fit narrow screens and scaled Hindi/English',
      (tester) async {
    for (final style in SimpleReadingHighlightStyle.values) {
      for (final width in [320.0, 360.0, 393.0]) {
        for (final scale in [1.0, 1.5, 2.0]) {
          await tester.pumpWidget(
            buildView(
              style: style,
              currentIndex: 8,
              width: width,
              height: 520,
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$style at width $width and text scale $scale',
          );
        }
      }
    }
  });
}
