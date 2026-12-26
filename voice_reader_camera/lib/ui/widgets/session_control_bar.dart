import 'package:material_ui/material_ui.dart';

/// Responsive hit-area size for the floating camera top toolbar.
class CameraToolbarMetrics {
  const CameraToolbarMetrics._();

  static const double compactWidthThreshold = 340;
  static const double compactActionExtent = 42;
  static const double regularActionExtent = 48;

  static double actionExtentForWidth(double availableWidth) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return compactActionExtent;
    }
    return availableWidth < compactWidthThreshold
        ? compactActionExtent
        : regularActionExtent;
  }
}

/// Height-aware spacing for the full-screen camera workspace.
class CameraScreenLayoutMetrics {
  const CameraScreenLayoutMetrics._();

  static double topSpacerForHeight(double availableHeight) {
    if (!availableHeight.isFinite || availableHeight <= 0) return 16;
    return (availableHeight * 0.095).clamp(16.0, 76.0).toDouble();
  }

  static double loaderMaxHeightForHeight(double availableHeight) {
    if (!availableHeight.isFinite || availableHeight <= 0) return 0;
    return (availableHeight * 0.30).clamp(0.0, 240.0).toDouble();
  }
}

/// Compact Word/Line selector. The visible dots stay small while each tap
/// target remains 48dp and exposes the selected state to accessibility.
class WordLineHighlightToggle extends StatelessWidget {
  const WordLineHighlightToggle({
    super.key,
    required this.lineMode,
    required this.onChanged,
  });

  final bool lineMode;
  final ValueChanged<bool> onChanged;

  Widget _dot({
    required bool selected,
    required String label,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: selected ? 10 : 8,
                height: selected ? 10 : 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Colors.white : Colors.white24,
                  border: Border.all(color: Colors.white, width: 0.8),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dot(
              selected: !lineMode,
              label: 'Word highlight',
              onTap: () => onChanged(false),
            ),
            _dot(
              selected: lineMode,
              label: 'Line highlight',
              onTap: () => onChanged(true),
            ),
          ],
        ),
        const Text(
          'Word / Line Highlight',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            shadows: [
              Shadow(color: Colors.black87, blurRadius: 5),
            ],
          ),
        ),
      ],
    );
  }
}


/// Camera middle-row controls shown in the approved full-screen HUD.
/// Blur and Color Grading remain visible but explicitly unavailable until
/// their real processing pipelines are implemented.
class CameraFeatureControls extends StatelessWidget {
  const CameraFeatureControls({
    super.key,
    required this.lineMode,
    required this.onHighlightModeChanged,
    required this.onUnavailableFeatureTap,
  });

  final bool lineMode;
  final ValueChanged<bool> onHighlightModeChanged;
  final ValueChanged<String> onUnavailableFeatureTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity > 80 && lineMode == false) {
              onHighlightModeChanged(true);
            } else if (velocity < -80 && lineMode == true) {
              onHighlightModeChanged(false);
            }
          },
          child: WordLineHighlightToggle(
            lineMode: lineMode,
            onChanged: onHighlightModeChanged,
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Background Blur unavailable',
              onPressed: () => onUnavailableFeatureTap('Background Blur'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 42, height: 36),
              color: Colors.white70,
              icon: const Icon(Icons.blur_on_rounded, size: 21),
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  onTap: () => onUnavailableFeatureTap('Background Blur'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Background Blur',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Color Grading unavailable',
              onPressed: () => onUnavailableFeatureTap('Color Grading'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 42, height: 36),
              color: Colors.white70,
              icon: const Icon(Icons.tune_rounded, size: 21),
            ),
          ],
        ),
      ],
    );
  }
}

class SessionControlBar extends StatelessWidget {
  const SessionControlBar({
    super.key,
    required this.isRecording,
    required this.recordButtonEnabled,
    required this.canPause,
    required this.isPaused,
    required this.isDpadExpanded,
    required this.isTimingScrollRunning,
    required this.onToggleRecord,
    required this.onTogglePause,
    required this.onOpenRecordings,
    required this.onOpenCameraQuickSettings,
    required this.onToggleCameraLens,
    required this.onOpenFilters,
    required this.onToggleDpad,
    required this.onToggleTimingScroll,
    required this.onMovePrevious,
    required this.onMoveNext,
    required this.onIncreaseSpeed,
    required this.onDecreaseSpeed,
    this.isPhotoMode = false,
    this.canTakePhoto = false,
    this.onCaptureModeChanged,
    this.onTakePhoto,
  });

  final bool isRecording;
  final bool recordButtonEnabled;
  final bool canPause;
  final bool isPaused;
  final bool isDpadExpanded;
  final bool isTimingScrollRunning;

  final VoidCallback onToggleRecord;
  final VoidCallback? onTogglePause;
  final VoidCallback onOpenRecordings;
  final VoidCallback onOpenCameraQuickSettings;
  final VoidCallback onToggleCameraLens;
  final VoidCallback onOpenFilters;
  final VoidCallback onToggleDpad;
  final VoidCallback onToggleTimingScroll;
  final VoidCallback onMovePrevious;
  final VoidCallback onMoveNext;
  final VoidCallback onIncreaseSpeed;
  final VoidCallback onDecreaseSpeed;
  final bool isPhotoMode;
  final bool canTakePhoto;
  final ValueChanged<bool>? onCaptureModeChanged;
  final VoidCallback? onTakePhoto;

  ButtonStyle get _iconStyle => IconButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        overlayColor: Colors.white12,
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  ButtonStyle get _dpadStyle => IconButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        overlayColor: Colors.white12,
        padding: EdgeInsets.zero,
        minimumSize: const Size(40, 26),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isDpadExpanded)
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: IconButton(
                      tooltip: 'Camera Filters',
                      onPressed: onOpenFilters,
                      style: _iconStyle,
                      icon: const Icon(
                        Icons.keyboard_double_arrow_left_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: isRecording
                          ? const SizedBox.shrink()
                          : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: isRecording ? null : () => onCaptureModeChanged?.call(true),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.photo_camera_outlined,
                                      color: isPhotoMode ? Colors.white : Colors.white54, size: 17),
                                    const SizedBox(width: 4),
                                    Text('PHOTO', style: TextStyle(
                                      color: isPhotoMode ? Colors.white : Colors.white70,
                                      fontSize: 13,
                                      fontWeight: isPhotoMode ? FontWeight.w600 : FontWeight.normal,
                                    )),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            InkWell(
                              onTap: isRecording ? null : () => onCaptureModeChanged?.call(false),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.videocam_outlined,
                                      color: isPhotoMode ? Colors.white54 : Colors.white, size: 17),
                                    const SizedBox(width: 4),
                                    Text('VIDEO', style: TextStyle(
                                      color: isPhotoMode ? Colors.white70 : Colors.white,
                                      fontSize: 13,
                                      fontWeight: isPhotoMode ? FontWeight.normal : FontWeight.w600,
                                    )),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: IconButton(
                      tooltip: 'Camera Quick Settings',
                      onPressed: onOpenCameraQuickSettings,
                      style: _iconStyle,
                      icon: const Icon(Icons.more_vert_rounded, size: 22),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 84,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Increase reading speed',
                    onPressed: onIncreaseSpeed,
                    style: _dpadStyle,
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 25),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Previous word',
                        onPressed: onMovePrevious,
                        style: _dpadStyle,
                        icon: const Icon(Icons.keyboard_arrow_left_rounded,
                            size: 25),
                      ),
                      IconButton(
                        tooltip: isTimingScrollRunning
                            ? 'Pause teleprompter'
                            : 'Start teleprompter',
                        onPressed: onToggleTimingScroll,
                        style: _dpadStyle,
                        icon: Icon(
                          isTimingScrollRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 25,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next word',
                        onPressed: onMoveNext,
                        style: _dpadStyle,
                        icon: const Icon(Icons.keyboard_arrow_right_rounded,
                            size: 25),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Decrease reading speed',
                    onPressed: onDecreaseSpeed,
                    style: _dpadStyle,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 25),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: 34,
            child: Center(
              child: IconButton(
                tooltip: isDpadExpanded ? 'Close D-pad' : 'Open D-pad',
                onPressed: onToggleDpad,
                style: _iconStyle,
                icon: Icon(
                  isDpadExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  size: 27,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Saved recordings',
                onPressed: isRecording ? null : onOpenRecordings,
                style: _iconStyle,
                icon: const Icon(Icons.photo_library_outlined, size: 25),
              ),
              if (canPause && onTogglePause != null)
                IconButton(
                  tooltip: isPaused ? 'Resume recording' : 'Pause recording',
                  onPressed: onTogglePause,
                  style: _iconStyle,
                  icon: Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 24,
                  ),
                )
              else
                const SizedBox(width: 48),
              IconButton(
                tooltip: isPhotoMode ? 'Take photo' : (isRecording ? 'Stop recording' : 'Start recording'),
                onPressed: !recordButtonEnabled ? null : (isPhotoMode ? (canTakePhoto ? onTakePhoto : null) : onToggleRecord),
                style: IconButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(54, 54),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPhotoMode ? Icons.camera_alt_rounded : (isRecording ? Icons.stop_rounded : Icons.circle),
                    color: Colors.white,
                    size: isPhotoMode ? 23 : (isRecording ? 21 : 25),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Switch front / rear camera',
                onPressed: onToggleCameraLens,
                style: _iconStyle,
                icon: const Icon(Icons.cameraswitch_outlined, size: 25),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
