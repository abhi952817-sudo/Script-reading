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
  static const int _wordsPerFocusLine = 6;

  @override
  void didUpdateWidget(covariant ScrollingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.settings.focusLineMode &&
        oldWidget.currentIndex != widget.currentIndex &&
        _scrollController.hasClients &&
        widget.tokens.isNotEmpty) {
      final progress = widget.currentIndex / widget.tokens.length;
      final maxScroll = _scrollController.position.maxScrollExtent;
      final targetOffset = (progress * maxScroll).clamp(0.0, maxScroll).toDouble();
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _focusLine(int lineIndex, {required bool primary}) {
    final start = lineIndex * _wordsPerFocusLine;
    if (start < 0 || start >= widget.tokens.length) {
      return const SizedBox(height: 34);
    }
    final end = (start + _wordsPerFocusLine).clamp(0, widget.tokens.length);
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
        text: '${token.rawText}${i == end - 1 ? '' : ' '}',
        style: isCurrentWord
            ? style.copyWith(color: Colors.lightBlueAccent, backgroundColor: Colors.lightBlueAccent.withValues(alpha: 0.16))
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
          child: Text.rich(
            TextSpan(children: spans),
            textAlign: TextAlign.center,
            maxLines: primary ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _buildFocusMode() {
    final safeCurrentIndex = widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final currentLine = safeCurrentIndex ~/ _wordsPerFocusLine;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (currentLine > 0)
            _focusLine(currentLine - 1, primary: false),
          _focusLine(currentLine, primary: true),
          if (currentLine + 1 < (widget.tokens.length / _wordsPerFocusLine).ceil())
            _focusLine(currentLine + 1, primary: false),
        ],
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

    if (widget.settings.focusLineMode) return _buildFocusMode();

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
