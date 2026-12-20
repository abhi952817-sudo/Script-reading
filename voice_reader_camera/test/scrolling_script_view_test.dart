import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/ui/widgets/scrolling_script_view.dart';

void main() {
  final sampleTokens = <ScriptToken>[
    const ScriptToken(index: 0, rawText: 'पहला', normalized: 'पहला'),
    const ScriptToken(index: 1, rawText: 'पैराग्राफ', normalized: 'पैराग्राफ'),
    const ScriptToken(index: 2, rawText: 'यहाँ', normalized: 'यहाँ', lineBreaksBefore: 1),
    const ScriptToken(index: 3, rawText: 'आगे', normalized: 'आगे'),
    const ScriptToken(index: 4, rawText: 'दूसरा', normalized: 'दूसरा', lineBreaksBefore: 2),
    const ScriptToken(index: 5, rawText: 'पैराग्राफ', normalized: 'पैराग्राफ'),
    const ScriptToken(index: 6, rawText: 'English', normalized: 'english'),
    const ScriptToken(index: 7, rawText: 'words', normalized: 'words'),
  ];

  Widget buildHarness({
    List<ScriptToken>? tokens,
    required double fontSize,
    required double systemScale,
    required FocusContentMode mode,
    required double width,
    double viewportHeight = 600,
    int focusWordCount = 3,
    int focusLineCount = 1,
    double lineHeight = 1.6,
    double focusAnchorPosition = 0.5,
    bool focusAnchorAuto = true,
    double topSafeInset = 0,
    double bottomSafeInset = 0,
    int currentIndex = 3,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, viewportHeight + 160),
          textScaler: TextScaler.linear(systemScale),
          padding: EdgeInsets.only(top: topSafeInset, bottom: bottomSafeInset),
        ),
        child: Scaffold(
          body: SizedBox(
            width: width,
            height: viewportHeight,
            child: ScrollingScriptView(
              tokens: tokens ?? sampleTokens,
              currentIndex: currentIndex,
              settings: ReaderSettings(
                fontSize: fontSize,
                lineHeight: lineHeight,
                focusLineMode: true,
                focusContentMode: mode,
                focusWordCount: focusWordCount,
                focusLineCount: focusLineCount,
                focusAnchorPosition: focusAnchorPosition,
                focusAnchorAuto: focusAnchorAuto,
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final mode in FocusContentMode.values) {
    testWidgets('renders $mode at small and large font/system scales', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 16,
          systemScale: 1,
          mode: mode,
          width: 320,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        buildHarness(
          fontSize: 42,
          systemScale: 1.8,
          mode: mode,
          width: 360,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Stress a narrow viewport with large accessibility text scaling.
      await tester.pumpWidget(
        buildHarness(
          fontSize: 42,
          systemScale: 2,
          mode: mode,
          width: 240,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('updates layout when Android system text scaling changes', (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 2,
        mode: FocusContentMode.automatic,
        width: 360,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
  testWidgets('fixed highlight remains one line despite a legacy three-line preference',
      (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        currentIndex: 0,
        focusLineCount: 3,
      ),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(Viewport).first);
    final lineCenter = tester.getCenter(find.text('पहला')).dy;
    final expectedCenter = viewport.top + viewport.height * 0.5;
    expect((lineCenter - expectedCenter).abs(), lessThan(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('paragraph gap keeps the next paragraph line in the fixed focus lane',
      (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        currentIndex: 4,
        focusWordCount: 1,
        focusLineCount: 3,
      ),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(Viewport).first);
    final lineCenter = tester.getCenter(find.text('दूसरा')).dy;
    final expectedCenter = viewport.top + viewport.height * 0.5;
    expect((lineCenter - expectedCenter).abs(), lessThan(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fixed focus word style colors only the current word without changing line typography', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 760),
            textScaler: TextScaler.linear(1),
          ),
          child: Scaffold(
            body: SizedBox(
              width: 360,
              height: 620,
              child: ScrollingScriptView(
                tokens: sampleTokens,
                currentIndex: 2,
                settings: const ReaderSettings(
                  fontSize: 24,
                  focusLineMode: true,
                  focusWordCount: 3,
                  highlightStyle: ScrollingHighlightStyle.wordHighlight,
                  fontWeight: ReaderFontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final activeStyleFinder = find.ancestor(
      of: find.text('यहाँ'),
      matching: find.byType(AnimatedDefaultTextStyle),
    );
    final groupedStyleFinder = find.ancestor(
      of: find.text('आगे'),
      matching: find.byType(AnimatedDefaultTextStyle),
    );
    final activeStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      activeStyleFinder,
    );
    final groupedStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      groupedStyleFinder,
    );
    expect(
      activeStyles.any((style) => style.style.color == Colors.lightBlueAccent),
      isTrue,
      reason: 'the active word must receive the text-only highlight color',
    );
    expect(
      groupedStyles.any((style) => style.style.color == Colors.white),
      isTrue,
      reason: 'non-current words keep the normal text color',
    );
    expect(
      activeStyles.any((active) => groupedStyles.any((other) =>
        active.style.fontSize == other.style.fontSize &&
        active.style.fontWeight == other.style.fontWeight)),
      isTrue,
      reason: 'every word uses the same font size and weight',
    );
    expect(
      activeStyles.any((style) => style.style.fontWeight == FontWeight.w700),
      isTrue,
    );
    expect(
      tester.widgetList<Container>(find.byType(Container)).where((container) => container.decoration != null),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera reading uses Style 1 blue text across the active visual line',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 620,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 2,
              settings: const ReaderSettings(
                fontSize: 24,
                focusLineMode: true,
                focusWordCount: 3,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final activeStyle = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('यहाँ'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      activeStyle.any((style) => style.style.color == Colors.lightBlueAccent),
      isTrue,
    );
    final secondLineWordStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('आगे'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      secondLineWordStyles.any((style) => style.style.color == Colors.lightBlueAccent),
      isTrue,
      reason: 'Style 1 highlights every word on the active visual line',
    );
    expect(
      find.ancestor(
        of: find.text('यहाँ'),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).color ==
                  const Color(0xFFE8BD4F),
        ),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus word count remains independent from font size and auto-scroll speed', (tester) async {
    const settings = ReaderSettings(
      fontSize: 32,
      autoScrollSpeed: 55,
      focusLineMode: true,
      focusWordCount: 8,
    );
    final changed = settings.copyWith(fontSize: 40);
    expect(changed.focusWordCount, 8);
    expect(changed.autoScrollSpeed, 55);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScrollingScriptView(
            tokens: sampleTokens,
            currentIndex: 0,
            settings: changed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });


  test('fixed-focus reading lane defaults to automatic visual centering', () {
    expect(const ReaderSettings().focusAnchorAuto, isTrue);
    expect(const ReaderSettings().focusAnchorPosition, 0.5);
    expect(
      const ReaderSettings(focusAnchorPosition: double.nan)
          .sanitized()
          .focusAnchorPosition,
      0.5,
    );
  });

  testWidgets('fixed focus mode respects reduced-motion accessibility', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 760),
            textScaler: TextScaler.linear(1),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SizedBox(
              width: 360,
              height: 620,
              child: ScrollingScriptView(
                tokens: sampleTokens,
                currentIndex: 3,
                settings: const ReaderSettings(
                  focusLineMode: true,
                  focusWordCount: 3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('यहाँ'), findsOneWidget);
  });


  test('custom reading lane positions are preserved and unsafe values are bounded', () {
    final upper = const ReaderSettings(focusAnchorPosition: 0.2).sanitized();
    final lower = const ReaderSettings(focusAnchorPosition: 0.75).sanitized();
    final tooHigh = const ReaderSettings(focusAnchorPosition: 1.0).sanitized();
    final tooLow = const ReaderSettings(focusAnchorPosition: 0.0).sanitized();

    expect(upper.focusAnchorPosition, 0.2);
    expect(lower.focusAnchorPosition, 0.75);
    expect(tooHigh.focusAnchorPosition, 0.8);
    expect(tooLow.focusAnchorPosition, 0.15);
  });



  test('focus line count is independent and bounded to one through three lines', () {
    final oneLine = const ReaderSettings(focusLineCount: 1).sanitized();
    final twoLines = const ReaderSettings(focusLineCount: 2).sanitized();
    final threeLines = const ReaderSettings(focusLineCount: 3).sanitized();
    final bounded = const ReaderSettings(focusLineCount: 5).sanitized();

    expect(oneLine.focusLineCount, 1);
    expect(twoLines.focusLineCount, 2);
    expect(threeLines.focusLineCount, 3);
    expect(bounded.focusLineCount, 3);
    expect(twoLines.focusWordCount, 3);
  });

  testWidgets('one, two and three line highlight settings remain usable on narrow scaled screens',
      (tester) async {
    for (final lineCount in [1, 2, 3]) {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 42,
          systemScale: 2,
          mode: FocusContentMode.automatic,
          width: 240,
          viewportHeight: 420,
          focusWordCount: 10,
          focusLineCount: lineCount,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'focusLineCount=$lineCount');
    }
  });

  testWidgets('re-anchors the active focus block when viewport height changes', (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 600,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 420,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('आगे'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('supports every focus word count on a narrow high-scale screen', (tester) async {
    for (var wordCount = 1; wordCount <= 10; wordCount++) {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 42,
          systemScale: 2,
          mode: FocusContentMode.automatic,
          width: 240,
          viewportHeight: 420,
          focusWordCount: wordCount,
          focusAnchorPosition: 0.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'focusWordCount=$wordCount');
    }
  });


  testWidgets('recalculates the automatic lane when system safe-area insets change', (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 600,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 600,
        topSafeInset: 36,
        bottomSafeInset: 18,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('आगे'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps one-word and two-word scripts reachable at both edges', (tester) async {
    const shortScripts = <List<ScriptToken>>[
      [ScriptToken(index: 0, rawText: 'एक', normalized: 'एक')],
      [
        ScriptToken(index: 0, rawText: 'पहला', normalized: 'पहला'),
        ScriptToken(index: 1, rawText: 'आखिरी', normalized: 'आखिरी'),
      ],
    ];

    for (final tokens in shortScripts) {
      for (final index in {0, tokens.length - 1}) {
        await tester.pumpWidget(
          buildHarness(
            tokens: tokens,
            fontSize: 24,
            systemScale: 1,
            mode: FocusContentMode.automatic,
            width: 360,
            viewportHeight: 600,
            focusWordCount: 1,
            currentIndex: index,
          ),
        );
        await tester.pumpAndSettle();

        final activeWord = tokens[index].rawText;
        final viewport = tester.getRect(find.byType(Viewport).first);
        final wordCenter = tester.getCenter(find.text(activeWord)).dy;
        final expectedCenter = viewport.top + viewport.height * 0.5;
        expect((wordCenter - expectedCenter).abs(), lessThan(30),
            reason: 'tokenCount=${tokens.length}, index=$index');
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('anchors first and last words at manual upper and lower lanes', (tester) async {
    Future<void> verifyAnchor({
      required int currentIndex,
      required String word,
      required double anchor,
    }) async {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 24,
          systemScale: 1,
          mode: FocusContentMode.automatic,
          width: 360,
          viewportHeight: 600,
          focusWordCount: 1,
          currentIndex: currentIndex,
          focusAnchorAuto: false,
          focusAnchorPosition: anchor,
        ),
      );
      await tester.pumpAndSettle();

      final viewport = tester.getRect(find.byType(Viewport).first);
      final wordCenter = tester.getCenter(find.text(word)).dy;
      final expectedY = viewport.top + viewport.height * anchor;
      // The word sits inside a padded focus block, so allow its vertical
      // text box to differ slightly from the block's alignment anchor.
      expect((wordCenter - expectedY).abs(), lessThan(30),
          reason: 'word=$word anchor=$anchor');
      expect(tester.takeException(), isNull);
    }

    await verifyAnchor(currentIndex: 0, word: 'पहला', anchor: 0.25);
    await verifyAnchor(currentIndex: 7, word: 'words', anchor: 0.75);
  });



  testWidgets('keeps the active word at the fixed focus lane while reading advances',
      (tester) async {
    for (final index in [0, 3, 7]) {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 24,
          systemScale: 1,
          mode: FocusContentMode.automatic,
          width: 360,
          viewportHeight: 600,
          focusWordCount: 1,
          focusLineCount: 1,
          currentIndex: index,
        ),
      );
      await tester.pumpAndSettle();

      final activeWord = sampleTokens[index].rawText;
      final viewport = tester.getRect(find.byType(Viewport).first);
      final wordCenter = tester.getCenter(find.text(activeWord)).dy;
      final expectedCenter = viewport.top + viewport.height * 0.5;
      expect(
        (wordCenter - expectedCenter).abs(),
        lessThan(30),
        reason: 'active word $activeWord at index $index must stay in the fixed focus lane',
      );
      expect(tester.takeException(), isNull);
    }
  });


  testWidgets('re-anchors the active focus block when line spacing changes', (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        lineHeight: 1.1,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 600,
        focusWordCount: 1,
        currentIndex: 3,
      ),
    );
    await tester.pumpAndSettle();

    final viewport = tester.getRect(find.byType(Viewport).first);
    final firstCenter = tester.getCenter(find.text('आगे')).dy;
    final expectedCenter = viewport.top + viewport.height * 0.5;
    expect((firstCenter - expectedCenter).abs(), lessThan(30));

    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        lineHeight: 2.2,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
        viewportHeight: 600,
        focusWordCount: 1,
        currentIndex: 3,
      ),
    );
    await tester.pumpAndSettle();

    final updatedViewport = tester.getRect(find.byType(Viewport).first);
    final updatedCenter = tester.getCenter(find.text('आगे')).dy;
    final updatedExpectedCenter =
        updatedViewport.top + updatedViewport.height * 0.5;
    expect((updatedCenter - updatedExpectedCenter).abs(), lessThan(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading fade-line style emphasizes only the active line',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 620,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 0,
              settings: const ReaderSettings(
                fontSize: 24,
                focusLineMode: true,
                focusLineCount: 1,
                highlightStyle: ScrollingHighlightStyle.fadeLine,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final activeLineWords = tester.widgetList<AnimatedDefaultTextStyle>(
      find.descendant(
        of: find.byType(ScrollingScriptView),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      activeLineWords.any((style) => style.style.color == Colors.lightBlueAccent),
      isTrue,
      reason: 'the active visual line uses blue text without a colored lane',
    );
    expect(
      tester.widgetList<Container>(find.byType(Container)).where(
        (container) =>
            container.decoration is BoxDecoration &&
            ((container.decoration! as BoxDecoration).color ==
                    const Color(0x24D5A94F) ||
                (container.decoration! as BoxDecoration).border != null),
      ),
      isEmpty,
      reason: 'line highlight must not draw a gold background or border',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Style 1 progressively shrinks earlier visual lines',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 620,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 4,
              settings: const ReaderSettings(
                fontSize: 24,
                focusLineMode: true,
                focusLineCount: 1,
                highlightStyle: ScrollingHighlightStyle.fadeLine,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double fontSizeFor(String word) {
      final styles = tester.widgetList<AnimatedDefaultTextStyle>(
        find.ancestor(
          of: find.text(word),
          matching: find.byType(AnimatedDefaultTextStyle),
        ),
      );
      return styles.first.style.fontSize!;
    }

    final oldestLine = fontSizeFor('पहला');
    final mostRecentLine = fontSizeFor('यहाँ');
    final activeLine = fontSizeFor('दूसरा');
    expect(oldestLine, lessThan(mostRecentLine));
    expect(mostRecentLine, lessThan(activeLine));
    expect(activeLine, 24);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading word style highlights the active word only',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 620,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 2,
              settings: const ReaderSettings(
                fontSize: 24,
                focusLineMode: true,
                focusLineCount: 1,
                highlightStyle: ScrollingHighlightStyle.wordHighlight,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final activeWordStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('यहाँ'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    final inactiveWordStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('आगे'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      activeWordStyles.any((style) => style.style.color == Colors.lightBlueAccent),
      isTrue,
    );
    expect(
      inactiveWordStyles.any((style) => style.style.color == Colors.white),
      isTrue,
    );
    final previousLineStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('पहला'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      previousLineStyles.every((style) => style.style.fontSize == 24),
      isTrue,
      reason: 'Style 2 keeps previously read text at the same font size; '
          'actual font sizes=${previousLineStyles.map((style) => style.style.fontSize).toList()}, '
          'configured size=${tester.widget<ScrollingScriptView>(find.byType(ScrollingScriptView)).settings.fontSize}, '
          'configured style=${tester.widget<ScrollingScriptView>(find.byType(ScrollingScriptView)).settings.highlightStyle}, '
          'matching text nodes=${find.text('पहला').evaluate().length}',
    );
    expect(
      [...activeWordStyles, ...inactiveWordStyles, ...previousLineStyles]
          .every((style) => style.style.height == 1.6),
      isTrue,
      reason: 'Style 2 keeps line height identical across all text',
    );
    expect(
      tester.widgetList<Container>(find.byType(Container)).where(
        (container) =>
            container.decoration is BoxDecoration &&
            (container.decoration! as BoxDecoration).color ==
                const Color(0x66D7A83E),
      ),
      isEmpty,
      reason: 'word highlight must not use a colored pill or background',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('re-anchors the active line when cursor advances within a multi-line focus block',
      (tester) async {
    Widget harness(int index) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 360,
          height: 600,
          child: ScrollingScriptView(
            tokens: sampleTokens,
            currentIndex: index,
            settings: const ReaderSettings(
              fontSize: 24,
              focusLineMode: true,
              focusWordCount: 1,
              focusLineCount: 3,
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(harness(0));
    await tester.pumpAndSettle();
    final viewport = tester.getRect(find.byType(Viewport).first);

    await tester.pumpWidget(harness(1));
    await tester.pumpAndSettle();
    final activeLine = tester.getCenter(find.text('पैराग्राफ').first).dy;
    final expected = viewport.top + viewport.height * 0.5;
    expect((activeLine - expected).abs(), lessThan(30));
    expect(tester.takeException(), isNull);
  });


  testWidgets('fade-line style colors every word on the active visual line blue',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 620,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 2,
              settings: const ReaderSettings(
                fontSize: 24,
                focusLineMode: true,
                focusLineCount: 1,
                highlightStyle: ScrollingHighlightStyle.fadeLine,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final word in ['यहाँ', 'आगे']) {
      final styles = tester.widgetList<AnimatedDefaultTextStyle>(
        find.ancestor(
          of: find.text(word),
          matching: find.byType(AnimatedDefaultTextStyle),
        ),
      );
      expect(
        styles.any((style) => style.style.color == Colors.lightBlueAccent),
        isTrue,
        reason: '$word belongs to the active visual line',
      );
    }
    final previousLineStyles = tester.widgetList<AnimatedDefaultTextStyle>(
      find.ancestor(
        of: find.text('पहला'),
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    expect(
      previousLineStyles.any((style) => style.style.fontSize! < 24),
      isTrue,
      reason: 'previously read lines progressively shrink',
    );
    expect(tester.takeException(), isNull);
  });

}
