import 'package:camera/camera.dart';

/// Returns the requested lens only when that direction is actually present.
/// A missing front/rear lens must never silently select an unrelated camera.
CameraLensDirection? selectRequestedCameraLens(
  Iterable<CameraLensDirection> availableDirections,
  CameraLensDirection requestedDirection,
) {
  for (final direction in availableDirections) {
    if (direction == requestedDirection) return requestedDirection;
  }
  return null;
}
