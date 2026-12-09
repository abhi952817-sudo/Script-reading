import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import '../../models/script_token.dart';

enum SimpleReadingHighlightStyle {
  fadeLine,
  wordHighlight;

  String get label => switch (this) {
        SimpleReadingHighlightStyle.fadeLine => 'Style 1 · Fade',
        SimpleReadingHighlightStyle.wordHighlight => 'Style 2 · Word Highlight',
      };

  String get semanticsLabel => switch (this) {
        SimpleReadingHighlightStyle.fadeLine =>
          'Style 1, fixed focus line with faded surrounding text',
        SimpleReadingHighlightStyle.wordHighlight =>
          'Style 2, highlight the current word',
      };
}

class SimpleReadingStyleSelector extends StatelessWidget {
  const SimpleReadingStyleSelector({
    super.key,
    required this.selectedStyle,
    required this.onChanged,
  });

  final SimpleReadingHighlightStyle selectedStyle;
  final ValueChanged<SimpleReadingHighlightStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Reading highlight style',
      child: Row(
        children: [
          for (final style in SimpleReadingHighlightStyle.values) ...[
            if (style != SimpleReadingHighlightStyle.fadeLine)
              const SizedBox(width: 8),
            Expanded(
              child: _StyleChoice(
                key: ValueKey('simple-reading-${style.name}-selector'),
                style: style,
                selected: selectedStyle == style,
                onTap: () => onChanged(style),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StyleChoice extends StatelessWidget {
  const _StyleChoice({
    super.key,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final SimpleReadingHighlightStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: style.semanticsLabel,
      child: Tooltip(
        message: style.semanticsLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF4A3B22).withValues(alpha: 0.72)
                    : const Color(0xFF242833).withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? const Color(0xFFE8C36E)
                      : const Color(0xFF48505E),
                  width: selected ? 1.4 : 1,
                ),
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: Color(0x33E8C36E),
                          blurRadius: 9,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : const [],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    style == SimpleReadingHighlightStyle.fadeLine
                        ? Icons.center_focus_strong_rounded
                        : Icons.highlight_rounded,
                    size: 17,
                    color: selected
                        ? const Color(0xFFFFE7B0)
                        : const Color(0xFFB9C0CB),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      style.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected
                            ? const Color(0xFFFFE7B0)
                            : const Color(0xFFD0D5DE),
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SimpleReadingScriptView extends StatefulWidget {
  const SimpleReadingScriptView({
    super.key,
    required this.tokens,
    required this.currentIndex,
    required this.settings,
    required this.highlightStyle,
    this.onTapWord,
    this.onSwipeStyle,
  });

  final List<ScriptToken> tokens;
  final int currentIndex;
  final ReaderSettings settings;
  final SimpleReadingHighlightStyle highlightStyle;
  final ValueChanged<int>? onTapWord;
  final ValueChanged<SimpleReadingHighlightStyle>? onSwipeStyle;

  @override
  State<SimpleReadingScriptView> createState() =>
      _SimpleReadingScriptViewState();
}

class _ReadingLine {
  const _ReadingLine({
    required this.start,
    required this.end,
    this.blankRowsBefore = 0,
  });

  final int start;
  final int end;
  final int blankRowsBefore;
}

class _SimpleReadingScriptViewState extends State<SimpleReadingScriptView> {
  final ScrollController _scrollController = ScrollController();
  List<_ReadingLine> _lines = const [];
  List<GlobalKey> _lineKeys = const [];
  List<GlobalKey> _wordKeys = const [];

  FontWeight _fontWeight(ReaderFontWeight weight) => switch (weight) {
        ReaderFontWeight.light => FontWeight.w300,
        ReaderFontWeight.normal => FontWeight.w400,
        ReaderFontWeight.medium => FontWeight.w500,
        ReaderFontWeight.bold => FontWeight.w700,
      };

  @override
  void initState() {
    super.initState();
    _rebuildLines();
  }

  @override
  void didUpdateWidget(covariant SimpleReadingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tokens, widget.tokens)) {
      _rebuildLines();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.minScrollExtent);
        }
        _revealCurrent();
      });
      return;
    }

    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.highlightStyle != widget.highlightStyle ||
        oldWidget.settings.fontSize != widget.settings.fontSize ||
        oldWidget.settings.lineHeight != widget.settings.lineHeight ||
        oldWidget.settings.fontWeight != widget.settings.fontWeight) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCurrent();
      });
    }
  }

  void _rebuildLines() {
    final lines = <_ReadingLine>[];
    if (widget.tokens.isNotEmpty) {
      var start = 0;
      var blankRows = 0;
      for (var i = 1; i < widget.tokens.length; i++) {
        final breaks = widget.tokens[i].lineBreaksBefore;
        if (breaks > 0) {
          lines.add(
            _ReadingLine(
              start: start,
              end: i,
              blankRowsBefore: blankRows,
            ),
          );
          start = i;
          blankRows = breaks - 1;
        }
      }
      lines.add(
        _ReadingLine(
          start: start,
          end: widget.tokens.length,
          blankRowsBefore: blankRows,
        ),
      );
    }

    _lines = lines;
    _lineKeys = List<GlobalKey>.generate(_lines.length, (_) => GlobalKey());
    _wordKeys =
        List<GlobalKey>.generate(widget.tokens.length, (_) => GlobalKey());
  }

  int _activeLineIndex() {
    if (_lines.isEmpty) return 0;
    final index =
        widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    var low = 0;
    var high = _lines.length - 1;
    var result = 0;
    while (low <= high) {
      final middle = low + ((high - low) ~/ 2);
      if (_lines[middle].start <= index) {
        result = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return result;
  }

  void _revealCurrent() {
    if (!mounted || _lines.isEmpty) return;
    final activeLine = _activeLineIndex();
    final key = widget.highlightStyle == SimpleReadingHighlightStyle.fadeLine
        ? _lineKeys[activeLine]
        : _wordKeys[
            widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt()
          ];
    final target = key.currentContext;
    if (target == null) return;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 230),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleHorizontalSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final callback = widget.onSwipeStyle;
    if (callback == null || velocity.abs() < 260) return;

    if (velocity < 0 &&
        widget.highlightStyle == SimpleReadingHighlightStyle.fadeLine) {
      callback(SimpleReadingHighlightStyle.wordHighlight);
    } else if (velocity > 0 &&
        widget.highlightStyle == SimpleReadingHighlightStyle.wordHighlight) {
      callback(SimpleReadingHighlightStyle.fadeLine);
    }
  }

  Widget _buildWord({
    required int tokenOffset,
    required ScriptToken token,
    required bool activeLine,
  }) {
    final wordHighlight =
        widget.highlightStyle == SimpleReadingHighlightStyle.wordHighlight;
    final activeWord = token.index == widget.currentIndex;
    final lineFade =
        widget.highlightStyle == SimpleReadingHighlightStyle.fadeLine;
    // Fade is applied once at the complete-line level below. Applying a
    // second per-word opacity would make surrounding context nearly vanish.
    final opacity = lineFade ? 1.0 : 0.94;

    return GestureDetector(
      key: _wordKeys[tokenOffset],
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTapWord == null
          ? null
          : () => widget.onTapWord!(token.index),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: opacity,
          child: AnimatedContainer(
            key: wordHighlight && activeWord
                ? const ValueKey('simple-reading-active-word')
                : ValueKey('simple-reading-word-${token.index}'),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            decoration: BoxDecoration(
              color: wordHighlight && activeWord
                  ? const Color(0x66D7A83E)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: wordHighlight && activeWord
                  ? Border.all(
                      color: const Color(0xFFFFD979),
                      width: 1.1,
                    )
                  : null,
              boxShadow: wordHighlight && activeWord
                  ? const [
                      BoxShadow(
                        color: Color(0x33F2C764),
                        blurRadius: 8,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : const [],
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                token.rawText,
                softWrap: true,
                style: TextStyle(
                  fontFamily: 'sans-serif',
                  fontSize: widget.settings.fontSize,
                  height: widget.settings.lineHeight,
                  color: lineFade && activeLine
                      ? const Color(0xFFFFE9B6)
                      : wordHighlight && activeWord
                          ? const Color(0xFFFFE8AE)
                          : const Color(0xFFF4F4F5),
                  fontWeight: activeWord || (lineFade && activeLine)
                      ? FontWeight.w600
                      : _fontWeight(widget.settings.fontWeight),
                  shadows: const [
                    Shadow(color: Color(0xAA000000), blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLine(int lineIndex) {
    final line = _lines[lineIndex];
    final activeLine = lineIndex == _activeLineIndex();
    final lineDistance = (lineIndex - _activeLineIndex()).abs();
    final isFade =
        widget.highlightStyle == SimpleReadingHighlightStyle.fadeLine;

    final words = <Widget>[
      for (var i = line.start; i < line.end; i++)
        _buildWord(
          tokenOffset: i,
          token: widget.tokens[i],
          activeLine: activeLine,
        ),
    ];

    final lineContent = Wrap(
      alignment: WrapAlignment.center,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      runSpacing: 4,
      children: words,
    );

    return Padding(
      key: _lineKeys[lineIndex],
      padding: EdgeInsets.only(
        top: lineIndex == 0
            ? 0
            : 5 +
                line.blankRowsBefore *
                    widget.settings.fontSize *
                    widget.settings.lineHeight,
        bottom: 5,
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 190),
        opacity: isFade
            ? activeLine
                ? 1
                : lineDistance == 1
                    ? 0.42
                    : 0.25
            : 0.94,
        child: AnimatedContainer(
          key: isFade && activeLine
              ? const ValueKey('simple-reading-active-line')
              : ValueKey('simple-reading-line-${lineIndex}'),
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isFade && activeLine ? 8 : 2,
            vertical: isFade && activeLine ? 7 : 2,
          ),
          decoration: BoxDecoration(
            color: isFade && activeLine
                ? const Color(0x24D5A94F)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: isFade && activeLine
                ? Border.symmetric(
                    vertical: BorderSide(
                      color: const Color(0xCCF3D27C),
                      width: 2,
                    ),
                  )
                : null,
            boxShadow: isFade && activeLine
                ? const [
                    BoxShadow(
                      color: Color(0x22F3D27C),
                      blurRadius: 12,
                      spreadRadius: 0.5,
                    ),
                  ]
                : const [],
          ),
          child: lineContent,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tokens.isEmpty) {
      return const Center(
        child: Text(
          'Your script will appear here',
          style: TextStyle(color: Color(0xFF9299A5), fontSize: 16),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final edgeSpace = constraints.maxHeight * 0.42;
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: _handleHorizontalSwipe,
          child: ListView.builder(
            key: const ValueKey('simple-reading-scroll-list'),
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(12, edgeSpace, 12, edgeSpace),
            itemCount: _lines.length,
            itemBuilder: (context, index) => _buildLine(index),
          ),
        );
      },
    );
  }
}
