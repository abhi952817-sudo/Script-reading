import 'dart:ui' show Offset, Size;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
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

  /// Applies the same lightweight Flutter preview effect to CameraX and
  /// native Camera2 texture previews. Encoded files are processed separately
  /// after Stop, so this never adds a CPU frame-copy pipeline to recording.
  static Widget applyFilter(Widget child, CameraFilterPreset preset) {
    final filter = filterForPreset(preset);
    return filter == null
        ? child
        : ColorFiltered(colorFilter: filter, child: child);
  }

  /// Matches CameraPreview's orientation rules so its aspect ratio is not
  /// distorted when the preview is expanded to fill the camera viewport.
  static double displayAspectRatioFor(CameraController controller) {
    final value = controller.value;
    final orientation = (value.isRecordingVideo
            ? value.recordingOrientation
            : null) ??
        value.previewPauseOrientation ??
        value.lockedCaptureOrientation ??
        value.deviceOrientation;
    return orientedAspectRatioFor(
      sensorAspectRatio: value.aspectRatio,
      orientation: orientation,
    );
  }

  @visibleForTesting
  static double orientedAspectRatioFor({
    required double sensorAspectRatio,
    required DeviceOrientation orientation,
  }) {
    if (!sensorAspectRatio.isFinite || sensorAspectRatio <= 0) return 1.0;
    final landscape = orientation == DeviceOrientation.landscapeLeft ||
        orientation == DeviceOrientation.landscapeRight;
    return landscape ? sensorAspectRatio : 1 / sensorAspectRatio;
  }

  /// The natural preview size after applying BoxFit.cover to [viewportSize].
  @visibleForTesting
  static Size coverSizeFor(Size viewportSize, double previewAspectRatio) {
    if (viewportSize.width <= 0 ||
        viewportSize.height <= 0 ||
        !previewAspectRatio.isFinite ||
        previewAspectRatio <= 0) {
      return Size.zero;
    }
    final viewportAspectRatio =
        viewportSize.width / viewportSize.height;
    return viewportAspectRatio > previewAspectRatio
        ? Size(
            viewportSize.width,
            viewportSize.width / previewAspectRatio,
          )
        : Size(
            viewportSize.height * previewAspectRatio,
            viewportSize.height,
          );
  }

  /// Converts a tap in the visible, center-cropped viewport into the
  /// normalized coordinates expected by CameraController.setFocusPoint.
  @visibleForTesting
  static Offset normalizePreviewTap({
    required Offset localPosition,
    required Size viewportSize,
    required double previewAspectRatio,
  }) {
    final rendered = coverSizeFor(viewportSize, previewAspectRatio);
    if (rendered == Size.zero) return Offset.zero;
    final cropLeft = (rendered.width - viewportSize.width) / 2;
    final cropTop = (rendered.height - viewportSize.height) / 2;
    return Offset(
      ((localPosition.dx + cropLeft) / rendered.width)
          .clamp(0.0, 1.0)
          .toDouble(),
      ((localPosition.dy + cropTop) / rendered.height)
          .clamp(0.0, 1.0)
          .toDouble(),
    );
  }

  /// Maps a normalized camera point back to the visible viewport so the
  /// focus indicator stays under the user's finger after center cropping.
  @visibleForTesting
  static Offset viewportPointForPreviewFocus({
    required Offset previewPoint,
    required Size viewportSize,
    required double previewAspectRatio,
  }) {
    final rendered = coverSizeFor(viewportSize, previewAspectRatio);
    if (rendered == Size.zero) return Offset.zero;
    final cropLeft = (rendered.width - viewportSize.width) / 2;
    final cropTop = (rendered.height - viewportSize.height) / 2;
    return Offset(
      (previewPoint.dx * rendered.width - cropLeft) / viewportSize.width,
      (previewPoint.dy * rendered.height - cropTop) / viewportSize.height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    if (ctrl == null || !ctrl.value.isInitialized || ctrl.value.previewSize == null) {
      return const Positioned.fill(
        child: ColoredBox(color: Colors.black),
      );
    }

    final previewAspectRatio = displayAspectRatioFor(ctrl);

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = Size(
              constraints.maxWidth,
              constraints.maxHeight,
            );
            final indicator = focusIndicator == null
                ? null
                : viewportPointForPreviewFocus(
                    previewPoint: focusIndicator!,
                    viewportSize: viewport,
                    previewAspectRatio: previewAspectRatio,
                  );
            final indicatorIsVisible = indicator != null &&
                indicator.dx >= 0 &&
                indicator.dx <= 1 &&
                indicator.dy >= 0 &&
                indicator.dy <= 1;

            final preview = applyFilter(
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: previewAspectRatio,
                  height: 1,
                  child: CameraPreview(ctrl),
                ),
              ),
              filterPreset,
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: onTapFocus == null
                      ? null
                      : (details) {
                          if (viewport.width <= 0 || viewport.height <= 0) {
                            return;
                          }
                          onTapFocus!(
                            normalizePreviewTap(
                              localPosition: details.localPosition,
                              viewportSize: viewport,
                              previewAspectRatio: previewAspectRatio,
                            ),
                          );
                        },
                  child: preview,
                ),
                if (indicatorIsVisible)
                  Align(
                    alignment: Alignment(
                      indicator.dx * 2 - 1,
                      indicator.dy * 2 - 1,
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
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.20),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class CameraGridPainter extends CustomPainter {
  const CameraGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final oneThirdX = size.width / 3;
    final twoThirdsX = oneThirdX * 2;
    final oneThirdY = size.height / 3;
    final twoThirdsY = oneThirdY * 2;
    canvas.drawLine(Offset(oneThirdX, 0), Offset(oneThirdX, size.height), paint);
    canvas.drawLine(Offset(twoThirdsX, 0), Offset(twoThirdsX, size.height), paint);
    canvas.drawLine(Offset(0, oneThirdY), Offset(size.width, oneThirdY), paint);
    canvas.drawLine(Offset(0, twoThirdsY), Offset(size.width, twoThirdsY), paint);
  }

  @override
  bool shouldRepaint(covariant CameraGridPainter oldDelegate) => false;
}
