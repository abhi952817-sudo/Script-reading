import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class VoiceMatcherService {
  final int lookAheadWindow;

  const VoiceMatcherService({this.lookAheadWindow = 8});

  List<int> matchTranscriptIndices({
    required String transcript,
    required List<ScriptToken> tokens,
    required int currentIndex,
    bool allowPartial = false,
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

        // A complete spoken word must never match a shorter script token
        // merely because the longer word starts with that token (cat/catalog).
        // Prefix matching is preview-only and only in the safe direction:
        // the transcript may contain the beginning of the expected word.
        final isExactMatch = target == spoken;
        final isPartialPrefixMatch = allowPartial &&
            spoken.runes.length >= 2 &&
            target.startsWith(spoken);
        if (isExactMatch || isPartialPrefixMatch) {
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
    bool allowPartial = false,
  }) {
    final matched = matchTranscriptIndices(
      transcript: transcript,
      tokens: tokens,
      currentIndex: currentIndex,
      allowPartial: allowPartial,
    );
    if (matched.isEmpty) {
      return currentIndex.clamp(0, tokens.length).toInt();
    }
    return matched.last + 1;
  }
}
