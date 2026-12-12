import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

enum StrictLineMatchStatus { pending, accepted, rejected, completed }

class StrictLineMatchResult {
  const StrictLineMatchResult({
    required this.status,
    required this.lineStartIndex,
    required this.lineEndIndex,
    required this.expectedWords,
    required this.actualWords,
  });

  final StrictLineMatchStatus status;
  final int lineStartIndex;
  final int lineEndIndex;
  final List<String> expectedWords;
  final List<String> actualWords;

  bool get isAccepted => status == StrictLineMatchStatus.accepted;
}

/// A line is accepted only when the final transcript contains the full
/// normalized lexical sequence with no missing, changed, reordered or extra words.
class StrictLineMatcherService {
  const StrictLineMatcherService();

  StrictLineMatchResult matchNextLine({
    required String transcript,
    required List<ScriptToken> tokens,
    required int currentIndex,
    required bool isFinal,
  }) {
    if (tokens.isEmpty || currentIndex >= tokens.length) {
      return const StrictLineMatchResult(
        status: StrictLineMatchStatus.completed,
        lineStartIndex: 0,
        lineEndIndex: 0,
        expectedWords: [],
        actualWords: [],
      );
    }

    final safeIndex = currentIndex.clamp(0, tokens.length - 1).toInt();
    var lineStart = safeIndex;
    while (lineStart > 0 && tokens[lineStart].lineBreaksBefore == 0) {
      lineStart--;
    }

    var lineEnd = lineStart + 1;
    while (lineEnd < tokens.length && tokens[lineEnd].lineBreaksBefore == 0) {
      lineEnd++;
    }

    final expectedWords = tokens.sublist(lineStart, lineEnd)
        .map((token) => TextNormalizer.clean(token.rawText))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    final actualWords = TextNormalizer.tokenizeWords(transcript)
        .map(TextNormalizer.clean)
        .where((word) => word.isNotEmpty)
        .toList(growable: false);

    if (!isFinal) {
      return StrictLineMatchResult(
        status: StrictLineMatchStatus.pending,
        lineStartIndex: lineStart,
        lineEndIndex: lineEnd,
        expectedWords: expectedWords,
        actualWords: actualWords,
      );
    }

    final matches = expectedWords.length == actualWords.length &&
        List.generate(expectedWords.length, (index) => index)
            .every((index) => expectedWords[index] == actualWords[index]);

    return StrictLineMatchResult(
      status: matches
          ? StrictLineMatchStatus.accepted
          : StrictLineMatchStatus.rejected,
      lineStartIndex: lineStart,
      lineEndIndex: lineEnd,
      expectedWords: expectedWords,
      actualWords: actualWords,
    );
  }
}
