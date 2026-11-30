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

  test('accepts only exact complete lines in chronological order', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('first line\nsecond line'),
      segments: [
        segment([('first', 100), ('line', 350)]),
        segment([('second', 1000), ('line', 1300)]),
      ],
    );

    expect(result.acceptedLines, hasLength(2));
    expect(result.acceptedLines[0].startMs, 100);
    expect(result.acceptedLines[0].endMs, 850);
    expect(result.acceptedLines[1].startMs, 1000);
    expect(result.rejectedAttemptCount, 0);
  });

  test('keeps an incomplete line pending across recognition segments', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two'),
      segments: [
        segment([('one', 100)]),
        segment([('two', 400)]),
      ],
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.rejectedAttemptCount, 0);
    expect(result.pendingWordCount, 0);
  });

  test('rejects extra, changed and reordered words as whole attempts', () {
    for (final words in [
      [('one', 100), ('two', 300), ('extra', 500)],
      [('one', 100), ('changed', 300)],
      [('two', 100), ('one', 300)],
    ]) {
      final result = aligner.align(
        scriptTokens: loader.parseFromString('one two'),
        segments: [segment(words)],
      );
      expect(result.acceptedLines, isEmpty, reason: words.toString());
      expect(result.rejectedAttemptCount, 1, reason: words.toString());
      expect(result.excludedRanges, hasLength(1), reason: words.toString());
    }
  });

  test('keeps a missing final word pending instead of accepting a partial line', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two'),
      segments: [segment([('one', 100)])],
    );

    expect(result.acceptedLines, isEmpty);
    expect(result.rejectedAttemptCount, 0);
    expect(result.pendingWordCount, 1);
    expect(result.excludedRanges, hasLength(1));
  });

  test('rejects a wrong attempt and later accepts a complete retry', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('correct line'),
      segments: [
        segment([('wrong', 100), ('line', 300)]),
        segment([('correct', 1500), ('line', 1800)]),
      ],
    );

    expect(result.acceptedLines, hasLength(1));
    expect(result.acceptedLines.single.startMs, 1500);
    expect(result.rejectedAttemptCount, 1);
    expect(result.excludedRanges, hasLength(1));
    expect(result.excludedRanges.single.startMs, 100);
    expect(result.excludedRanges.single.endMs, 800);
  });

  test('records an unfinished final attempt as pending and excluded', () {
    final result = aligner.align(
      scriptTokens: loader.parseFromString('one two three'),
      segments: [segment([('one', 100), ('two', 400)])],
    );

    expect(result.acceptedLines, isEmpty);
    expect(result.pendingWordCount, 2);
    expect(result.excludedRanges, hasLength(1));
  });
}
