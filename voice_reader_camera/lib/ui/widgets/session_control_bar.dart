import 'package:material_ui/material_ui.dart';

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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: Colors.black.withValues(alpha: 0.65),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            onPressed: onPickFile,
            icon: const Icon(Icons.file_open, color: Colors.white),
            tooltip: 'Load .txt',
          ),
          ElevatedButton.icon(
            onPressed: onToggleListen,
            icon: Icon(isListening ? Icons.mic_off : Icons.mic),
            label: Text(isListening ? 'Stop Voice' : 'Voice Sync'),
          ),
          ElevatedButton.icon(
            onPressed: onToggleRecord,
            style: ElevatedButton.styleFrom(
              backgroundColor: isRecording ? Colors.red : Colors.blueGrey,
              foregroundColor: Colors.white,
            ),
            icon: Icon(isRecording ? Icons.stop : Icons.videocam),
            label: Text(isRecording ? 'Stop Rec' : 'Record'),
          ),
          IconButton(
            onPressed: onOpenRecordings,
            icon: const Icon(Icons.video_library_outlined, color: Colors.white),
            tooltip: 'Saved recordings',
          ),
          IconButton(
            onPressed: onOpenSettings,
            icon: const Icon(Icons.tune, color: Colors.white),
            tooltip: 'Settings & Filters',
          ),
        ],
      ),
    );
  }
}
