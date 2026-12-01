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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: 0.96),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              AppIconButton(
                icon: AppIcons.importFile,
                label: 'Import a TXT script',
                onPressed: onPickFile,
              ),
              AppIconButton(
                icon: isListening ? AppIcons.microphoneOff : AppIcons.microphone,
                label: isListening ? 'Stop voice sync' : 'Start voice sync',
                color: isListening ? scheme.primary : scheme.onSurface,
                onPressed: onToggleListen,
              ),
              AppIconButton(
                icon: isRecording ? AppIcons.stop : AppIcons.record,
                label: isRecording ? 'Stop video recording' : 'Start video recording',
                color: isRecording ? scheme.error : scheme.onSurface,
                onPressed: onToggleRecord,
              ),
              AppIconButton(
                icon: AppIcons.video,
                label: 'Open saved recordings',
                onPressed: onOpenRecordings,
              ),
              AppIconButton(
                icon: AppIcons.settings,
                label: 'Open reader and camera settings',
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
