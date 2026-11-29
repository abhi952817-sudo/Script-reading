import 'package:shared_preferences/shared_preferences.dart';
import '../models/reader_settings.dart';
class LocalAppStorage {
 static const _scriptKey='last_script_text',_fontSizeKey='font_size',_lineHeightKey='line_height',_fadeOpacityKey='read_fade_opacity',_lookAheadKey='look_ahead_window',_localeKey='speech_locale',_filterKey='camera_filter',_frontCameraKey='front_camera',_allowNetworkRecognitionKey='allow_network_speech_recognition',_autoScrollEnabledKey='auto_scroll_enabled',_autoScrollSpeedKey='auto_scroll_speed';
 final SharedPreferencesAsync _preferences=SharedPreferencesAsync();
 Future<String?> loadLastScript()=>_preferences.getString(_scriptKey);
 Future<void> saveLastScript(String script)=>_preferences.setString(_scriptKey,script);
 Future<ReaderSettings> loadSettings() async {
 final index=await _preferences.getInt(_filterKey)??0;final safe=index.clamp(0,CameraFilterPreset.values.length-1).toInt();
 return ReaderSettings(fontSize:await _preferences.getDouble(_fontSizeKey)??24,lineHeight:await _preferences.getDouble(_lineHeightKey)??1.6,readFadeOpacity:await _preferences.getDouble(_fadeOpacityKey)??0.14,lookAheadWindow:await _preferences.getInt(_lookAheadKey)??8,localeId:await _preferences.getString(_localeKey)??'hi_IN',filterPreset:CameraFilterPreset.values[safe],isFrontCamera:await _preferences.getBool(_frontCameraKey)??true,allowNetworkRecognition:await _preferences.getBool(_allowNetworkRecognitionKey)??false,autoScrollEnabled:await _preferences.getBool(_autoScrollEnabledKey)??true,autoScrollSpeed:await _preferences.getDouble(_autoScrollSpeedKey)??32.0);
 }
 Future<void> saveSettings(ReaderSettings s) async {
 await _preferences.setDouble(_fontSizeKey,s.fontSize);await _preferences.setDouble(_lineHeightKey,s.lineHeight);await _preferences.setDouble(_fadeOpacityKey,s.readFadeOpacity);await _preferences.setInt(_lookAheadKey,s.lookAheadWindow);await _preferences.setString(_localeKey,s.localeId);await _preferences.setInt(_filterKey,s.filterPreset.index);await _preferences.setBool(_frontCameraKey,s.isFrontCamera);await _preferences.setBool(_allowNetworkRecognitionKey,s.allowNetworkRecognition);await _preferences.setBool(_autoScrollEnabledKey,s.autoScrollEnabled);await _preferences.setDouble(_autoScrollSpeedKey,s.autoScrollSpeed);
 }
}