import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/recording_countdown_controller.dart';

void main() {
  testWidgets('countdown ticks to zero and completes capture once',
      (tester) async {
    final countdown = RecordingCountdownController();
    var updates = 0;

    final result = countdown.start(
      seconds: 3,
      isForeground: () => true,
      onChanged: () => updates++,
    );

    expect(countdown.isActive, isTrue);
    expect(countdown.remainingSeconds, 3);

    await tester.pump(const Duration(seconds: 1));
    expect(countdown.remainingSeconds, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(countdown.remainingSeconds, 1);
    await tester.pump(const Duration(seconds: 1));

    expect(await result, isTrue);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);
    expect(updates, 4);
  });

  testWidgets('manual cancellation clears the overlay and completes false',
      (tester) async {
    final countdown = RecordingCountdownController();
    var updates = 0;

    final result = countdown.start(
      seconds: 5,
      isForeground: () => true,
      onChanged: () => updates++,
    );
    expect(countdown.remainingSeconds, 5);

    countdown.cancel(onChanged: () => updates++);

    expect(await result, isFalse);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);
    expect(updates, 2);

    await tester.pump(const Duration(seconds: 2));
    expect(countdown.remainingSeconds, isNull);
  });

  testWidgets('background transition cancels and clears the visible value',
      (tester) async {
    final countdown = RecordingCountdownController();
    var foreground = true;
    var updates = 0;

    final result = countdown.start(
      seconds: 5,
      isForeground: () => foreground,
      onChanged: () => updates++,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(countdown.remainingSeconds, 4);

    foreground = false;
    await tester.pump(const Duration(seconds: 1));

    expect(await result, isFalse);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);
    expect(updates, 3);
  });

  testWidgets('dispose completes pending countdown without stale timer updates',
      (tester) async {
    final countdown = RecordingCountdownController();
    var updates = 0;

    final result = countdown.start(
      seconds: 5,
      isForeground: () => true,
      onChanged: () => updates++,
    );
    countdown.dispose();

    expect(await result, isFalse);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);

    await tester.pump(const Duration(seconds: 2));
    expect(updates, 1);
    expect(countdown.remainingSeconds, isNull);
  });

  testWidgets('zero-second setting starts capture without showing a timer',
      (tester) async {
    final countdown = RecordingCountdownController();
    final result = countdown.start(
      seconds: 0,
      isForeground: () => true,
      onChanged: () {},
    );

    expect(await result, isTrue);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);
  });

  testWidgets('backgrounded start is rejected without showing a timer',
      (tester) async {
    final countdown = RecordingCountdownController();
    final result = countdown.start(
      seconds: 5,
      isForeground: () => false,
      onChanged: () {},
    );

    expect(await result, isFalse);
    expect(countdown.isActive, isFalse);
    expect(countdown.remainingSeconds, isNull);
  });
}
