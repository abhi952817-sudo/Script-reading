enum CameraFilterPreset {
  none,
  vivid,
  warm,
  cool,
  mono,
}

class ReaderSettings {
  final double fontSize;
  final double lineHeight;
  final double readFadeOpacity;
  final int lookAheadWindow;
  final String localeId;
  final CameraFilterPreset filterPreset;
  final bool isFrontCamera;
  final bool allowNetworkRecognition;

  const ReaderSettings({
    this.fontSize = 24.0,
    this.lineHeight = 1.6,
    this.readFadeOpacity = 0.14,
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
    int? lookAheadWindow,
    String? localeId,
    CameraFilterPreset? filterPreset,
    bool? isFrontCamera,
    bool? allowNetworkRecognition,
  }) {
    return ReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      readFadeOpacity: readFadeOpacity ?? this.readFadeOpacity,
      lookAheadWindow: lookAheadWindow ?? this.lookAheadWindow,
      localeId: localeId ?? this.localeId,
      filterPreset: filterPreset ?? this.filterPreset,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      allowNetworkRecognition:
          allowNetworkRecognition ?? this.allowNetworkRecognition,
    );
  }
}
