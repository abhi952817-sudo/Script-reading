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
    this.isTimingScrollRunning = false,
    this.onToggleTimingScroll,
    this.canPause = false,
    this.isPaused = false,
    this.onTogglePause,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: Colors.black.withValues(alpha: 0.65),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _ControlAction(
            icon: Icons.note_add_outlined,
            label: 'फ़ाइल जोड़ें',
            onPressed: onPickFile,
          ),
          if (onToggleTimingScroll != null)
            _ControlAction(
              icon: isTimingScrollRunning
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_fill,
              label: isTimingScrollRunning ? 'टाइमिंग रोकें' : 'टाइमिंग शुरू',
              onPressed: onToggleTimingScroll!,
              highlighted: isTimingScrollRunning,
            ),
          _ControlAction(
            icon: isListening ? Icons.mic_off : Icons.mic,
            label: isListening ? 'आवाज़ बंद' : 'आवाज़ से चलाएँ',
            onPressed: onToggleListen,
            highlighted: isListening,
          ),
          if (canPause && onTogglePause != null)
            _ControlAction(
              icon: isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              label: isPaused ? 'फिर शुरू करें' : 'रोकें',
              onPressed: onTogglePause!,
              highlighted: isPaused,
            ),
          _ControlAction(
            icon: isRecording ? Icons.stop_circle : Icons.fiber_manual_record,
            label: isRecording ? 'रिकॉर्ड रोकें' : 'रिकॉर्ड करें',
            onPressed: onToggleRecord,
            highlighted: isRecording,
          ),
          _ControlAction(
            icon: Icons.video_library_outlined,
            label: 'रिकॉर्डिंग',
            onPressed: onOpenRecordings,
          ),
          if (onOpenQuickControls != null)
            _ControlAction(
              icon: Icons.tune_rounded,
              label: 'Quick',
              onPressed: onOpenQuickControls!,
            ),
          _ControlAction(
            icon: Icons.settings_outlined,
            label: 'सेटिंग',
            onPressed: onOpenSettings,
          ),
        ],
      ),
    );
  }
}


class _ControlAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool highlighted;

  const _ControlAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        backgroundColor: highlighted ? Colors.teal.shade700 : Colors.blueGrey.shade800,
        foregroundColor: Colors.white,
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(icon, size: 19),
      label: Text(label, maxLines: 1),
    );
  }
}
