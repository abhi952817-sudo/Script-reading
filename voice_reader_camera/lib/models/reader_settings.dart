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

class ReaderSettings {
  final double fontSize, lineHeight, readFadeOpacity, autoScrollSpeed;
  final double focusAnchorPosition;
  final bool focusAnchorAuto;
  final int lookAheadWindow;
  final int focusWordCount;
  final int focusLineCount;
  final int preRollSeconds, postRollSeconds;
  final bool retainOriginalRecording;
  final MatchedRecordingMode matchedRecordingMode;
  final ReaderProgressionMode progressionMode;
  final ReaderFontWeight fontWeight;
  final String localeId;
  final CameraFilterPreset filterPreset;
  final FocusContentMode focusContentMode;
  final bool isFrontCamera, allowNetworkRecognition, autoScrollEnabled;
  final bool focusLineMode;
  final CameraVideoQuality videoQuality;
  final CameraFrameRate frameRate;
  final CameraStabilizationMode stabilizationMode;

  const ReaderSettings({
    this.fontSize = 24.0,
    this.lineHeight = 1.6,
    this.readFadeOpacity = 0.14,
    this.autoScrollSpeed = 32.0,
    this.focusAnchorPosition = 0.5,
    this.focusAnchorAuto = true,
    this.autoScrollEnabled = true,
    this.focusLineMode = false,
    this.focusContentMode = FocusContentMode.automatic,
    this.focusWordCount = 3,
    this.focusLineCount = 1,
    this.preRollSeconds = 3,
    this.postRollSeconds = 3,
    this.retainOriginalRecording = true,
    this.matchedRecordingMode = MatchedRecordingMode.normalVideo,
    this.progressionMode = ReaderProgressionMode.speedAutoScroll,
    this.fontWeight = ReaderFontWeight.normal,
    this.lookAheadWindow = 8,
    this.localeId = 'hi_IN',
    this.filterPreset = CameraFilterPreset.none,
    this.isFrontCamera = true,
    this.allowNetworkRecognition = false,
    this.videoQuality = CameraVideoQuality.p720,
    this.frameRate = CameraFrameRate.auto,
    this.stabilizationMode = CameraStabilizationMode.off,
  });

  ReaderSettings sanitized() {
    double bounded(double value, double fallback, double min, double max) =>
        value.isFinite ? value.clamp(min, max).toDouble() : fallback;

    final safeLocale = const {'hi_IN', 'en_IN', 'en_US'}.contains(localeId)
        ? localeId
        : 'hi_IN';

    return ReaderSettings(
      fontSize: bounded(fontSize, 24, 16, 42),
      lineHeight: bounded(lineHeight, 1.6, 1.1, 2.2),
      readFadeOpacity: bounded(readFadeOpacity, 0.14, 0, 1),
      autoScrollSpeed: bounded(autoScrollSpeed, 32, 5, 100),
      focusAnchorPosition: bounded(focusAnchorPosition, 0.5, 0.15, 0.80),
      focusAnchorAuto: focusAnchorAuto,
      autoScrollEnabled: autoScrollEnabled,
      focusLineMode: focusLineMode,
      focusContentMode: focusContentMode,
      focusWordCount: focusWordCount.clamp(1, 10),
      focusLineCount: focusLineCount.clamp(1, 2),
      preRollSeconds: preRollSeconds.clamp(0, 5),
      postRollSeconds: postRollSeconds.clamp(0, 5),
      retainOriginalRecording: retainOriginalRecording,
      matchedRecordingMode: matchedRecordingMode,
      progressionMode: progressionMode,
      fontWeight: fontWeight,
      lookAheadWindow: lookAheadWindow.clamp(3, 20),
      localeId: safeLocale,
      filterPreset: filterPreset,
      isFrontCamera: isFrontCamera,
      allowNetworkRecognition: allowNetworkRecognition,
      videoQuality: videoQuality,
      frameRate: frameRate,
      stabilizationMode: stabilizationMode,
    );
  }

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? readFadeOpacity,
    double? autoScrollSpeed,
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
    ReaderFontWeight? fontWeight,
    String? localeId,
    CameraFilterPreset? filterPreset,
    FocusContentMode? focusContentMode,
    bool? isFrontCamera,
    bool? allowNetworkRecognition,
    bool? autoScrollEnabled,
    bool? focusLineMode,
    CameraVideoQuality? videoQuality,
    CameraFrameRate? frameRate,
    CameraStabilizationMode? stabilizationMode,
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    readFadeOpacity: readFadeOpacity ?? this.readFadeOpacity,
    autoScrollSpeed: autoScrollSpeed ?? this.autoScrollSpeed,
    focusAnchorPosition: focusAnchorPosition ?? this.focusAnchorPosition,
    focusAnchorAuto: focusAnchorAuto ?? this.focusAnchorAuto,
    autoScrollEnabled: autoScrollEnabled ?? this.autoScrollEnabled,
    focusLineMode: focusLineMode ?? this.focusLineMode,
    focusContentMode: focusContentMode ?? this.focusContentMode,
    focusWordCount: focusWordCount ?? this.focusWordCount,
    focusLineCount: focusLineCount ?? this.focusLineCount,
    preRollSeconds: preRollSeconds ?? this.preRollSeconds,
    postRollSeconds: postRollSeconds ?? this.postRollSeconds,
    retainOriginalRecording: retainOriginalRecording ?? this.retainOriginalRecording,
    matchedRecordingMode: matchedRecordingMode ?? this.matchedRecordingMode,
    progressionMode: progressionMode ?? this.progressionMode,
    fontWeight: fontWeight ?? this.fontWeight,
    lookAheadWindow: lookAheadWindow ?? this.lookAheadWindow,
    localeId: localeId ?? this.localeId,
    filterPreset: filterPreset ?? this.filterPreset,
    isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    allowNetworkRecognition: allowNetworkRecognition ?? this.allowNetworkRecognition,
    videoQuality: videoQuality ?? this.videoQuality,
    frameRate: frameRate ?? this.frameRate,
    stabilizationMode: stabilizationMode ?? this.stabilizationMode,
  );
}
