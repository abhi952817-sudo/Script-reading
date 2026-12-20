enum CameraFilterPreset { none, vivid, warm, cool, mono }

/// CameraX quality targets for Normal Video. CameraX may select a lower
/// supported quality on devices that cannot provide the requested target.
enum CameraVideoQuality { p480, p720, p1080, p2160, maxAvailable }

/// Standard frame rates exposed by the current CameraX recording path.
/// High-speed 90/120/240 FPS requires a separate HighSpeedVideoSession.
enum CameraFrameRate {
  auto,
  fps24,
  fps30,
  fps60;

  int? get framesPerSecond => switch (this) {
        CameraFrameRate.auto => null,
        CameraFrameRate.fps24 => 24,
        CameraFrameRate.fps30 => 30,
        CameraFrameRate.fps60 => 60,
      };
}

/// CameraX stabilization levels, filtered by the active camera's capabilities.
enum CameraStabilizationMode { off, level1, level2, level3 }

/// Final encoded video shape. Source keeps the camera's natural recording ratio.
enum CameraAspectRatio {
  source,
  landscape16x9,
  portrait9x16,
  square1x1;

  double? get ratio => switch (this) {
    CameraAspectRatio.source => null,
    CameraAspectRatio.landscape16x9 => 16 / 9,
    CameraAspectRatio.portrait9x16 => 9 / 16,
    CameraAspectRatio.square1x1 => 1,
  };
}

enum CameraCropMode { fit, fill }

enum DualCameraLayoutPreference { split, pictureInPicture }

/// Legacy presets retained to migrate older saved reader preferences.
enum ReaderFontWeight { light, normal, medium, bold }

enum FocusContentMode {
  automatic,
  oneWord,
  twoWords,
  oneLine,
  threeLines,
  paragraph,
}

/// Capture behavior for the camera recording screen.
enum MatchedRecordingMode { normalVideo, strictMatchedClips }

/// Determines which input is allowed to advance the reading position.
enum ReaderProgressionMode { voiceMatching, speedAutoScroll }

/// Teleprompter pace/layout profile for common creator formats. These profiles
/// do not change the actual encoded camera aspect ratio or video resolution.
enum PresenterProfile { standard, youtubeLong, instagramReels, vlog, videoPodcast }

extension PresenterProfileLabels on PresenterProfile {
  String get label => switch (this) {
        PresenterProfile.standard => 'Standard',
        PresenterProfile.youtubeLong => 'YouTube · Long video',
        PresenterProfile.instagramReels => 'Instagram Reels / Shorts',
        PresenterProfile.vlog => 'Vlog',
        PresenterProfile.videoPodcast => 'Video podcast',
      };

  String get description => switch (this) {
        PresenterProfile.standard => 'Balanced text size and pacing',
        PresenterProfile.youtubeLong => 'Measured pacing, clear sentence blocks and room for explanations',
        PresenterProfile.instagramReels => 'Short focus blocks and a quicker delivery pace',
        PresenterProfile.vlog => 'Conversational pacing with compact focus blocks',
        PresenterProfile.videoPodcast => 'Larger focus blocks and slower pacing for longer conversations',
      };

  String get deliveryGuidance => switch (this) {
        PresenterProfile.standard =>
          'Speak naturally at a steady pace. Pause briefly between complete ideas.',
        PresenterProfile.youtubeLong =>
          'Open with the topic, explain one point at a time, and pause after important examples.',
        PresenterProfile.instagramReels =>
          'State the hook early, use short phrases, emphasize the main point, and avoid rushing.',
        PresenterProfile.vlog =>
          'Use a conversational tone. Describe what is happening and leave natural pauses between moments.',
        PresenterProfile.videoPodcast =>
          'Use a measured pace, finish each thought, and leave room for a conversational response.',
      };
}

enum ScrollingHighlightStyle { standard, fadeLine, wordHighlight }

class ReaderSettings {
  final double fontSize, lineHeight, readFadeOpacity, autoScrollSpeed;
  final int readingSpeedWpm;
  final double focusAnchorPosition;
  final bool focusAnchorAuto;
  final int lookAheadWindow;
  final int focusWordCount;
  final int focusLineCount;
  final int preRollSeconds, postRollSeconds;
  final bool retainOriginalRecording;
  final MatchedRecordingMode matchedRecordingMode;
  final ReaderProgressionMode progressionMode;
  final PresenterProfile presenterProfile;
  final ReaderFontWeight fontWeight;
  final String localeId;
  final String timingProfileId;
  final CameraFilterPreset filterPreset;
  final FocusContentMode focusContentMode;
  final bool isFrontCamera, allowNetworkRecognition, autoScrollEnabled;
  final bool focusLineMode;
  final ScrollingHighlightStyle highlightStyle;
  final CameraVideoQuality videoQuality;
  final CameraFrameRate frameRate;
  final CameraStabilizationMode stabilizationMode;
  final CameraAspectRatio cameraAspectRatio;
  final CameraCropMode cameraCropMode;
  final DualCameraLayoutPreference dualCameraLayout;
  final double pipScale, pipHorizontalPosition, pipVerticalPosition;
  final int maximumRecordingDurationMinutes;
  final int recordingCountdownSeconds;
  final bool cameraGridEnabled;

  const ReaderSettings({
    this.fontSize = 24.0,
    this.lineHeight = 1.6,
    this.readFadeOpacity = 0.14,
    this.autoScrollSpeed = 32.0,
    this.readingSpeedWpm = 140,
    this.focusAnchorPosition = 0.5,
    this.focusAnchorAuto = true,
    this.autoScrollEnabled = true,
    this.focusLineMode = false,
    this.highlightStyle = ScrollingHighlightStyle.fadeLine,
    this.focusContentMode = FocusContentMode.automatic,
    this.focusWordCount = 3,
    this.focusLineCount = 1,
    this.preRollSeconds = 3,
    this.postRollSeconds = 3,
    this.retainOriginalRecording = true,
    this.matchedRecordingMode = MatchedRecordingMode.normalVideo,
    this.progressionMode = ReaderProgressionMode.speedAutoScroll,
    this.presenterProfile = PresenterProfile.standard,
    this.fontWeight = ReaderFontWeight.normal,
    this.lookAheadWindow = 8,
    this.localeId = 'auto',
    this.timingProfileId = 'none',
    this.filterPreset = CameraFilterPreset.none,
    this.isFrontCamera = true,
    this.allowNetworkRecognition = false,
    this.videoQuality = CameraVideoQuality.p720,
    this.frameRate = CameraFrameRate.auto,
    this.stabilizationMode = CameraStabilizationMode.off,
    this.cameraAspectRatio = CameraAspectRatio.source,
    this.cameraCropMode = CameraCropMode.fit,
    this.dualCameraLayout = DualCameraLayoutPreference.split,
    this.pipScale = 0.34,
    this.pipHorizontalPosition = 0.98,
    this.pipVerticalPosition = 0.98,
    this.maximumRecordingDurationMinutes = 0,
    this.recordingCountdownSeconds = 0,
    this.cameraGridEnabled = false,
  });

  /// Apply a creator profile while preserving language, camera, recording and
  /// progression-mode choices made elsewhere.
  ReaderSettings applyPresenterProfile(PresenterProfile profile) {
    final values = switch (profile) {
      PresenterProfile.standard => (
          fontSize: 24.0, lineHeight: 1.6, speed: 32.0, words: 3, lines: 1,
        ),
      PresenterProfile.youtubeLong => (
          fontSize: 27.0, lineHeight: 1.55, speed: 30.0, words: 3, lines: 2,
        ),
      PresenterProfile.instagramReels => (
          fontSize: 25.0, lineHeight: 1.4, speed: 42.0, words: 2, lines: 1,
        ),
      PresenterProfile.vlog => (
          fontSize: 25.0, lineHeight: 1.55, speed: 36.0, words: 3, lines: 1,
        ),
      PresenterProfile.videoPodcast => (
          fontSize: 28.0, lineHeight: 1.65, speed: 26.0, words: 4, lines: 2,
        ),
    };
    return copyWith(
      presenterProfile: profile,
      fontSize: values.fontSize,
      lineHeight: values.lineHeight,
      autoScrollSpeed: values.speed,
      focusWordCount: values.words,
      focusLineCount: values.lines,
      focusLineMode: true,
      focusAnchorAuto: true,
      focusAnchorPosition: 0.5,
      focusContentMode: FocusContentMode.automatic,
    );
  }

  ReaderSettings sanitized() {
    double bounded(double value, double fallback, double min, double max) =>
        value.isFinite ? value.clamp(min, max).toDouble() : fallback;

    final safeLocale = const {
      'auto', 'hi_IN', 'en_IN', 'en_US', 'bn_IN', 'pa_IN', 'gu_IN',
      'or_IN', 'ta_IN', 'te_IN', 'kn_IN', 'ml_IN', 'ur_IN', 'ja_JP',
      'zh_CN', 'ko_KR', 'th_TH',
    }.contains(localeId) ? localeId : 'auto';

    return ReaderSettings(
      fontSize: bounded(fontSize, 24, 16, 42),
      lineHeight: bounded(lineHeight, 1.6, 1.1, 2.2),
      readFadeOpacity: bounded(readFadeOpacity, 0.14, 0, 1),
      autoScrollSpeed: bounded(autoScrollSpeed, 32, 5, 100),
      readingSpeedWpm: readingSpeedWpm.clamp(80, 190).toInt(),
      focusAnchorPosition: bounded(focusAnchorPosition, 0.5, 0.15, 0.80),
      focusAnchorAuto: focusAnchorAuto,
      autoScrollEnabled: autoScrollEnabled,
      focusLineMode: focusLineMode,
      highlightStyle: highlightStyle,
      focusContentMode: focusContentMode,
      focusWordCount: focusWordCount.clamp(1, 10),
      focusLineCount: focusLineCount.clamp(1, 3),
      preRollSeconds: preRollSeconds.clamp(0, 5),
      postRollSeconds: postRollSeconds.clamp(0, 5),
      retainOriginalRecording: retainOriginalRecording,
      matchedRecordingMode: matchedRecordingMode,
      progressionMode: progressionMode,
      presenterProfile: presenterProfile,
      fontWeight: fontWeight,
      lookAheadWindow: lookAheadWindow.clamp(3, 20),
      localeId: safeLocale,
      timingProfileId: const {
        'none', 'fnjan_phase_1', 'fnjan_phase_2', 'fnjan_phase_3',
        'fnjan_phase_4', 'fnjan_phase_5',
      }.contains(timingProfileId) ? timingProfileId : 'none',
      filterPreset: filterPreset,
      isFrontCamera: isFrontCamera,
      allowNetworkRecognition: allowNetworkRecognition,
      videoQuality: videoQuality,
      frameRate: frameRate,
      stabilizationMode: stabilizationMode,
      cameraAspectRatio: cameraAspectRatio,
      cameraCropMode: cameraCropMode,
      dualCameraLayout: dualCameraLayout,
      pipScale: bounded(pipScale, 0.34, 0.18, 0.48),
      pipHorizontalPosition: bounded(pipHorizontalPosition, 0.98, 0.02, 0.98),
      pipVerticalPosition: bounded(pipVerticalPosition, 0.98, 0.02, 0.98),
      maximumRecordingDurationMinutes: maximumRecordingDurationMinutes.clamp(0, 180),
      recordingCountdownSeconds: const {0, 3, 4, 5, 6, 7, 8, 9, 10}.contains(recordingCountdownSeconds) ? recordingCountdownSeconds : 0,
      cameraGridEnabled: cameraGridEnabled,
    );
  }

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? readFadeOpacity,
    double? autoScrollSpeed,
    int? readingSpeedWpm,
    double? focusAnchorPosition,
    bool? focusAnchorAuto,
    int? lookAheadWindow,
    int? focusWordCount,
    int? focusLineCount,
    int? preRollSeconds,
    int? postRollSeconds,
    bool? retainOriginalRecording,
    MatchedRecordingMode? matchedRecordingMode,
    ReaderProgressionMode? progressionMode,
    PresenterProfile? presenterProfile,
    ReaderFontWeight? fontWeight,
    String? localeId,
    String? timingProfileId,
    CameraFilterPreset? filterPreset,
    FocusContentMode? focusContentMode,
    bool? isFrontCamera,
    bool? allowNetworkRecognition,
    bool? autoScrollEnabled,
    bool? focusLineMode,
    ScrollingHighlightStyle? highlightStyle,
    CameraVideoQuality? videoQuality,
    CameraFrameRate? frameRate,
    CameraStabilizationMode? stabilizationMode,
    CameraAspectRatio? cameraAspectRatio,
    CameraCropMode? cameraCropMode,
    DualCameraLayoutPreference? dualCameraLayout,
    double? pipScale,
    double? pipHorizontalPosition,
    double? pipVerticalPosition,
    int? maximumRecordingDurationMinutes,
    int? recordingCountdownSeconds,
    bool? cameraGridEnabled,
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    readFadeOpacity: readFadeOpacity ?? this.readFadeOpacity,
    autoScrollSpeed: autoScrollSpeed ?? this.autoScrollSpeed,
    readingSpeedWpm: readingSpeedWpm ?? this.readingSpeedWpm,
    focusAnchorPosition: focusAnchorPosition ?? this.focusAnchorPosition,
    focusAnchorAuto: focusAnchorAuto ?? this.focusAnchorAuto,
    autoScrollEnabled: autoScrollEnabled ?? this.autoScrollEnabled,
    focusLineMode: focusLineMode ?? this.focusLineMode,
    highlightStyle: highlightStyle ?? this.highlightStyle,
    focusContentMode: focusContentMode ?? this.focusContentMode,
    focusWordCount: focusWordCount ?? this.focusWordCount,
    focusLineCount: focusLineCount ?? this.focusLineCount,
    preRollSeconds: preRollSeconds ?? this.preRollSeconds,
    postRollSeconds: postRollSeconds ?? this.postRollSeconds,
    retainOriginalRecording: retainOriginalRecording ?? this.retainOriginalRecording,
    matchedRecordingMode: matchedRecordingMode ?? this.matchedRecordingMode,
    progressionMode: progressionMode ?? this.progressionMode,
    presenterProfile: presenterProfile ?? this.presenterProfile,
    fontWeight: fontWeight ?? this.fontWeight,
    lookAheadWindow: lookAheadWindow ?? this.lookAheadWindow,
    localeId: localeId ?? this.localeId,
    timingProfileId: timingProfileId ?? this.timingProfileId,
    filterPreset: filterPreset ?? this.filterPreset,
    isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    allowNetworkRecognition: allowNetworkRecognition ?? this.allowNetworkRecognition,
    videoQuality: videoQuality ?? this.videoQuality,
    frameRate: frameRate ?? this.frameRate,
    stabilizationMode: stabilizationMode ?? this.stabilizationMode,
    cameraAspectRatio: cameraAspectRatio ?? this.cameraAspectRatio,
    cameraCropMode: cameraCropMode ?? this.cameraCropMode,
    dualCameraLayout: dualCameraLayout ?? this.dualCameraLayout,
    pipScale: pipScale ?? this.pipScale,
    pipHorizontalPosition: pipHorizontalPosition ?? this.pipHorizontalPosition,
    pipVerticalPosition: pipVerticalPosition ?? this.pipVerticalPosition,
    maximumRecordingDurationMinutes: maximumRecordingDurationMinutes ?? this.maximumRecordingDurationMinutes,
    recordingCountdownSeconds: recordingCountdownSeconds ?? this.recordingCountdownSeconds,
    cameraGridEnabled: cameraGridEnabled ?? this.cameraGridEnabled,
  );
}
