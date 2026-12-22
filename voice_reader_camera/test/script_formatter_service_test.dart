import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/script_formatter_service.dart';

void main() {
  const formatter = ScriptFormatterService();

  test('removes Markdown decoration but preserves words and link labels', () {
    final result = formatter.formatForReading(
      '# परिचय\n\n**नमस्ते दुनिया।** [यहाँ पढ़ें](https://example.com)',
    );
    expect(result, contains('परिचय'));
    expect(result, contains('नमस्ते दुनिया।'));
    expect(result, contains('यहाँ पढ़ें'));
    expect(result, isNot(contains('https://example.com')));
    expect(result, isNot(contains('**')));
  });

  test('puts sentence endings on separate teleprompter lines', () {
    expect(
      formatter.formatForReading('पहला वाक्य। दूसरा वाक्य! तीसरा वाक्य?'),
      'पहला वाक्य।\nदूसरा वाक्य!\nतीसरा वाक्य?',
    );
  });

  test('keeps commas and expands Hindi symbols', () {
    expect(
      formatter.formatForReading('राशि ₹500, वृद्धि 20% और सेवा अच्छी है।'),
      'राशि 500 रुपये, वृद्धि 20 प्रतिशत और सेवा अच्छी है।',
    );
  });

  test('uses English symbol words in English scripts', () {
    expect(
      formatter.formatForReading(
        'Revenue is ₹500 & growth is 20%.',
        localeId: 'en_IN',
      ),
      'Revenue is 500 rupees and growth is 20 percent.',
    );
  });

  test('converts common HTML structure to readable text', () {
    expect(
      formatter.formatForReading('<p>Hello,</p><p>world.</p>'),
      'Hello,\nworld.',
    );
  });

  test('preserves code characters and decimal numbers', () {
    expect(
      formatter.formatForReading('Use value = 3.14 in the demo.'),
      'Use value = 3.14 in the demo.',
    );
  });

  test('reads code operators aloud when code format is selected', () {
    final output = const ScriptFormatterService().formatForReading(
      'val total = amount + 5 * 2;',
      localeId: 'en_IN',
      mode: ScriptFormatMode.readCodeSymbols,
    );

    expect(output, 'val total equals amount plus 5 times 2 semicolon');
  });

  test('automatic mode detects a simple source-code statement', () {
    final output = const ScriptFormatterService().formatForReading(
      'val total = amount + 5;',
      localeId: 'en_IN',
    );

    expect(output, 'val total equals amount plus 5 semicolon');
  });

  test('returns an empty string for an empty script', () {
    expect(formatter.formatForReading(' \n '), isEmpty);
  });
}
