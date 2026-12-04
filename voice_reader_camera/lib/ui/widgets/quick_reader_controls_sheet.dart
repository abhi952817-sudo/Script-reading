import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';

class QuickReaderControlsSheet extends StatelessWidget {
  const QuickReaderControlsSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    this.isRecording = false,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final bool isRecording;

  @override
  Widget build(BuildContext context) => SafeArea(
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
                  'Quick controls',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<PresenterProfile>(
                  initialValue: settings.presenterProfile,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Presenter profile',
                    prefixIcon: Icon(Icons.video_settings_outlined),
                  ),
                  items: PresenterProfile.values
                      .map((profile) => DropdownMenuItem(
                            value: profile,
                            child: Text(
                              profile.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  selectedItemBuilder: (context) => PresenterProfile.values
                      .map((profile) => Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              profile.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (profile) {
                    if (profile != null) {
                      onChanged(settings.applyPresenterProfile(profile));
                    }
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  settings.presenterProfile.description + '\n' +
                      settings.presenterProfile.deliveryGuidance,
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 14),
                const Text('How the script advances'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Voice match'),
                      selected: settings.progressionMode ==
                          ReaderProgressionMode.voiceMatching,
                      onSelected: (_) => onChanged(settings.copyWith(
                        progressionMode: ReaderProgressionMode.voiceMatching,
                      )),
                    ),
                    ChoiceChip(
                      label: const Text('Auto-scroll'),
                      selected: settings.progressionMode ==
                          ReaderProgressionMode.speedAutoScroll,
                      onSelected: (_) => onChanged(settings.copyWith(
                        progressionMode: ReaderProgressionMode.speedAutoScroll,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _ControlLabel(
                  label: 'Text size · ' + settings.fontSize.round().toString(),
                  icon: Icons.text_fields,
                ),
                Slider(
                  min: 16,
                  max: 42,
                  divisions: 26,
                  value: settings.fontSize.clamp(16, 42).toDouble(),
                  onChanged: (value) =>
                      onChanged(settings.copyWith(fontSize: value)),
                ),
                if (settings.progressionMode ==
                    ReaderProgressionMode.speedAutoScroll) ...[
                  _ControlLabel(
                    label: 'Reading speed · ' +
                        settings.autoScrollSpeed.round().toString(),
                    icon: Icons.speed,
                  ),
                  Slider(
                    min: 5,
                    max: 100,
                    divisions: 19,
                    value: settings.autoScrollSpeed.clamp(5, 100).toDouble(),
                    onChanged: (value) =>
                        onChanged(settings.copyWith(autoScrollSpeed: value)),
                  ),
                ],
                _ControlLabel(
                  label: 'Highlight words · ' +
                      settings.focusWordCount.toString(),
                  icon: Icons.center_focus_strong,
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
                const Text('Highlight position'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Top'),
                      selected: !settings.focusAnchorAuto &&
                          settings.focusAnchorPosition < 0.42,
                      onSelected: (_) => onChanged(settings.copyWith(
                        focusAnchorPosition: 0.32,
                        focusAnchorAuto: false,
                      )),
                    ),
                    ChoiceChip(
                      label: const Text('Center'),
                      selected: settings.focusAnchorAuto,
                      onSelected: (_) => onChanged(settings.copyWith(
                        focusAnchorPosition: 0.5,
                        focusAnchorAuto: true,
                      )),
                    ),
                    ChoiceChip(
                      label: const Text('Bottom'),
                      selected: !settings.focusAnchorAuto &&
                          settings.focusAnchorPosition > 0.58,
                      onSelected: (_) => onChanged(settings.copyWith(
                        focusAnchorPosition: 0.68,
                        focusAnchorAuto: false,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Focus Line mode'),
                  value: settings.focusLineMode,
                  onChanged: (value) =>
                      onChanged(settings.copyWith(focusLineMode: value)),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('1 line'),
                      selected: settings.focusLineCount == 1,
                      onSelected: (_) =>
                          onChanged(settings.copyWith(focusLineCount: 1)),
                    ),
                    ChoiceChip(
                      label: const Text('2 lines'),
                      selected: settings.focusLineCount == 2,
                      onSelected: (_) =>
                          onChanged(settings.copyWith(focusLineCount: 2)),
                    ),
                    ChoiceChip(
                      label: const Text('3 lines'),
                      selected: settings.focusLineCount == 3,
                      onSelected: (_) =>
                          onChanged(settings.copyWith(focusLineCount: 3)),
                    ),
                  ],
                ),
                const Divider(height: 28),
                const Text('Voice recognition',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                DropdownButtonFormField<String>(
                  initialValue: settings.localeId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Speech language',
                    prefixIcon: Icon(Icons.language),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'auto', child: Text('Auto — detect from script')),
                    DropdownMenuItem(value: 'hi_IN', child: Text('Hindi (India)')),
                    DropdownMenuItem(value: 'en_IN', child: Text('English (India)')),
                    DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
                    DropdownMenuItem(value: 'bn_IN', child: Text('Bengali')),
                    DropdownMenuItem(value: 'pa_IN', child: Text('Punjabi')),
                    DropdownMenuItem(value: 'gu_IN', child: Text('Gujarati')),
                    DropdownMenuItem(value: 'or_IN', child: Text('Odia')),
                    DropdownMenuItem(value: 'ta_IN', child: Text('Tamil')),
                    DropdownMenuItem(value: 'te_IN', child: Text('Telugu')),
                    DropdownMenuItem(value: 'kn_IN', child: Text('Kannada')),
                    DropdownMenuItem(value: 'ml_IN', child: Text('Malayalam')),
                    DropdownMenuItem(value: 'ur_IN', child: Text('Urdu')),
                    DropdownMenuItem(value: 'ja_JP', child: Text('Japanese')),
                    DropdownMenuItem(value: 'zh_CN', child: Text('Chinese')),
                    DropdownMenuItem(value: 'ko_KR', child: Text('Korean')),
                    DropdownMenuItem(value: 'th_TH', child: Text('Thai')),
                  ],
                  onChanged: isRecording
                      ? null
                      : (value) {
                          if (value != null) {
                            onChanged(settings.copyWith(localeId: value));
                          }
                        },
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Auto selects from the script writing system. Manual choices require that language to be supported by the phone speech service.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_outlined),
                  title: const Text('Allow network recognition'),
                  subtitle: const Text(
                    'Off keeps network recognition disabled. If error_server appears, check the offline language pack. Network recognition is never enabled automatically.',
                  ),
                  value: settings.allowNetworkRecognition,
                  onChanged: isRecording
                      ? null
                      : (value) => onChanged(settings.copyWith(
                            allowNetworkRecognition: value,
                          )),
                ),
                if (isRecording)
                  const Text(
                    'Stop recording before changing speech language or network recognition.',
                    style: TextStyle(fontSize: 12),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Presenter profiles adjust teleprompter layout and reading pace only; they do not change the recorded video aspect ratio.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ControlLabel extends StatelessWidget {
  const _ControlLabel({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
}
