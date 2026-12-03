/// Local script clean-up for teleprompter reading.
///
/// It preserves the user's wording, removes common presentation markup,
/// expands a few unambiguous symbols and puts sentence boundaries on new lines.
class ScriptFormatterService {
  const ScriptFormatterService();

  String formatForReading(String input, {String localeId = 'hi_IN'}) {
    if (input.trim().isEmpty) return '';
    final isHindi = localeId.toLowerCase().startsWith('hi');
    var text = input
        .replaceAll('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');

    text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    text = text.replaceAll(
      RegExp(r'</(?:p|div|li|h[1-6]|section|article|blockquote)\s*>',
          caseSensitive: false),
      '\n',
    );
    text = text.replaceAll(RegExp(r'<[a-zA-Z/][^>]*>'), '');

    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#160;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');

    text = text.replaceAllMapped(
      RegExp(r'!\[([^\]]*)\]\([^)]+\)'),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]+\)'),
      (match) => match[1] ?? '',
    );

    text = text.replaceAll(RegExp(r'^\s*\x60{3}[^\n]*$', multiLine: true), '');
    text = text.replaceAllMapped(
      RegExp(r'\x60([^\x60]+)\x60'),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'\*\*(.+?)\*\*', dotAll: true),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'__(.+?)__', dotAll: true),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'~~(.+?)~~', dotAll: true),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<!\w)\*(\S(?:.*?\S)?)\*(?!\w)', dotAll: true),
      (match) => match[1] ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<!\w)_(\S(?:.*?\S)?)_(?!\w)', dotAll: true),
      (match) => match[1] ?? '',
    );

    text = text
        .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^\s{0,3}>\s?', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), '')
        .replaceAll(
          RegExp(r'^\s*(?:-{3,}|\*{3,}|_{3,})\s*$', multiLine: true),
          '',
        );

    text = text.replaceAllMapped(
      RegExp(r'(\d[\d,]*(?:\.\d+)?)\s*%'),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'प्रतिशत' : 'percent'),
    );
    text = text.replaceAllMapped(
      RegExp(r'₹\s*(\d[\d,]*(?:\.\d+)?)'),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'रुपये' : 'rupees'),
    );
    text = text.replaceAll('&', isHindi ? ' और ' : ' and ');

    final lines = text
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .map(_splitSentences);
    return lines.join('\n').trim();
  }

  String _splitSentences(String line) {
    final output = StringBuffer();
    var index = 0;
    while (index < line.length) {
      final character = line[index];
      output.write(character);
      if (!_isSentenceBoundary(character) ||
          (character == '.' && _isAbbreviationOrDecimal(line, index))) {
        index++;
        continue;
      }
      var next = index + 1;
      while (next < line.length && _isClosingPunctuation(line[next])) {
        output.write(line[next]);
        next++;
      }
      if (next < line.length && line[next].trim().isEmpty) {
        while (next < line.length && line[next].trim().isEmpty) {
          next++;
        }
        if (next < line.length) {
          output.write('\n');
          index = next;
          continue;
        }
      }
      index++;
    }
    return output.toString();
  }

  bool _isSentenceBoundary(String value) =>
      value == '.' || value == '?' || value == '!' ||
      value == '।' || value == '॥';

  bool _isClosingPunctuation(String value) =>
      value == '"' || value == "'" || value == '”' ||
      value == '’' || value == ')' || value == ']' || value == '}';

  bool _isAbbreviationOrDecimal(String line, int periodIndex) {
    if (periodIndex > 0 &&
        periodIndex + 1 < line.length &&
        _isDigit(line[periodIndex - 1]) &&
        _isDigit(line[periodIndex + 1])) {
      return true;
    }
    final prefix = line.substring(0, periodIndex).trimRight().toLowerCase();
    if (prefix.endsWith('e.g') || prefix.endsWith('i.e')) return true;
    final word = RegExp(r'([a-z]{1,5})$').firstMatch(prefix)?.group(1);
    return const {'mr', 'mrs', 'ms', 'dr', 'prof', 'sr', 'jr', 'vs', 'etc'}
        .contains(word);
  }

  bool _isDigit(String value) => RegExp(r'[0-9]').hasMatch(value);
}
