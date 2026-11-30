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
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Row(children: [const Icon(Icons.tune), const SizedBox(width: 10), const Text(
            'Reader & Camera Filter Settings',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          )]),
          const SizedBox(height: 12),
          Row(children: [const Icon(Icons.text_fields, size: 18), const SizedBox(width: 8), Text('Font Size: ${settings.fontSize.toStringAsFixed(0)}')]),
          Slider(
            min: 16,
            max: 42,
            value: settings.fontSize.clamp(16, 42).toDouble(),
            onChanged: (v) => onChanged(settings.copyWith(fontSize: v)),
          ),
          Row(children: [const Icon(Icons.visibility_outlined, size: 18), const SizedBox(width: 8), Text('Read Fade Opacity: ${settings.readFadeOpacity.toStringAsFixed(2)}')]),
          Slider(
            min: 0.0,
            max: 0.6,
            value: settings.readFadeOpacity.clamp(0.0, 0.6).toDouble(),
            onChanged: (v) => onChanged(settings.copyWith(readFadeOpacity: v)),
          ),
          Row(children: [const Icon(Icons.format_line_spacing, size: 18), const SizedBox(width: 8), Text('Line Spacing: ${settings.lineHeight.toStringAsFixed(1)}')]),
          Slider(
            min: 1.1,
            max: 2.2,
            value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
            onChanged: (v) => onChanged(settings.copyWith(lineHeight: v)),
          ),
          Row(children: [const Icon(Icons.graphic_eq, size: 18), const SizedBox(width: 8), Text('Voice Match Look-ahead: ${settings.lookAheadWindow} words')]),
          Slider(
            min: 3,
            max: 20,
            divisions: 17,
            value: settings.lookAheadWindow.clamp(3, 20).toDouble(),
            onChanged: (v) => onChanged(settings.copyWith(lookAheadWindow: v.round())),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: settings.localeId,
            decoration: const InputDecoration(labelText: 'Speech language', prefixIcon: Icon(Icons.language)),
            items: const [
              DropdownMenuItem(value: 'hi_IN', child: Text('Hindi (India)')),
              DropdownMenuItem(value: 'en_IN', child: Text('English (India)')),
              DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
            ],
            onChanged: (locale) {
              if (locale != null) onChanged(settings.copyWith(localeId: locale));
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.cloud_outlined),
            title: const Text('Allow network speech recognition'),
            subtitle: const Text(
              'If on-device recognition is unavailable, Android/Google Speech Services may use the internet. Audio may be sent to the speech provider.',
            ),
            value: settings.allowNetworkRecognition,
            onChanged: (value) => onChanged(
              settings.copyWith(allowNetworkRecognition: value),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.cameraswitch_outlined),
            title: const Text('Use front camera'),
            value: settings.isFrontCamera,
            onChanged: (value) => onChanged(settings.copyWith(isFrontCamera: value)),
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
      ),
    );
  }
}
