import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import '../../services/speech_timing_profile_service.dart';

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
                const Text('Text appearance',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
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
                            child: Text(switch (weight) {
                              ReaderFontWeight.light => 'Light',
                              ReaderFontWeight.normal => 'Normal',
                              ReaderFontWeight.medium => 'Medium',
                              ReaderFontWeight.bold => 'Bold',
                            }),
                          ))
                      .toList(),
                  onChanged: (weight) {
                    if (weight != null) {
                      onChanged(settings.copyWith(fontWeight: weight));
                    }
                  },
                ),
                _ControlLabel(
                  label: 'Line spacing · ${settings.lineHeight.toStringAsFixed(1)}',
                  icon: Icons.format_line_spacing,
                ),
                Slider(
                  min: 1.1,
                  max: 2.2,
                  divisions: 11,
                  value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
                  onChanged: (value) =>
                      onChanged(settings.copyWith(lineHeight: value)),
                ),
                const SizedBox(height: 8),
                const Text('How the script advances',
                    style: TextStyle(fontWeight: FontWeight.w700)),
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
                  label: 'Reading highlight style',
                  icon: Icons.highlight,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('quick-reader-highlight-line'),
                      label: const Text('Style 1 · Line'),
                      selected: settings.highlightStyle ==
                          ScrollingHighlightStyle.fadeLine,
                      onSelected: (_) => onChanged(settings.copyWith(
                        highlightStyle: ScrollingHighlightStyle.fadeLine,
                      )),
                    ),
                    ChoiceChip(
                      key: const ValueKey('quick-reader-highlight-word'),
                      label: const Text('Style 2 · Word'),
                      selected: settings.highlightStyle ==
                          ScrollingHighlightStyle.wordHighlight,
                      onSelected: (_) => onChanged(settings.copyWith(
                        highlightStyle: ScrollingHighlightStyle.wordHighlight,
                      )),
                    ),
                  ],
                ),
                if (settings.focusLineMode) ...[
                  DropdownButtonFormField<FocusContentMode>(
                    initialValue: settings.focusContentMode,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Focus content',
                      prefixIcon: Icon(Icons.center_focus_strong),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: FocusContentMode.automatic,
                        child: Text('Automatic'),
                      ),
                      DropdownMenuItem(
                        value: FocusContentMode.oneWord,
                        child: Text('One word'),
                      ),
                      DropdownMenuItem(
                        value: FocusContentMode.twoWords,
                        child: Text('Two words'),
                      ),
                      DropdownMenuItem(
                        value: FocusContentMode.oneLine,
                        child: Text('One line'),
                      ),
                      DropdownMenuItem(
                        value: FocusContentMode.threeLines,
                        child: Text('Three lines'),
                      ),
                      DropdownMenuItem(
                        value: FocusContentMode.paragraph,
                        child: Text('Paragraph'),
                      ),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        onChanged(settings.copyWith(focusContentMode: mode));
                      }
                    },
                  ),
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
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.vertical_align_center),
                  title: const Text('Auto-scroll by default'),
                  value: settings.autoScrollEnabled,
                  onChanged: (value) => onChanged(
                    settings.copyWith(autoScrollEnabled: value),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Highlight Mode'),
                  subtitle: const Text(
                    'Keep the active reading line highlighted while the camera is running.',
                  ),
                  value: settings.focusLineMode,
                  onChanged: (value) =>
                      onChanged(settings.copyWith(focusLineMode: value)),
                ),
                if (settings.focusLineMode) ...[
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
                ],
                if (settings.progressionMode ==
                    ReaderProgressionMode.voiceMatching) ...[
                  const Divider(height: 28),
                  const Text('Voice recognition',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  _ControlLabel(
                    label: 'Word matching look-ahead · ${settings.lookAheadWindow}',
                    icon: Icons.manage_search,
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
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.language),
                    title: Text('Speech language · Automatic'),
                    subtitle: Text(
                      'Detected from the loaded script on this device. The app does not guess a language when detection is uncertain.',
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
                ],
                if (settings.focusLineMode &&
                    settings.progressionMode == ReaderProgressionMode.speedAutoScroll) ...[
                  DropdownButtonFormField<String>(
                    initialValue: SpeechTimingProfileService.isKnownProfile(
                      settings.timingProfileId,
                    )
                        ? settings.timingProfileId
                        : SpeechTimingProfileService.none,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Analyzed timing profile',
                      prefixIcon: Icon(Icons.timeline),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: SpeechTimingProfileService.none,
                        child: Text('Manual speed'),
                      ),
                      ...SpeechTimingProfileService.patterns.map(
                        (pattern) => DropdownMenuItem<String>(
                          value: pattern.id,
                          child: Text(
                            pattern.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        onChanged(settings.copyWith(timingProfileId: value));
                      }
                    },
                  ),
                ],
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
