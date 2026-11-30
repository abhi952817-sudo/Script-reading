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

/// Aligns final, timestamped on-device recognition segments to complete source
/// lines. A segment is either a prefix that remains pending, an exact line, or
/// a rejected attempt. It never accepts a partial or approximate lexical match.
class MatchedLineAlignmentService {
  const MatchedLineAlignmentService({
    StrictLineMatcherService matcher = const StrictLineMatcherService(),
  }) : _matcher = matcher;

  final StrictLineMatcherService _matcher;
  static const int _lastWordTailMs = 500;

  MatchedLineAlignmentResult align({
    required List<ScriptToken> scriptTokens,
    required List<TimedRecognitionSegment> segments,
  }) {
    final accepted = <AcceptedLineTiming>[];
    final excluded = <ExcludedRecognitionRange>[];
    final pending = <TimedRecognitionWord>[];
    var cursor = 0;
    var rejected = 0;

    void excludePending() {
      if (pending.isEmpty) return;
      final start = pending.first.timestampMs;
      final end = pending.last.timestampMs + _lastWordTailMs;
      if (start >= 0 && end > start) {
        excluded.add(ExcludedRecognitionRange(startMs: start, endMs: end));
      }
    }

    for (final segment in segments) {
      if (segment.words.isEmpty) continue;
      if (cursor >= scriptTokens.length) {
        pending
          ..clear()
          ..addAll(segment.words);
        excludePending();
        pending.clear();
        rejected++;
        continue;
      }

      pending.addAll(segment.words);
      final transcript = pending.map((word) => word.text).join(' ');
      final probe = _matcher.matchNextLine(
        transcript: transcript,
        tokens: scriptTokens,
        currentIndex: cursor,
        isFinal: false,
      );
      final actual = pending
          .map((word) => TextNormalizer.clean(word.text))
          .where((word) => word.isNotEmpty)
          .toList(growable: false);
      final expected = probe.expectedWords;
      final isPrefix = actual.length <= expected.length &&
          actual.asMap().entries.every(
                (entry) => entry.value == expected[entry.key],
              );

      if (isPrefix && actual.length < expected.length) {
        continue;
      }

      final finalMatch = _matcher.matchNextLine(
        transcript: transcript,
        tokens: scriptTokens,
        currentIndex: cursor,
        isFinal: true,
      );
      if (finalMatch.status == StrictLineMatchStatus.accepted) {
        final start = pending.first.timestampMs;
        // RecognitionPart exposes word-start offsets. This bounded tail
        // protects the last syllable before configurable post-roll is added.
        final end = pending.last.timestampMs + _lastWordTailMs;
        if (start >= 0 && end > start) {
          accepted.add(AcceptedLineTiming(
            lineIndex: cursor,
            startMs: start,
            endMs: end,
          ));
          cursor = finalMatch.lineEndIndex;
        } else {
          excludePending();
          rejected++;
        }
      } else {
        excludePending();
        rejected++;
      }
      pending.clear();
    }

    final pendingCount = pending.length;
    if (pending.isNotEmpty) excludePending();

    return MatchedLineAlignmentResult(
      acceptedLines: List.unmodifiable(accepted),
      excludedRanges: List.unmodifiable(excluded),
      rejectedAttemptCount: rejected,
      pendingWordCount: pendingCount,
    );
  }
}
