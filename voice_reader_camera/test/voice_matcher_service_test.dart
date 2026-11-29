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

  test('advances to the completed state after matching the last word', () {\n    final tokens = tokensFor('एक दो');\n\n    final nextIndex = matcher.matchTranscript(\n      transcript: 'एक दो',\n      tokens: tokens,\n      currentIndex: 0,\n    );\n\n    expect(nextIndex, tokens.length);\n  });\n\n  test('handles an empty script safely', () {
    expect(
      matcher.matchTranscript(
        transcript: 'कोई भी शब्द',
        tokens: const [],
        currentIndex: 0,
      ),
      0,
    );
  });
}
