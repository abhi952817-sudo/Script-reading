import 'package:material_ui/material_ui.dart';
import '../../models/reader_settings.dart';
import '../../models/script_token.dart';
import 'app_icon.dart';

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
      final scheme = Theme.of(context).colorScheme;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.book, size: 34, color: scheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'Paste script or select a .txt file to begin',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurface, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: widget.tokens.map((token) {
          final isRead = token.index < widget.currentIndex;
          final isCurrent = token.index == widget.currentIndex;
          final opacity = isRead
              ? widget.settings.readFadeOpacity
              : isCurrent
                  ? 1.0
                  : 0.88;

          final onTap = widget.onTapWord == null
              ? null
              : () => widget.onTapWord!.call(token.index);
          return Semantics(
            button: onTap != null,
            label: onTap == null
                ? 'Script word ${token.rawText}'
                : 'Move reading position to ${token.rawText}',
            onTap: onTap,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 250),
                    opacity: opacity,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      decoration: isCurrent
                          ? BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null,
                      child: Text(
                        token.rawText,
                        style: TextStyle(
                          fontSize: widget.settings.fontSize,
                          height: widget.settings.lineHeight,
                          color: isCurrent
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                          shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black87),
                          ],
                        ),
                      ),
                    ),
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
