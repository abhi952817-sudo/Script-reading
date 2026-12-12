import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/dual_camera_capability_service.dart';

void main() {
  group('DualCameraCapability', () {
    test('requires a reported front and rear pair', () {
      final report = DualCameraCapability.fromMap({
        'supported': true,
        'apiLevel': 35,
        'cameraCount': 3,
        'frontCameraId': '1',
        'backCameraId': '0',
        'frontVideoSizes': [
          {'width': 1280, 'height': 720},
        ],
        'backVideoSizes': [
          {'width': 1920, 'height': 1080},
        ],
        'reason': 'Concurrent pair advertised.',
        'captureImplemented': false,
      });

      expect(report.supported, isTrue);
      expect(report.frontCameraId, '1');
      expect(report.backCameraId, '0');
      expect(report.frontVideoSizes.single.width, 1280);
      expect(report.backVideoSizes.single.height, 1080);
      expect(report.canOfferDualCameraCapture, isFalse);
    });

    test('does not trust supported flag when a lens id is missing', () {
      final report = DualCameraCapability.fromMap({
        'supported': true,
        'apiLevel': 35,
        'cameraCount': 2,
        'frontCameraId': null,
        'backCameraId': '0',
        'reason': 'Malformed platform response.',
      });

      expect(report.supported, isFalse);
      expect(report.canOfferDualCameraCapture, isFalse);
    });

    test('treats invalid stream sizes as malformed and skips them', () {
      final report = DualCameraCapability.fromMap({
        'supported': true,
        'apiLevel': 35,
        'cameraCount': 2,
        'frontCameraId': '1',
        'backCameraId': '0',
        'frontVideoSizes': [
          {'width': 0, 'height': 720},
          {'width': 1280, 'height': 720},
        ],
        'backVideoSizes': 'not-a-list',
        'reason': 'Pair found.',
        'captureImplemented': false,
      });

      expect(report.frontVideoSizes, hasLength(1));
      expect(report.frontVideoSizes.single.width, 1280);
      expect(report.backVideoSizes, isEmpty);
    });

    test('offers capture only when a concurrent pair and engine are available', () {
      final report = DualCameraCapability.fromMap({
        'supported': true,
        'apiLevel': 35,
        'cameraCount': 2,
        'frontCameraId': '1',
        'backCameraId': '0',
        'reason': 'Concurrent pair advertised.',
        'captureImplemented': true,
      });

      expect(report.supported, isTrue);
      expect(report.captureImplemented, isTrue);
      expect(report.canOfferDualCameraCapture, isTrue);
    });

    test('does not offer capture when the engine is not implemented', () {
      final report = DualCameraCapability.fromMap({
        'supported': true,
        'apiLevel': 35,
        'cameraCount': 2,
        'frontCameraId': '1',
        'backCameraId': '0',
        'reason': 'Concurrent pair advertised.',
        'captureImplemented': false,
      });

      expect(report.canOfferDualCameraCapture, isFalse);
    });
  });
}
