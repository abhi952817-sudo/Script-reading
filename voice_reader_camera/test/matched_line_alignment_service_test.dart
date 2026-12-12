import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/matched_line_alignment_service.dart';
import 'package:voice_reader_camera/services/script_loader_service.dart';

void main() {
  final loader = ScriptLoaderService();
  const aligner = MatchedLineAlignmentService();

  TimedRecognitionSegment segment(List<(String, int)> words) =>
      TimedRecognitionSegment(words
          .map((word) => TimedRecognitionWord(
                text: word.$1,
                timestampMs: word.$2,
              ))
          .toList(growable: false));

  test('accepts exact complete lines in chronological order', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('first line\nsecond line'),
      segments: [
        segment([('first', 100), ('line', 350)]),
        segment([('second', 1000), ('line', 1300)]),
      ],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, hasLength(2));
    expect(result.acceptedLines[0].startMs, 100);
    expect(result.acceptedLines[0].endMs, 850);
    expect(result.acceptedLines[1].startMs, 1000);
    expect(result.rejectedAttemptCount, 0);
  });

  test('keeps an incomplete line pending across provider segments', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two'),
      segments: [
        segment([('one', 100)]),
        segment([('two', 400)]),
      ],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.rejectedAttemptCount, 0);
    expect(result.pendingWordCount, 0);
  });

  test('rejects changed and reordered words without advancing the script cursor', () {
    for (final words in [
      [('one', 100), ('changed', 300)],
      [('two', 100), ('one', 300)],
    ]) {
      final result = aligner.align(
        scriptTokens: loader.parseFromString('one two'),
        segments: [segment(words)],
        mediaDurationMs: 5000,
      );
      expect(result.acceptedLines, isEmpty, reason: words.toString());
      expect(result.rejectedAttemptCount, 1, reason: words.toString());
      expect(result.excludedRanges, hasLength(1), reason: words.toString());
      expect(result.excludedRanges.single.endMs, 5000);
    }
  });

  test('does not export extra words after the last scripted line', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two'),
      segments: [
        segment([('one', 100), ('two', 300), ('extra', 900)]),
      ],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.rejectedAttemptCount, 1);
    expect(result.excludedRanges, hasLength(1));
    expect(result.excludedRanges.single.startMs, 900);
    expect(result.excludedRanges.single.endMs, 5000);
  });

  test('matches multiple complete script lines returned in one provider segment', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('first line\nsecond line'),
      segments: [
        segment([
          ('first', 100), ('line', 250),
          ('second', 700), ('line', 900),
        ]),
      ],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, hasLength(2));
    expect(result.acceptedLines[0].lineIndex, 0);
    expect(result.acceptedLines[1].lineIndex, 2);
    expect(result.rejectedAttemptCount, 0);
    expect(result.pendingWordCount, 0);
  });

  test('rejects a wrong attempt and accepts a later retry in the same segment', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('correct line'),
      segments: [
        segment([
          ('wrong', 100), ('line', 300),
          ('correct', 1500), ('line', 1800),
        ]),
      ],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.acceptedLines.single.startMs, 1500);
    expect(result.rejectedAttemptCount, 1);
    expect(result.excludedRanges.single.startMs, 100);
    expect(result.excludedRanges.single.endMs, 1500);
  });

  test('keeps a missing final word pending and excludes it through source end', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two'),
      segments: [segment([('one', 100)])],
      mediaDurationMs: 5000,
    );

    expect(result.acceptedLines, isEmpty);
    expect(result.rejectedAttemptCount, 0);
    expect(result.pendingWordCount, 1);
    expect(result.excludedRanges, hasLength(1));
    expect(result.excludedRanges.single.startMs, 100);
    expect(result.excludedRanges.single.endMs, 5000);
  });

  test('excludes trailing rejected speech through the end of the source', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('correct line'),
      segments: [
        segment([
          ('correct', 100), ('line', 300),
          ('wrong', 1500), ('attempt', 1700),
        ]),
      ],
      mediaDurationMs: 9000,
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.rejectedAttemptCount, 1);
    expect(result.excludedRanges, hasLength(1));
    expect(result.excludedRanges.single.startMs, 1500);
    expect(result.excludedRanges.single.endMs, 9000);
  });

  test('rejects timestamps outside the source recording duration', () {
    expect(
      () => aligner.align(
        scriptTokens: loader.parseFromString('one two'),
        segments: [segment([('one', 6000)])],
        mediaDurationMs: 5000,
      ),
      throwsRangeError,
    );
  });


  test('live session emits an accepted line as soon as its last word arrives', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('first line\nsecond line'),
    );

    final first = session.addWord(
      const TimedRecognitionWord(text: 'first', timestampMs: 100),
    );
    expect(first.acceptedLine, isNull);
    expect(first.pendingWordCount, 1);
    expect(first.acceptedLineCount, 0);

    final second = session.addWord(
      const TimedRecognitionWord(text: 'line', timestampMs: 350),
    );
    expect(second.acceptedLine, isNotNull);
    expect(second.acceptedLine!.lineIndex, 0);
    expect(second.acceptedLine!.startMs, 100);
    expect(second.acceptedLine!.endMs, 850);
    expect(second.acceptedLineCount, 1);
    expect(second.isComplete, isFalse);
    expect(session.currentScriptIndex, 2);

    final result = session.finish(mediaDurationMs: 1000);
    expect(result.acceptedLines, hasLength(1));
    expect(result.acceptedLines.single.endMs, 850);
  });

  test('live session rejects a mismatch immediately and accepts a later retry', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('correct line'),
    );

    session.addWord(
      const TimedRecognitionWord(text: 'correct', timestampMs: 100),
    );
    final rejected = session.addWord(
      const TimedRecognitionWord(text: 'wrong', timestampMs: 300),
    );
    expect(rejected.rejectedAttempt, isTrue);
    expect(rejected.resolvedPendingStartMs, 100);
    expect(rejected.acceptedLineCount, 0);
    expect(rejected.pendingWordCount, 0);

    session.addWord(
      const TimedRecognitionWord(text: 'correct', timestampMs: 1500),
    );
    final accepted = session.addWord(
      const TimedRecognitionWord(text: 'line', timestampMs: 1800),
    );
    expect(accepted.acceptedLine, isNotNull);
    expect(accepted.acceptedLine!.startMs, 1500);

    final result = session.finish(mediaDurationMs: 3000);
    expect(result.acceptedLines, hasLength(1));
    expect(result.rejectedAttemptCount, 1);
    expect(result.excludedRanges.single.startMs, 100);
    expect(result.excludedRanges.single.endMs, 1500);
  });

  test('live session rejects a line before pending words exceed the hard cap', () {
    final words = List<String>.filled(
      LiveMatchedLineAlignmentSession.maxPendingWords + 1,
      'word',
    );
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString(words.join(' ')),
    );

    LiveAlignmentUpdate? lastUpdate;
    for (var index = 0; index < words.length; index++) {
      lastUpdate = session.addWord(TimedRecognitionWord(
        text: words[index],
        timestampMs: index * 100,
      ));
    }

    expect(lastUpdate!.rejectedAttempt, isTrue);
    expect(lastUpdate.resolvedPendingStartMs, 0);
    expect(lastUpdate.pendingWordCount, 0);
    expect(lastUpdate.acceptedLineCount, 0);
    final result = session.finish(mediaDurationMs: 30000);
    expect(result.acceptedLines, isEmpty);
    expect(result.rejectedAttemptCount, 1);
    expect(result.pendingWordCount, 0);
  });

  test('live session rejects a pending line that exceeds the time cap', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('first second'),
    );
    session.addWord(
      const TimedRecognitionWord(text: 'first', timestampMs: 100),
    );
    final rejected = session.addWord(
      const TimedRecognitionWord(text: 'second', timestampMs: 60101),
    );

    expect(rejected.rejectedAttempt, isTrue);
    expect(rejected.resolvedPendingStartMs, 100);
    expect(rejected.pendingWordCount, 0);
    expect(rejected.acceptedLineCount, 0);
    final result = session.finish(mediaDurationMs: 61000);
    expect(result.acceptedLines, isEmpty);
    expect(result.rejectedAttemptCount, 1);
  });

  test('live session accepts a line exactly at the pending time limit', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('first second'),
    );
    session.addWord(
      const TimedRecognitionWord(text: 'first', timestampMs: 100),
    );
    final accepted = session.addWord(
      const TimedRecognitionWord(text: 'second', timestampMs: 60100),
    );

    expect(accepted.acceptedLine, isNotNull);
    expect(accepted.acceptedLineCount, 1);
    expect(accepted.pendingWordCount, 0);
    expect(
      session.finish(mediaDurationMs: 61000).acceptedLines,
      hasLength(1),
    );
  });

  test('live session rejects non-chronological recognition timestamps', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('one two'),
    );
    session.addWord(
      const TimedRecognitionWord(text: 'one', timestampMs: 500),
    );
    expect(
      () => session.addWord(
        const TimedRecognitionWord(text: 'two', timestampMs: 400),
      ),
      throwsRangeError,
    );
  });

  test('live session cannot accept words after it is finalized', () {
    final session = aligner.startLiveSession(
      scriptTokens: loader.parseFromString('one two'),
    );
    session.finish(mediaDurationMs: 1000);
    expect(
      () => session.addWord(
        const TimedRecognitionWord(text: 'one', timestampMs: 100),
      ),
      throwsStateError,
    );
  });

}
