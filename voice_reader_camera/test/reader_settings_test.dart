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
  });
}
