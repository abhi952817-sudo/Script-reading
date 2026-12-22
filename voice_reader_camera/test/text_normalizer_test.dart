import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/utils/text_normalizer.dart';

void main() {
  group('TextNormalizer.clean', () {
    test('preserves Devanagari letters and combining marks', () {
      expect(TextNormalizer.clean('नमस्ते, दुनिया!'), 'नमस्ते दुनिया');
    });

    test('preserves Latin letters, digits and word spacing', () {
      expect(TextNormalizer.clean('Hello, WORLD! 42'), 'hello world 42');
    });

    test('removes optional Arabic pronunciation marks', () {
      expect(TextNormalizer.clean('مُحَمَّد'), 'محمد');
    });

    test('preserves Hindi matras and nukta while cleaning punctuation', () {
      expect(TextNormalizer.clean('क़िताब, नमस्ते!'), 'क़िताब नमस्ते');
    });

    test('removes punctuation without deleting Hindi matras', () {
      expect(TextNormalizer.clean('भारत। मेरा देश।'), 'भारत मेरा देश');
    });
  });

  group('TextNormalizer.tokenizeWords', () {
    test('splits on whitespace and ignores repeated whitespace', () {
      expect(
        TextNormalizer.tokenizeWords('  नमस्ते   दुनिया\nभारत  '),
        ['नमस्ते', 'दुनिया', 'भारत'],
      );
    });

    test('returns an empty list for blank input', () {
      expect(TextNormalizer.tokenizeWords('  \n  '), isEmpty);
    });
  });
}
