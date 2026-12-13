class AdsFrequencyPolicy {
  /// Existing grace period: no full-screen ads during the first ten
  /// successfully completed app launches.
  static const minimumSuccessfulLaunchesBeforeFullscreenAd = 10;
  static const interstitialCooldown = Duration(hours: 4);

  static bool canShowInterstitial({
    required int successfulLaunchesBeforeThisLaunch,
    required DateTime now,
    DateTime? lastShownAt,
  }) {
    if (successfulLaunchesBeforeThisLaunch <
        minimumSuccessfulLaunchesBeforeFullscreenAd) {
      return false;
    }
    if (lastShownAt == null) return true;
    return !now.isBefore(lastShownAt.add(interstitialCooldown));
  }
}

/// Captures the successful-launch count once for the current process launch.
///
/// The snapshot must remain the count *before* this launch even after the
/// successful hand-off to Home persists the increment. Both startup and the
/// splash hand-off share this future so asynchronous preference loading cannot
/// reset the counter or shift the first-ten-launch ad boundary.
class SuccessfulLaunchCounter {
  SuccessfulLaunchCounter({
    required Future<int> Function() readCount,
    required Future<void> Function(int value) writeCount,
  })  : _readCount = readCount,
        _writeCount = writeCount;

  final Future<int> Function() _readCount;
  final Future<void> Function(int value) _writeCount;

  Future<int>? _launchesBeforeThisLaunch;
  Future<void>? _markFuture;
  bool _recorded = false;

  Future<int> get launchesBeforeThisLaunch =>
      _launchesBeforeThisLaunch ??= _readCount().catchError((Object error) {
        _launchesBeforeThisLaunch = null;
        throw error;
      });

  Future<void> markSuccessfulLaunch() {
    if (_recorded) return Future<void>.value();
    return _markFuture ??= _persistSuccessfulLaunch().catchError((Object error) {
      _markFuture = null;
      throw error;
    });
  }

  Future<void> _persistSuccessfulLaunch() async {
    final previousCount = await launchesBeforeThisLaunch;
    await _writeCount(previousCount + 1);
    _recorded = true;
  }
}
