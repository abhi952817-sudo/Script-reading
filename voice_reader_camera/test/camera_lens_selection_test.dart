import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/camera_lens_selection.dart';

void main() {
  group('selectRequestedCameraLens', () {
    test('selects the requested front camera when available', () {
      expect(
        selectRequestedCameraLens(
          [CameraLensDirection.back, CameraLensDirection.front],
          CameraLensDirection.front,
        ),
        CameraLensDirection.front,
      );
    });

    test('selects the requested rear camera when available', () {
      expect(
        selectRequestedCameraLens(
          [CameraLensDirection.front, CameraLensDirection.back],
          CameraLensDirection.back,
        ),
        CameraLensDirection.back,
      );
    });

    test('does not silently substitute the rear camera for a missing front camera', () {
      expect(
        selectRequestedCameraLens(
          [CameraLensDirection.back, CameraLensDirection.external],
          CameraLensDirection.front,
        ),
        isNull,
      );
    });

    test('does not silently substitute the front camera for a missing rear camera', () {
      expect(
        selectRequestedCameraLens(
          [CameraLensDirection.front],
          CameraLensDirection.back,
        ),
        isNull,
      );
    });

    test('returns null when the device reports no cameras', () {
      expect(
        selectRequestedCameraLens(
          const <CameraLensDirection>[],
          CameraLensDirection.front,
        ),
        isNull,
      );
    });
  });
}
