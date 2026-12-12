import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/camera_recorder_service.dart';

void main() {
  group('CameraExposureRange', () {
    test('exposes an adjustable EV range only when supported', () {
      expect(
        const CameraExposureRange(min: -2, max: 2, step: 0.5).isAdjustable,
        isTrue,
      );
      expect(
        const CameraExposureRange(min: 0, max: 0, step: -1).isAdjustable,
        isFalse,
      );
      expect(
        const CameraExposureRange(min: -1, max: 1, step: -1).isAdjustable,
        isFalse,
      );
    });

    test('clamps values and provides neutral exposure', () {
      const range = CameraExposureRange(min: -2, max: 2, step: 0.5);

      expect(range.neutral, 0);
      expect(range.clamp(-3), -2);
      expect(range.clamp(1.5), 1.5);
      expect(range.clamp(3), 2);
    });

    test('hides the slider when the camera reports continuous or invalid steps safely', () {
      expect(
        const CameraExposureRange(min: -1, max: 1, step: 0).divisions,
        isNull,
      );
      expect(
        const CameraExposureRange(min: -1, max: 1, step: 0.5).divisions,
        4,
      );
    });
  });
}
