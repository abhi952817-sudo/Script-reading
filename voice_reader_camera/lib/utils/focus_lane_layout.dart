/// Calculates a stable focus-lane position for the available reading viewport.
class FocusLaneLayout {
  const FocusLaneLayout._();

  /// Returns a normalized vertical alignment in the range 0.15..0.80.
  ///
  /// Automatic mode centers the lane inside the usable viewport after
  /// accounting for system safe-area insets. Each inset is capped at 12% of
  /// the viewport so malformed platform metrics cannot push the lane away.
  /// Manual mode preserves the user's chosen normalized position.
  static double resolve({
    required double viewportHeight,
    required double topSafeInset,
    required double bottomSafeInset,
    required bool automatic,
    required double manualPosition,
  }) {
    if (!automatic) {
      return manualPosition.isFinite
          ? manualPosition.clamp(0.15, 0.80).toDouble()
          : 0.5;
    }

    if (!viewportHeight.isFinite || viewportHeight <= 0) return 0.5;

    double safeInset(double value) {
      if (!value.isFinite || value <= 0) return 0;
      return value.clamp(0.0, viewportHeight * 0.12).toDouble();
    }

    final top = safeInset(topSafeInset);
    final bottom = safeInset(bottomSafeInset);
    final usableHeight =
        (viewportHeight - top - bottom).clamp(1.0, viewportHeight);
    final usableCenter = top + (usableHeight / 2);

    return (usableCenter / viewportHeight).clamp(0.15, 0.80).toDouble();
  }
}
