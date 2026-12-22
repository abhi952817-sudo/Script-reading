import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';

void main() {
  group('Camera recording settings', () {
    test('defaults to a broadly compatible Normal Video profile', () {
      const settings = ReaderSettings();
      expect(settings.videoQuality, CameraVideoQuality.p720);
      expect(settings.frameRate, CameraFrameRate.auto);
      expect(settings.frameRate.framesPerSecond, isNull);
      expect(settings.stabilizationMode, CameraStabilizationMode.off);
    });

    test('copyWith updates camera recording preferences independently', () {
      const settings = ReaderSettings();
      final updated = settings.copyWith(
        videoQuality: CameraVideoQuality.p1080,
        frameRate: CameraFrameRate.fps60,
        stabilizationMode: CameraStabilizationMode.level1,
      );
      expect(updated.videoQuality, CameraVideoQuality.p1080);
      expect(updated.frameRate.framesPerSecond, 60);
      expect(updated.stabilizationMode, CameraStabilizationMode.level1);
      expect(settings.videoQuality, CameraVideoQuality.p720);
    });

    test('sanitized settings preserve valid camera preferences', () {
      final settings = const ReaderSettings(
        videoQuality: CameraVideoQuality.p2160,
        frameRate: CameraFrameRate.fps30,
        stabilizationMode: CameraStabilizationMode.level2,
      ).sanitized();
      expect(settings.videoQuality, CameraVideoQuality.p2160);
      expect(settings.frameRate, CameraFrameRate.fps30);
      expect(settings.stabilizationMode, CameraStabilizationMode.level2);
    });
  });
}
