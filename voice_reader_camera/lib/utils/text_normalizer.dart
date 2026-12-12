class TextNormalizer {
  // Keep letters, combining marks (matras/diacritics), numbers and whitespace
  // from every supported script instead of stripping non-Latin characters.
  static final RegExp _nonWordRegex = RegExp(
    r'[^\p{L}\p{M}\p{N}\s]',
    unicode: true,
  );

  // Arabic tashkeel and tatweel are optional pronunciation/ornamental marks.
  // Removing them avoids false mismatches without removing meaningful letters
  // or Indic vowel signs (matras).
  static final RegExp _optionalArabicMarks = RegExp(r'[\u0640\u064B-\u065F\u0670]');

  static String clean(String input) {
    return input
        .toLowerCase()
        .replaceAll(_optionalArabicMarks, '')
        .replaceAll(_nonWordRegex, '')
        .trim();
  }

  static List<String> tokenizeWords(String rawText) {
    return rawText
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList();
  }
}
