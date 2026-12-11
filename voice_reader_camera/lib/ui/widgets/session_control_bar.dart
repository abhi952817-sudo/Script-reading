import 'package:material_ui/material_ui.dart';

class SessionControlBar extends StatelessWidget {
  final bool isListening;
  final bool isRecording;
  final bool isPhotoMode;
  final bool canTakePhoto;
  final ValueChanged<bool>? onCaptureModeChanged;
  final VoidCallback? onTakePhoto;
  final VoidCallback onPickFile;
  final VoidCallback onToggleListen;
  final VoidCallback onToggleRecord;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenRecordings;
  final VoidCallback? onOpenQuickControls;
  final VoidCallback? onSwitchCamera;
  final bool isTimingScrollRunning;
  final VoidCallback? onToggleTimingScroll;
  final ValueChanged<double>? onAdjustAutoScrollSpeed;
  final ValueChanged<double>? onAdjustScriptFontSize;
  final bool canPause;
  final bool isPaused;
  final VoidCallback? onTogglePause;

  const SessionControlBar({
    super.key,
    required this.isListening,
    required this.isRecording,
    this.isPhotoMode = false,
    this.canTakePhoto = false,
    this.onCaptureModeChanged,
    this.onTakePhoto,
    required this.onPickFile,
    required this.onToggleListen,
    required this.onToggleRecord,
    required this.onOpenSettings,
    required this.onOpenRecordings,
    this.onOpenQuickControls,
    this.onSwitchCamera,
    this.isTimingScrollRunning = false,
    this.onToggleTimingScroll,
    this.onAdjustAutoScrollSpeed,
    this.onAdjustScriptFontSize,
    this.canPause = false,
    this.isPaused = false,
    this.onTogglePause,
  });

  @override
  Widget build(BuildContext context) {
    final pauseAction = canPause ? onTogglePause : null;
    final pauseIcon =
        isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded;
    final pauseLabel = canPause
        ? (isPaused ? 'Resume recording' : 'Pause recording')
        : 'Pause unavailable';

    final savedRecordingsAction = _RoundAction(
      tooltip: 'Saved recordings',
      onPressed: onOpenRecordings,
      child: const Icon(
        Icons.photo_library_outlined,
        color: Colors.white,
        size: 25,
      ),
    );
    final recordingPauseAction = _RoundAction(
      tooltip: pauseLabel,
      onPressed: pauseAction,
      child: Icon(pauseIcon, color: Colors.white, size: 25),
    );
    final captureAction = isPhotoMode ? onTakePhoto : onToggleRecord;
    final captureLabel = isPhotoMode
        ? (canTakePhoto ? 'Take photo' : 'Photo capture unavailable')
        : isRecording
            ? 'Stop video recording'
            : 'Start video recording';
    final recordAction = Semantics(
      button: true,
      label: captureLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: isPhotoMode && !canTakePhoto ? null : captureAction,
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isPhotoMode
                  ? const Color(0xFFF0F0F0)
                  : isRecording
                      ? const Color(0xFFB92D35)
                      : const Color(0xFFE83F43),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: isPhotoMode
                  ? const Icon(
                      Icons.camera_alt_rounded,
                      color: Color(0xFF202226),
                      size: 30,
                    )
                  : isRecording
                      ? Container(
                          width: 23,
                          height: 23,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        )
                      : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    final switchCameraAction = _RoundAction(
      tooltip: 'Switch camera',
      onPressed: onSwitchCamera,
      child: const Icon(
        Icons.cameraswitch_rounded,
        color: Colors.white,
        size: 24,
      ),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xD9232428),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 2,
            children: [
              IconButton(
                tooltip: 'Filters',
                onPressed: onOpenSettings,
                color: Colors.white,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.keyboard_double_arrow_left_rounded,
                  size: 22,
                ),
              ),
              _AutoScrollDPad(
                isRunning: isTimingScrollRunning,
                onToggle: onToggleTimingScroll,
                onSpeedChanged: onAdjustAutoScrollSpeed,
                onFontSizeChanged: onAdjustScriptFontSize,
              ),
              IconButton(
                tooltip: 'Quick controls',
                onPressed: onOpenQuickControls,
                color: Colors.white,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.more_vert_rounded, size: 22),
              ),
            ],
          ),
          if (onCaptureModeChanged != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: SegmentedButton<bool>(
                key: const ValueKey('camera-capture-mode'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment<bool>(
                    value: true,
                    enabled: canTakePhoto,
                    icon: const Icon(Icons.photo_camera_outlined, size: 17),
                    label: const Text('Photo'),
                  ),
                  const ButtonSegment<bool>(
                    value: false,
                    icon: Icon(Icons.videocam_outlined, size: 17),
                    label: Text('Video'),
                  ),
                ],
                selected: {isPhotoMode},
                onSelectionChanged: (selection) =>
                    onCaptureModeChanged!(selection.first),
              ),
            ),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 300) {
                return SizedBox(
                  height: 70,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            savedRecordingsAction,
                            const SizedBox(width: 4),
                            recordingPauseAction,
                          ],
                        ),
                      ),
                      Align(
                        alignment: Alignment.center,
                        child: recordAction,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: switchCameraAction,
                      ),
                    ],
                  ),
                );
              }
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: constraints.maxWidth < 280 ? 4 : 8,
                runSpacing: 6,
                children: [
                  savedRecordingsAction,
                  recordingPauseAction,
                  recordAction,
                  switchCameraAction,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AutoScrollDPad extends StatelessWidget {
  const _AutoScrollDPad({
    required this.isRunning,
    required this.onToggle,
    required this.onSpeedChanged,
    required this.onFontSizeChanged,
  });

  final bool isRunning;
  final VoidCallback? onToggle;
  final ValueChanged<double>? onSpeedChanged;
  final ValueChanged<double>? onFontSizeChanged;

  Widget _direction({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    Color iconColor = Colors.white70,
  }) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 28,
        height: 24,
        child: Material(
          color: const Color(0xFF383A40),
          borderRadius: BorderRadius.circular(7),
          child: InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: onPressed,
            child: Center(
              child: Icon(icon, color: iconColor, size: 15),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Auto Scroll and script size controls',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _direction(
              tooltip: 'Increase reading speed',
              icon: Icons.keyboard_arrow_up_rounded,
              onPressed: onSpeedChanged == null
                  ? null
                  : () => onSpeedChanged!(2),
              iconColor: const Color(0xFFE9C04D),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _direction(
                  tooltip: 'Decrease script text size',
                  icon: Icons.keyboard_arrow_left_rounded,
                  onPressed: onFontSizeChanged == null
                      ? null
                      : () => onFontSizeChanged!(-1),
                ),
                const SizedBox(width: 2),
                Tooltip(
                  message: isRunning ? 'Pause Auto Scroll' : 'Start Auto Scroll',
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: Material(
                      color: isRunning
                          ? const Color(0xFFE9C04D)
                          : const Color(0xFF4A4C53),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onToggle,
                        child: Icon(
                          isRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: isRunning
                              ? const Color(0xFF17181B)
                              : Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                _direction(
                  tooltip: 'Increase script text size',
                  icon: Icons.keyboard_arrow_right_rounded,
                  onPressed: onFontSizeChanged == null
                      ? null
                      : () => onFontSizeChanged!(1),
                ),
              ],
            ),
            const SizedBox(height: 2),
            _direction(
              tooltip: 'Decrease reading speed',
              icon: Icons.keyboard_arrow_down_rounded,
              onPressed: onSpeedChanged == null
                  ? null
                  : () => onSpeedChanged!(-2),
              iconColor: const Color(0xFFE9C04D),
            ),
          ],
        ),
      );
}

class _RoundAction extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;

  const _RoundAction({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 54,
      child: Material(
        color: const Color(0xFF37383D),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          icon: child,
        ),
      ),
    );
  }
}
