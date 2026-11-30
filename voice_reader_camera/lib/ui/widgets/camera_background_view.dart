import 'dart:ui' show Offset;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';

class CameraBackgroundView extends StatelessWidget {
  final CameraController? controller;
  final CameraFilterPreset filterPreset;
  final ValueChanged<Offset>? onTapFocus;
  final Offset? focusIndicator;

  const CameraBackgroundView({
    super.key,
    required this.controller,
    required this.filterPreset,
    this.onTapFocus,
    this.focusIndicator,
  });

  ColorFilter? _buildFilter(CameraFilterPreset preset) {
    switch (preset) {
      case CameraFilterPreset.none:
        return null;
      case CameraFilterPreset.vivid:
        return const ColorFilter.matrix([
          1.12, 0, 0, 0, 0,
          0, 1.12, 0, 0, 0,
          0, 0, 1.12, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case CameraFilterPreset.warm:
        return const ColorFilter.matrix([
          1.08, 0, 0, 0, 0,
          0, 1.0, 0, 0, 0,
          0, 0, 0.94, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case CameraFilterPreset.cool:
        return const ColorFilter.matrix([
          0.96, 0, 0, 0, 0,
          0, 1.0, 0, 0, 0,
          0, 0, 1.08, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case CameraFilterPreset.mono:
        return const ColorFilter.matrix([
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return const Positioned.fill(
        child: ColoredBox(color: Colors.black),
      );
    }

    final filter = _buildFilter(filterPreset);
    Widget preview = CameraPreview(ctrl);
    if (filter != null) {
      preview = ColorFiltered(colorFilter: filter, child: preview);
    }

    // Keep the sensor's real aspect ratio. BoxFit.cover can crop a portrait
    // camera preview substantially on phones with different sensor ratios,
    // making framing look unexpectedly tight.
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: ctrl.value.aspectRatio,
                child: LayoutBuilder(
                  builder: (context, constraints) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: onTapFocus == null
                        ? null
                        : (details) {
                            final width = constraints.maxWidth;
                            final height = constraints.maxHeight;
                            if (width <= 0 || height <= 0) return;
                            onTapFocus!(Offset(
                              (details.localPosition.dx / width)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                              (details.localPosition.dy / height)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                            ));
                          },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        preview,
                        if (focusIndicator != null)
                          Align(
                            alignment: Alignment(
                              focusIndicator!.dx * 2 - 1,
                              focusIndicator!.dy * 2 - 1,
                            ),
                            child: IgnorePointer(
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.amberAccent,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // A subtle overlay keeps teleprompter text readable without
            // unnecessarily darkening the camera image.
            IgnorePointer(
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.20)),
            ),
          ],
        ),
      ),
    );
  }
}
