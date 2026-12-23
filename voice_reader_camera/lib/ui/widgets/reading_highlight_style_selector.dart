import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';

/// Compact shared selector for the two approved teleprompter highlight styles.
class ReadingHighlightStyleSelector extends StatelessWidget {
  const ReadingHighlightStyleSelector({
    super.key,
    required this.selectedStyle,
    required this.onChanged,
  });

  final ReaderHighlightStyle selectedStyle;
  final ValueChanged<ReaderHighlightStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity > 80 && selectedStyle != ReaderHighlightStyle.line) {
          onChanged(ReaderHighlightStyle.line);
        } else if (velocity < -80 &&
            selectedStyle != ReaderHighlightStyle.word) {
          onChanged(ReaderHighlightStyle.word);
        }
      },
      child: SegmentedButton<ReaderHighlightStyle>(
        key: const ValueKey('camera-highlight-style-selector'),
        showSelectedIcon: false,
        segments: const [
          ButtonSegment<ReaderHighlightStyle>(
            value: ReaderHighlightStyle.line,
            label: Text('Style 1 · Line'),
          ),
          ButtonSegment<ReaderHighlightStyle>(
            value: ReaderHighlightStyle.word,
            label: Text('Style 2 · Word'),
          ),
        ],
        selected: {selectedStyle},
        onSelectionChanged: (selection) {
          if (selection.isNotEmpty) onChanged(selection.first);
        },
      ),
    );
  }
}
