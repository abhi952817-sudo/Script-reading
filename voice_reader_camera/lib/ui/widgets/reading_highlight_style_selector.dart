import 'package:material_ui/material_ui.dart';

import 'scrolling_script_view.dart';

/// Compact shared selector for the two approved teleprompter highlight styles.
class ReadingHighlightStyleSelector extends StatelessWidget {
  const ReadingHighlightStyleSelector({
    super.key,
    required this.selectedStyle,
    required this.onChanged,
  });

  final ScrollingHighlightStyle selectedStyle;
  final ValueChanged<ScrollingHighlightStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ScrollingHighlightStyle>(
      key: const ValueKey('camera-highlight-style-selector'),
      showSelectedIcon: false,
      segments: const [
        ButtonSegment<ScrollingHighlightStyle>(
          value: ScrollingHighlightStyle.fadeLine,
          label: Text('Style 1 · Line'),
        ),
        ButtonSegment<ScrollingHighlightStyle>(
          value: ScrollingHighlightStyle.wordHighlight,
          label: Text('Style 2 · Word'),
        ),
      ],
      selected: {selectedStyle},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) onChanged(selection.first);
      },
    );
  }
}
