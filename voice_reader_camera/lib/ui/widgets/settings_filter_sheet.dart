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

  String _fontWeightLabel(ReaderFontWeight weight) => switch (weight) {
        ReaderFontWeight.light => 'Light',
        ReaderFontWeight.normal => 'Normal',
        ReaderFontWeight.medium => 'Medium',
        ReaderFontWeight.bold => 'Bold',
      };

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
              const Text(
                'Reading Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _SettingLabel(
                icon: Icons.text_fields,
                label: 'Font size: ${settings.fontSize.toStringAsFixed(0)}',
              ),
              Slider(
                min: 16,
                max: 42,
                divisions: 26,
                value: settings.fontSize.clamp(16, 42).toDouble(),
                onChanged: (value) => onChanged(settings.copyWith(fontSize: value)),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'The Android system text-size setting is respected too.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              DropdownButtonFormField<ReaderFontWeight>(
                initialValue: settings.fontWeight,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Font weight',
                  prefixIcon: Icon(Icons.format_bold),
                ),
                items: ReaderFontWeight.values
                    .map((weight) => DropdownMenuItem(
                          value: weight,
                          child: Text(_fontWeightLabel(weight)),
                        ))
                    .toList(),
                onChanged: (weight) {
                  if (weight != null) {
                    onChanged(settings.copyWith(fontWeight: weight));
                  }
                },
              ),
              const SizedBox(height: 8),
              _SettingLabel(
                icon: Icons.format_line_spacing,
                label: 'Line spacing: ${settings.lineHeight.toStringAsFixed(1)}',
              ),
              Slider(
                min: 1.1,
                max: 2.2,
                divisions: 11,
                value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
                onChanged: (value) => onChanged(settings.copyWith(lineHeight: value)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.swap_vert),
                title: const Text('Auto-scroll by default'),
                value: settings.autoScrollEnabled,
                onChanged: (value) => onChanged(settings.copyWith(autoScrollEnabled: value)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.center_focus_strong),
                title: const Text('Focus Line mode'),
                subtitle: const Text(
                  'Keep the current reading position clear and fade nearby content.',
                ),
                value: settings.focusLineMode,
                onChanged: (value) => onChanged(settings.copyWith(focusLineMode: value)),
              ),
              _SettingLabel(
                icon: Icons.center_focus_strong,
                label: 'Focus words: ${settings.focusWordCount}',
              ),
              Slider(
                min: 1,
                max: 10,
                divisions: 9,
                value: settings.focusWordCount.clamp(1, 10).toDouble(),
                onChanged: (value) => onChanged(
                  settings.copyWith(focusWordCount: value.round()),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 0, bottom: 8),
                child: Text(
                  'Choose 1–10 words for the active Focus Line group. Words wrap to fit the available width; font size and scroll speed stay independent.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              _SettingLabel(
                icon: Icons.speed,
                label: 'Auto-scroll speed: ${settings.autoScrollSpeed.toStringAsFixed(0)}',
              ),
              Slider(
                min: 5,
                max: 100,
                divisions: 19,
                value: settings.autoScrollSpeed.clamp(5, 100).toDouble(),
                onChanged: (value) => onChanged(settings.copyWith(autoScrollSpeed: value)),
              ),
              if (showVoiceSettings) ...[
                const Divider(height: 28),
                const _SectionLabel(icon: Icons.graphic_eq, label: 'Voice Matching'),
                _SettingLabel(
                  icon: Icons.manage_search,
                  label: 'Word matching look-ahead: ${settings.lookAheadWindow} words',
                ),
                Slider(
                  min: 3,
                  max: 20,
                  divisions: 17,
                  value: settings.lookAheadWindow.clamp(3, 20).toDouble(),
                  onChanged: (value) => onChanged(
                    settings.copyWith(lookAheadWindow: value.round()),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: settings.localeId,
                  decoration: const InputDecoration(
                    labelText: 'Speech language',
                    prefixIcon: Icon(Icons.language),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'hi_IN', child: Text('Hindi (India)')),
                    DropdownMenuItem(value: 'en_IN', child: Text('English (India)')),
                    DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
                  ],
                  onChanged: (value) {
                    if (value != null) onChanged(settings.copyWith(localeId: value));
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_outlined),
                  title: const Text('Allow network speech recognition'),
                  subtitle: const Text(
                    'If enabled, the speech provider may use internet and process audio remotely.',
                  ),
                  value: settings.allowNetworkRecognition,
                  onChanged: (value) => onChanged(
                    settings.copyWith(allowNetworkRecognition: value),
                  ),
                ),
              ],
              if (showCameraSettings) ...[
                const Divider(height: 28),
                const _SectionLabel(
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera & Effects',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cameraswitch_outlined),
                  title: const Text('Use front camera'),
                  value: settings.isFrontCamera,
                  onChanged: (value) => onChanged(
                    settings.copyWith(isFrontCamera: value),
                  ),
                ),
                const SizedBox(height: 8),
                const _SettingLabel(
                  icon: Icons.filter_vintage_outlined,
                  label: 'Camera effect',
                ),
                const SizedBox(height: 8),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    ),
  );
}

class _SettingLabel extends StatelessWidget {
  const _SettingLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(label)),
    ],
  );
}
