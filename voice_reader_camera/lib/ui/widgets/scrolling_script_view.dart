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

  @override
  void didUpdateWidget(covariant ScrollingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex &&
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
