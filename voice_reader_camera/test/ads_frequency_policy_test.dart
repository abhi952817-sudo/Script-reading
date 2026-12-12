import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/ads_frequency_policy.dart';

void main() {
  group('AdsFrequencyPolicy', () {
    final now = DateTime(2026, 12, 12, 12);

    test('blocks full-screen ads during the first ten successful app launches', () {
      for (var launches = 0; launches < 10; launches++) {
        expect(
          AdsFrequencyPolicy.canShowInterstitial(
            successfulLaunchesBeforeThisLaunch: launches,
            shownThisSession: 0,
            now: now,
          ),
          isFalse,
        );
      }
    });

    test('allows a completion ad starting with the eleventh launch', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 0,
          now: now,
        ),
        isTrue,
      );
    });

    test('requires four complete hours since the previous full-screen ad', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 0,
          now: now,
          lastShownAt: now.subtract(
            const Duration(hours: 3, minutes: 59, seconds: 59),
          ),
        ),
        isFalse,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 0,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 4)),
        ),
        isTrue,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 0,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 6)),
        ),
        isTrue,
      );
    });

    test('allows at most one full-screen ad in a running app session', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 0,
          now: now,
        ),
        isTrue,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          shownThisSession: 1,
          now: now,
        ),
        isFalse,
      );
    });
  });
}
