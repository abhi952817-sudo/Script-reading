enum CameraFilterPreset { none, vivid, warm, cool, mono }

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
  final int lookAheadWindow;
  final int focusWordCount;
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

  const ReaderSettings({
    this.fontSize = 24.0,
    this.lineHeight = 1.6,
    this.readFadeOpacity = 0.14,
    this.autoScrollSpeed = 32.0,
    this.autoScrollEnabled = true,
    this.focusLineMode = false,
    this.focusContentMode = FocusContentMode.automatic,
    this.focusWordCount = 3,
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
      autoScrollEnabled: autoScrollEnabled,
      focusLineMode: focusLineMode,
      focusContentMode: focusContentMode,
      focusWordCount: focusWordCount.clamp(1, 10),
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
    );
  }

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? readFadeOpacity,
    double? autoScrollSpeed,
    int? lookAheadWindow,
    int? focusWordCount,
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
  }) => ReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    readFadeOpacity: readFadeOpacity ?? this.readFadeOpacity,
    autoScrollSpeed: autoScrollSpeed ?? this.autoScrollSpeed,
    autoScrollEnabled: autoScrollEnabled ?? this.autoScrollEnabled,
    focusLineMode: focusLineMode ?? this.focusLineMode,
    focusContentMode: focusContentMode ?? this.focusContentMode,
    focusWordCount: focusWordCount ?? this.focusWordCount,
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
  );
}
