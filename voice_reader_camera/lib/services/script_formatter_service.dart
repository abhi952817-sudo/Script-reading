/// Local text normalization for teleprompter reading.
/// Scripts are processed on-device. The formatter preserves wording while
/// converting common visible symbols into their spoken equivalents.
enum ScriptFormatMode { automatic, naturalSpeech, readCodeSymbols }

class ScriptFormatterService {
  const ScriptFormatterService();

  String formatForReading(
    String input, {
    String localeId = 'hi_IN',
    ScriptFormatMode mode = ScriptFormatMode.automatic,
  }) {
    if (input.trim().isEmpty) return '';
    final isHindi = localeId.toLowerCase().startsWith('hi');
    final selectedMode = mode == ScriptFormatMode.automatic
        ? (_looksLikeCode(input)
            ? ScriptFormatMode.readCodeSymbols
            : ScriptFormatMode.naturalSpeech)
        : mode;

    var text = _removePresentationMarkup(input);
    if (selectedMode == ScriptFormatMode.readCodeSymbols) {
      text = _expandCodeSymbols(text, isHindi: isHindi);
    } else {
      text = _expandNaturalSymbols(text, isHindi: isHindi);
    }

    final lines = text
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .map(
          (line) => selectedMode == ScriptFormatMode.readCodeSymbols
              ? line
              : _splitSentences(line),
        );
    return lines.join('\n').trim();
  }

  bool _looksLikeCode(String input) {
    if (RegExp(r'\x60{3}[\w+-]*\s*(?:\n|$)').hasMatch(input)) return true;
    final signals = RegExp(
      r'(^|\n)\s*(?:import|export|package|class|interface|enum|fun|function|def|void|const|let|var|val|final|return|if|else|for|while|switch)\b|=>|->|[{};]',
      multiLine: true,
      caseSensitive: false,
    ).allMatches(input).length;
    final wordCount = RegExp(r'\S+').allMatches(input).length;
    return signals >= 2 && signals >= (wordCount * 0.08).ceil();
  }

  String _removePresentationMarkup(String input) {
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

    // Preserve code contents and remove only Markdown fences/inline markers.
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
    return text;
  }

  String _expandNaturalSymbols(String text, {required bool isHindi}) {
    const number = r'(\d+(?:,\d{2,3})*(?:\.\d+)?)';
    text = text.replaceAllMapped(
      RegExp(number + r'\s*%'),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'प्रतिशत' : 'percent'),
    );
    text = text.replaceAllMapped(
      RegExp(r'₹\s*' + number),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'रुपये' : 'rupees'),
    );
    text = text.replaceAllMapped(
      RegExp(r'\$\s*' + number),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'डॉलर' : 'dollars'),
    );
    text = text.replaceAllMapped(
      RegExp(r'€\s*' + number),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'यूरो' : 'euros'),
    );
    text = text.replaceAllMapped(
      RegExp(r'£\s*' + number),
      (match) => (match[1] ?? '') + ' ' + (isHindi ? 'पाउंड' : 'pounds'),
    );

    text = text.replaceAll('&', isHindi ? ' और ' : ' and ');
    text = text.replaceAll('@', isHindi ? ' एट ' : ' at ');
    text = text.replaceAllMapped(
      RegExp(r'#(?=[A-Za-z0-9_])'),
      (_) => isHindi ? 'हैशटैग ' : 'hashtag ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<=\d)\s*\+\s*(?=\d)'),
      (_) => isHindi ? ' जोड़ ' : ' plus ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<=\s)<(?=\s)'),
      (_) => isHindi ? ' से छोटा ' : ' less than ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<=\s)>(?=\s)'),
      (_) => isHindi ? ' से बड़ा ' : ' greater than ',
    );
    return text;
  }

  String _expandCodeSymbols(String text, {required bool isHindi}) {
    final words = isHindi
        ? const <String, String>{
            '===': 'सख्ती से बराबर',
            '!==': 'सख्ती से बराबर नहीं',
            '==': 'बराबर',
            '!=': 'बराबर नहीं',
            '=>': 'एरो',
            '->': 'की ओर',
            '&&': 'और',
            '||': 'या',
            '<=': 'से छोटा या बराबर',
            '>=': 'से बड़ा या बराबर',
            '++': 'इन्क्रीमेंट',
            '--': 'डिक्रीमेंट',
            '+=': 'जोड़कर बराबर',
            '-=': 'घटाकर बराबर',
            '*=': 'गुणा करके बराबर',
            '/=': 'भाग देकर बराबर',
            '::': 'स्कोप सेपरेटर',
            '...': 'एलिप्सिस',
            '{': 'ओपन ब्रेसेस',
            '}': 'क्लोज ब्रेसेस',
            '(': 'ओपन पैरेंथेसिस',
            ')': 'क्लोज पैरेंथेसिस',
            '[': 'ओपन ब्रैकेट',
            ']': 'क्लोज ब्रैकेट',
            ',': 'कॉमा',
            ';': 'सेमीकोलन',
            ':': 'कोलन',
            '.': 'डॉट',
            '<': 'से छोटा',
            '>': 'से बड़ा',
            '=': 'बराबर',
            '!': 'नॉट',
            '&': 'और',
            '|': 'पाइप',
            '^': 'एक्स ओ आर',
            '~': 'बिटवाइज नॉट',
            '+': 'जोड़',
            '-': 'माइनस',
            '*': 'गुणा',
            '/': 'भाग',
            '%': 'मॉड्यूलो',
            '#': 'हैश',
            '@': 'एट',
            '?': 'क्वेश्चन मार्क',
            '\\': 'बैकस्लैश',
            '_': 'अंडरस्कोर',
            '"': 'डबल कोट',
            "'": 'सिंगल कोट',
          }
        : const <String, String>{
            '===': 'strictly equal to',
            '!==': 'not strictly equal to',
            '==': 'equals',
            '!=': 'not equal to',
            '=>': 'arrow',
            '->': 'to',
            '&&': 'and',
            '||': 'or',
            '<=': 'less than or equal to',
            '>=': 'greater than or equal to',
            '++': 'increment',
            '--': 'decrement',
            '+=': 'plus equals',
            '-=': 'minus equals',
            '*=': 'multiply equals',
            '/=': 'divide equals',
            '::': 'scope resolution',
            '...': 'ellipsis',
            '{': 'open brace',
            '}': 'close brace',
            '(': 'open parenthesis',
            ')': 'close parenthesis',
            '[': 'open bracket',
            ']': 'close bracket',
            ',': 'comma',
            ';': 'semicolon',
            ':': 'colon',
            '.': 'dot',
            '<': 'less than',
            '>': 'greater than',
            '=': 'equals',
            '!': 'not',
            '&': 'and',
            '|': 'pipe',
            '^': 'xor',
            '~': 'bitwise not',
            '+': 'plus',
            '-': 'minus',
            '*': 'times',
            '/': 'divided by',
            '%': 'modulo',
            '#': 'hash',
            '@': 'at',
            '?': 'question mark',
            '\\': 'backslash',
            '_': 'underscore',
            '"': 'double quote',
            "'": 'single quote',
          };
    final pattern = RegExp(
      r'''\d+(?:\.\d+)?|===|!==|==|!=|=>|->|&&|\|\||<=|>=|\+\+|--|\+=|-=|\*=|/=|::|\.\.\.|[{}()\[\],;:.<>!=&|^~+*/%#@?\\_'"-]''',
    );
    final output = StringBuffer();
    var offset = 0;
    for (final match in pattern.allMatches(text)) {
      output.write(text.substring(offset, match.start));
      final token = match[0]!;
      final spoken = words[token];
      if (spoken == null) {
        output.write(token);
      } else {
        output.write(' ');
        output.write(spoken);
        output.write(' ');
      }
      offset = match.end;
    }
    output.write(text.substring(offset));
    return output
        .toString()
        .replaceAll(RegExp(r'\\s+'), ' ')
        .trim();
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
