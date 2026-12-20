import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import '../../services/dual_camera_capability_service.dart';
import '../../services/speech_timing_profile_service.dart';

class SettingsFilterSheet extends StatelessWidget {
  const SettingsFilterSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    this.showCameraSettings = true,
    this.showVoiceSettings = true,
    this.showReaderSettings = true,
    this.simpleReadingMode = false,
    this.dualCameraCapabilityFuture,
    this.supportedFrameRates = const [],
    this.supportedStabilizationModes = const [CameraStabilizationMode.off],
    this.previewStreamSizeLabel,
  });

  final List<int> supportedFrameRates;
  final List<CameraStabilizationMode> supportedStabilizationModes;
  final String? previewStreamSizeLabel;

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final bool showCameraSettings;
  final bool showVoiceSettings;
  final bool showReaderSettings;
  final bool simpleReadingMode;
  final Future<DualCameraCapability>? dualCameraCapabilityFuture;

  String _progressionModeLabel(ReaderProgressionMode mode) => switch (mode) {
        ReaderProgressionMode.voiceMatching => 'Voice Matching',
        ReaderProgressionMode.speedAutoScroll => 'Speed-based Auto-scroll',
      };

  String _fontWeightLabel(ReaderFontWeight weight) => switch (weight) {
        ReaderFontWeight.light => 'Light',
        ReaderFontWeight.normal => 'Normal',
        ReaderFontWeight.medium => 'Medium',
        ReaderFontWeight.bold => 'Bold',
      };

  @override
  Widget build(BuildContext context) {
    final frameRateOptions = CameraFrameRate.values.where((rate) =>
        rate == CameraFrameRate.auto ||
        supportedFrameRates.contains(rate.framesPerSecond)).toList();
    final selectedFrameRate = frameRateOptions.contains(settings.frameRate)
        ? settings.frameRate
        : CameraFrameRate.auto;
    final stabilizationOptions = <CameraStabilizationMode>{
      CameraStabilizationMode.off,
      ...supportedStabilizationModes,
    }.toList();
    final selectedStabilization =
        stabilizationOptions.contains(settings.stabilizationMode)
            ? settings.stabilizationMode
            : CameraStabilizationMode.off;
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
              Text(
                simpleReadingMode ? 'Simple Reading Settings' : (showReaderSettings ? 'Reading Settings' : 'Camera Settings'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (showReaderSettings) ...[
              if (!simpleReadingMode) ...[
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
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: Text(
                  '${settings.presenterProfile.description}. ${settings.presenterProfile.deliveryGuidance} This adjusts the teleprompter only, not the video aspect ratio.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              ],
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
              if (simpleReadingMode) ...[
                _SettingLabel(
                  icon: Icons.speed,
                  label: 'Reading speed · ${settings.readingSpeedWpm} WPM',
                ),
                Slider(
                  key: const ValueKey('simple-reading-settings-wpm'),
                  min: 80,
                  max: 190,
                  divisions: 22,
                  value: settings.readingSpeedWpm.clamp(80, 190).toDouble(),
                  onChanged: (value) => onChanged(
                    settings.copyWith(readingSpeedWpm: value.round()),
                  ),
                ),
              ],
              if (showVoiceSettings && !simpleReadingMode) ...[
                DropdownButtonFormField<ReaderProgressionMode>(
                  initialValue: settings.progressionMode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Reading progression mode',
                    prefixIcon: Icon(Icons.play_circle_outline),
                  ),
                  items: ReaderProgressionMode.values
                      .map((mode) => DropdownMenuItem(
                            value: mode,
                            child: Text(_progressionModeLabel(mode)),
                          ))
                      .toList(),
                  onChanged: (mode) {
                    if (mode != null) {
                      onChanged(settings.copyWith(progressionMode: mode));
                    }
                  },
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6, bottom: 8),
                  child: Text(
                    'Voice Matching advances only on confirmed speech matches. Android may end a listening window after a pause; the app reopens short sessions. Continuous matching also depends on the installed speech service.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.swap_vert),
                title: Text(simpleReadingMode ? 'Auto Play after loading' : 'Auto-scroll by default'),
                value: settings.autoScrollEnabled,
                onChanged: (value) => onChanged(settings.copyWith(autoScrollEnabled: value)),
              ),
              _SettingLabel(
                icon: Icons.highlight,
                label: 'Reading highlight style',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const ValueKey('settings-highlight-style-line'),
                    label: const Text('Style 1 · Line'),
                    selected: settings.highlightStyle ==
                        ScrollingHighlightStyle.fadeLine,
                    onSelected: (_) => onChanged(settings.copyWith(
                      highlightStyle: ScrollingHighlightStyle.fadeLine,
                    )),
                  ),
                  ChoiceChip(
                    key: const ValueKey('settings-highlight-style-word'),
                    label: const Text('Style 2 · Word'),
                    selected: settings.highlightStyle ==
                        ScrollingHighlightStyle.wordHighlight,
                    onSelected: (_) => onChanged(settings.copyWith(
                      highlightStyle: ScrollingHighlightStyle.wordHighlight,
                    )),
                  ),
                ],
              ),
              if (simpleReadingMode || settings.focusLineMode ||
                  settings.highlightStyle != ScrollingHighlightStyle.standard) ...[
                _SettingLabel(
                  icon: Icons.vertical_align_center,
                  label: settings.focusAnchorAuto
                      ? 'Position · Auto'
                      : 'Position · ${(settings.focusAnchorPosition * 100).round()}%',
                ),
                Slider(
                  min: 0.15,
                  max: 0.80,
                  divisions: 13,
                  value: settings.focusAnchorPosition.clamp(0.15, 0.80).toDouble(),
                  onChanged: (value) => onChanged(
                    settings.copyWith(
                      focusAnchorPosition: value,
                      focusAnchorAuto: false,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: settings.focusAnchorAuto
                        ? null
                        : () => onChanged(
                              settings.copyWith(focusAnchorAuto: true),
                            ),
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Auto'),
                  ),
                ),
                if (!simpleReadingMode) Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Icon(Icons.view_agenda_outlined, size: 20),
                    const Text('Highlight'),
                    ChoiceChip(
                      avatar: const Icon(Icons.looks_one, size: 18),
                      label: const Text('1 line'),
                      selected: settings.focusLineCount == 1,
                      onSelected: (_) => onChanged(settings.copyWith(focusLineCount: 1)),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      avatar: const Icon(Icons.looks_two, size: 18),
                      label: const Text('2 lines'),
                      selected: settings.focusLineCount == 2,
                      onSelected: (_) => onChanged(settings.copyWith(focusLineCount: 2)),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      avatar: const Icon(Icons.looks_3, size: 18),
                      label: const Text('3 lines'),
                      selected: settings.focusLineCount == 3,
                      onSelected: (_) => onChanged(settings.copyWith(focusLineCount: 3)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                if (!simpleReadingMode) DropdownButtonFormField<String>(
                  initialValue: SpeechTimingProfileService.isKnownProfile(
                    settings.timingProfileId,
                  ) ? settings.timingProfileId : SpeechTimingProfileService.none,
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
                    ...SpeechTimingProfileService.patterns.map((pattern) =>
                      DropdownMenuItem<String>(
                        value: pattern.id,
                        child: Text(
                          '${pattern.label} · ${pattern.startWpm}/${pattern.middleWpm}/${pattern.endWpm} WPM',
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
                const Padding(
                  padding: EdgeInsets.only(top: 6, bottom: 8),
                  child: Text(
                    'The selected cadence changes across the paragraph: start, middle and end. Commas and sentence endings add a short pause. Only the current word changes color.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
              if (!simpleReadingMode && settings.autoScrollEnabled &&
                  (!showVoiceSettings ||
                      settings.progressionMode == ReaderProgressionMode.speedAutoScroll)) ...[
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
              ],
              if (showVoiceSettings &&
                  settings.progressionMode == ReaderProgressionMode.voiceMatching) ...[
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_outlined),
                  title: const Text('Allow network speech recognition'),
                  subtitle: const Text(
                    'When enabled, the selected provider may use online recognition and send microphone audio to its service. The provider decides its routing; this is not limited to an online fallback. When disabled, the app requests on-device recognition only and will not switch to network recognition.',
                  ),
                  value: settings.allowNetworkRecognition,
                  onChanged: (value) => onChanged(
                    settings.copyWith(allowNetworkRecognition: value),
                  ),
                ),
              ],
              ],
              if (showCameraSettings) ...[
                const Divider(height: 28),
                ExpansionTile(
                  initiallyExpanded: false,
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const Text(
                    'Camera & Effects',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cameraswitch_outlined),
                  title: const Text('Use front camera'),
                  value: settings.isFrontCamera,
                  onChanged: (value) => onChanged(
                    settings.copyWith(isFrontCamera: value),
                  ),
                ),
                DropdownButtonFormField<CameraVideoQuality>(
                  initialValue: settings.videoQuality,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Video quality (Normal Video)',
                    prefixIcon: Icon(Icons.high_quality_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: CameraVideoQuality.p480, child: Text('480p')),
                    DropdownMenuItem(value: CameraVideoQuality.p720, child: Text('720p')),
                    DropdownMenuItem(value: CameraVideoQuality.p1080, child: Text('1080p')),
                    DropdownMenuItem(value: CameraVideoQuality.p2160, child: Text('4K / 2160p')),
                    DropdownMenuItem(value: CameraVideoQuality.maxAvailable, child: Text('Maximum available')),
                  ],
                  onChanged: (value) {
                    if (value != null) onChanged(settings.copyWith(videoQuality: value));
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<CameraFrameRate>(
                  initialValue: selectedFrameRate,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Frame rate (Normal Video)',
                    prefixIcon: Icon(Icons.speed),
                  ),
                  items: [
                    const DropdownMenuItem(value: CameraFrameRate.auto, child: Text('Auto')),
                    ...frameRateOptions
                        .where((rate) => rate != CameraFrameRate.auto)
                        .map((rate) => DropdownMenuItem(
                              value: rate,
                              child: Text('${rate.framesPerSecond} FPS'),
                            )),
                  ],
                  onChanged: (value) {
                    if (value != null) onChanged(settings.copyWith(frameRate: value));
                  },
                ),
                DropdownButtonFormField<CameraStabilizationMode>(
                  initialValue: selectedStabilization,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Video stabilization (Normal Video)',
                    prefixIcon: Icon(Icons.videocam_outlined),
                  ),
                  items: stabilizationOptions.map((mode) {
                    final label = switch (mode) {
                      CameraStabilizationMode.off => 'Off',
                      CameraStabilizationMode.level1 => 'Level 1',
                      CameraStabilizationMode.level2 => 'Level 2',
                      CameraStabilizationMode.level3 => 'Level 3',
                    };
                    return DropdownMenuItem(value: mode, child: Text(label));
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) onChanged(settings.copyWith(stabilizationMode: value));
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 8),
                  child: Text(
                    'FPS choices are limited to rates advertised by the active camera. Quality is a target; CameraX may choose a lower supported size. Stabilization options are limited to modes reported by this camera.',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (previewStreamSizeLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Current preview stream: $previewStreamSizeLabel. This does not guarantee the final encoded video dimensions.',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const Divider(height: 28),
                const _SectionLabel(icon: Icons.aspect_ratio, label: 'Video Output'),
                DropdownButtonFormField<CameraAspectRatio>(
                  initialValue: settings.cameraAspectRatio,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Encoded video aspect ratio', prefixIcon: Icon(Icons.aspect_ratio)),
                  items: const [
                    DropdownMenuItem(value: CameraAspectRatio.source, child: Text('Original camera ratio')),
                    DropdownMenuItem(value: CameraAspectRatio.landscape16x9, child: Text('16:9 · YouTube')),
                    DropdownMenuItem(value: CameraAspectRatio.portrait9x16, child: Text('9:16 · Shorts / Reels')),
                    DropdownMenuItem(value: CameraAspectRatio.square1x1, child: Text('1:1 · Square')),
                  ],
                  onChanged: (value) { if (value != null) onChanged(settings.copyWith(cameraAspectRatio: value)); },
                ),
                DropdownButtonFormField<CameraCropMode>(
                  initialValue: settings.cameraCropMode,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Frame handling', prefixIcon: Icon(Icons.crop)),
                  items: const [
                    DropdownMenuItem(value: CameraCropMode.fit, child: Text('Fit · show full frame')),
                    DropdownMenuItem(value: CameraCropMode.fill, child: Text('Fill · crop to frame')),
                  ],
                  onChanged: (value) { if (value != null) onChanged(settings.copyWith(cameraCropMode: value)); },
                ),
                DropdownButtonFormField<int>(
                  initialValue: settings.maximumRecordingDurationMinutes,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Maximum recording duration', prefixIcon: Icon(Icons.timer_outlined)),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('No limit')),
                    DropdownMenuItem(value: 5, child: Text('5 minutes')),
                    DropdownMenuItem(value: 10, child: Text('10 minutes')),
                    DropdownMenuItem(value: 15, child: Text('15 minutes')),
                    DropdownMenuItem(value: 30, child: Text('30 minutes')),
                    DropdownMenuItem(value: 60, child: Text('60 minutes')),
                    DropdownMenuItem(value: 120, child: Text('120 minutes')),
                  ],
                  onChanged: (value) { if (value != null) onChanged(settings.copyWith(maximumRecordingDurationMinutes: value)); },
                ),
                DropdownButtonFormField<int>(
                  initialValue: settings.recordingCountdownSeconds,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Self Timer',
                    helperText: 'Applies to Photo and Video capture.',
                    prefixIcon: Icon(Icons.timer_3_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Off')),
                    DropdownMenuItem(value: 3, child: Text('3 seconds')),
                    DropdownMenuItem(value: 4, child: Text('4 seconds')),
                    DropdownMenuItem(value: 5, child: Text('5 seconds')),
                    DropdownMenuItem(value: 6, child: Text('6 seconds')),
                    DropdownMenuItem(value: 7, child: Text('7 seconds')),
                    DropdownMenuItem(value: 8, child: Text('8 seconds')),
                    DropdownMenuItem(value: 9, child: Text('9 seconds')),
                    DropdownMenuItem(value: 10, child: Text('10 seconds')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      onChanged(settings.copyWith(recordingCountdownSeconds: value));
                    }
                  },
                ),
                const Divider(height: 28),
                const _SectionLabel(icon: Icons.picture_in_picture_alt_outlined, label: 'Dual Camera Layout'),
                DropdownButtonFormField<DualCameraLayoutPreference>(
                  initialValue: settings.dualCameraLayout,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Composition', prefixIcon: Icon(Icons.video_camera_back_outlined)),
                  items: const [
                    DropdownMenuItem(value: DualCameraLayoutPreference.split, child: Text('Split screen')),
                    DropdownMenuItem(value: DualCameraLayoutPreference.pictureInPicture, child: Text('Picture in Picture')),
                  ],
                  onChanged: (value) { if (value != null) onChanged(settings.copyWith(dualCameraLayout: value)); },
                ),
                if (settings.dualCameraLayout == DualCameraLayoutPreference.pictureInPicture) ...[
                  _SettingLabel(icon: Icons.photo_size_select_small, label: 'PiP size: ${(settings.pipScale * 100).round()}%'),
                  Slider(min: 0.18, max: 0.48, divisions: 15, value: settings.pipScale.clamp(0.18, 0.48).toDouble(),
                    onChanged: (value) => onChanged(settings.copyWith(pipScale: value))),
                  _SettingLabel(icon: Icons.swap_horiz, label: 'PiP horizontal position: ${(settings.pipHorizontalPosition * 100).round()}%'),
                  Slider(min: 0.02, max: 0.98, divisions: 24, value: settings.pipHorizontalPosition.clamp(0.02, 0.98).toDouble(),
                    onChanged: (value) => onChanged(settings.copyWith(pipHorizontalPosition: value))),
                  _SettingLabel(icon: Icons.swap_vert, label: 'PiP vertical position: ${(settings.pipVerticalPosition * 100).round()}%'),
                  Slider(min: 0.02, max: 0.98, divisions: 24, value: settings.pipVerticalPosition.clamp(0.02, 0.98).toDouble(),
                    onChanged: (value) => onChanged(settings.copyWith(pipVerticalPosition: value))),
                  const Text('Position is measured from the top-left of the video. Controls affect the next Dual Camera recording.', style: TextStyle(fontSize: 12)),
                ],
                const SizedBox(height: 8),
                const _SettingLabel(icon: Icons.filter_vintage_outlined, label: 'Camera effect'),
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
                  'The selected effect is shown in the live camera preview and applied to the saved video after Stop. If export fails, the original recording is kept.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                FutureBuilder<DualCameraCapability>(
                  future: dualCameraCapabilityFuture,
                  builder: (context, snapshot) {
                    final capability = snapshot.data;
                    final hardwareSupported = capability?.supported == true;
                    final captureReady =
                        capability?.canOfferDualCameraCapture == true;
                    final title = snapshot.connectionState ==
                            ConnectionState.waiting
                        ? 'Checking device support…'
                        : captureReady
                            ? 'Dual-camera capture is ready'
                            : hardwareSupported
                                ? 'Device supports concurrent cameras'
                                : 'Concurrent front/rear cameras unavailable';
                    final detail = snapshot.connectionState ==
                            ConnectionState.waiting
                        ? 'Checking whether Android advertises a simultaneous front and rear camera pair.'
                        : capability?.reason ??
                            'Device capability information is unavailable.';
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              captureReady
                                  ? Icons.verified_outlined
                                  : hardwareSupported
                                      ? Icons.info_outline
                                      : Icons.camera_alt_outlined,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    detail,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  if (hardwareSupported && !captureReady) ...[
                                    const SizedBox(height: 4),
                                    const Text(
                                      'The app’s simultaneous recording and single-video composition engine is still under development. Existing single-camera recording and lens switching remain available.',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 28),
                const _SectionLabel(
                  icon: Icons.video_camera_back_outlined,
                  label: 'Recording Mode',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Normal Video'),
                      selected: settings.matchedRecordingMode == MatchedRecordingMode.normalVideo,
                      onSelected: (_) => onChanged(
                        settings.copyWith(matchedRecordingMode: MatchedRecordingMode.normalVideo),
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Strict Matched Clips'),
                      selected: settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips,
                      onSelected: (_) => onChanged(
                        settings.copyWith(matchedRecordingMode: MatchedRecordingMode.strictMatchedClips),
                      ),
                    ),
                  ],
                ),
                if (settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'The quality, FPS and stabilization controls above apply to Normal Video. Strict Matched Clips currently uses its separate native Camera2 recording profile.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const Text(
                    'Strict mode always uses the Android on-device recognizer (no online fallback), then checks complete script lines and creates matched video plus separate clean audio. Word-timing support depends on Android version and the installed speech service; if unavailable, the original recording is kept and matched export is stopped.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  _SettingLabel(
                    icon: Icons.fast_rewind,
                    label: 'Pre-roll: ${settings.preRollSeconds} sec',
                  ),
                  Slider(
                    min: 0,
                    max: 5,
                    divisions: 5,
                    value: settings.preRollSeconds.clamp(0, 5).toDouble(),
                    onChanged: (value) => onChanged(
                      settings.copyWith(preRollSeconds: value.round()),
                    ),
                  ),
                  _SettingLabel(
                    icon: Icons.fast_forward,
                    label: 'Post-roll: ${settings.postRollSeconds} sec',
                  ),
                  Slider(
                    min: 0,
                    max: 5,
                    divisions: 5,
                    value: settings.postRollSeconds.clamp(0, 5).toDouble(),
                    onChanged: (value) => onChanged(
                      settings.copyWith(postRollSeconds: value.round()),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.save_outlined),
                    title: const Text('Keep original full recording'),
                    subtitle: const Text(
                      'The original remains available as a fallback until matched video and clean audio are both verified.',
                    ),
                    value: settings.retainOriginalRecording,
                    onChanged: (value) => onChanged(
                      settings.copyWith(retainOriginalRecording: value),
                    ),
                  ),
                ],
                  ],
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
      Expanded(
         child: Text(
           label,
           style: const TextStyle(
             fontFamily: 'monospace',
             fontWeight: FontWeight.w700,
             letterSpacing: 0.1,
           ),
         ),
       ),
    ],
  );
}
