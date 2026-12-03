import 'package:material_ui/material_ui.dart';
import '../../models/reader_settings.dart';
import 'app_icon.dart';

class SettingsFilterSheet extends StatelessWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  const SettingsFilterSheet({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  Widget _settingLabel(BuildContext context, IconData icon, String label) {
    return Row(
      children: [
        AppIcon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(label)),
      ],
    );
  }

  IconData _filterIcon(CameraFilterPreset preset) {
    switch (preset) {
      case CameraFilterPreset.none:
        return AppIcons.camera;
      case CameraFilterPreset.vivid:
        return AppIcons.flare;
      case CameraFilterPreset.warm:
        return AppIcons.sun;
      case CameraFilterPreset.cool:
        return AppIcons.snowflake;
      case CameraFilterPreset.mono:
        return AppIcons.contrast;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppIcon(AppIcons.settings, size: 22, color: scheme.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Reader & Camera Settings',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _settingLabel(context, AppIcons.textSize, 'Font Size: ${settings.fontSize.toStringAsFixed(0)}'),
            Slider(
              min: 16,
              max: 42,
              value: settings.fontSize.clamp(16, 42).toDouble(),
              label: 'Font size ${settings.fontSize.toStringAsFixed(0)}',
              semanticFormatterCallback: (value) => 'Font size ${value.round()}',
              onChanged: (v) => onChanged(settings.copyWith(fontSize: v)),
            ),
            const SizedBox(height: 8),
            _settingLabel(context, AppIcons.eye, 'Read Fade Opacity: ${settings.readFadeOpacity.toStringAsFixed(2)}'),
            Slider(
              min: 0.0,
              max: 0.6,
              value: settings.readFadeOpacity.clamp(0.0, 0.6).toDouble(),
              label: 'Read fade opacity ${settings.readFadeOpacity.toStringAsFixed(2)}',
              semanticFormatterCallback: (value) => 'Read fade opacity ${value.toStringAsFixed(2)}',
              onChanged: (v) => onChanged(settings.copyWith(readFadeOpacity: v)),
            ),
            const SizedBox(height: 8),
            _settingLabel(context, AppIcons.lineHeight, 'Line Spacing: ${settings.lineHeight.toStringAsFixed(1)}'),
            Slider(
              min: 1.1,
              max: 2.2,
              value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
              label: 'Line spacing ${settings.lineHeight.toStringAsFixed(1)}',
              semanticFormatterCallback: (value) => 'Line spacing ${value.toStringAsFixed(1)}',
              onChanged: (v) => onChanged(settings.copyWith(lineHeight: v)),
            ),
            const SizedBox(height: 8),
            _settingLabel(context, AppIcons.microphone, 'Voice Match Look-ahead: ${settings.lookAheadWindow} words'),
            Slider(
              min: 3,
              max: 20,
              divisions: 17,
              value: settings.lookAheadWindow.clamp(3, 20).toDouble(),
              label: 'Look ahead ${settings.lookAheadWindow} words',
              semanticFormatterCallback: (value) => 'Voice match look-ahead ${value.round()} words',
              onChanged: (v) => onChanged(settings.copyWith(lookAheadWindow: v.round())),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: settings.localeId == 'en_US' ? 'en_US' : 'hi_IN',
              icon: AppIcon(AppIcons.chevronDown, color: scheme.onSurfaceVariant),
              decoration: InputDecoration(
                labelText: 'Speech language',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
                  child: AppIcon(AppIcons.language, color: scheme.primary),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'hi_IN', child: Text('Hindi (India)')),
                DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
              ],
              onChanged: (locale) {
                if (locale != null) onChanged(settings.copyWith(localeId: locale));
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: AppIcon(
                settings.isFrontCamera ? AppIcons.camera : AppIcons.cameraRotate,
                color: scheme.primary,
              ),
              title: const Text('Use front camera'),
              value: settings.isFrontCamera,
              onChanged: (value) => onChanged(settings.copyWith(isFrontCamera: value)),
            ),
            const SizedBox(height: 8),
            _settingLabel(context, AppIcons.filter, 'Camera preview filter'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CameraFilterPreset.values.map((preset) {
                final selected = settings.filterPreset == preset;
                return ChoiceChip(
                  showCheckmark: false,
                  avatar: AppIcon(
                    _filterIcon(preset),
                    size: 22,
                    color: selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
                  ),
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
