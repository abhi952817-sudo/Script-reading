import 'package:material_ui/material_ui.dart';
import '../../models/reader_settings.dart';

class SettingsFilterSheet extends StatelessWidget {
  const SettingsFilterSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    this.showCameraSettings = true,
    this.showVoiceSettings = true,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final bool showCameraSettings;
  final bool showVoiceSettings;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reading Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text('Font size: ${settings.fontSize.toStringAsFixed(0)}'),
              Slider(
                min: 16, max: 42,
                value: settings.fontSize.clamp(16, 42).toDouble(),
                onChanged: (v) => onChanged(settings.copyWith(fontSize: v)),
              ),
              Text('Line spacing: ${settings.lineHeight.toStringAsFixed(1)}'),
              Slider(
                min: 1.1, max: 2.2,
                value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
                onChanged: (v) => onChanged(settings.copyWith(lineHeight: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-scroll by default'),
                value: settings.autoScrollEnabled,
                onChanged: (v) => onChanged(settings.copyWith(autoScrollEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Focus Line mode'),
                subtitle: const Text('Keep the current reading line large and clear; fade nearby lines.'),
                value: settings.focusLineMode,
                onChanged: (v) => onChanged(settings.copyWith(focusLineMode: v)),
              ),
              Text('Auto-scroll speed: ${settings.autoScrollSpeed.toStringAsFixed(0)}'),
              Slider(
                min: 5, max: 100, divisions: 19,
                value: settings.autoScrollSpeed.clamp(5, 100).toDouble(),
                onChanged: (v) => onChanged(settings.copyWith(autoScrollSpeed: v)),
              ),
              if (showVoiceSettings) ...[
                const Divider(height: 28),
                const Text('Voice Matching',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('Word matching look-ahead: ${settings.lookAheadWindow} words'),
                Slider(
                  min: 3, max: 20, divisions: 17,
                  value: settings.lookAheadWindow.clamp(3, 20).toDouble(),
                  onChanged: (v) => onChanged(settings.copyWith(lookAheadWindow: v.round())),
                ),
                DropdownButtonFormField<String>(
                  initialValue: settings.localeId,
                  decoration: const InputDecoration(labelText: 'Speech language'),
                  items: const [
                    DropdownMenuItem(value: 'hi_IN', child: Text('Hindi (India)')),
                    DropdownMenuItem(value: 'en_IN', child: Text('English (India)')),
                    DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
                  ],
                  onChanged: (v) {
                    if (v != null) onChanged(settings.copyWith(localeId: v));
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allow network speech recognition'),
                  subtitle: const Text(
                    'If enabled, the speech provider may use internet and process audio remotely.',
                  ),
                  value: settings.allowNetworkRecognition,
                  onChanged: (v) => onChanged(
                    settings.copyWith(allowNetworkRecognition: v),
                  ),
                ),
              ],
              if (showCameraSettings) ...[
                const Divider(height: 28),
                const Text('Camera & Effects',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use front camera'),
                  value: settings.isFrontCamera,
                  onChanged: (v) => onChanged(settings.copyWith(isFrontCamera: v)),
                ),
                const SizedBox(height: 8),
                const Text('Camera effect'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: CameraFilterPreset.values.map((preset) {
                    return ChoiceChip(
                      label: Text(preset.name.toUpperCase()),
                      selected: settings.filterPreset == preset,
                      onSelected: (_) => onChanged(
                        settings.copyWith(filterPreset: preset),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The selected effect is applied to the preview and exported recording when you stop. Export may take extra time; if processing fails, the original recording is kept.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
