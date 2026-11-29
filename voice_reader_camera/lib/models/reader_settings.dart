enum CameraFilterPreset { none, vivid, warm, cool, mono }

class ReaderSettings {
  final double fontSize, lineHeight, readFadeOpacity, autoScrollSpeed;
  final int lookAheadWindow;
  final String localeId;
  final CameraFilterPreset filterPreset;
  final bool isFrontCamera, allowNetworkRecognition, autoScrollEnabled;
  final bool focusLineMode;

  const ReaderSettings({
    this.fontSize = 24.0,
    this.lineHeight = 1.6,
    this.readFadeOpacity = 0.14,
    this.autoScrollSpeed = 32.0,
    this.autoScrollEnabled = true,
    this.focusLineMode = false,
    this.lookAheadWindow = 8,
    this.localeId = 'hi_IN',
    this.filterPreset = CameraFilterPreset.none,
    this.isFrontCamera = true,
    this.allowNetworkRecognition = false,
  });

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? readFadeOpacity,
    double? autoScrollSpeed,
    int? lookAheadWindow,
    String? localeId,
    CameraFilterPreset? filterPreset,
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
    lookAheadWindow: lookAheadWindow ?? this.lookAheadWindow,
    localeId: localeId ?? this.localeId,
    filterPreset: filterPreset ?? this.filterPreset,
    isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    allowNetworkRecognition: allowNetworkRecognition ?? this.allowNetworkRecognition,
  );
}
