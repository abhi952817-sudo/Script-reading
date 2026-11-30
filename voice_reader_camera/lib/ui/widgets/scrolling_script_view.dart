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
  List<GlobalKey> _wordKeys = const [];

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
    var start = 0;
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
      final word = widget.tokens[i].rawText;
      final span = TextSpan(text: candidate.isEmpty ? word : ' $word');
      final proposed = [...candidate, span];
      if (candidate.isNotEmpty && measure(proposed) > maxWidth) {
        starts.add(start);
        ends.add(i);
        start = i;
        candidate = [TextSpan(text: word)];
      } else {
        candidate = proposed;
      }
    }
    if (start < widget.tokens.length) {
      starts.add(start);
      ends.add(widget.tokens.length);
    }

    _lineStarts = starts;
    _lineEnds = ends;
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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _focusLine(int lineIndex, {required bool primary}) {
    if (lineIndex < 0 || lineIndex >= _lineStarts.length) {
      return const SizedBox.shrink();
    }
    final start = _lineStarts[lineIndex];
    final end = _lineEnds[lineIndex];
    final baseSize = widget.settings.fontSize;
    final style = TextStyle(
      fontSize: primary ? baseSize : baseSize * 0.58,
      height: primary ? widget.settings.lineHeight : 1.15,
      color: primary ? Colors.white : Colors.white.withValues(alpha: 0.32),
      fontWeight: primary ? FontWeight.w700 : FontWeight.w400,
    );
    final spans = <InlineSpan>[];
    for (var i = start; i < end; i++) {
      final token = widget.tokens[i];
      final isCurrentWord = primary && token.index == widget.currentIndex;
      spans.add(TextSpan(
        text: '${i == start ? '' : ' '}${token.rawText}',
        style: isCurrentWord
            ? style.copyWith(
                color: Colors.lightBlueAccent,
                backgroundColor: Colors.lightBlueAccent.withValues(alpha: 0.16),
              )
            : style,
      ));
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onTapWord?.call(start),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: primary ? 1 : 0.62,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: primary ? 16 : 9, horizontal: 12),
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
    final currentLine = _lineStarts.lastIndexWhere((start) => start <= safeCurrentIndex);
    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.10),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Column(
          key: ValueKey<int>(currentLine),
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
          if (currentLine > 0)
            _focusLine(currentLine - 1, primary: false),
          _focusLine(currentLine, primary: true),
          if (currentLine + 1 < _lineStarts.length)
            _focusLine(currentLine + 1, primary: false),
          ],
        ),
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
        children: widget.tokens.map((token) {
          final isRead = token.index < widget.currentIndex;
          final isCurrent = token.index == widget.currentIndex;
          final opacity = isRead
              ? widget.settings.readFadeOpacity
              : isCurrent
                  ? 1.0
                  : 0.88;

          return GestureDetector(
            key: _wordKeys[token.index],
            onTap: () => widget.onTapWord?.call(token.index),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: opacity,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: isCurrent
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
                    color: isCurrent ? Colors.lightBlueAccent : Colors.white,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                    shadows: const [
                      Shadow(blurRadius: 6, color: Colors.black87),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
