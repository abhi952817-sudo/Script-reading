import 'package:shared_preferences/shared_preferences.dart';

import '../models/reader_settings.dart';

class LocalAppStorage {
  static const _scriptKey = 'last_script_text';
  static const _fontSizeKey = 'font_size';
  static const _lineHeightKey = 'line_height';
  static const _fadeOpacityKey = 'read_fade_opacity';
  static const _lookAheadKey = 'look_ahead_window';
  static const _localeKey = 'speech_locale';
  static const _filterKey = 'camera_filter';
  static const _frontCameraKey = 'front_camera';
  static const _allowNetworkRecognitionKey = 'allow_network_speech_recognition';
  static const _autoScrollEnabledKey = 'auto_scroll_enabled';
  static const _autoScrollSpeedKey = 'auto_scroll_speed';
  static const _focusLineModeKey = 'focus_line_mode';
  static const _focusContentModeKey = 'focus_content_mode';

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<String?> loadLastScript() => _preferences.getString(_scriptKey);
  Future<void> saveLastScript(String script) => _preferences.setString(_scriptKey, script);

  Future<ReaderSettings> loadSettings() async {
    final filterIndex = await _preferences.getInt(_filterKey) ?? 0;
    final safeFilterIndex =
        filterIndex.clamp(0, CameraFilterPreset.values.length - 1).toInt();
    final focusModeIndex = await _preferences.getInt(_focusContentModeKey) ?? 0;
    final safeFocusModeIndex =
        focusModeIndex.clamp(0, FocusContentMode.values.length - 1).toInt();

    return ReaderSettings(
      fontSize: await _preferences.getDouble(_fontSizeKey) ?? 24,
      lineHeight: await _preferences.getDouble(_lineHeightKey) ?? 1.6,
      readFadeOpacity: await _preferences.getDouble(_fadeOpacityKey) ?? 0.14,
      lookAheadWindow: await _preferences.getInt(_lookAheadKey) ?? 8,
      localeId: await _preferences.getString(_localeKey) ?? 'hi_IN',
      filterPreset: CameraFilterPreset.values[safeFilterIndex],
      focusContentMode: FocusContentMode.values[safeFocusModeIndex],
      isFrontCamera: await _preferences.getBool(_frontCameraKey) ?? true,
      allowNetworkRecognition:
          await _preferences.getBool(_allowNetworkRecognitionKey) ?? false,
      autoScrollEnabled: await _preferences.getBool(_autoScrollEnabledKey) ?? true,
      autoScrollSpeed: await _preferences.getDouble(_autoScrollSpeedKey) ?? 32.0,
      focusLineMode: await _preferences.getBool(_focusLineModeKey) ?? false,
    ).sanitized();
  }

  Future<void> saveSettings(ReaderSettings settings) async {
    await _preferences.setDouble(_fontSizeKey, settings.fontSize);
    await _preferences.setDouble(_lineHeightKey, settings.lineHeight);
    await _preferences.setDouble(_fadeOpacityKey, settings.readFadeOpacity);
    await _preferences.setInt(_lookAheadKey, settings.lookAheadWindow);
    await _preferences.setString(_localeKey, settings.localeId);
    await _preferences.setInt(_filterKey, settings.filterPreset.index);
    await _preferences.setInt(_focusContentModeKey, settings.focusContentMode.index);
    await _preferences.setBool(_frontCameraKey, settings.isFrontCamera);
    await _preferences.setBool(
      _allowNetworkRecognitionKey,
      settings.allowNetworkRecognition,
    );
    await _preferences.setBool(_autoScrollEnabledKey, settings.autoScrollEnabled);
    await _preferences.setDouble(_autoScrollSpeedKey, settings.autoScrollSpeed);
    await _preferences.setBool(_focusLineModeKey, settings.focusLineMode);
  }
}
