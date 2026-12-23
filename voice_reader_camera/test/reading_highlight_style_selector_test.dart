import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/reading_highlight_style_selector.dart';

void main() {
  testWidgets('reading highlight selector switches between line and word styles',
      (tester) async {
    var selectedStyle = ReaderHighlightStyle.word;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(
              child: ReadingHighlightStyleSelector(
                selectedStyle: selectedStyle,
                onChanged: (style) => setState(() => selectedStyle = style),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Style 1 · Line'), findsOneWidget);
    expect(find.text('Style 2 · Word'), findsOneWidget);
    expect(selectedStyle, ReaderHighlightStyle.word);

    await tester.tap(find.text('Style 1 · Line'));
    await tester.pump();
    expect(selectedStyle, ReaderHighlightStyle.line);

    await tester.tap(find.text('Style 2 · Word'));
    await tester.pump();
    expect(selectedStyle, ReaderHighlightStyle.word);
    expect(tester.takeException(), isNull);
  });


  testWidgets('right swipe selects Line and left swipe selects Word', (tester) async {
    var selectedStyle = ReaderHighlightStyle.word;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(
              child: ReadingHighlightStyleSelector(
                selectedStyle: selectedStyle,
                onChanged: (style) => setState(() => selectedStyle = style),
              ),
            ),
          ),
        ),
      ),
    );

    final selector = find.byKey(
      const ValueKey('camera-highlight-style-selector'),
    );
    await tester.fling(selector, const Offset(140, 0), 1000);
    await tester.pumpAndSettle();
    expect(selectedStyle, ReaderHighlightStyle.line);
    expect(
      tester.widget<SegmentedButton<ReaderHighlightStyle>>(selector).selected,
      {ReaderHighlightStyle.line},
    );

    await tester.fling(selector, const Offset(-140, 0), 1000);
    await tester.pumpAndSettle();
    expect(selectedStyle, ReaderHighlightStyle.word);
    expect(
      tester.widget<SegmentedButton<ReaderHighlightStyle>>(selector).selected,
      {ReaderHighlightStyle.word},
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reading highlight selector fits a narrow phone viewport',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(240, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 640),
            textScaler: TextScaler.linear(1.8),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: ReadingHighlightStyleSelector(
                  selectedStyle: ReaderHighlightStyle.word,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Style 1 · Line'), findsOneWidget);
    expect(find.text('Style 2 · Word'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
