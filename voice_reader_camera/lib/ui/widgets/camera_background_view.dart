import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reader_settings.dart';
import 'app_icon.dart';

class CameraBackgroundView extends StatelessWidget {
  final CameraController? controller;
  final CameraFilterPreset filterPreset;
  final bool isLoading;

  const CameraBackgroundView({
    super.key,
    required this.controller,
    required this.filterPreset,
    this.isLoading = false,
  });

  ColorFilter? _buildFilter(CameraFilterPreset preset) {
    switch (preset) {
      case CameraFilterPreset.none:
        return null;
      case CameraFilterPreset.vivid:
        return const ColorFilter.matrix([
          1.25, 0, 0, 0, 8,
          0, 1.25, 0, 0, 8,
          0, 0, 1.25, 0, 8,
          0, 0, 0, 1, 0,
        ]);
      case CameraFilterPreset.warm:
        return const ColorFilter.matrix([
          1.2, 0, 0, 0, 12,
          0, 1.0, 0, 0, 4,
          0, 0, 0.8, 0, -6,
          0, 0, 0, 1, 0,
        ]);
      case CameraFilterPreset.cool:
        return const ColorFilter.matrix([
          0.85, 0, 0, 0, -4,
          0, 1.0, 0, 0, 4,
          0, 0, 1.25, 0, 14,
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
      final scheme = Theme.of(context).colorScheme;
      return Positioned.fill(
        child: ColoredBox(
          color: scheme.surface,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  AppIcon(AppIcons.camera, size: 28, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 8),
                  Text('Starting camera...', style: TextStyle(color: scheme.onSurfaceVariant)),
                ] else ...[
                  AppIcon(AppIcons.cameraOff, size: 36, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 10),
                  Text('Camera preview not available', style: TextStyle(color: scheme.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        ),
      );
    }

    Widget preview = CameraPreview(ctrl);
    final filter = _buildFilter(filterPreset);
    if (filter != null) {
      preview = ColorFiltered(colorFilter: filter, child: preview);
    }

    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: ctrl.value.previewSize?.height ?? 1,
              height: ctrl.value.previewSize?.width ?? 1,
              child: preview,
            ),
          ),
          Container(color: Colors.black.withValues(alpha: 0.35)),
        ],
      ),
    );
  }
}
