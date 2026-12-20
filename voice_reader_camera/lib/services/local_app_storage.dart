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
  static const _readingSpeedWpmKey = 'simple_reading_speed_wpm';
  static const _timingProfileKey = 'reader_timing_profile_id';
  static const _focusLineModeKey = 'focus_line_mode';
  static const _highlightStyleKey = 'reading_highlight_style';
  static const _focusContentModeKey = 'focus_content_mode';
  static const _focusWordCountKey = 'focus_word_count';
  static const _focusLineCountKey = 'focus_line_count';
  static const _focusAnchorPositionKey = 'focus_anchor_position';
  static const _focusAnchorAutoKey = 'focus_anchor_auto';
  static const _fontWeightKey = 'reader_font_weight';
  static const _matchedRecordingModeKey = 'matched_recording_mode';
  static const _progressionModeKey = 'reader_progression_mode';
  static const _presenterProfileKey = 'presenter_profile';
  static const _preRollSecondsKey = 'matched_recording_pre_roll_seconds';
  static const _postRollSecondsKey = 'matched_recording_post_roll_seconds';
  static const _retainOriginalRecordingKey = 'retain_original_recording';
  static const _videoQualityKey = 'camera_video_quality';
  static const _frameRateKey = 'camera_frame_rate';
  static const _stabilizationModeKey = 'camera_stabilization_mode';
  static const _cameraAspectRatioKey = 'camera_aspect_ratio';
  static const _cameraCropModeKey = 'camera_crop_mode';
  static const _dualCameraLayoutKey = 'dual_camera_layout';
  static const _pipScaleKey = 'dual_camera_pip_scale';
  static const _pipHorizontalPositionKey = 'dual_camera_pip_x';
  static const _pipVerticalPositionKey = 'dual_camera_pip_y';
  static const _maximumRecordingDurationKey = 'maximum_recording_duration_minutes';
  static const _recordingCountdownKey = 'recording_countdown_seconds';
  static const _cameraGridEnabledKey = 'camera_grid_enabled';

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
    final legacyFocusMode = FocusContentMode.values[safeFocusModeIndex];
    final migratedWordCount = switch (legacyFocusMode) {
      FocusContentMode.oneWord => 1,
      FocusContentMode.twoWords => 2,
      _ => 3,
    };
    final focusWordCount =
        await _preferences.getInt(_focusWordCountKey) ?? migratedWordCount;
    final highlightStyleIndex = await _preferences.getInt(_highlightStyleKey) ??
        ScrollingHighlightStyle.fadeLine.index;
    final safeHighlightStyleIndex = highlightStyleIndex
        .clamp(0, ScrollingHighlightStyle.values.length - 1).toInt();
    final storedFocusAnchorPosition =
        await _preferences.getDouble(_focusAnchorPositionKey);
    final storedFocusAnchorAuto =
        await _preferences.getBool(_focusAnchorAutoKey);
    // Before automatic positioning existed, 0.42 was the default. Preserve
    // any non-default legacy position as a manual user choice during upgrade.
    final migratedFocusAnchorAuto = storedFocusAnchorAuto ??
        (storedFocusAnchorPosition == null ||
            (storedFocusAnchorPosition - 0.42).abs() < 0.0001);
    final recordingModeIndex = await _preferences.getInt(_matchedRecordingModeKey) ?? 0;
    final safeRecordingModeIndex = recordingModeIndex
        .clamp(0, MatchedRecordingMode.values.length - 1).toInt();
    final progressionModeIndex = await _preferences.getInt(_progressionModeKey) ??
        ReaderProgressionMode.speedAutoScroll.index;
    final safeProgressionModeIndex = progressionModeIndex
        .clamp(0, ReaderProgressionMode.values.length - 1).toInt();
    final presenterProfileIndex =
        await _preferences.getInt(_presenterProfileKey) ?? PresenterProfile.standard.index;
    final safePresenterProfileIndex = presenterProfileIndex
        .clamp(0, PresenterProfile.values.length - 1).toInt();
    final fontWeightIndex = await _preferences.getInt(_fontWeightKey) ?? 1;
    final videoQualityIndex = await _preferences.getInt(_videoQualityKey) ??
        CameraVideoQuality.p720.index;
    final safeVideoQualityIndex = videoQualityIndex
        .clamp(0, CameraVideoQuality.values.length - 1).toInt();
    final frameRateIndex = await _preferences.getInt(_frameRateKey) ??
        CameraFrameRate.auto.index;
    final safeFrameRateIndex = frameRateIndex
        .clamp(0, CameraFrameRate.values.length - 1).toInt();
    final stabilizationIndex =
        await _preferences.getInt(_stabilizationModeKey) ??
            CameraStabilizationMode.off.index;
    final safeStabilizationIndex = stabilizationIndex
        .clamp(0, CameraStabilizationMode.values.length - 1).toInt();
    final safeFontWeightIndex =
        fontWeightIndex.clamp(0, ReaderFontWeight.values.length - 1).toInt();
    final aspectIndex = await _preferences.getInt(_cameraAspectRatioKey) ?? 0;
    final cropIndex = await _preferences.getInt(_cameraCropModeKey) ?? 0;
    final dualLayoutIndex = await _preferences.getInt(_dualCameraLayoutKey) ?? 0;
    final safeAspectIndex = aspectIndex.clamp(0, CameraAspectRatio.values.length - 1).toInt();
    final safeCropIndex = cropIndex.clamp(0, CameraCropMode.values.length - 1).toInt();
    final safeDualLayoutIndex = dualLayoutIndex.clamp(0, DualCameraLayoutPreference.values.length - 1).toInt();

    return ReaderSettings(
      fontSize: await _preferences.getDouble(_fontSizeKey) ?? 24,
      lineHeight: await _preferences.getDouble(_lineHeightKey) ?? 1.6,
      readFadeOpacity: await _preferences.getDouble(_fadeOpacityKey) ?? 0.14,
      lookAheadWindow: await _preferences.getInt(_lookAheadKey) ?? 8,
      localeId: await _preferences.getString(_localeKey) ?? 'auto',
      timingProfileId: await _preferences.getString(_timingProfileKey) ?? 'none',
      filterPreset: CameraFilterPreset.values[safeFilterIndex],
      focusContentMode: legacyFocusMode,
      focusWordCount: focusWordCount,
      focusLineCount: await _preferences.getInt(_focusLineCountKey) ?? 1,
      focusAnchorPosition: storedFocusAnchorPosition ?? 0.5,
      focusAnchorAuto: migratedFocusAnchorAuto,
      matchedRecordingMode: MatchedRecordingMode.values[safeRecordingModeIndex],
      progressionMode: ReaderProgressionMode.values[safeProgressionModeIndex],
      presenterProfile: PresenterProfile.values[safePresenterProfileIndex],
      preRollSeconds: await _preferences.getInt(_preRollSecondsKey) ?? 3,
      postRollSeconds: await _preferences.getInt(_postRollSecondsKey) ?? 3,
      retainOriginalRecording:
          await _preferences.getBool(_retainOriginalRecordingKey) ?? true,
      fontWeight: ReaderFontWeight.values[safeFontWeightIndex],
      isFrontCamera: await _preferences.getBool(_frontCameraKey) ?? true,
      allowNetworkRecognition:
          await _preferences.getBool(_allowNetworkRecognitionKey) ?? false,
      autoScrollEnabled: await _preferences.getBool(_autoScrollEnabledKey) ?? true,
      autoScrollSpeed: await _preferences.getDouble(_autoScrollSpeedKey) ?? 32.0,
      readingSpeedWpm: await _preferences.getInt(_readingSpeedWpmKey) ?? 140,
      focusLineMode: await _preferences.getBool(_focusLineModeKey) ?? false,
      highlightStyle: ScrollingHighlightStyle.values[safeHighlightStyleIndex],
      videoQuality: CameraVideoQuality.values[safeVideoQualityIndex],
      frameRate: CameraFrameRate.values[safeFrameRateIndex],
      stabilizationMode: CameraStabilizationMode.values[safeStabilizationIndex],
      cameraAspectRatio: CameraAspectRatio.values[safeAspectIndex],
      cameraCropMode: CameraCropMode.values[safeCropIndex],
      dualCameraLayout: DualCameraLayoutPreference.values[safeDualLayoutIndex],
      pipScale: await _preferences.getDouble(_pipScaleKey) ?? 0.34,
      pipHorizontalPosition: await _preferences.getDouble(_pipHorizontalPositionKey) ?? 0.98,
      pipVerticalPosition: await _preferences.getDouble(_pipVerticalPositionKey) ?? 0.98,
      maximumRecordingDurationMinutes: await _preferences.getInt(_maximumRecordingDurationKey) ?? 0,
      recordingCountdownSeconds: await _preferences.getInt(_recordingCountdownKey) ?? 0,
      cameraGridEnabled: await _preferences.getBool(_cameraGridEnabledKey) ?? false,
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
    await _preferences.setInt(_focusWordCountKey, settings.focusWordCount);
    await _preferences.setInt(_focusLineCountKey, settings.focusLineCount);
    await _preferences.setDouble(_focusAnchorPositionKey, settings.focusAnchorPosition);
    await _preferences.setBool(_focusAnchorAutoKey, settings.focusAnchorAuto);
    await _preferences.setInt(_matchedRecordingModeKey, settings.matchedRecordingMode.index);
    await _preferences.setInt(_progressionModeKey, settings.progressionMode.index);
    await _preferences.setInt(_presenterProfileKey, settings.presenterProfile.index);
    await _preferences.setInt(_preRollSecondsKey, settings.preRollSeconds);
    await _preferences.setInt(_postRollSecondsKey, settings.postRollSeconds);
    await _preferences.setBool(
      _retainOriginalRecordingKey,
      settings.retainOriginalRecording,
    );
    await _preferences.setInt(_fontWeightKey, settings.fontWeight.index);
    await _preferences.setBool(_frontCameraKey, settings.isFrontCamera);
    await _preferences.setBool(
      _allowNetworkRecognitionKey,
      settings.allowNetworkRecognition,
    );
    await _preferences.setBool(_autoScrollEnabledKey, settings.autoScrollEnabled);
    await _preferences.setDouble(_autoScrollSpeedKey, settings.autoScrollSpeed);
    await _preferences.setInt(_readingSpeedWpmKey, settings.readingSpeedWpm);
    await _preferences.setString(_timingProfileKey, settings.timingProfileId);
    await _preferences.setBool(_focusLineModeKey, settings.focusLineMode);
    await _preferences.setInt(_highlightStyleKey, settings.highlightStyle.index);
    await _preferences.setInt(_videoQualityKey, settings.videoQuality.index);
    await _preferences.setInt(_frameRateKey, settings.frameRate.index);
    await _preferences.setInt(_stabilizationModeKey, settings.stabilizationMode.index);
    await _preferences.setInt(_cameraAspectRatioKey, settings.cameraAspectRatio.index);
    await _preferences.setInt(_cameraCropModeKey, settings.cameraCropMode.index);
    await _preferences.setInt(_dualCameraLayoutKey, settings.dualCameraLayout.index);
    await _preferences.setDouble(_pipScaleKey, settings.pipScale);
    await _preferences.setDouble(_pipHorizontalPositionKey, settings.pipHorizontalPosition);
    await _preferences.setDouble(_pipVerticalPositionKey, settings.pipVerticalPosition);
    await _preferences.setInt(_maximumRecordingDurationKey, settings.maximumRecordingDurationMinutes);
    await _preferences.setInt(_recordingCountdownKey, settings.recordingCountdownSeconds);
    await _preferences.setBool(_cameraGridEnabledKey, settings.cameraGridEnabled);
  }
}

extension LocalAppStorageClearAll on LocalAppStorage {
  Future<void> clearAll() => _preferences.clear();
}

extension LocalAppStorageClearLastScript on LocalAppStorage {
  /// Removes the legacy single-script key only after it has been copied into
  /// the new Script Book file library successfully.
  Future<void> clearLastScript() =>
      _preferences.remove(LocalAppStorage._scriptKey);
}

extension LocalDeviceProfileStorage on LocalAppStorage {
  static const _profileNameKey = 'local_profile_name';
  static const _profileEmailKey = 'local_profile_email';

  Future<String?> loadProfileName() => _preferences.getString(_profileNameKey);
  Future<String?> loadProfileEmail() => _preferences.getString(_profileEmailKey);

  Future<void> saveLocalProfile({
    required String name,
    required String email,
  }) async {
    final safeName = name.trim();
    final safeEmail = email.trim();
    if (safeName.isEmpty) {
      await _preferences.remove(_profileNameKey);
    } else {
      await _preferences.setString(_profileNameKey, safeName);
    }
    if (safeEmail.isEmpty) {
      await _preferences.remove(_profileEmailKey);
    } else {
      await _preferences.setString(_profileEmailKey, safeEmail);
    }
  }
}
