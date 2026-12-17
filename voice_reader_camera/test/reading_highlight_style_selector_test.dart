import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/reading_highlight_style_selector.dart';
import 'package:voice_reader_camera/ui/widgets/scrolling_script_view.dart';

void main() {
  testWidgets('reading highlight selector switches between line and word styles',
      (tester) async {
    var selectedStyle = ScrollingHighlightStyle.wordHighlight;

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
    expect(selectedStyle, ScrollingHighlightStyle.wordHighlight);

    await tester.tap(find.text('Style 1 · Line'));
    await tester.pump();
    expect(selectedStyle, ScrollingHighlightStyle.fadeLine);

    await tester.tap(find.text('Style 2 · Word'));
    await tester.pump();
    expect(selectedStyle, ScrollingHighlightStyle.wordHighlight);
    expect(tester.takeException(), isNull);
  });
}
