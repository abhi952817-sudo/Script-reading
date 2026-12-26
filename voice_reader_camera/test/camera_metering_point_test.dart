import 'dart:ui' show Size;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/camera_recorder_service.dart';
import 'package:voice_reader_camera/ui/widgets/camera_background_view.dart';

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

  group('CameraBackgroundView orientation geometry', () {
    test('uses portrait reciprocal and landscape sensor ratio', () {
      const sensorRatio = 16 / 9;

      expect(
        CameraBackgroundView.orientedAspectRatioFor(
          sensorAspectRatio: sensorRatio,
          orientation: DeviceOrientation.portraitUp,
        ),
        closeTo(9 / 16, 0.0001),
      );
      expect(
        CameraBackgroundView.orientedAspectRatioFor(
          sensorAspectRatio: sensorRatio,
          orientation: DeviceOrientation.landscapeLeft,
        ),
        closeTo(16 / 9, 0.0001),
      );
      expect(
        CameraBackgroundView.orientedAspectRatioFor(
          sensorAspectRatio: sensorRatio,
          orientation: DeviceOrientation.landscapeRight,
        ),
        closeTo(16 / 9, 0.0001),
      );
    });

    test('uses square fallback for invalid preview ratios', () {
      for (final ratio in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          CameraBackgroundView.orientedAspectRatioFor(
            sensorAspectRatio: ratio,
            orientation: DeviceOrientation.portraitUp,
          ),
          1.0,
        );
      }
    });
  });

  group('CameraBackgroundView preview crop geometry', () {
    test('cover size preserves the preview aspect ratio', () {
      final covered = CameraBackgroundView.coverSizeFor(
        const Size(90, 160),
        16 / 9,
      );
      expect(covered.width / covered.height, closeTo(16 / 9, 0.0001));
      expect(covered.width, greaterThan(90));
      expect(covered.height, 160);
    });

    test('tap coordinates account for the horizontal crop in portrait', () {
      final center = CameraBackgroundView.normalizePreviewTap(
        localPosition: const Offset(45, 80),
        viewportSize: const Size(90, 160),
        previewAspectRatio: 16 / 9,
      );
      final leftEdge = CameraBackgroundView.normalizePreviewTap(
        localPosition: const Offset(0, 80),
        viewportSize: const Size(90, 160),
        previewAspectRatio: 16 / 9,
      );
      final rightEdge = CameraBackgroundView.normalizePreviewTap(
        localPosition: const Offset(90, 80),
        viewportSize: const Size(90, 160),
        previewAspectRatio: 16 / 9,
      );

      expect(center.dx, closeTo(0.5, 0.0001));
      expect(center.dy, closeTo(0.5, 0.0001));
      expect(leftEdge.dx, greaterThan(0));
      expect(rightEdge.dx, lessThan(1));
      expect(leftEdge.dx, lessThan(center.dx));
      expect(rightEdge.dx, greaterThan(center.dx));
    });

    test('tap coordinates account for the vertical crop in landscape', () {
      final topEdge = CameraBackgroundView.normalizePreviewTap(
        localPosition: const Offset(80, 0),
        viewportSize: const Size(160, 90),
        previewAspectRatio: 9 / 16,
      );
      final bottomEdge = CameraBackgroundView.normalizePreviewTap(
        localPosition: const Offset(80, 90),
        viewportSize: const Size(160, 90),
        previewAspectRatio: 9 / 16,
      );

      expect(topEdge.dy, greaterThan(0));
      expect(bottomEdge.dy, lessThan(1));
      expect(topEdge.dy, lessThan(bottomEdge.dy));
    });

    test('focus marker maps back to the same visible tap position', () {
      const viewport = Size(90, 160);
      const ratio = 16 / 9;
      const tap = Offset(20, 75);
      final previewPoint = CameraBackgroundView.normalizePreviewTap(
        localPosition: tap,
        viewportSize: viewport,
        previewAspectRatio: ratio,
      );
      final markerPoint = CameraBackgroundView.viewportPointForPreviewFocus(
        previewPoint: previewPoint,
        viewportSize: viewport,
        previewAspectRatio: ratio,
      );

      expect(markerPoint.dx, closeTo(tap.dx / viewport.width, 0.0001));
      expect(markerPoint.dy, closeTo(tap.dy / viewport.height, 0.0001));
    });
  });

  group('CameraBackgroundView selected frame geometry', () {
    test('centers portrait and square frames inside a landscape viewport', () {
      expect(
        CameraBackgroundView.frameSizeFor(
          const Size(800, 400),
          9 / 16,
        ),
        const Size(225, 400),
      );
      expect(
        CameraBackgroundView.frameSizeFor(
          const Size(800, 400),
          1,
        ),
        const Size(400, 400),
      );
      final landscapeFrame = CameraBackgroundView.frameSizeFor(
        const Size(800, 400),
        16 / 9,
      );
      expect(landscapeFrame.width, closeTo(400 * 16 / 9, 0.001));
      expect(landscapeFrame.height, 400);
    });

    test('Original frame uses the full viewport and invalid sizes are safe', () {
      expect(
        CameraBackgroundView.frameSizeFor(
          const Size(800, 400),
          null,
        ),
        const Size(800, 400),
      );
      expect(
        CameraBackgroundView.frameSizeFor(
          const Size(0, 400),
          9 / 16,
        ),
        Size.zero,
      );
    });

    test('Fit contains the full source and ignores taps on letterbox bars', () {
      const frame = Size(90, 160);
      final contained = CameraBackgroundView.containSizeFor(frame, 16 / 9);
      expect(contained.width, 90);
      expect(contained.height, closeTo(50.625, 0.001));

      final center = CameraBackgroundView.normalizePreviewTapForCrop(
        localPosition: const Offset(45, 80),
        viewportSize: frame,
        previewAspectRatio: 16 / 9,
        cropMode: CameraCropMode.fit,
      );
      final letterboxTap = CameraBackgroundView.normalizePreviewTapForCrop(
        localPosition: const Offset(45, 10),
        viewportSize: frame,
        previewAspectRatio: 16 / 9,
        cropMode: CameraCropMode.fit,
      );

      expect(center, const Offset(0.5, 0.5));
      expect(letterboxTap, isNull);
    });

    test('Fill crops the source symmetrically without distorting coordinates', () {
      const frame = Size(90, 160);
      final covered = CameraBackgroundView.coverSizeFor(frame, 16 / 9);
      expect(covered.width, greaterThan(frame.width));
      expect(covered.height, frame.height);

      final left = CameraBackgroundView.normalizePreviewTapForCrop(
        localPosition: const Offset(0, 80),
        viewportSize: frame,
        previewAspectRatio: 16 / 9,
        cropMode: CameraCropMode.fill,
      );
      final center = CameraBackgroundView.normalizePreviewTapForCrop(
        localPosition: const Offset(45, 80),
        viewportSize: frame,
        previewAspectRatio: 16 / 9,
        cropMode: CameraCropMode.fill,
      );
      final right = CameraBackgroundView.normalizePreviewTapForCrop(
        localPosition: const Offset(90, 80),
        viewportSize: frame,
        previewAspectRatio: 16 / 9,
        cropMode: CameraCropMode.fill,
      );

      final leftPoint = left!;
      final centerPoint = center!;
      final rightPoint = right!;
      expect(leftPoint.dx, greaterThan(0));
      expect(centerPoint, const Offset(0.5, 0.5));
      expect(rightPoint.dx, lessThan(1));
      expect(leftPoint.dx, lessThan(centerPoint.dx));
      expect(rightPoint.dx, greaterThan(centerPoint.dx));
    });

    test('focus marker maps to the same position for Fit and Fill', () {
      for (final mode in CameraCropMode.values) {
        const frame = Size(90, 160);
        const tap = Offset(45, 80);
        final previewPoint = CameraBackgroundView.normalizePreviewTapForCrop(
          localPosition: tap,
          viewportSize: frame,
          previewAspectRatio: 16 / 9,
          cropMode: mode,
        );
        final markerPoint =
            CameraBackgroundView.viewportPointForPreviewFocusForCrop(
          previewPoint: previewPoint!,
          viewportSize: frame,
          previewAspectRatio: 16 / 9,
          cropMode: mode,
        );
        expect(markerPoint.dx, closeTo(0.5, 0.0001));
        expect(markerPoint.dy, closeTo(0.5, 0.0001));
      }
    });
    testWidgets('renders the selected frame centered inside the preview', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 800,
                height: 400,
                child: CameraPreviewFrame(
                  child: const ColoredBox(color: Colors.red),
                  sourceAspectRatio: 16 / 9,
                  frameAspectRatio: 9 / 16,
                  cropMode: CameraCropMode.fit,
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSize(
          find.byKey(const ValueKey('camera-preview-output-frame')),
        ),
        const Size(225, 400),
      );
      expect(tester.widget<FittedBox>(find.byType(FittedBox)).fit, BoxFit.contain);
      expect(tester.takeException(), isNull);
    });

    testWidgets('uses crop fill only inside the selected output frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 400,
              child: CameraPreviewFrame(
                child: const ColoredBox(color: Colors.red),
                sourceAspectRatio: 16 / 9,
                frameAspectRatio: 9 / 16,
                cropMode: CameraCropMode.fill,
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSize(
          find.byKey(const ValueKey('camera-preview-output-frame')),
        ),
        const Size(225, 400),
      );
      expect(tester.widget<FittedBox>(find.byType(FittedBox)).fit, BoxFit.cover);
      expect(tester.takeException(), isNull);
    });

  });

}
