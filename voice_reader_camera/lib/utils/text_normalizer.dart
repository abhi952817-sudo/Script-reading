class TextNormalizer {
  // Keep letters, combining marks (matras/diacritics), numbers and whitespace
  // from every supported script instead of stripping non-Latin characters.
  static final RegExp _nonWordRegex = RegExp(
    r'[^\p{L}\p{M}\p{N}\s]',
    unicode: true,
  );

  static String clean(String input) {
    return input.toLowerCase().replaceAll(_nonWordRegex, '').trim();
  }

  static List<String> tokenizeWords(String rawText) {
    return rawText
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList();
  }
}
