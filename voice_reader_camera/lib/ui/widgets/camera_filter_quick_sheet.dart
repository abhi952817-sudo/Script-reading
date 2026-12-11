import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';

/// Lightweight shortcut panel for the filter control shown on the camera HUD.
/// Advanced camera configuration remains in the top-right Camera Settings.
class CameraFilterQuickSheet extends StatelessWidget {
  const CameraFilterQuickSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.isRecording,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final bool isRecording;

  static const _labels = <CameraFilterPreset, String>{
    CameraFilterPreset.none: 'Original',
    CameraFilterPreset.vivid: 'Vivid',
    CameraFilterPreset.warm: 'Warm',
    CameraFilterPreset.cool: 'Cool',
    CameraFilterPreset.mono: 'Mono',
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.filter_vintage_outlined),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Filters',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose a live preview look. The selected effect is also used by the recording export.',
              style: TextStyle(fontSize: 12),
            ),
            if (isRecording) ...[
              const SizedBox(height: 10),
              const Text(
                'Stop recording before changing the filter.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CameraFilterPreset.values.map((preset) {
                return ChoiceChip(
                  label: Text(_labels[preset]!),
                  selected: settings.filterPreset == preset,
                  onSelected: isRecording
                      ? null
                      : (_) => onChanged(
                            settings.copyWith(filterPreset: preset),
                          ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
