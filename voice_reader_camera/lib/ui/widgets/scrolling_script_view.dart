import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import '../../models/script_token.dart';

class ScrollingScriptView extends StatefulWidget {
  final List<ScriptToken> tokens;
  final int currentIndex;
  final ReaderSettings settings;
  final ValueChanged<int>? onTapWord;

  const ScrollingScriptView({
    super.key,
    required this.tokens,
    required this.currentIndex,
    required this.settings,
    this.onTapWord,
  });

  @override
  State<ScrollingScriptView> createState() => _ScrollingScriptViewState();
}

class _ScrollingScriptViewState extends State<ScrollingScriptView> {
  final ScrollController _scrollController = ScrollController();
  final ScrollController _focusScrollController = ScrollController();
  List<GlobalKey> _wordKeys = const [];
  List<GlobalKey> _lineKeys = const [];
  int? _lastRevealedFocusLine;

  void _ensureWordKeys() {
    if (_wordKeys.length != widget.tokens.length) {
      _wordKeys = List<GlobalKey>.generate(widget.tokens.length, (_) => GlobalKey());
    }
  }

  void _revealCurrentWord() {
    if (widget.settings.focusLineMode || widget.tokens.isEmpty) return;
    _ensureWordKeys();
    final index = widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final targetContext = _wordKeys[index].currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.42,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  List<int> _lineStarts = const [];
  List<int> _lineEnds = const [];
  List<int> _lineBlankRowsBefore = const [];
  List<ScriptToken>? _cachedTokens;
  double? _cachedWidth;
  double? _cachedFontSize;

  void _ensureFocusLines(double maxWidth) {
    if (identical(_cachedTokens, widget.tokens) &&
        _cachedWidth == maxWidth &&
        _cachedFontSize == widget.settings.fontSize) {
      return;
    }

    final starts = <int>[];
    final ends = <int>[];
    final blankRowsBefore = <int>[];
    var start = 0;
    var currentBlankRowsBefore = 0;
    var candidate = <InlineSpan>[];
    final style = TextStyle(
      fontSize: widget.settings.fontSize,
      fontWeight: FontWeight.w700,
    );

    double measure(List<InlineSpan> spans) {
      final painter = TextPainter(
        text: TextSpan(style: style, children: spans),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    for (var i = 0; i < widget.tokens.length; i++) {
      final token = widget.tokens[i];
      final word = token.rawText;

      if (token.lineBreaksBefore > 0 && candidate.isNotEmpty) {
        starts.add(start);
        ends.add(i);
        blankRowsBefore.add(currentBlankRowsBefore);
        start = i;
        currentBlankRowsBefore = token.lineBreaksBefore - 1;
        candidate = [TextSpan(text: word)];
        continue;
      }

      final span = TextSpan(text: candidate.isEmpty ? word : ' $word');
      final proposed = [...candidate, span];
      if (candidate.isNotEmpty && measure(proposed) > maxWidth) {
        starts.add(start);
        ends.add(i);
        blankRowsBefore.add(currentBlankRowsBefore);
        start = i;
        currentBlankRowsBefore = 0;
        candidate = [TextSpan(text: word)];
      } else {
        candidate = proposed;
      }
    }

    if (start < widget.tokens.length) {
      starts.add(start);
      ends.add(widget.tokens.length);
      blankRowsBefore.add(currentBlankRowsBefore);
    }

    _lineStarts = starts;
    _lineEnds = ends;
    _lineBlankRowsBefore = blankRowsBefore;
    _cachedTokens = widget.tokens;
    _cachedWidth = maxWidth;
    _cachedFontSize = widget.settings.fontSize;
  }

  @override
  void didUpdateWidget(covariant ScrollingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tokens != widget.tokens) {
      _wordKeys = const [];
    }
    if (!widget.settings.focusLineMode &&
        (oldWidget.currentIndex != widget.currentIndex ||
            oldWidget.settings.focusLineMode != widget.settings.focusLineMode)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCurrentWord();
      });
    }
  }

  void _revealFocusLine(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= _lineKeys.length) return;
    final targetContext = _lineKeys[lineIndex].currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _focusScrollController.dispose();
    super.dispose();
  }

  Widget _focusLine(int lineIndex, {required bool primary}) {
    if (lineIndex < 0 || lineIndex >= _lineStarts.length) {
      return const SizedBox.shrink();
    }
    final start = _lineStarts[lineIndex];
    final end = _lineEnds[lineIndex];
    final baseSize = widget.settings.fontSize;
    final currentLine = _lineStarts.lastIndexWhere(
      (lineStart) => lineStart <= widget.currentIndex,
    );
    final distance = (lineIndex - currentLine).abs();
    final adjacent = distance == 1;
    final style = TextStyle(
      fontSize: primary ? baseSize : baseSize * (adjacent ? 0.58 : 0.42),
      height: primary ? widget.settings.lineHeight : 1.15,
      color: primary
          ? Colors.white
          : Colors.white.withValues(alpha: adjacent ? 0.32 : 0.12),
      fontWeight: primary ? FontWeight.w700 : FontWeight.w400,
    );
    final spans = <InlineSpan>[];
    for (var i = start; i < end; i++) {
      final token = widget.tokens[i];
      final isCurrentWord = primary && token.index == widget.currentIndex;
      spans.add(
        TextSpan(
          text: '${i == start ? '' : ' '}${token.rawText}',
          style: isCurrentWord
              ? style.copyWith(
                  color: Colors.lightBlueAccent,
                  backgroundColor: Colors.lightBlueAccent.withValues(alpha: 0.16),
                )
              : style,
        ),
      );
    }
    final blankRows = _lineBlankRowsBefore[lineIndex];
    final normalVerticalPadding = primary ? 16.0 : 9.0;
    return GestureDetector(
      key: _lineKeys.length > lineIndex ? _lineKeys[lineIndex] : null,
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onTapWord?.call(start),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: primary ? 1 : (adjacent ? 0.62 : 0.20),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            normalVerticalPadding +
                (blankRows * baseSize * widget.settings.lineHeight),
            12,
            normalVerticalPadding,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(children: spans),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFocusMode(double maxWidth) {
    _ensureFocusLines((maxWidth - 24).clamp(1.0, double.infinity).toDouble());
    final safeCurrentIndex =
        widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final currentLine =
        _lineStarts.lastIndexWhere((start) => start <= safeCurrentIndex);
    if (_lineKeys.length != _lineStarts.length) {
      _lineKeys = List<GlobalKey>.generate(_lineStarts.length, (_) => GlobalKey());
      _lastRevealedFocusLine = null;
    }
    if (_lastRevealedFocusLine != currentLine) {
      _lastRevealedFocusLine = currentLine;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealFocusLine(currentLine);
      });
    }
    return ListView.builder(
      controller: _focusScrollController,
      padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 12),
      itemCount: _lineStarts.length,
      itemBuilder: (context, index) => _focusLine(
        index,
        primary: index == currentLine,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tokens.isEmpty) {
      return const Center(
        child: Text(
          'Paste script or select a .txt file to begin',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
      );
    }

    if (widget.settings.focusLineMode) {
      return LayoutBuilder(
        builder: (context, constraints) => _buildFocusMode(constraints.maxWidth),
      );
    }

    _ensureWordKeys();
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final token in widget.tokens) ...[
            if (token.lineBreaksBefore > 0)
              SizedBox(
                width: double.infinity,
                height: (token.lineBreaksBefore - 1) *
                    widget.settings.fontSize *
                    widget.settings.lineHeight,
              ),
            GestureDetector(
              key: _wordKeys[token.index],
              onTap: () => widget.onTapWord?.call(token.index),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: token.index < widget.currentIndex
                    ? widget.settings.readFadeOpacity
                    : token.index == widget.currentIndex
                        ? 1.0
                        : 0.88,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: token.index == widget.currentIndex
                      ? BoxDecoration(
                          color: Colors.lightBlueAccent.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                        )
                      : null,
                  child: Text(
                    token.rawText,
                    style: TextStyle(
                      fontSize: widget.settings.fontSize,
                      height: widget.settings.lineHeight,
                      color: token.index == widget.currentIndex
                          ? Colors.lightBlueAccent
                          : Colors.white,
                      fontWeight: token.index == widget.currentIndex
                          ? FontWeight.bold
                          : FontWeight.w500,
                      shadows: const [
                        Shadow(blurRadius: 6, color: Colors.black87),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
