import 'package:material_ui/material_ui.dart';

import 'app_icon.dart';

class SessionControlBar extends StatelessWidget {
  final bool isListening;
  final bool isRecording;
  final VoidCallback onPickFile;
  final VoidCallback onToggleListen;
  final VoidCallback onToggleRecord;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenRecordings;

  const SessionControlBar({
    super.key,
    required this.isListening,
    required this.isRecording,
    required this.onPickFile,
    required this.onToggleListen,
    required this.onToggleRecord,
    required this.onOpenSettings,
    required this.onOpenRecordings,
  });

  Widget _action(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required String visibleLabel,
    required VoidCallback onPressed,
    Color? color,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconButton(
            icon: icon,
            label: tooltip,
            color: color,
            onPressed: onPressed,
          ),
          Text(
            visibleLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: color ?? scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: 0.96),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          child: Row(
            children: [
              _action(
                context,
                icon: AppIcons.importFile,
                tooltip: 'Import a TXT script',
                visibleLabel: 'Import',
                onPressed: onPickFile,
              ),
              _action(
                context,
                icon: isListening ? AppIcons.microphoneOff : AppIcons.microphone,
                tooltip: isListening ? 'Stop voice sync' : 'Start voice sync',
                visibleLabel: isListening ? 'Stop voice' : 'Voice sync',
                color: isListening ? scheme.primary : null,
                onPressed: onToggleListen,
              ),
              _action(
                context,
                icon: isRecording ? AppIcons.stop : AppIcons.record,
                tooltip: isRecording ? 'Stop video recording' : 'Start video recording',
                visibleLabel: isRecording ? 'Stop' : 'Record',
                color: isRecording ? scheme.error : null,
                onPressed: onToggleRecord,
              ),
              _action(
                context,
                icon: AppIcons.video,
                tooltip: 'Open saved recordings',
                visibleLabel: 'Videos',
                onPressed: onOpenRecordings,
              ),
              _action(
                context,
                icon: AppIcons.settings,
                tooltip: 'Open reader and camera settings',
                visibleLabel: 'Settings',
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
