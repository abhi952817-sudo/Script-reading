import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/ads_frequency_policy.dart';

void main() {
  group('AdsFrequencyPolicy', () {
    final now = DateTime(2026, 12, 4, 12);

    test('skips app-open ads during the first ten successful launches', () {
      for (var launches = 0; launches < 10; launches++) {
        expect(
          AdsFrequencyPolicy.shouldShowAppOpen(
            previousSuccessfulLaunches: launches,
            now: now,
          ),
          isFalse,
        );
      }
    });

    test('allows app-open from the eleventh launch when cooldown passed', () {
      expect(
        AdsFrequencyPolicy.shouldShowAppOpen(
          previousSuccessfulLaunches: 10,
          now: now,
        ),
        isTrue,
      );
      expect(
        AdsFrequencyPolicy.shouldShowAppOpen(
          previousSuccessfulLaunches: 10,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 4)),
        ),
        isTrue,
      );
    });

    test('blocks app-open until four hours have elapsed', () {
      expect(
        AdsFrequencyPolicy.shouldShowAppOpen(
          previousSuccessfulLaunches: 20,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 3, minutes: 59)),
        ),
        isFalse,
      );
    });

    test('allows at most one interstitial in a session', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          shownThisSession: 0,
          now: now,
        ),
        isTrue,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          shownThisSession: 1,
          now: now,
        ),
        isFalse,
      );
    });

    test('enforces the global fifteen-minute interstitial cooldown', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          shownThisSession: 0,
          now: now,
          lastShownAt: now.subtract(const Duration(minutes: 14, seconds: 59)),
        ),
        isFalse,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          shownThisSession: 0,
          now: now,
          lastShownAt: now.subtract(const Duration(minutes: 15)),
        ),
        isTrue,
      );
    });
  });
}
