import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('new installs default to automatic focus positioning', () async {
    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.5);
    expect(settings.highlightStyle, ScrollingHighlightStyle.fadeLine);
  });


  test('one and two line highlight preferences survive local persistence', () async {
    final storage = LocalAppStorage();
    const twoLines = ReaderSettings(focusLineCount: 2);
    await storage.saveSettings(twoLines);

    final loaded = await storage.loadSettings();
    expect(loaded.focusLineCount, 2);

    const oneLine = ReaderSettings(focusLineCount: 1);
    await storage.saveSettings(oneLine);
    expect((await storage.loadSettings()).focusLineCount, 1);
  });

  test('reading highlight style is shared and persists locally', () async {
    final storage = LocalAppStorage();
    await storage.saveSettings(const ReaderSettings(
      highlightStyle: ScrollingHighlightStyle.wordHighlight,
    ));
    expect((await storage.loadSettings()).highlightStyle,
        ScrollingHighlightStyle.wordHighlight);

    await storage.saveSettings(const ReaderSettings(
      highlightStyle: ScrollingHighlightStyle.fadeLine,
    ));
    expect((await storage.loadSettings()).highlightStyle,
        ScrollingHighlightStyle.fadeLine);
  });

  test('invalid stored highlight style index is safely clamped', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'reading_highlight_style': 999,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.highlightStyle, ScrollingHighlightStyle.values.last);
  });

  test('legacy default position migrates to automatic positioning', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'focus_anchor_position': 0.42,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.42);
  });

  test('legacy non-default position is preserved as a manual choice', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'focus_anchor_position': 0.68,
    });

    final settings = await LocalAppStorage().loadSettings();

    expect(settings.focusAnchorAuto, isFalse);
    expect(settings.focusAnchorPosition, 0.68);
  });

  test('explicit automatic preference takes precedence over legacy position', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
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

  test('Simple Reading WPM survives local persistence', () async {
    final storage = LocalAppStorage();
    await storage.saveSettings(const ReaderSettings(readingSpeedWpm: 175));
    expect((await storage.loadSettings()).readingSpeedWpm, 175);
  });

}
