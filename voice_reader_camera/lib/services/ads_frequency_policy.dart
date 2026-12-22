class AdsFrequencyPolicy {
  static const appOpenLaunchSkipCount = 10;
  static const appOpenCooldown = Duration(hours: 4);
  static const interstitialCooldown = Duration(minutes: 15);
  static const maxInterstitialsPerSession = 1;

  static bool shouldShowAppOpen({
    required int previousSuccessfulLaunches,
    required DateTime now,
    DateTime? lastShownAt,
  }) {
    if (previousSuccessfulLaunches < appOpenLaunchSkipCount) return false;
    if (lastShownAt == null) return true;
    return !now.isBefore(lastShownAt.add(appOpenCooldown));
  }

  static bool canShowInterstitial({
    required int shownThisSession,
    required DateTime now,
    DateTime? lastShownAt,
  }) {
    if (shownThisSession >= maxInterstitialsPerSession) return false;
    if (lastShownAt == null) return true;
    return !now.isBefore(lastShownAt.add(interstitialCooldown));
  }
}
