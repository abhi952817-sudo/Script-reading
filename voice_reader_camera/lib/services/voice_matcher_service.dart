import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class VoiceMatcherService {
  final int lookAheadWindow;

  const VoiceMatcherService({this.lookAheadWindow = 8});

  int matchTranscript({
    required String transcript,
    required List<ScriptToken> tokens,
    required int currentIndex,
  }) {
    if (tokens.isEmpty) return 0;
    var nextIndex = currentIndex.clamp(0, tokens.length - 1).toInt();
    final spokenWords = TextNormalizer.tokenizeWords(transcript)
        .map(TextNormalizer.clean)
        .where((w) => w.isNotEmpty);

    for (final spoken in spokenWords) {
      final limit = (nextIndex + lookAheadWindow).clamp(0, tokens.length).toInt();
      for (int i = nextIndex; i < limit; i++) {
        final target = tokens[i].normalized;
        if (target.isEmpty) continue;

        final isMatch = target == spoken ||
            (spoken.length >= 3 && target.contains(spoken)) ||
            (target.length >= 3 && spoken.contains(target));

        if (isMatch) {
          nextIndex = (i + 1).clamp(0, tokens.length - 1).toInt();
          break;
        }
      }
    }

    return nextIndex;
  }
}
