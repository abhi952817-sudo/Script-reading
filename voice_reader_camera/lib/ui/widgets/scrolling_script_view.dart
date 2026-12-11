import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import '../../models/script_token.dart';
import '../../utils/focus_lane_layout.dart';

enum ScrollingHighlightStyle { standard, fadeLine, wordHighlight }

class ScrollingScriptView extends StatefulWidget {
  final List<ScriptToken> tokens;
  final int currentIndex;
  final ReaderSettings settings;
  final ValueChanged<int>? onTapWord;

  /// Uses the gold active-word pill shown on the Camera Reading reference.
  /// Kept opt-in so Simple Reading retains its existing highlight treatment.
  final bool cameraWordHighlightStyle;
  /// Optional Simple Reading visual style, rendered by this shared engine.
  final ScrollingHighlightStyle highlightStyle;

  const ScrollingScriptView({
    super.key,
    required this.tokens,
    required this.currentIndex,
    required this.settings,
    this.onTapWord,
    this.cameraWordHighlightStyle = false,
    this.highlightStyle = ScrollingHighlightStyle.standard,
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
  List<GlobalKey> _focusBlockKeys = const [];
  int? _lastRevealedFocusBlock;

  List<int> _lineStarts = const [];
  List<int> _lineEnds = const [];
  List<int> _lineBlankRowsBefore = const [];
  List<_FocusBlock> _focusBlocks = const [];

  List<ScriptToken>? _cachedTokens;
  double? _cachedWidth;
  double? _cachedFontSize;
  double? _cachedScaledFontSize;
  double? _cachedLineHeight;
  double? _cachedViewportHeight;
  double? _cachedSafeTopInset;
  double? _cachedSafeBottomInset;
  TextDirection? _cachedTextDirection;
  int? _cachedFocusWordCount;
  ReaderFontWeight? _cachedFontWeight;

  FontWeight _fontWeightForSettings(ReaderFontWeight weight) =>
      switch (weight) {
        ReaderFontWeight.light => FontWeight.w300,
        ReaderFontWeight.normal => FontWeight.w400,
        ReaderFontWeight.medium => FontWeight.w500,
        ReaderFontWeight.bold => FontWeight.w700,
      };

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
    if (widget.settings.focusLineMode ||
        widget.highlightStyle != ScrollingHighlightStyle.standard ||
        widget.tokens.isEmpty) return;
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

  double _resolveFocusAnchorPosition(double viewportHeight) {
    final safePadding = MediaQuery.paddingOf(context);
    return FocusLaneLayout.resolve(
      viewportHeight: viewportHeight,
      topSafeInset: safePadding.top,
      bottomSafeInset: safePadding.bottom,
      automatic: widget.settings.focusAnchorAuto,
      manualPosition: widget.settings.focusAnchorPosition,
    );
  }

  void _revealFocusBlock(int blockIndex) {
    if (blockIndex < 0 || blockIndex >= _focusBlockKeys.length) return;
    if (!_focusScrollController.hasClients) return;

    final targetContext = _focusBlockKeys[blockIndex].currentContext;
    if (targetContext == null) return;

    final targetObject = targetContext.findRenderObject();
    if (targetObject == null || !targetObject.attached) return;

    // ensureVisible() only scrolls when a child is outside the viewport. That
    // lets the active block drift vertically while it is still partly visible.
    // Calculate the reveal offset every time so the active block is anchored
    // to the same configurable reading lane (center by default).
    final viewport = RenderAbstractViewport.of(targetObject);
    if (viewport is! RenderBox || targetObject is! RenderBox) return;
    final position = _focusScrollController.position;
    final viewportHeight = position.viewportDimension;
    final alignment = _resolveFocusAnchorPosition(viewportHeight);
    // Align the rendered block center to the selected lane. This corrects
    // re-anchoring after font/line-height changes, even when already visible.
    final viewportRenderObject =
        position.context.notificationContext?.findRenderObject();
    if (viewportRenderObject is! RenderBox) return;
    final viewportTop =
        viewportRenderObject.localToGlobal(Offset.zero).dy;
    final blockCenter = targetObject.localToGlobal(
      Offset(0, targetObject.size.height / 2),
    ).dy;
    final desiredCenter = viewportTop + (viewportHeight * alignment);
    final targetOffset = (position.pixels + blockCenter - desiredCenter)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();

    // Respect Android/iOS reduced-motion accessibility settings.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final durationMs = reduceMotion
        ? 0
        : widget.settings.progressionMode ==
                ReaderProgressionMode.voiceMatching
            ? 360
            : 260;

    if (durationMs == 0) {
      _focusScrollController.jumpTo(targetOffset);
    } else {
      _focusScrollController.animateTo(
        targetOffset,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.linear,
      );
    }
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
        _cachedLineHeight == widget.settings.lineHeight &&
        _cachedTextDirection == textDirection &&
        _cachedFocusWordCount == widget.settings.focusWordCount &&
        _cachedFontWeight == widget.settings.fontWeight) {
      return false;
    }

    final starts = <int>[];
    final ends = <int>[];
    final blankRowsBefore = <int>[];
    var start = 0;
    var currentBlankRowsBefore = 0;
    var candidateWords = <String>[];

    final style = TextStyle(
      fontFamily: 'sans-serif',
      fontSize: widget.settings.fontSize,
      fontWeight: _fontWeightForSettings(widget.settings.fontWeight),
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
    _cachedLineHeight = widget.settings.lineHeight;
    _cachedTextDirection = textDirection;
    _cachedFocusWordCount = widget.settings.focusWordCount;
    _cachedFontWeight = widget.settings.fontWeight;
    return true;
  }

  List<_FocusBlock> _createFocusBlocks() {
    final targetLineCount = widget.settings.focusLineCount.clamp(1, 3);
    final blocks = <_FocusBlock>[];
    var groupLines = <_FocusLine>[];

    void finishGroup() {
      if (groupLines.isEmpty) return;
      blocks.add(_FocusBlock(lines: List.unmodifiable(groupLines)));
      groupLines = [];
    }

    // Keep each naturally wrapped screen line intact. Words are highlighted
    // individually inside the line; the line moves only after it is complete.
    for (var lineIndex = 0; lineIndex < _lineStarts.length; lineIndex++) {
      final lineStart = _lineStarts[lineIndex];
      final lineEnd = _lineEnds[lineIndex];
      final blankRowsBefore = _lineBlankRowsBefore[lineIndex];
      if (blankRowsBefore > 0 && groupLines.isNotEmpty) finishGroup();

      groupLines.add(_FocusLine(
        start: lineStart,
        end: lineEnd,
        blankRowsBefore: groupLines.isEmpty ? blankRowsBefore : 0,
      ));
      if (groupLines.length >= targetLineCount) finishGroup();
    }

    finishGroup();
    return blocks;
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
      _focusBlockKeys = const [];
      _lastRevealedFocusBlock = null;
    }

    if (!widget.settings.focusLineMode &&
        widget.highlightStyle == ScrollingHighlightStyle.standard &&
        (oldWidget.currentIndex != widget.currentIndex ||
            oldWidget.settings.focusLineMode != widget.settings.focusLineMode)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCurrentChunk();
      });
    }

    if ((widget.settings.focusLineMode ||
            widget.highlightStyle != ScrollingHighlightStyle.standard) &&
        (oldWidget.settings.focusLineMode != widget.settings.focusLineMode ||
            oldWidget.highlightStyle != widget.highlightStyle ||
            oldWidget.settings.focusWordCount != widget.settings.focusWordCount ||
            oldWidget.settings.focusLineCount != widget.settings.focusLineCount ||
            oldWidget.settings.lineHeight != widget.settings.lineHeight ||
            oldWidget.settings.focusAnchorPosition !=
                widget.settings.focusAnchorPosition ||
            oldWidget.settings.focusAnchorAuto !=
                widget.settings.focusAnchorAuto)) {
      // Keep the cached focus block while the cursor moves within that block.
      // The active block index comparison in build() reveals only when the
      // reader crosses into a different block. Re-anchor when geometry changes.
      _focusBlocks = const [];
      _lastRevealedFocusBlock = null;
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
    required bool highlightGroup,
  }) {
    final isCurrent = token.index == widget.currentIndex;
    final isRead = token.index < widget.currentIndex;
    final isHighlighted = isCurrent || highlightGroup;
    final useCameraHighlight = widget.cameraWordHighlightStyle && isCurrent;
    final useReadingWordHighlight =
        widget.highlightStyle == ScrollingHighlightStyle.wordHighlight &&
            isCurrent;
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: AnimatedDefaultTextStyle(
              duration: Duration(milliseconds: focusStyle ? 110 : 520),
              curve: Curves.linear,
              style: TextStyle(
                fontFamily: 'sans-serif',
                fontSize: fontSize,
                height: widget.settings.lineHeight,
                color: useCameraHighlight
                    ? const Color(0xFF171717)
                    : useReadingWordHighlight
                        ? const Color(0xFFFFE8AE)
                        : isHighlighted
                            ? Colors.lightBlueAccent
                            : Colors.white,
                fontWeight: useCameraHighlight || useReadingWordHighlight
                    ? FontWeight.w700
                    : _fontWeightForSettings(widget.settings.fontWeight),
                shadows: useCameraHighlight
                    ? const []
                    : const [Shadow(blurRadius: 6, color: Colors.black87)],
              ),
              child: useCameraHighlight
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8BD4F),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(token.rawText, softWrap: true),
                    )
                  : useReadingWordHighlight
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x66D7A83E),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: const Color(0xFFFFD979),
                              width: 1.1,
                            ),
                          ),
                          child: Text(token.rawText, softWrap: true),
                        )
                      : Text(token.rawText, softWrap: true),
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
                          highlightGroup: false,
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
    double maxWordWidth,
  ) {
    final block = _focusBlocks[blockIndex];
    final baseSize = widget.settings.fontSize;
    final effectiveBaseSize = MediaQuery.textScalerOf(context).scale(baseSize);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        10 + (block.blankRowsBefore *
            effectiveBaseSize *
            widget.settings.lineHeight),
        12,
        10,
      ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in block.lines)
              AnimatedOpacity(
                duration: const Duration(milliseconds: 190),
                opacity: widget.highlightStyle == ScrollingHighlightStyle.fadeLine
                    ? line.start <= widget.currentIndex &&
                            widget.currentIndex < line.end
                        ? 1.0
                        : 0.32
                    : 1.0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 190),
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.highlightStyle == ScrollingHighlightStyle.fadeLine &&
                            line.start <= widget.currentIndex &&
                            widget.currentIndex < line.end
                        ? 8
                        : 2,
                    vertical: widget.highlightStyle == ScrollingHighlightStyle.fadeLine &&
                            line.start <= widget.currentIndex &&
                            widget.currentIndex < line.end
                        ? 7
                        : 2,
                  ),
                  decoration: BoxDecoration(
                    color: widget.highlightStyle == ScrollingHighlightStyle.fadeLine &&
                            line.start <= widget.currentIndex &&
                            widget.currentIndex < line.end
                        ? const Color(0x24D5A94F)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: widget.highlightStyle == ScrollingHighlightStyle.fadeLine &&
                            line.start <= widget.currentIndex &&
                            widget.currentIndex < line.end
                        ? const Border.symmetric(
                            vertical: BorderSide(
                              color: Color(0xCCF3D27C),
                              width: 2,
                            ),
                          )
                        : null,
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var i = line.start; i < line.end; i++)
                        _wordWidget(
                          widget.tokens[i],
                          fontSize: baseSize,
                          maxWidth: maxWordWidth,
                          focusStyle: true,
                          highlightGroup: false,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
    );
  }

  Widget _buildFocusMode(BoxConstraints constraints) {
    // Re-anchor the active block after a viewport-height change (rotation,
    // split-screen resize, or an accessibility/window-size change). Width
    // changes already invalidate the measured line layout below.
    final safePadding = MediaQuery.paddingOf(context);
    if (_cachedViewportHeight != constraints.maxHeight ||
        _cachedSafeTopInset != safePadding.top ||
        _cachedSafeBottomInset != safePadding.bottom) {
      _cachedViewportHeight = constraints.maxHeight;
      _cachedSafeTopInset = safePadding.top;
      _cachedSafeBottomInset = safePadding.bottom;
      _lastRevealedFocusBlock = null;
    }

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
    }
    if (layoutChanged || _focusBlockKeys.length != _focusBlocks.length) {
      _focusBlockKeys =
          List<GlobalKey>.generate(_focusBlocks.length, (_) => GlobalKey());
      _lastRevealedFocusBlock = null;
    }

    final safeCurrentIndex =
        widget.currentIndex.clamp(0, widget.tokens.length - 1).toInt();
    final activeBlockIndex = _findActiveFocusBlock(safeCurrentIndex);
    // Reserve enough scrollable space before the first and after the last
    // focus block so either boundary can reach the configured reading lane.
    final anchorPosition = _resolveFocusAnchorPosition(constraints.maxHeight);

    if (_lastRevealedFocusBlock != activeBlockIndex) {
      _lastRevealedFocusBlock = activeBlockIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealFocusBlock(activeBlockIndex);
      });
    }

    return ListView.builder(
      controller: _focusScrollController,
      padding: EdgeInsets.only(
        top: constraints.maxHeight * anchorPosition,
        bottom: constraints.maxHeight * (1 - anchorPosition),
      ),
      itemCount: chunkCount,
      itemBuilder: (context, chunkIndex) {
        final start = chunkIndex * _focusChunkSize;
        final end = (start + _focusChunkSize).clamp(0, _focusBlocks.length);
        return Column(
          key: _focusChunkKeys[chunkIndex],
          children: [
            for (var blockIndex = start; blockIndex < end; blockIndex++)
              KeyedSubtree(
                key: _focusBlockKeys[blockIndex],
                child: _buildFocusBlock(blockIndex, maxWordWidth),
              ),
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

    if (widget.settings.focusLineMode ||
        widget.highlightStyle != ScrollingHighlightStyle.standard) {
      return LayoutBuilder(
        builder: (context, constraints) => _buildFocusMode(constraints),
      );
    }

    return _buildNormalMode();
  }
}
