import '../models/script_token.dart';
import 'matched_clip_planner.dart';
import 'strict_line_matcher_service.dart';
import '../utils/text_normalizer.dart';

class TimedRecognitionWord {
  const TimedRecognitionWord({required this.text, required this.timestampMs});
  final String text;
  final int timestampMs;
}

class TimedRecognitionSegment {
  const TimedRecognitionSegment(this.words);
  final List<TimedRecognitionWord> words;
}

class ExcludedRecognitionRange {
  const ExcludedRecognitionRange({required this.startMs, required this.endMs});
  final int startMs;
  final int endMs;
}

class MatchedLineAlignmentResult {
  const MatchedLineAlignmentResult({
    required this.acceptedLines,
    required this.excludedRanges,
    required this.rejectedAttemptCount,
    required this.pendingWordCount,
  });

  final List<AcceptedLineTiming> acceptedLines;
  final List<ExcludedRecognitionRange> excludedRanges;
  final int rejectedAttemptCount;
  final int pendingWordCount;
}

/// One update emitted for each word received by a live matching session.
class LiveAlignmentUpdate {
  const LiveAlignmentUpdate({
    this.acceptedLine,
    required this.rejectedAttempt,
    required this.acceptedLineCount,
    required this.rejectedAttemptCount,
    required this.pendingWordCount,
    required this.isComplete,
    this.pendingStartMs,
    this.latestPendingTimestampMs,
    this.resolvedPendingStartMs,
  });

  /// Non-null only when this word completed the next exact script line.
  final AcceptedLineTiming? acceptedLine;
  final bool rejectedAttempt;
  final int acceptedLineCount;
  final int rejectedAttemptCount;
  final int pendingWordCount;
  final bool isComplete;
  final int? pendingStartMs;
  final int? latestPendingTimestampMs;
  final int? resolvedPendingStartMs;
}

/// Incremental, ordered whole-line matcher for live recognition callbacks.
///
/// It retains only the current line attempt and a small amount of timing
/// metadata. It does not retain the source audio, video, or a full transcript.
/// Call [finish] once recording has stopped to close any rejected/pending range.
class LiveMatchedLineAlignmentSession {
  LiveMatchedLineAlignmentSession({
    required List<ScriptToken> scriptTokens,
    StrictLineMatcherService matcher = const StrictLineMatcherService(),
  })  : _scriptTokens = List.unmodifiable(scriptTokens),
        _matcher = matcher;

  final List<ScriptToken> _scriptTokens;
  final StrictLineMatcherService _matcher;
  static const int _lastWordTailMs = 500;

  /// Hard limits for a single live line attempt. These match the native
  /// Camera2 rolling horizon (60s) and keep pending state bounded.
  static const int maxPendingWords = 256;
  static const int maxPendingDurationMs = 60000;

  final List<AcceptedLineTiming> _accepted = [];
  final List<ExcludedRecognitionRange> _excluded = [];
  final List<TimedRecognitionWord> _pending = [];

  int _cursor = 0;
  int _rejected = 0;
  int? _openExcludedStartMs;
  int? _lastTimestampMs;
  bool _skippingRejectedAttempt = false;
  bool _finished = false;

  int get currentScriptIndex => _cursor;
  int get acceptedLineCount => _accepted.length;
  int get rejectedAttemptCount => _rejected;
  int get pendingWordCount => _pending.length;
  bool get isComplete => _cursor >= _scriptTokens.length;
  bool get isFinished => _finished;

  LiveAlignmentUpdate addWord(TimedRecognitionWord word) {
    if (_finished) {
      throw StateError('Cannot add recognition words after the live session is finished.');
    }
    if (word.timestampMs < 0) {
      throw RangeError('Recognition timestamps cannot be negative.');
    }
    final previousTimestamp = _lastTimestampMs;
    if (previousTimestamp != null && word.timestampMs < previousTimestamp) {
      throw RangeError(
        'Recognition timestamps must be chronological: '
        '${word.timestampMs} followed ${previousTimestamp}.',
      );
    }
    _lastTimestampMs = word.timestampMs;

    if (isComplete) {
      final isNewRejectedAttempt = !_skippingRejectedAttempt;
      if (isNewRejectedAttempt) _rejected++;
      _skippingRejectedAttempt = true;
      _openExclusion(word.timestampMs);
      return _update(rejectedAttempt: isNewRejectedAttempt);
    }

    final line = _matcher.matchNextLine(
      transcript: '',
      tokens: _scriptTokens,
      currentIndex: _cursor,
      isFinal: false,
    );
    final expected = line.expectedWords;
    if (expected.isEmpty) {
      throw StateError('The current script line contains no matchable words.');
    }

    final normalizedWord = TextNormalizer.clean(word.text);
    if (normalizedWord.isEmpty) return _update();

    // After a mismatch, ignore the rest of that attempt. A retry can begin
    // only when the first expected word is heard again.
    if (_skippingRejectedAttempt && _pending.isEmpty) {
      if (normalizedWord != expected.first) {
        _openExclusion(word.timestampMs);
        return _update();
      }
      _skippingRejectedAttempt = false;
    }

    final pendingStartMs =
        _pending.isEmpty ? word.timestampMs : _pending.first.timestampMs;
    final exceedsWordLimit = _pending.length >= maxPendingWords;
    final exceedsDurationLimit =
        word.timestampMs - pendingStartMs > maxPendingDurationMs;
    if (exceedsWordLimit || exceedsDurationLimit) {
      // Reject the whole attempt before retaining the over-limit word. It can
      // never advance the script cursor or produce an accepted clip.
      _rejected++;
      _openExclusion(pendingStartMs);
      _pending.clear();
      _skippingRejectedAttempt = true;
      return _update(
        rejectedAttempt: true,
        resolvedPendingStartMs: pendingStartMs,
      );
    }

    _pending.add(TimedRecognitionWord(
      text: normalizedWord,
      timestampMs: word.timestampMs,
    ));

    final actual = _pending
        .map((item) => TextNormalizer.clean(item.text))
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    final isPrefix = actual.length <= expected.length &&
        actual.asMap().entries.every(
              (entry) => entry.value == expected[entry.key],
            );

    if (isPrefix && actual.length < expected.length) {
      return _update();
    }

    if (isPrefix && actual.length == expected.length) {
      final startMs = _pending.first.timestampMs;
      final accepted = AcceptedLineTiming(
        lineIndex: line.lineStartIndex,
        startMs: startMs,
        // This is a timeline estimate used only for the clip tail. The final
        // recording duration is checked and applied by [finish].
        endMs: _pending.last.timestampMs + _lastWordTailMs,
      );
      _closeExclusionAt(startMs);
      _accepted.add(accepted);
      _cursor = line.lineEndIndex;
      _pending.clear();
      _skippingRejectedAttempt = false;
      return _update(acceptedLine: accepted);
    }

    // A changed, reordered, or extra word rejects the entire current attempt.
    final rejectedStartMs = _pending.first.timestampMs;
    _rejected++;
    _openExclusion(rejectedStartMs);
    _pending.clear();
    _skippingRejectedAttempt = true;
    return _update(
      rejectedAttempt: true,
      resolvedPendingStartMs: rejectedStartMs,
    );
  }

  MatchedLineAlignmentResult finish({required int mediaDurationMs}) {
    if (_finished) {
      throw StateError('The live matching session has already been finished.');
    }
    if (mediaDurationMs <= 0) {
      throw ArgumentError.value(mediaDurationMs, 'mediaDurationMs');
    }
    final lastTimestamp = _lastTimestampMs;
    if (lastTimestamp != null && lastTimestamp > mediaDurationMs) {
      throw RangeError(
        'Recognition timestamp $lastTimestamp is outside the source recording.',
      );
    }

    final pendingCount = _pending.length;
    if (_pending.isNotEmpty) {
      _openExclusion(_pending.first.timestampMs);
    }
    _closeExclusionAt(mediaDurationMs);
    _finished = true;

    final boundedAccepted = _accepted
        .map((line) => AcceptedLineTiming(
              lineIndex: line.lineIndex,
              startMs: line.startMs,
              endMs: line.endMs.clamp(0, mediaDurationMs).toInt(),
            ))
        .where((line) => line.endMs > line.startMs)
        .toList(growable: false);

    return MatchedLineAlignmentResult(
      acceptedLines: List.unmodifiable(boundedAccepted),
      excludedRanges: List.unmodifiable(_excluded),
      rejectedAttemptCount: _rejected,
      pendingWordCount: pendingCount,
    );
  }

  LiveAlignmentUpdate _update({
    AcceptedLineTiming? acceptedLine,
    bool rejectedAttempt = false,
    int? resolvedPendingStartMs,
  }) {
    return LiveAlignmentUpdate(
      acceptedLine: acceptedLine,
      rejectedAttempt: rejectedAttempt,
      acceptedLineCount: _accepted.length,
      rejectedAttemptCount: _rejected,
      pendingWordCount: _pending.length,
      isComplete: isComplete,
      pendingStartMs: _pending.isEmpty ? null : _pending.first.timestampMs,
      latestPendingTimestampMs: _pending.isEmpty ? null : _pending.last.timestampMs,
      resolvedPendingStartMs: resolvedPendingStartMs,
    );
  }

  void _openExclusion(int startMs) {
    if (startMs < 0) return;
    final current = _openExcludedStartMs;
    if (current == null || startMs < current) {
      _openExcludedStartMs = startMs;
    }
  }

  void _closeExclusionAt(int endMs) {
    final startMs = _openExcludedStartMs;
    if (startMs == null) return;
    if (endMs > startMs) {
      _excluded.add(ExcludedRecognitionRange(
        startMs: startMs,
        endMs: endMs,
      ));
    }
    _openExcludedStartMs = null;
  }
}

/// Aligns timestamped words against script lines in order. Provider segment
/// boundaries are not assumed to equal script line boundaries. Batch alignment
/// is implemented by feeding the same incremental session used for live capture.
class MatchedLineAlignmentService {
  const MatchedLineAlignmentService({
    StrictLineMatcherService matcher = const StrictLineMatcherService(),
  }) : _matcher = matcher;

  final StrictLineMatcherService _matcher;

  LiveMatchedLineAlignmentSession startLiveSession({
    required List<ScriptToken> scriptTokens,
  }) {
    return LiveMatchedLineAlignmentSession(
      scriptTokens: scriptTokens,
      matcher: _matcher,
    );
  }

  MatchedLineAlignmentResult align({
    required List<ScriptToken> scriptTokens,
    required List<TimedRecognitionSegment> segments,
    required int mediaDurationMs,
  }) {
    if (mediaDurationMs <= 0) {
      throw ArgumentError.value(mediaDurationMs, 'mediaDurationMs');
    }

    final session = startLiveSession(scriptTokens: scriptTokens);
    for (final segment in segments) {
      for (final word in segment.words) {
        session.addWord(word);
      }
    }
    return session.finish(mediaDurationMs: mediaDurationMs);
  }
}
