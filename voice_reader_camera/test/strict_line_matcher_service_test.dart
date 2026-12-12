import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/script_loader_service.dart';
import 'package:voice_reader_camera/services/strict_line_matcher_service.dart';

void main() {
  const matcher = StrictLineMatcherService();
  final loader = ScriptLoaderService();

  test('accepts a complete Hindi line after punctuation normalization', () {
    final tokens = loader.parseFromString('नमस्ते, दुनिया! आज अच्छा है।\nअगली पंक्ति');
    final result = matcher.matchNextLine(
      transcript: 'नमस्ते दुनिया आज अच्छा है',
      tokens: tokens, currentIndex: 0, isFinal: true,
    );
    expect(result.status, StrictLineMatchStatus.accepted);
    expect(result.lineStartIndex, 0);
    expect(result.lineEndIndex, 5);
  });

  test('rejects extra, missing, changed and reordered words', () {
    final tokens = loader.parseFromString('first second third');
    for (final transcript in [
      'first second third extra',
      'first third',
      'first changed third',
      'second first third',
    ]) {
      final result = matcher.matchNextLine(
        transcript: transcript, tokens: tokens, currentIndex: 0, isFinal: true,
      );
      expect(result.status, StrictLineMatchStatus.rejected, reason: transcript);
    }
  });

  test('interim result is pending and cannot accept an incomplete line', () {
    final result = matcher.matchNextLine(
      transcript: 'one complete',
      tokens: loader.parseFromString('one complete line'),
      currentIndex: 0, isFinal: false,
    );
    expect(result.status, StrictLineMatchStatus.pending);
    expect(result.lineEndIndex, 3);
  });

  test('rejects transcripts crossing the next source line', () {
    final tokens = loader.parseFromString('first line\nsecond line');
    final combined = matcher.matchNextLine(
      transcript: 'first line second line',
      tokens: tokens, currentIndex: 0, isFinal: true,
    );
    final second = matcher.matchNextLine(
      transcript: 'second line', tokens: tokens, currentIndex: 2, isFinal: true,
    );
    expect(combined.status, StrictLineMatchStatus.rejected);
    expect(second.status, StrictLineMatchStatus.accepted);
    expect(second.lineStartIndex, 2);
  });

  test('reports completion at end of script or for an empty script', () {
    final tokens = loader.parseFromString('single line');
    expect(matcher.matchNextLine(
      transcript: '', tokens: tokens, currentIndex: tokens.length, isFinal: true,
    ).status, StrictLineMatchStatus.completed);
    expect(matcher.matchNextLine(
      transcript: 'ignored', tokens: const [], currentIndex: 0, isFinal: true,
    ).status, StrictLineMatchStatus.completed);
  });
}
