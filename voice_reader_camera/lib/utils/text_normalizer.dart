class TextNormalizer {
  static final RegExp _nonWordRegex = RegExp(r'[^a-zA-Z0-9\s]');

  static String clean(String input) {
    return input.toLowerCase().replaceAll(_nonWordRegex, '').trim();
  }

  static List<String> tokenizeWords(String rawText) {
    return rawText
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.trim().isNotEmpty)
        .toList();
  }
}
