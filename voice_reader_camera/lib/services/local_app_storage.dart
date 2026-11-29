import 'package:shared_preferences/shared_preferences.dart';

import '../models/reader_settings.dart';

/// Stores lightweight app data on this device only. No account or server.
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

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<String?> loadLastScript() => _preferences.getString(_scriptKey);
  Future<void> saveLastScript(String script) => _preferences.setString(_scriptKey, script);

  Future<ReaderSettings> loadSettings() async {
    final filterIndex = await _preferences.getInt(_filterKey) ?? 0;
    final safeFilterIndex = filterIndex.clamp(0, CameraFilterPreset.values.length - 1).toInt();
    return ReaderSettings(
      fontSize: await _preferences.getDouble(_fontSizeKey) ?? 24,
      lineHeight: await _preferences.getDouble(_lineHeightKey) ?? 1.6,
      readFadeOpacity: await _preferences.getDouble(_fadeOpacityKey) ?? 0.14,
      lookAheadWindow: await _preferences.getInt(_lookAheadKey) ?? 8,
      localeId: await _preferences.getString(_localeKey) ?? 'hi_IN',
      filterPreset: CameraFilterPreset.values[safeFilterIndex],
      isFrontCamera: await _preferences.getBool(_frontCameraKey) ?? true,
      allowNetworkRecognition:
          await _preferences.getBool(_allowNetworkRecognitionKey) ?? false,
    );
  }

  Future<void> saveSettings(ReaderSettings settings) async {
    await _preferences.setDouble(_fontSizeKey, settings.fontSize);
    await _preferences.setDouble(_lineHeightKey, settings.lineHeight);
    await _preferences.setDouble(_fadeOpacityKey, settings.readFadeOpacity);
    await _preferences.setInt(_lookAheadKey, settings.lookAheadWindow);
    await _preferences.setString(_localeKey, settings.localeId);
    await _preferences.setInt(_filterKey, settings.filterPreset.index);
    await _preferences.setBool(_frontCameraKey, settings.isFrontCamera);
    await _preferences.setBool(
      _allowNetworkRecognitionKey,
      settings.allowNetworkRecognition,
    );
  }
}
