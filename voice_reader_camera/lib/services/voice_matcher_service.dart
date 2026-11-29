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

    // Allow tokens.length to represent the completed-script state.
    var nextIndex = currentIndex.clamp(0, tokens.length).toInt();
    final spokenWords = TextNormalizer.tokenizeWords(transcript)
        .map(TextNormalizer.clean)
        .where((word) => word.isNotEmpty);

    for (final spoken in spokenWords) {
      final limit = (nextIndex + lookAheadWindow)
          .clamp(0, tokens.length)
          .toInt();
      for (int i = nextIndex; i < limit; i++) {
        final target = tokens[i].normalized;
        if (target.isEmpty) continue;

        // Match complete words or a recognized prefix only. Interior substring
        // matches cause false progress (for example, 'राम' inside 'परामर्श').
        final isMatch = target == spoken ||
            (spoken.length >= 3 && target.startsWith(spoken)) ||
            (target.length >= 3 && spoken.startsWith(target));

        if (isMatch) {
          nextIndex = i + 1;
          break;
        }
      }
    }

    return nextIndex;
  }
}
