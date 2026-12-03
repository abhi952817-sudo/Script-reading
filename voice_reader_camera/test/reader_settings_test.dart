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
}
