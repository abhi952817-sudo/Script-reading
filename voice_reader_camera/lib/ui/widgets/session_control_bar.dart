import 'package:material_ui/material_ui.dart';

class SessionControlBar extends StatelessWidget {
  final bool isListening;
  final bool isRecording;
  final VoidCallback onPickFile;
  final VoidCallback onToggleListen;
  final VoidCallback onToggleRecord;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenRecordings;
  final VoidCallback? onOpenQuickControls;
  final VoidCallback? onSwitchCamera;
  final bool isTimingScrollRunning;
  final VoidCallback? onToggleTimingScroll;
  final bool canPause;
  final bool isPaused;
  final VoidCallback? onTogglePause;

  const SessionControlBar({
    super.key,
    required this.isListening,
    required this.isRecording,
    required this.onPickFile,
    required this.onToggleListen,
    required this.onToggleRecord,
    required this.onOpenSettings,
    required this.onOpenRecordings,
    this.onOpenQuickControls,
    this.onSwitchCamera,
    this.isTimingScrollRunning = false,
    this.onToggleTimingScroll,
    this.canPause = false,
    this.isPaused = false,
    this.onTogglePause,
  });

  @override
  Widget build(BuildContext context) {
    final pauseAction = canPause && onTogglePause != null
        ? onTogglePause
        : onToggleTimingScroll;
    final pauseIcon = canPause && onTogglePause != null
        ? (isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded)
        : (isTimingScrollRunning ? Icons.pause_rounded : Icons.play_arrow_rounded);
    final pauseLabel = canPause && onTogglePause != null
        ? (isPaused ? 'Resume recording' : 'Pause recording')
        : (isTimingScrollRunning ? 'Pause reading' : 'Start reading');

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
            spacing: 8,
            runSpacing: 4,
            children: [
              IconButton(
                tooltip: 'Filters',
                onPressed: onOpenSettings,
                color: Colors.white,
                icon: const Icon(Icons.keyboard_double_arrow_left_rounded),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF37383D),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 3,
                  runSpacing: 3,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PHOTO',
                        style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'VIDEO',
                        style: TextStyle(color: Color(0xFF202126), fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Quick controls',
                onPressed: onOpenQuickControls,
                color: Colors.white,
                icon: const Icon(Icons.more_vert_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: constraints.maxWidth < 280 ? 4 : 8,
              runSpacing: 6,
              children: [
              _RoundAction(
                tooltip: 'Saved recordings',
                onPressed: onOpenRecordings,
                child: const Icon(Icons.photo_library_outlined, color: Colors.white, size: 28),
              ),
              _RoundAction(
                tooltip: pauseLabel,
                onPressed: pauseAction,
                child: Icon(pauseIcon, color: Colors.white, size: 28),
              ),
              Semantics(
                button: true,
                label: isRecording ? 'Stop video recording' : 'Start video recording',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onToggleRecord,
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isRecording ? const Color(0xFFB92D35) : const Color(0xFFE83F43),
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 3)),
                        ],
                      ),
                      child: Center(
                        child: isRecording
                            ? Container(
                                width: 26,
                                height: 26,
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
              ),
              _RoundAction(
                tooltip: 'Switch camera',
                onPressed: onSwitchCamera,
                child: const Icon(Icons.cameraswitch_rounded, color: Colors.white, size: 26),
              ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      width: 58,
      height: 58,
      child: Material(
        color: const Color(0xFF37383D),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: child,
        ),
      ),
    );
  }
}
