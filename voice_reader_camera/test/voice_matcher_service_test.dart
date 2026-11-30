import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/services/voice_matcher_service.dart';
import 'package:voice_reader_camera/utils/text_normalizer.dart';

List<ScriptToken> tokensFor(String script) {
  final words = TextNormalizer.tokenizeWords(script);
  return List.generate(
    words.length,
    (index) => ScriptToken(
      index: index,
      rawText: words[index],
      normalized: TextNormalizer.clean(words[index]),
    ),
  );
}

void main() {
  const matcher = VoiceMatcherService(lookAheadWindow: 8);

  test('matches Hindi speech against a Devanagari script', () {
    final tokens = tokensFor('नमस्ते दुनिया भारत');
    final nextIndex = matcher.matchTranscript(
      transcript: 'नमस्ते, दुनिया।',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, 2);
  });

  test('matches English speech after punctuation normalization', () {
    final tokens = tokensFor('Welcome to the presentation');
    final nextIndex = matcher.matchTranscript(
      transcript: 'Welcome, to the',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, 3);
  });

  test('does not move when no script token matches', () {
    final tokens = tokensFor('आज मौसम अच्छा है');
    final nextIndex = matcher.matchTranscript(
      transcript: 'unrelated words',
      tokens: tokens,
      currentIndex: 1,
    );
    expect(nextIndex, 1);
  });

  test('advances to the completed state after matching the last word', () {
    final tokens = tokensFor('एक दो');
    final nextIndex = matcher.matchTranscript(
      transcript: 'एक दो',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, tokens.length);
  });

  test('handles an empty script safely', () {
    expect(
      matcher.matchTranscript(
        transcript: 'कोई भी शब्द',
        tokens: const [],
        currentIndex: 0,
      ),
      0,
    );
  });

  test('does not match a target word found only inside another word', () {
    final tokens = tokensFor('राम आज आए');
    final nextIndex = matcher.matchTranscript(
      transcript: 'परामर्श',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, 0);
  });

  test('does not match a longer spoken word to a shorter script token', () {
    final tokens = tokensFor('cat');
    final nextIndex = matcher.matchTranscript(
      transcript: 'catalog',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, 0);
  });

  test('matches a partial word only from its beginning', () {
    final tokens = tokensFor('नमस्ते दुनिया');
    final nextIndex = matcher.matchTranscript(
      transcript: 'नमस्',
      tokens: tokens,
      currentIndex: 0,
      allowPartial: true,
    );
    expect(nextIndex, 1);
  });

  test('does not match a one-character partial token even in preview mode', () {
    final tokens = tokensFor('hello');
    final nextIndex = matcher.matchTranscript(
      transcript: 'h',
      tokens: tokens,
      currentIndex: 0,
      allowPartial: true,
    );
    expect(nextIndex, 0);
  });

  test('defaults to exact matching unless preview mode is requested', () {
    final tokens = tokensFor('presentation');
    final nextIndex = matcher.matchTranscript(
      transcript: 'pre',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(nextIndex, 0);
  });

  test('reports only the script positions that actually matched', () {
    final tokens = tokensFor('alpha beta gamma delta');
    final matched = matcher.matchTranscriptIndices(
      transcript: 'alpha gamma',
      tokens: tokens,
      currentIndex: 0,
    );
    expect(matched, [0, 2]);
  });

  test('can disable partial matching for final speech results', () {
    final tokens = tokensFor('presentation');
    final nextIndex = matcher.matchTranscript(
      transcript: 'pre',
      tokens: tokens,
      currentIndex: 0,
      allowPartial: false,
    );
    expect(nextIndex, 0);
  });
}
