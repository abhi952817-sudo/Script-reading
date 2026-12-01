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
      color: scheme.surface.withValues(alpha: 0.94),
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
                label: 'Load a TXT script',
                onPressed: onPickFile,
              ),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onToggleListen,
                  icon: AppIcon(
                    isListening ? AppIcons.microphoneOff : AppIcons.microphone,
                    size: 20,
                  ),
                  label: Text(isListening ? 'Stop Voice' : 'Voice Sync'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: isListening ? scheme.secondaryContainer : scheme.primary,
                    foregroundColor: isListening ? scheme.onSecondaryContainer : scheme.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onToggleRecord,
                  icon: AppIcon(
                    isRecording ? AppIcons.stop : AppIcons.record,
                    size: 20,
                  ),
                  label: Text(isRecording ? 'Stop' : 'Record'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: isRecording ? scheme.error : scheme.secondary,
                    foregroundColor: isRecording ? scheme.onError : scheme.onSecondary,
                  ),
                ),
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
