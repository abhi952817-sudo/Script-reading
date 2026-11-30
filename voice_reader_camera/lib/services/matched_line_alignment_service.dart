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

/// Aligns timestamped words against script lines in order. Recognition segment
/// boundaries are not assumed to equal script line boundaries: a single
/// provider segment may contain several complete lines, and one line may span
/// several segments.
///
/// A rejected attempt opens a conservative exclusion range. That range closes
/// only when a later complete line is accepted, so the unknown end of a
/// rejected final word cannot leak into a clean clip. A trailing pending or
/// rejected attempt is excluded through the end of the source recording.
class MatchedLineAlignmentService {
  const MatchedLineAlignmentService({
    StrictLineMatcherService matcher = const StrictLineMatcherService(),
  }) : _matcher = matcher;

  final StrictLineMatcherService _matcher;
  static const int _lastWordTailMs = 500;

  MatchedLineAlignmentResult align({
    required List<ScriptToken> scriptTokens,
    required List<TimedRecognitionSegment> segments,
    required int mediaDurationMs,
  }) {
    if (mediaDurationMs <= 0) {
      throw ArgumentError.value(mediaDurationMs, 'mediaDurationMs');
    }

    final accepted = <AcceptedLineTiming>[];
    final excluded = <ExcludedRecognitionRange>[];
    final pending = <TimedRecognitionWord>[];
    var cursor = 0;
    var rejected = 0;
    int? openExcludedStartMs;
    var skippingRejectedAttempt = false;

    void openExclusion(int startMs) {
      if (startMs < 0) return;
      final current = openExcludedStartMs;
      if (current == null || startMs < current) {
        openExcludedStartMs = startMs;
      }
    }

    void closeExclusionAt(int endMs) {
      final startMs = openExcludedStartMs;
      if (startMs == null) return;
      if (endMs > startMs) {
        excluded.add(ExcludedRecognitionRange(
          startMs: startMs,
          endMs: endMs,
        ));
      }
      openExcludedStartMs = null;
    }

    for (final segment in segments) {
      for (final word in segment.words) {
        if (word.timestampMs < 0 || word.timestampMs > mediaDurationMs) {
          throw RangeError(
            'Recognition timestamp ${word.timestampMs} is outside the source recording.',
          );
        }

        if (cursor >= scriptTokens.length) {
          if (!skippingRejectedAttempt) {
            rejected++;
            skippingRejectedAttempt = true;
          }
          openExclusion(word.timestampMs);
          continue;
        }

        final line = _matcher.matchNextLine(
          transcript: '',
          tokens: scriptTokens,
          currentIndex: cursor,
          isFinal: false,
        );
        final expected = line.expectedWords;
        if (expected.isEmpty) {
          throw StateError('The current script line contains no matchable words.');
        }

        final normalizedWord = TextNormalizer.clean(word.text);
        if (normalizedWord.isEmpty) continue;

        // After a rejected attempt, ignore its remaining words until a new
        // attempt visibly begins with the first word of the current script line.
        if (skippingRejectedAttempt && pending.isEmpty) {
          if (normalizedWord != expected.first) {
            openExclusion(word.timestampMs);
            continue;
          }
          skippingRejectedAttempt = false;
        }

        pending.add(TimedRecognitionWord(
          text: normalizedWord,
          timestampMs: word.timestampMs,
        ));

        final actual = pending
            .map((item) => TextNormalizer.clean(item.text))
            .where((item) => item.isNotEmpty)
            .toList(growable: false);

        final isPrefix = actual.length <= expected.length &&
            actual.asMap().entries.every(
                  (entry) => entry.value == expected[entry.key],
                );

        if (isPrefix && actual.length < expected.length) {
          continue;
        }

        if (isPrefix && actual.length == expected.length) {
          final startMs = pending.first.timestampMs;
          final endMs = (pending.last.timestampMs + _lastWordTailMs)
              .clamp(0, mediaDurationMs)
              .toInt();
          if (startMs >= 0 && endMs > startMs) {
            // Any earlier wrong attempt is excluded all the way up to this
            // verified retry. This may shorten pre-roll, but cannot retain the
            // unbounded tail of rejected speech.
            closeExclusionAt(startMs);
            accepted.add(AcceptedLineTiming(
              lineIndex: line.lineStartIndex,
              startMs: startMs,
              endMs: endMs,
            ));
            cursor = line.lineEndIndex;
            pending.clear();
            skippingRejectedAttempt = false;
          } else {
            rejected++;
            openExclusion(startMs);
            pending.clear();
            skippingRejectedAttempt = true;
          }
          continue;
        }

        // A changed, reordered or extra word rejects the current whole-line
        // attempt. Do not advance the script cursor or accept partial words.
        rejected++;
        openExclusion(pending.first.timestampMs);
        pending.clear();
        skippingRejectedAttempt = true;
      }
    }

    final pendingCount = pending.length;
    if (pending.isNotEmpty) {
      openExclusion(pending.first.timestampMs);
    }
    closeExclusionAt(mediaDurationMs);

    return MatchedLineAlignmentResult(
      acceptedLines: List.unmodifiable(accepted),
      excludedRanges: List.unmodifiable(excluded),
      rejectedAttemptCount: rejected,
      pendingWordCount: pendingCount,
    );
  }
}
