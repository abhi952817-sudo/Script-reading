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
    expect(safe.localeId, 'auto');
    expect(safe.focusContentMode, FocusContentMode.automatic);
    expect(safe.focusAnchorPosition, 0.5);
    expect(safe.focusAnchorAuto, isTrue);
  });

  test('Line is the default shared highlight style and Word copies independently', () {
    const defaults = ReaderSettings();
    expect(defaults.highlightStyle, ReaderHighlightStyle.line);

    final word = defaults.copyWith(highlightStyle: ReaderHighlightStyle.word);
    expect(word.highlightStyle, ReaderHighlightStyle.word);
    expect(word.fontSize, defaults.fontSize);
    expect(word.autoScrollSpeed, defaults.autoScrollSpeed);
    expect(word.sanitized().highlightStyle, ReaderHighlightStyle.word);
  });

  test('uses automatic script language selection by default', () {
    expect(const ReaderSettings().localeId, 'auto');
    expect(
      const ReaderSettings(localeId: 'ta_IN').sanitized().localeId,
      'ta_IN',
    );
  });

  test('clamps and copies the fixed reading anchor independently', () {
    expect(
      const ReaderSettings(focusAnchorPosition: 0.95).sanitized().focusAnchorPosition,
      0.80,
    );
    expect(
      const ReaderSettings(focusAnchorPosition: 0.05).sanitized().focusAnchorPosition,
      0.15,
    );
    const original = ReaderSettings(fontSize: 30, focusAnchorPosition: 0.42);
    final moved = original.copyWith(focusAnchorPosition: 0.68);
    expect(moved.focusAnchorPosition, 0.68);
    expect(moved.fontSize, 30);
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

  test('matched recording settings clamp buffers and preserve independent reading settings', () {
    const original = ReaderSettings(
      fontSize: 34,
      autoScrollSpeed: 48,
      focusWordCount: 7,
      matchedRecordingMode: MatchedRecordingMode.strictMatchedClips,
      preRollSeconds: 9,
      postRollSeconds: -1,
      retainOriginalRecording: false,
    );
    final safe = original.sanitized();

    expect(safe.matchedRecordingMode, MatchedRecordingMode.strictMatchedClips);
    expect(safe.preRollSeconds, 5);
    expect(safe.postRollSeconds, 0);
    expect(safe.retainOriginalRecording, isFalse);
    expect(safe.fontSize, 34);
    expect(safe.autoScrollSpeed, 48);
    expect(safe.focusWordCount, 7);
  });

  test('progression mode copies independently of display and recording preferences', () {
    const original = ReaderSettings(
      fontSize: 34,
      autoScrollSpeed: 61,
      focusWordCount: 7,
      matchedRecordingMode: MatchedRecordingMode.strictMatchedClips,
    );
    final voice = original.copyWith(
      progressionMode: ReaderProgressionMode.voiceMatching,
    );
    expect(voice.progressionMode, ReaderProgressionMode.voiceMatching);
    expect(voice.fontSize, 34);
    expect(voice.autoScrollSpeed, 61);
    expect(voice.focusWordCount, 7);
    expect(voice.matchedRecordingMode, MatchedRecordingMode.strictMatchedClips);
    expect(voice.copyWith(progressionMode: ReaderProgressionMode.speedAutoScroll)
        .progressionMode, ReaderProgressionMode.speedAutoScroll);
  });


  test('selected reference timing pattern survives sanitizing and copying', () {
    const initial = ReaderSettings(timingProfileId: 'fnjan_phase_2');
    expect(initial.sanitized().timingProfileId, 'fnjan_phase_2');
    expect(initial.copyWith(fontSize: 30).timingProfileId, 'fnjan_phase_2');
    expect(
      const ReaderSettings(timingProfileId: 'unknown').sanitized().timingProfileId,
      'none',
    );
  });

  test('normal video remains the backwards-compatible default', () {
    const settings = ReaderSettings();
    expect(settings.matchedRecordingMode, MatchedRecordingMode.normalVideo);
    expect(settings.preRollSeconds, 3);
    expect(settings.postRollSeconds, 3);
    expect(settings.retainOriginalRecording, isTrue);
  });

  test('switching recording mode does not reset reading preferences', () {
    const original = ReaderSettings(
      fontSize: 31,
      autoScrollSpeed: 63,
      focusWordCount: 6,
      focusLineMode: true,
    );
    final updated = original.copyWith(
      matchedRecordingMode: MatchedRecordingMode.strictMatchedClips,
      preRollSeconds: 2,
      postRollSeconds: 4,
    );

    expect(updated.fontSize, 31);
    expect(updated.autoScrollSpeed, 63);
    expect(updated.focusWordCount, 6);
    expect(updated.focusLineMode, isTrue);
  });


  test('automatic focus lane is the default and manual lane survives copying', () {
    const defaults = ReaderSettings();
    expect(defaults.focusAnchorAuto, isTrue);
    final manual = defaults.copyWith(
      focusAnchorPosition: 0.68,
      focusAnchorAuto: false,
    );
    expect(manual.focusAnchorAuto, isFalse);
    expect(manual.focusAnchorPosition, 0.68);
    final restored = manual.copyWith(focusAnchorAuto: true);
    expect(restored.focusAnchorAuto, isTrue);
    expect(restored.focusAnchorPosition, 0.68);
  });

  test('camera capture settings default to backwards-compatible values', () {
    const settings = ReaderSettings();
    expect(settings.cameraAspectRatio, CameraAspectRatio.source);
    expect(settings.cameraCropMode, CameraCropMode.fit);
    expect(settings.dualCameraLayout, DualCameraLayoutPreference.split);
    expect(settings.maximumRecordingDurationMinutes, 0);
    expect(settings.pipScale, 0.34);
  });

  test('recording countdown accepts supported presets and copies independently', () {
    const original = ReaderSettings(recordingCountdownSeconds: 5);
    expect(original.sanitized().recordingCountdownSeconds, 5);
    expect(
      const ReaderSettings(recordingCountdownSeconds: 6)
          .copyWith(recordingCountdownSeconds: 10)
          .recordingCountdownSeconds,
      10,
    );
    expect(
      const ReaderSettings(recordingCountdownSeconds: 42)
          .sanitized()
          .recordingCountdownSeconds,
      0,
    );
  });

  test('camera capture settings sanitize PiP bounds and recording duration', () {
    const unsafe = ReaderSettings(
      pipScale: 0.9,
      pipHorizontalPosition: -2,
      pipVerticalPosition: 3,
      maximumRecordingDurationMinutes: 500,
    );
    final safe = unsafe.sanitized();
    expect(safe.pipScale, 0.48);
    expect(safe.pipHorizontalPosition, 0.02);
    expect(safe.pipVerticalPosition, 0.98);
    expect(safe.maximumRecordingDurationMinutes, 180);
  });

  test('camera capture profile copies without resetting reader preferences', () {
    const original = ReaderSettings(fontSize: 33, autoScrollSpeed: 51);
    final updated = original.copyWith(
      cameraAspectRatio: CameraAspectRatio.portrait9x16,
      cameraCropMode: CameraCropMode.fill,
      dualCameraLayout: DualCameraLayoutPreference.pictureInPicture,
      pipScale: 0.42,
      maximumRecordingDurationMinutes: 30,
    );
    expect(updated.cameraAspectRatio, CameraAspectRatio.portrait9x16);
    expect(updated.cameraCropMode, CameraCropMode.fill);
    expect(updated.dualCameraLayout, DualCameraLayoutPreference.pictureInPicture);
    expect(updated.pipScale, 0.42);
    expect(updated.maximumRecordingDurationMinutes, 30);
    expect(updated.fontSize, 33);
    expect(updated.autoScrollSpeed, 51);
  });

}
