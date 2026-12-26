import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';

/// Compact camera configuration based only on settings already supported
/// by the current recording pipeline. Filters remain in their dedicated sheet.
class CompactCameraSettingsSheet extends StatelessWidget {
  const CompactCameraSettingsSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.supportedFrameRates,
    required this.supportedStabilizationModes,
    this.dualCameraAvailable = false,
    this.dualCameraModeEnabled = false,
    this.isRecording = false,
    this.onDualCameraModeChanged,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;
  final List<int> supportedFrameRates;
  final List<CameraStabilizationMode> supportedStabilizationModes;
  final bool dualCameraAvailable;
  final bool dualCameraModeEnabled;
  final bool isRecording;
  final ValueChanged<bool>? onDualCameraModeChanged;

  String _qualityLabel(CameraVideoQuality value) => switch (value) {
        CameraVideoQuality.p480 => '480p',
        CameraVideoQuality.p720 => '720p',
        CameraVideoQuality.p1080 => '1080p',
        CameraVideoQuality.p2160 => '4K',
        CameraVideoQuality.maxAvailable => 'Max',
      };

  String _frameRateLabel(CameraFrameRate value) =>
      value == CameraFrameRate.auto ? 'Auto' : '${value.framesPerSecond} FPS';

  String _stabilizationLabel(CameraStabilizationMode value) => switch (value) {
        CameraStabilizationMode.off => 'Off',
        CameraStabilizationMode.level1 => 'Level 1',
        CameraStabilizationMode.level2 => 'Level 2',
        CameraStabilizationMode.level3 => 'Level 3',
      };

  String _aspectLabel(CameraAspectRatio value) => switch (value) {
        CameraAspectRatio.source => 'Original',
        CameraAspectRatio.landscape16x9 => '16:9',
        CameraAspectRatio.portrait9x16 => '9:16',
        CameraAspectRatio.square1x1 => '1:1',
      };

  Widget _row<T>({
    required IconData icon,
    required String title,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChangedValue,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: Icon(icon, size: 18, color: const Color(0xFFE4C77B)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 13)),
          ),
          SizedBox(
            width: 132,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                isExpanded: true,
                isDense: true,
                alignment: Alignment.centerRight,
                items: items,
                onChanged: enabled ? onChangedValue : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rates = <CameraFrameRate>[
      CameraFrameRate.auto,
      ...CameraFrameRate.values.where((rate) =>
          rate != CameraFrameRate.auto &&
          supportedFrameRates.contains(rate.framesPerSecond)),
    ];
    final stabilization = <CameraStabilizationMode>{
      CameraStabilizationMode.off,
      ...supportedStabilizationModes,
    }.toList();
    final selectedRate = rates.contains(settings.frameRate)
        ? settings.frameRate
        : CameraFrameRate.auto;
    final selectedStabilization =
        stabilization.contains(settings.stabilizationMode)
            ? settings.stabilizationMode
            : CameraStabilizationMode.off;
    var dualEnabled = dualCameraModeEnabled;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16, 10, 16, MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Advanced Camera Settings',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close camera settings',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const Divider(height: 8),
            _row<CameraVideoQuality>(
              icon: Icons.high_quality_outlined,
              title: 'Video Quality',
              enabled: !isRecording,
              value: settings.videoQuality,
              items: CameraVideoQuality.values.map((value) =>
                DropdownMenuItem(value: value, child: Text(_qualityLabel(value), overflow: TextOverflow.ellipsis)),
              ).toList(),
              onChangedValue: (value) {
                if (value != null) onChanged(settings.copyWith(videoQuality: value));
              },
            ),
            _row<CameraFrameRate>(
              icon: Icons.speed,
              title: 'Frame Rate',
              enabled: !isRecording,
              value: selectedRate,
              items: rates.map((value) =>
                DropdownMenuItem(value: value, child: Text(_frameRateLabel(value))),
              ).toList(),
              onChangedValue: (value) {
                if (value != null) onChanged(settings.copyWith(frameRate: value));
              },
            ),
            _row<CameraStabilizationMode>(
              icon: Icons.videocam_outlined,
              title: 'Stabilization',
              enabled: !isRecording,
              value: selectedStabilization,
              items: stabilization.map((value) =>
                DropdownMenuItem(value: value, child: Text(_stabilizationLabel(value))),
              ).toList(),
              onChangedValue: (value) {
                if (value != null) onChanged(settings.copyWith(stabilizationMode: value));
              },
            ),
            _row<CameraAspectRatio>(
              icon: Icons.aspect_ratio,
              title: 'Aspect Ratio',
              enabled: !isRecording,
              value: settings.cameraAspectRatio,
              items: CameraAspectRatio.values.map((value) =>
                DropdownMenuItem(value: value, child: Text(_aspectLabel(value))),
              ).toList(),
              onChangedValue: (value) {
                if (value != null) onChanged(settings.copyWith(cameraAspectRatio: value));
              },
            ),
            const Padding(
              padding: EdgeInsets.only(left: 38, top: 2, bottom: 6),
              child: Text(
                'Quality, FPS and stabilization choices depend on the active camera hardware.',
                style: TextStyle(fontSize: 11, color: Colors.white60),
              ),
            ),
            const Divider(height: 10),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
                visualDensity: VisualDensity.compact,
                leading: const Icon(Icons.tune, size: 19),
                title: const Text(
                  'More Settings',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                children: [
                  SwitchListTile(
                    key: const ValueKey('camera-grid-toggle'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.grid_3x3_outlined),
                    title: const Text(
                      'Grid',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Show 3×3 framing guides over the camera preview.',
                      style: TextStyle(fontSize: 11),
                    ),
                    value: settings.cameraGridEnabled,
                    onChanged: (enabled) => onChanged(
                      settings.copyWith(cameraGridEnabled: enabled),
                    ),
                  ),
                  DropdownButtonFormField<int>(
                    key: const ValueKey('camera-self-timer'),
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
                        onChanged(
                          settings.copyWith(recordingCountdownSeconds: value),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _row<CameraCropMode>(
                    icon: Icons.crop,
                    title: 'Frame Handling',
              enabled: !isRecording,
                    value: settings.cameraCropMode,
                    items: const [
                      DropdownMenuItem(value: CameraCropMode.fit, child: Text('Fit')),
                      DropdownMenuItem(value: CameraCropMode.fill, child: Text('Fill')),
                    ],
                    onChangedValue: (value) {
                      if (value != null) onChanged(settings.copyWith(cameraCropMode: value));
                    },
                  ),
                  _row<int>(
                    icon: Icons.timer_outlined,
                    title: 'Recording Limit',
                    value: settings.maximumRecordingDurationMinutes,
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('No limit')),
                      DropdownMenuItem(value: 5, child: Text('5 min')),
                      DropdownMenuItem(value: 10, child: Text('10 min')),
                      DropdownMenuItem(value: 15, child: Text('15 min')),
                      DropdownMenuItem(value: 30, child: Text('30 min')),
                      DropdownMenuItem(value: 60, child: Text('60 min')),
                      DropdownMenuItem(value: 120, child: Text('120 min')),
                    ],
                    onChangedValue: (value) {
                      if (value != null) onChanged(settings.copyWith(maximumRecordingDurationMinutes: value));
                    },
                  ),
                  if (dualCameraAvailable)
                    StatefulBuilder(
                      builder: (context, setLocalState) {
                        return Column(
                          children: [
                            SwitchListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.picture_in_picture_alt_outlined),
                              title: const Text('Dual Camera recording',
                                  style: TextStyle(fontSize: 12)),
                              subtitle: const Text(
                                'Records front and rear cameras together with synchronized microphone audio.',
                                style: TextStyle(fontSize: 11),
                              ),
                              value: dualEnabled,
                              onChanged: isRecording ||
                                      settings.matchedRecordingMode ==
                                          MatchedRecordingMode.strictMatchedClips
                                  ? null
                                  : (enabled) {
                                      setLocalState(() => dualEnabled = enabled);
                                      onDualCameraModeChanged?.call(enabled);
                                    },
                            ),
                            if (dualEnabled) ...[
                              _row<DualCameraLayoutPreference>(
                                icon: Icons.video_camera_back_outlined,
                                title: 'Composition',
                                value: settings.dualCameraLayout,
                                items: const [
                                  DropdownMenuItem(
                                    value: DualCameraLayoutPreference.split,
                                    child: Text('Split screen'),
                                  ),
                                  DropdownMenuItem(
                                    value: DualCameraLayoutPreference.pictureInPicture,
                                    child: Text('Picture in Picture'),
                                  ),
                                ],
                                onChangedValue: (value) {
                                  if (value != null) {
                                    onChanged(settings.copyWith(dualCameraLayout: value));
                                  }
                                },
                              ),
                              if (settings.dualCameraLayout ==
                                  DualCameraLayoutPreference.pictureInPicture) ...[
                                _CompactSliderRow(
                                  label: 'PiP size · ${(settings.pipScale * 100).round()}%',
                                  value: settings.pipScale,
                                  min: 0.18,
                                  max: 0.48,
                                  divisions: 15,
                                  onChanged: (value) =>
                                      onChanged(settings.copyWith(pipScale: value)),
                                ),
                                _CompactSliderRow(
                                  label: 'PiP horizontal · ${(settings.pipHorizontalPosition * 100).round()}%',
                                  value: settings.pipHorizontalPosition,
                                  min: 0.02,
                                  max: 0.98,
                                  divisions: 24,
                                  onChanged: (value) => onChanged(
                                    settings.copyWith(pipHorizontalPosition: value),
                                  ),
                                ),
                                _CompactSliderRow(
                                  label: 'PiP vertical · ${(settings.pipVerticalPosition * 100).round()}%',
                                  value: settings.pipVerticalPosition,
                                  min: 0.02,
                                  max: 0.98,
                                  divisions: 24,
                                  onChanged: (value) => onChanged(
                                    settings.copyWith(pipVerticalPosition: value),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        );
                      },
                    ),
                  const Divider(height: 12),
                  const Text('Recording Mode', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Normal Video'),
                        selected: settings.matchedRecordingMode == MatchedRecordingMode.normalVideo,
                        onSelected: (_) => onChanged(settings.copyWith(matchedRecordingMode: MatchedRecordingMode.normalVideo)),
                      ),
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Strict Matched Clips'),
                        selected: settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips,
                        onSelected: (_) {
                          if (dualCameraModeEnabled) {
                            onDualCameraModeChanged?.call(false);
                          }
                          onChanged(settings.copyWith(
                            matchedRecordingMode:
                                MatchedRecordingMode.strictMatchedClips,
                          ));
                        },
                      ),
                    ],
                  ),
                  if (settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips) ...[
                    const Padding(
                      padding: EdgeInsets.only(top: 4, bottom: 4),
                      child: Text(
                        'Strict Matched Clips uses its separate native Camera2 profile.',
                        style: TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                    ),
                    _CompactSliderRow(
                      label: 'Pre-roll · ${settings.preRollSeconds}s',
                      value: settings.preRollSeconds.toDouble(),
                      min: 0,
                      max: 5,
                      divisions: 5,
                      onChanged: (value) => onChanged(settings.copyWith(preRollSeconds: value.round())),
                    ),
                    _CompactSliderRow(
                      label: 'Post-roll · ${settings.postRollSeconds}s',
                      value: settings.postRollSeconds.toDouble(),
                      min: 0,
                      max: 5,
                      divisions: 5,
                      onChanged: (value) => onChanged(settings.copyWith(postRollSeconds: value.round())),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Keep original recording', style: TextStyle(fontSize: 12)),
                      value: settings.retainOriginalRecording,
                      onChanged: (value) => onChanged(settings.copyWith(retainOriginalRecording: value)),
                    ),
                  ],
                  const Divider(height: 18),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      key: const ValueKey('camera-capability-notes'),
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(left: 38),
                      title: const Text(
                        'Camera capabilities',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Some advanced options depend on the active camera API.',
                        style: TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                      children: const [
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.center_focus_strong, size: 18),
                          title: Text('Focus', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Auto focus and exposure metering; tap the preview to refocus.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'Auto',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.photo_camera_outlined, size: 18),
                          title: Text('RAW / JPEG', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Still photos are saved as original JPEG. RAW/DNG capture, video aspect-ratio presets and post-export video filters are not applied to still images.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'JPEG only',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.wb_sunny_outlined, size: 18),
                          title: Text('White Balance', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Automatic white balance is managed by the camera. Manual temperature control is unavailable.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'Auto',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.nightlight, size: 18),
                          title: Text('Night Vision', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Dedicated low-light enhancement is not available in this lightweight build.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'Unavailable',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.blur_on, size: 18),
                          title: Text('Background Blur', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Live subject segmentation is not enabled; no artificial blur is applied.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'Unavailable',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.mic_none_rounded, size: 18),
                          title: Text('Microphone Source', style: TextStyle(fontSize: 12)),
                          subtitle: Text(
                            'Android selects the active built-in or connected input. Manual source selection is not exposed.',
                            style: TextStyle(fontSize: 11),
                          ),
                          trailing: SizedBox(
                            width: 68,
                            child: Text(
                              'System',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSliderRow extends StatelessWidget {
  const _CompactSliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          SizedBox(
            height: 30,
            child: Slider(
              min: min,
              max: max,
              divisions: divisions,
              value: value.clamp(min, max).toDouble(),
              onChanged: onChanged,
            ),
          ),
        ],
      );
}
