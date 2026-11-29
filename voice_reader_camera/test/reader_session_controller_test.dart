import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('restores the last script into the session controller', () async {
    final preferences = SharedPreferencesAsync();
    await preferences.setString('last_script_text', 'नमस्ते दुनिया');

    final controller = ReaderSessionController();
    await controller.initialize();

    expect(controller.lastScriptText, 'नमस्ते दुनिया');
    expect(controller.tokens.map((token) => token.rawText).toList(),
        ['नमस्ते', 'दुनिया']);
    controller.dispose();
  });

  test('saves a pasted script locally before completing the load', () async {
    final controller = ReaderSessionController();

    await controller.loadScriptFromText('Hello world');

    final preferences = SharedPreferencesAsync();
    expect(await preferences.getString('last_script_text'), 'Hello world');
    expect(controller.tokens.length, 2);
    controller.dispose();
  });

  test('persists reader settings and restores them on next launch', () async {
    final controller = ReaderSessionController();
    await controller.initialize();
    await controller.updateSettings(
      const ReaderSettings(fontSize: 32, localeId: 'en_US', lookAheadWindow: 12),
    );

    final nextLaunch = ReaderSessionController();
    await nextLaunch.initialize();

    expect(nextLaunch.settings.fontSize, 32);
    expect(nextLaunch.settings.localeId, 'en_US');
    expect(nextLaunch.settings.lookAheadWindow, 12);
    controller.dispose();
    nextLaunch.dispose();
  });
}
