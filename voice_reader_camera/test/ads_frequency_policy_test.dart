import 'dart:async';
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
          now: now,
        ),
        isTrue,
      );
    });

    test('requires four complete hours since the previous full-screen ad', () {
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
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
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 4)),
        ),
        isTrue,
      );
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 6)),
        ),
        isTrue,
      );
    });

    test('allows another completed-work ad in a long-running app after four hours', () {
      // There is no app-session counter. The global cooldown is the limit.
      expect(
        AdsFrequencyPolicy.canShowInterstitial(
          successfulLaunchesBeforeThisLaunch: 10,
          now: now,
          lastShownAt: now.subtract(const Duration(hours: 4)),
        ),
        isTrue,
      );
    });
  });

  group('SuccessfulLaunchCounter', () {
    test('waits for the stored count and records one successful launch', () async {
      final storedCount = Completer<int>();
      final writes = <int>[];
      final counter = SuccessfulLaunchCounter(
        readCount: () => storedCount.future,
        writeCount: (value) async => writes.add(value),
      );

      final snapshot = counter.launchesBeforeThisLaunch;
      final mark = counter.markSuccessfulLaunch();
      await Future<void>.delayed(Duration.zero);
      expect(writes, isEmpty);

      storedCount.complete(9);
      expect(await snapshot, 9);
      await mark;

      expect(writes, [10]);
      expect(await counter.launchesBeforeThisLaunch, 9);
    });

    test('keeps the pre-launch snapshot after persisting the increment', () async {
      var storedCount = 10;
      final counter = SuccessfulLaunchCounter(
        readCount: () async => storedCount,
        writeCount: (value) async {
          storedCount = value;
        },
      );

      expect(await counter.launchesBeforeThisLaunch, 10);
      await counter.markSuccessfulLaunch();

      expect(storedCount, 11);
      expect(await counter.launchesBeforeThisLaunch, 10);
    });

    test('does not increment twice when the splash hand-off is repeated',
        () async {
      var storedCount = 4;
      var writes = 0;
      final counter = SuccessfulLaunchCounter(
        readCount: () async => storedCount,
        writeCount: (value) async {
          storedCount = value;
          writes++;
        },
      );

      await Future.wait([
        counter.markSuccessfulLaunch(),
        counter.markSuccessfulLaunch(),
      ]);

      expect(storedCount, 5);
      expect(writes, 1);
    });
  });
}
