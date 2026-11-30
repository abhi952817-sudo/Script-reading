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

class _NormalLine {
  const _NormalLine({
    required this.start,
    required this.end,
    this.blankRowsBefore = 0,
  });

  final int start;
  final int end;
  final int blankRowsBefore;
}

class _FocusLine {
  const _FocusLine({
    required this.start,
    required this.end,
    this.blankRowsBefore = 0,
  });

  final int start;
  final int end;
  final int blankRowsBefore;
}

class _FocusBlock {
  const _FocusBlock({required this.lines});

  final List<_FocusLine> lines;

  int get start => lines.first.start;
  int get blankRowsBefore => lines.first.blankRowsBefore;
}

class _ScrollingScriptViewState extends State<ScrollingScriptView> {
  static const int _normalChunkSize = 40;
  static const int _focusChunkSize = 8;

  final ScrollController _scrollController = ScrollController();
  final ScrollController _focusScrollController = ScrollController();

  List<GlobalKey> _normalChunkKeys = const [];
  List<GlobalKey> _focusChunkKeys = const [];
  int? _lastRevealedFocusChunk;

  List<int> _lineStarts = const [];
  List<int> _lineEnds = const [];
  List<int> _lineBlankRowsBefore = const [];
  List<_FocusBlock> _focusBlocks = const [];

  List<ScriptToken>? _cachedTokens;
  double? _cachedWidth;
  double? _cachedFontSize;
  double? _cachedScaledFontSize;
  TextDirection? _cachedTextDirection;
  FocusContentMode? _cachedContentMode;

  void _ensureKeys(
    List<GlobalKey> keys,
    int count,
    void Function(List<GlobalKey>) assign,
  ) {
    if (keys.length != count) {
      assign(List<GlobalKey>.generate(count, (_) => GlobalKey()));
    }
  }

  void _revealCurrentChunk() {
    if (widget.settings.focusLineMode || widget.tokens.isEmpty) return;
    final safeIndex = widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final chunkIndex = safeIndex ~/ _normalChunkSize;
    if (chunkIndex >= _normalChunkKeys.length) return;
    final targetContext = _normalChunkKeys[chunkIndex].currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.42,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
    );
  }

  void _revealFocusChunk(int chunkIndex) {
    if (chunkIndex < 0 || chunkIndex >= _focusChunkKeys.length) return;
    final targetContext = _focusChunkKeys[chunkIndex].currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.42,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
    );
  }

  bool _ensureFocusLines({
    required double maxWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final scaledFontSize = textScaler.scale(widget.settings.fontSize);
    if (identical(_cachedTokens, widget.tokens) &&
        _cachedWidth == maxWidth &&
        _cachedFontSize == widget.settings.fontSize &&
        _cachedScaledFontSize == scaledFontSize &&
        _cachedTextDirection == textDirection &&
        _cachedContentMode == widget.settings.focusContentMode) {
      return false;
    }

    final starts = <int>[];
    final ends = <int>[];
    final blankRowsBefore = <int>[];
    var start = 0;
    var currentBlankRowsBefore = 0;
    var candidateWords = <String>[];

    final style = TextStyle(
      fontSize: widget.settings.fontSize,
      fontWeight: FontWeight.w700,
    );

    double measure(List<String> words) {
      final painter = TextPainter(
        text: TextSpan(text: words.join(' '), style: style),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final textWidth = painter.width;
      painter.dispose();
      return textWidth + (words.length * 8) + ((words.length - 1) * 8);
    }

    for (var i = 0; i < widget.tokens.length; i++) {
      final token = widget.tokens[i];
      if (token.lineBreaksBefore > 0 && candidateWords.isNotEmpty) {
        starts.add(start);
        ends.add(i);
        blankRowsBefore.add(currentBlankRowsBefore);
        start = i;
        currentBlankRowsBefore = token.lineBreaksBefore - 1;
        candidateWords = [token.rawText];
        continue;
      }

      final proposed = [...candidateWords, token.rawText];
      if (candidateWords.isNotEmpty && measure(proposed) > maxWidth) {
        starts.add(start);
        ends.add(i);
        blankRowsBefore.add(currentBlankRowsBefore);
        start = i;
        currentBlankRowsBefore = 0;
        candidateWords = [token.rawText];
      } else {
        candidateWords = proposed;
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
    _cachedScaledFontSize = scaledFontSize;
    _cachedTextDirection = textDirection;
    _cachedContentMode = widget.settings.focusContentMode;
    return true;
  }

  List<_FocusBlock> _createFocusBlocks() {
    final mode = widget.settings.focusContentMode;

    if (mode == FocusContentMode.oneWord) {
      return List<_FocusBlock>.generate(widget.tokens.length, (index) {
        final token = widget.tokens[index];
        return _FocusBlock(
          lines: [
            _FocusLine(
              start: index,
              end: index + 1,
              blankRowsBefore:
                  token.lineBreaksBefore > 0 ? token.lineBreaksBefore - 1 : 0,
            ),
          ],
        );
      });
    }

    if (mode == FocusContentMode.twoWords) {
      final blocks = <_FocusBlock>[];
      var start = 0;
      for (var i = 1; i <= widget.tokens.length; i++) {
        final atEnd = i == widget.tokens.length;
        final explicitNewLine = !atEnd && widget.tokens[i].lineBreaksBefore > 0;
        final reachedTwoWords = i - start >= 2;
        if (atEnd || explicitNewLine || reachedTwoWords) {
          final firstToken = widget.tokens[start];
          blocks.add(
            _FocusBlock(
              lines: [
                _FocusLine(
                  start: start,
                  end: i,
                  blankRowsBefore: firstToken.lineBreaksBefore > 0
                      ? firstToken.lineBreaksBefore - 1
                      : 0,
                ),
              ],
            ),
          );
          start = i;
        }
      }
      return blocks;
    }

    final lines = List<_FocusLine>.generate(
      _lineStarts.length,
      (index) => _FocusLine(
        start: _lineStarts[index],
        end: _lineEnds[index],
        blankRowsBefore: _lineBlankRowsBefore[index],
      ),
    );

    if (mode == FocusContentMode.threeLines) {
      final blocks = <_FocusBlock>[];
      var group = <_FocusLine>[];
      for (final line in lines) {
        if (line.blankRowsBefore > 0 && group.isNotEmpty) {
          blocks.add(_FocusBlock(lines: List.unmodifiable(group)));
          group = [];
        }
        group.add(line);
        if (group.length == 3) {
          blocks.add(_FocusBlock(lines: List.unmodifiable(group)));
          group = [];
        }
      }
      if (group.isNotEmpty) blocks.add(_FocusBlock(lines: List.unmodifiable(group)));
      return blocks;
    }

    if (mode == FocusContentMode.paragraph) {
      final blocks = <_FocusBlock>[];
      var group = <_FocusLine>[];
      for (final line in lines) {
        if (line.blankRowsBefore > 0 && group.isNotEmpty) {
          blocks.add(_FocusBlock(lines: List.unmodifiable(group)));
          group = [];
        }
        group.add(line);
      }
      if (group.isNotEmpty) blocks.add(_FocusBlock(lines: List.unmodifiable(group)));
      return blocks;
    }

    return lines
        .map((line) => _FocusBlock(lines: [line]))
        .toList(growable: false);
  }

  int _findActiveFocusBlock(int tokenIndex) {
    var low = 0;
    var high = _focusBlocks.length - 1;
    var result = 0;

    while (low <= high) {
      final middle = low + ((high - low) ~/ 2);
      if (_focusBlocks[middle].start <= tokenIndex) {
        result = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return result;
  }

  @override
  void didUpdateWidget(covariant ScrollingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tokens, widget.tokens)) {
      _normalChunkKeys = const [];
      _focusChunkKeys = const [];
      _cachedTokens = null;
      _lastRevealedFocusChunk = null;
    }

    if (!widget.settings.focusLineMode &&
        (oldWidget.currentIndex != widget.currentIndex ||
            oldWidget.settings.focusLineMode != widget.settings.focusLineMode)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCurrentChunk();
      });
    }

    if (widget.settings.focusLineMode &&
        (oldWidget.currentIndex != widget.currentIndex ||
            oldWidget.settings.focusLineMode != widget.settings.focusLineMode ||
            oldWidget.settings.focusContentMode != widget.settings.focusContentMode)) {
      _lastRevealedFocusChunk = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _focusScrollController.dispose();
    super.dispose();
  }

  Widget _wordWidget(
    ScriptToken token, {
    required double fontSize,
    required double maxWidth,
    required bool focusStyle,
  }) {
    final isCurrent = token.index == widget.currentIndex;
    final isRead = token.index < widget.currentIndex;
    return GestureDetector(
      onTap: () => widget.onTapWord?.call(token.index),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: focusStyle
            ? 1
            : isRead
                ? widget.settings.readFadeOpacity
                : isCurrent
                    ? 1
                    : 0.88,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: isCurrent
              ? BoxDecoration(
                  color: Colors.lightBlueAccent.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                )
              : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Text(
              token.rawText,
              softWrap: true,
              style: TextStyle(
                fontSize: fontSize,
                height: widget.settings.lineHeight,
                color: isCurrent ? Colors.lightBlueAccent : Colors.white,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                shadows: const [Shadow(blurRadius: 6, color: Colors.black87)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNormalMode() {
    final chunkCount = (widget.tokens.length / _normalChunkSize).ceil();
    _ensureKeys(
      _normalChunkKeys,
      chunkCount,
      (keys) => _normalChunkKeys = keys,
    );

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      itemCount: chunkCount,
      itemBuilder: (context, chunkIndex) {
        final effectiveFontSize =
            MediaQuery.textScalerOf(context).scale(widget.settings.fontSize);
        final start = chunkIndex * _normalChunkSize;
        final end = (start + _normalChunkSize).clamp(0, widget.tokens.length);

        final lines = <_NormalLine>[];
        var lineStart = start;
        var blankRowsBefore = widget.tokens[start].lineBreaksBefore > 0
            ? widget.tokens[start].lineBreaksBefore - 1
            : 0;

        for (var i = start + 1; i < end; i++) {
          final token = widget.tokens[i];
          if (token.lineBreaksBefore > 0) {
            lines.add(
              _NormalLine(
                start: lineStart,
                end: i,
                blankRowsBefore: blankRowsBefore,
              ),
            );
            lineStart = i;
            blankRowsBefore = token.lineBreaksBefore - 1;
          }
        }
        lines.add(
          _NormalLine(
            start: lineStart,
            end: end,
            blankRowsBefore: blankRowsBefore,
          ),
        );

        return Padding(
          key: _normalChunkKeys[chunkIndex],
          padding: const EdgeInsets.only(bottom: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final children = <Widget>[];
              for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
                final line = lines[lineIndex];
                if (lineIndex > 0) {
                  children.add(const SizedBox(height: 8));
                }
                if (line.blankRowsBefore > 0) {
                  children.add(
                    SizedBox(
                      height: line.blankRowsBefore *
                          effectiveFontSize *
                          widget.settings.lineHeight,
                    ),
                  );
                }
                children.add(
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = line.start; i < line.end; i++)
                        _wordWidget(
                          widget.tokens[i],
                          fontSize: widget.settings.fontSize,
                          maxWidth: (constraints.maxWidth - 8)
                              .clamp(1.0, double.infinity)
                              .toDouble(),
                          focusStyle: false,
                        ),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildFocusBlock(
    int blockIndex,
    int activeBlockIndex,
    double maxWordWidth,
  ) {
    final block = _focusBlocks[blockIndex];
    final primary = blockIndex == activeBlockIndex;
    final distance = (blockIndex - activeBlockIndex).abs();
    final adjacent = distance == 1;
    final baseSize = widget.settings.fontSize;
    final effectiveBaseSize = MediaQuery.textScalerOf(context).scale(baseSize);
    final blockFontSize = primary
        ? baseSize
        : baseSize * (adjacent ? 0.58 : 0.42);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: primary ? 1 : (adjacent ? 0.62 : 0.20),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          (primary ? 14 : 8) +
              (block.blankRowsBefore *
                  effectiveBaseSize *
                  widget.settings.lineHeight),
          12,
          primary ? 14 : 8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in block.lines)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = line.start; i < line.end; i++)
                    _wordWidget(
                      widget.tokens[i],
                      fontSize: blockFontSize,
                      maxWidth: maxWordWidth,
                      focusStyle: true,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFocusMode(BoxConstraints constraints) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final availableWidth =
        (constraints.maxWidth - 24).clamp(1.0, double.infinity).toDouble();
    final maxWordWidth =
        (availableWidth - 8).clamp(1.0, double.infinity).toDouble();

    final layoutChanged = _ensureFocusLines(
      maxWidth: availableWidth,
      textScaler: textScaler,
      textDirection: textDirection,
    );
    if (layoutChanged || _focusBlocks.isEmpty) {
      _focusBlocks = _createFocusBlocks();
    }

    final chunkCount = (_focusBlocks.length / _focusChunkSize).ceil();
    if (layoutChanged || _focusChunkKeys.length != chunkCount) {
      _focusChunkKeys =
          List<GlobalKey>.generate(chunkCount, (_) => GlobalKey());
      _lastRevealedFocusChunk = null;
    }

    final safeCurrentIndex =
        widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final activeBlockIndex = _findActiveFocusBlock(safeCurrentIndex);

    final activeChunkIndex = activeBlockIndex ~/ _focusChunkSize;
    if (_lastRevealedFocusChunk != activeChunkIndex) {
      _lastRevealedFocusChunk = activeChunkIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealFocusChunk(activeChunkIndex);
      });
    }

    return ListView.builder(
      controller: _focusScrollController,
      padding: const EdgeInsets.symmetric(vertical: 72),
      itemCount: chunkCount,
      itemBuilder: (context, chunkIndex) {
        final start = chunkIndex * _focusChunkSize;
        final end = (start + _focusChunkSize).clamp(0, _focusBlocks.length);
        return Column(
          key: _focusChunkKeys[chunkIndex],
          children: [
            for (var blockIndex = start; blockIndex < end; blockIndex++)
              _buildFocusBlock(blockIndex, activeBlockIndex, maxWordWidth),
          ],
        );
      },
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
        builder: (context, constraints) => _buildFocusMode(constraints),
      );
    }

    return _buildNormalMode();
  }
}
