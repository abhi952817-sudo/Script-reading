import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';

void main() {
  test('sanitizes invalid persisted reader settings', () {
    const settings = ReaderSettings(
      fontSize: double.infinity,
      lineHeight: -4,
      readFadeOpacity: 3,
      autoScrollSpeed: 0,
      lookAheadWindow: 99,
      localeId: 'invalid_locale',
    );

    final safe = settings.sanitized();

    expect(safe.fontSize, 24);
    expect(safe.lineHeight, 1.1);
    expect(safe.readFadeOpacity, 1);
    expect(safe.autoScrollSpeed, 5);
    expect(safe.lookAheadWindow, 20);
    expect(safe.localeId, 'hi_IN');
    expect(safe.focusContentMode, FocusContentMode.automatic);
  });

  test('copies selected focus content mode without changing other settings', () {
    const original = ReaderSettings(fontSize: 30, focusLineMode: true);
    final updated = original.copyWith(
      focusContentMode: FocusContentMode.paragraph,
    );

    expect(updated.focusContentMode, FocusContentMode.paragraph);
    expect(updated.fontSize, 30);
    expect(updated.focusLineMode, isTrue);
  });

  test('supports small and large font settings with every focus content mode', () {
    for (final mode in FocusContentMode.values) {
      final small = const ReaderSettings(fontSize: 16)
          .copyWith(focusContentMode: mode)
          .sanitized();
      final large = const ReaderSettings(fontSize: 42)
          .copyWith(focusContentMode: mode)
          .sanitized();

      expect(small.fontSize, 16);
      expect(large.fontSize, 42);
      expect(small.focusContentMode, mode);
      expect(large.focusContentMode, mode);
    }
  });
  test('focus word count and font weight stay independent of font size and speed', () {
    const original = ReaderSettings(
      fontSize: 30,
      autoScrollSpeed: 55,
      focusLineMode: true,
      focusWordCount: 4,
      fontWeight: ReaderFontWeight.light,
    );
    final updated = original.copyWith(focusWordCount: 9);
    expect(updated.focusWordCount, 9);
    expect(updated.fontWeight, ReaderFontWeight.light);
    expect(updated.fontSize, 30);
    expect(updated.autoScrollSpeed, 55);
    expect(updated.focusLineMode, isTrue);
  });

  test('focus word count is clamped to one through ten', () {
    expect(const ReaderSettings(focusWordCount: 0).sanitized().focusWordCount, 1);
    expect(const ReaderSettings(focusWordCount: 11).sanitized().focusWordCount, 10);
  });
}
