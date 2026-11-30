import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/camera_recorder_service.dart';

void main() {
  group('CameraRecorderService.normalizeMeteringPoint', () {
    test('keeps normalized preview coordinates unchanged', () {
      expect(
        CameraRecorderService.normalizeMeteringPoint(const Offset(0.25, 0.75)),
        const Offset(0.25, 0.75),
      );
    });

    test('clamps taps that fall outside normalized bounds', () {
      expect(
        CameraRecorderService.normalizeMeteringPoint(const Offset(-0.2, 1.4)),
        const Offset(0, 1),
      );
    });

    test('rejects non-finite coordinates', () {
      expect(
        () => CameraRecorderService.normalizeMeteringPoint(
          const Offset(double.nan, 0.5),
        ),
        throwsArgumentError,
      );
    });
  });
}
