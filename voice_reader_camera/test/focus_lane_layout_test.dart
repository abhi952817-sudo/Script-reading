import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/utils/focus_lane_layout.dart';

void main() {
  test('automatic lane centers on short, tall, portrait and landscape viewports', () {
    for (final height in [240.0, 420.0, 600.0, 900.0]) {
      expect(
        FocusLaneLayout.resolve(
          viewportHeight: height,
          topSafeInset: 0,
          bottomSafeInset: 0,
          automatic: true,
          manualPosition: 0.2,
        ),
        0.5,
      );
    }
  });

  test('automatic lane centers inside asymmetric safe-area insets', () {
    final position = FocusLaneLayout.resolve(
      viewportHeight: 800,
      topSafeInset: 48,
      bottomSafeInset: 24,
      automatic: true,
      manualPosition: 0.5,
    );

    expect(position, closeTo(0.515, 0.0001));
  });

  test('safe-area insets are capped so unusual device metrics cannot displace lane', () {
    final position = FocusLaneLayout.resolve(
      viewportHeight: 400,
      topSafeInset: 1000,
      bottomSafeInset: 1000,
      automatic: true,
      manualPosition: 0.5,
    );

    expect(position, 0.5);
  });

  test('manual lane overrides automatic calculation and remains bounded', () {
    expect(
      FocusLaneLayout.resolve(
        viewportHeight: 800,
        topSafeInset: 40,
        bottomSafeInset: 20,
        automatic: false,
        manualPosition: 0.72,
      ),
      0.72,
    );
    expect(
      FocusLaneLayout.resolve(
        viewportHeight: 800,
        topSafeInset: 40,
        bottomSafeInset: 20,
        automatic: false,
        manualPosition: 2,
      ),
      0.8,
    );
  });

  test('invalid viewport and inset metrics safely fall back', () {
    expect(
      FocusLaneLayout.resolve(
        viewportHeight: double.nan,
        topSafeInset: double.infinity,
        bottomSafeInset: -20,
        automatic: true,
        manualPosition: 0.3,
      ),
      0.5,
    );
    expect(
      FocusLaneLayout.resolve(
        viewportHeight: 500,
        topSafeInset: double.nan,
        bottomSafeInset: double.infinity,
        automatic: true,
        manualPosition: 0.3,
      ),
      0.5,
    );
  });
}
