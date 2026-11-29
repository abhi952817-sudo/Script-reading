import 'package:material_ui/material_ui.dart';
import '../../models/reader_settings.dart';

class SettingsFilterSheet extends StatelessWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  const SettingsFilterSheet({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reader & Camera Filter Settings',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text('Font Size: ${settings.fontSize.toStringAsFixed(0)}'),
          Slider(
            min: 16,
            max: 42,
            value: settings.fontSize,
            onChanged: (v) => onChanged(settings.copyWith(fontSize: v)),
          ),
          Text('Read Fade Opacity: ${settings.readFadeOpacity.toStringAsFixed(2)}'),
          Slider(
            min: 0.0,
            max: 0.6,
            value: settings.readFadeOpacity,
            onChanged: (v) => onChanged(settings.copyWith(readFadeOpacity: v)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: CameraFilterPreset.values.map((preset) {
              final selected = settings.filterPreset == preset;
              return ChoiceChip(
                label: Text(preset.name.toUpperCase()),
                selected: selected,
                onSelected: (_) => onChanged(settings.copyWith(filterPreset: preset)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
