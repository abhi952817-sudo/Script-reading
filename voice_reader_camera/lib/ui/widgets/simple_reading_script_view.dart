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
              key: ValueKey('simple-reading-${style.name}-selector'),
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
  Offset? _swipeStartPosition;
  bool _swipeTriggered = false;
  List<_ReadingLine> _lines = const [];
  List<GlobalKey> _lineKeys = const [];
  final GlobalKey _activeWordKey = GlobalKey();
  List<ScriptToken>? _cachedTokens;
  double? _cachedWidth;
  double? _cachedFontSize;
  double? _cachedScaledFontSize;
  double? _cachedLineHeight;
  TextDirection? _cachedTextDirection;
  ReaderFontWeight? _cachedFontWeight;

  FontWeight _fontWeight(ReaderFontWeight weight) => switch (weight) {
        ReaderFontWeight.light => FontWeight.w300,
        ReaderFontWeight.normal => FontWeight.w400,
        ReaderFontWeight.medium => FontWeight.w500,
        ReaderFontWeight.bold => FontWeight.w700,
      };

  @override
  void didUpdateWidget(covariant SimpleReadingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tokenChanged = !identical(oldWidget.tokens, widget.tokens);
    final layoutChanged =
        oldWidget.settings.fontSize != widget.settings.fontSize ||
        oldWidget.settings.lineHeight != widget.settings.lineHeight ||
        oldWidget.settings.fontWeight != widget.settings.fontWeight;

    if (tokenChanged || layoutChanged) {
      _cachedTokens = null;
      _lines = const [];
      _lineKeys = const [];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (tokenChanged && _scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.minScrollExtent);
        }
        _revealCurrent();
      });
      return;
    }

    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.highlightStyle != widget.highlightStyle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCurrent();
      });
    }
  }

  void _ensureLines({
    required double maxWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final scaledFontSize = textScaler.scale(widget.settings.fontSize);
    if (identical(_cachedTokens, widget.tokens) &&
        _cachedWidth == maxWidth &&
        _cachedFontSize == widget.settings.fontSize &&
        _cachedScaledFontSize == scaledFontSize &&
        _cachedLineHeight == widget.settings.lineHeight &&
        _cachedTextDirection == textDirection &&
        _cachedFontWeight == widget.settings.fontWeight) {
      return;
    }

    final style = TextStyle(
      fontFamily: 'sans-serif',
      fontSize: widget.settings.fontSize,
      fontWeight: _fontWeight(widget.settings.fontWeight),
    );

    double measure(List<String> words) {
      final painter = TextPainter(
        text: TextSpan(text: words.join(' '), style: style),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width + words.length * 10 + (words.length - 1) * 2;
      painter.dispose();
      return width;
    }

    final lines = <_ReadingLine>[];
    if (widget.tokens.isNotEmpty) {
      var start = 0;
      var blankRowsBefore = 0;
      var words = <String>[widget.tokens.first.rawText];

      for (var i = 1; i < widget.tokens.length; i++) {
        final token = widget.tokens[i];
        if (token.lineBreaksBefore > 0) {
          lines.add(
            _ReadingLine(
              start: start,
              end: i,
              blankRowsBefore: blankRowsBefore,
            ),
          );
          start = i;
          blankRowsBefore = token.lineBreaksBefore - 1;
          words = [token.rawText];
          continue;
        }

        final proposed = [...words, token.rawText];
        if (words.isNotEmpty && measure(proposed) > maxWidth) {
          lines.add(
            _ReadingLine(
              start: start,
              end: i,
              blankRowsBefore: blankRowsBefore,
            ),
          );
          start = i;
          blankRowsBefore = 0;
          words = [token.rawText];
        } else {
          words = proposed;
        }
      }

      lines.add(
        _ReadingLine(
          start: start,
          end: widget.tokens.length,
          blankRowsBefore: blankRowsBefore,
        ),
      );
    }

    _lines = lines;
    _lineKeys = List<GlobalKey>.generate(_lines.length, (_) => GlobalKey());
    _cachedTokens = widget.tokens;
    _cachedWidth = maxWidth;
    _cachedFontSize = widget.settings.fontSize;
    _cachedScaledFontSize = scaledFontSize;
    _cachedLineHeight = widget.settings.lineHeight;
    _cachedTextDirection = textDirection;
    _cachedFontWeight = widget.settings.fontWeight;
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
    final target = widget.highlightStyle ==
            SimpleReadingHighlightStyle.fadeLine
        ? _lineKeys[activeLine].currentContext
        : _activeWordKey.currentContext ?? _lineKeys[activeLine].currentContext;
    if (target == null) return;

    final renderObject = target.findRenderObject();
    final innerScrollable = Scrollable.maybeOf(target);
    if (renderObject == null || innerScrollable == null) return;

    // Reveal only inside this script ListView. Scrollable.ensureVisible()
    // walks every ancestor Scrollable, which would otherwise move the outer
    // screen and hide the editor/style controls while Auto Play advances.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    innerScrollable.position.ensureVisible(
      renderObject,
      alignment: 0.5,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 230),
      curve: Curves.easeOutCubic,
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    _swipeStartPosition = event.localPosition;
    _swipeTriggered = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final start = _swipeStartPosition;
    final callback = widget.onSwipeStyle;
    if (start == null || callback == null || _swipeTriggered) return;

    final delta = event.localPosition - start;
    if (delta.dx.abs() < 56 || delta.dx.abs() < delta.dy.abs() * 1.3) {
      return;
    }

    final nextStyle = delta.dx < 0
        ? SimpleReadingHighlightStyle.wordHighlight
        : SimpleReadingHighlightStyle.fadeLine;
    if (nextStyle != widget.highlightStyle) {
      callback(nextStyle);
      _swipeTriggered = true;
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    _swipeStartPosition = null;
    _swipeTriggered = false;
  }

  Widget _buildWord({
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
      key: activeWord
          ? _activeWordKey
          : ValueKey('simple-reading-word-${token.index}'),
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
            : 1.0,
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
        _ensureLines(
          maxWidth: (constraints.maxWidth - 24)
              .clamp(1.0, double.infinity)
              .toDouble(),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        );
        final edgeSpace = constraints.maxHeight * 0.42;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerEnd,
          onPointerCancel: _handlePointerEnd,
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
