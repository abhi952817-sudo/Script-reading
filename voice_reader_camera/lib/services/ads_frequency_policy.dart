class AdsFrequencyPolicy {
  /// Existing grace period: no full-screen ads during the first ten
  /// successfully completed app launches.
  static const minimumSuccessfulLaunchesBeforeFullscreenAd = 10;
  static const interstitialCooldown = Duration(hours: 4);
  static const maxInterstitialsPerSession = 1;

  static bool canShowInterstitial({
    required int successfulLaunchesBeforeThisLaunch,
    required int shownThisSession,
    required DateTime now,
    DateTime? lastShownAt,
  }) {
    if (successfulLaunchesBeforeThisLaunch <
        minimumSuccessfulLaunchesBeforeFullscreenAd) {
      return false;
    }
    if (shownThisSession >= maxInterstitialsPerSession) return false;
    if (lastShownAt == null) return true;
    return !now.isBefore(lastShownAt.add(interstitialCooldown));
  }
}
