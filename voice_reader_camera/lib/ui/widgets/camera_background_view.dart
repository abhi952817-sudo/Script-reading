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

  static ColorFilter? filterForPreset(CameraFilterPreset preset) {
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

  /// Applies the lightweight Flutter effect to CameraX and native Camera2
  /// texture previews. Standard CameraX recordings split at filter changes and
  /// export each segment with the preset active during that segment; the preview
  /// path itself does not copy or transform encoded camera frames.
  static Widget applyFilter(Widget child, CameraFilterPreset preset) {
    final filter = filterForPreset(preset);
    return filter == null ? child : ColorFiltered(colorFilter: filter, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return const Positioned.fill(
        child: ColoredBox(color: Colors.black),
      );
    }

    final preview = applyFilter(CameraPreview(ctrl), filterPreset);

    // CameraPreview already applies the camera sensor/display rotation and
    // its own preview aspect ratio. Wrapping it in another AspectRatio using
    // the unrotated sensor ratio constrains a portrait preview to a landscape
    // box (or vice versa), which visibly clips the center of the image.
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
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
                child: preview,
              ),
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
              // Keep teleprompter text readable without darkening the preview.
              IgnorePointer(
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.20)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
