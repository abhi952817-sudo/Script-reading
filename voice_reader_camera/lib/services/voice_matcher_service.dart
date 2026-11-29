import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class VoiceMatcherService {
  final int lookAheadWindow;

  const VoiceMatcherService({this.lookAheadWindow = 8});

  List<int> matchTranscriptIndices({
    required String transcript,
    required List<ScriptToken> tokens,
    required int currentIndex,
  }) {
    if (tokens.isEmpty) return const [];

    var nextIndex = currentIndex.clamp(0, tokens.length).toInt();
    final matchedIndices = <int>[];
    final spokenWords = TextNormalizer.tokenizeWords(transcript)
        .map(TextNormalizer.clean)
        .where((word) => word.isNotEmpty);

    for (final spoken in spokenWords) {
      final limit = (nextIndex + lookAheadWindow)
          .clamp(0, tokens.length)
          .toInt();
      for (var i = nextIndex; i < limit; i++) {
        final target = tokens[i].normalized;
        if (target.isEmpty) continue;

        final isMatch = target == spoken ||
            (spoken.length >= 3 && target.startsWith(spoken)) ||
            (target.length >= 3 && spoken.startsWith(target));

        if (isMatch) {
          matchedIndices.add(i);
          nextIndex = i + 1;
          break;
        }
      }
    }
    return matchedIndices;
  }

  int matchTranscript({
    required String transcript,
    required List<ScriptToken> tokens,
    required int currentIndex,
  }) {
    final matched = matchTranscriptIndices(
      transcript: transcript,
      tokens: tokens,
      currentIndex: currentIndex,
    );
    if (matched.isEmpty) {
      return currentIndex.clamp(0, tokens.length).toInt();
    }
    return matched.last + 1;
  }
}
