import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('new installs default to automatic focus positioning', () async {
    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.5);
  });

  test('legacy default position migrates to automatic positioning', () async {
    SharedPreferences.setMockInitialValues({
      'focus_anchor_position': 0.42,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.42);
  });

  test('legacy non-default position is preserved as a manual choice', () async {
    SharedPreferences.setMockInitialValues({
      'focus_anchor_position': 0.68,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isFalse);
    expect(settings.focusAnchorPosition, 0.68);
  });

  test('explicit automatic preference takes precedence over legacy position', () async {
    SharedPreferences.setMockInitialValues({
      'focus_anchor_position': 0.68,
      'focus_anchor_auto': true,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.68);
  });

  test('manual and automatic choices survive local persistence', () async {
    final storage = LocalAppStorage();
    const manual = ReaderSettings(
      focusAnchorAuto: false,
      focusAnchorPosition: 0.73,
    );
    await storage.saveSettings(manual);

    final loadedManual = await storage.loadSettings();
    expect(loadedManual.focusAnchorAuto, isFalse);
    expect(loadedManual.focusAnchorPosition, 0.73);

    const automatic = ReaderSettings(
      focusAnchorAuto: true,
      focusAnchorPosition: 0.73,
    );
    await storage.saveSettings(automatic);

    final loadedAutomatic = await storage.loadSettings();
    expect(loadedAutomatic.focusAnchorAuto, isTrue);
    expect(loadedAutomatic.focusAnchorPosition, 0.73);
  });
}
