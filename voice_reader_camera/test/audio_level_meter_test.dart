import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/widgets/audio_level_meter.dart';

void main() {
  test('normalizes finite recognizer input levels to the meter range', () {
    expect(AudioLevelMeter.normalizeRecognizerLevel(-2), 0);
    expect(AudioLevelMeter.normalizeRecognizerLevel(4), closeTo(0.5, 0.0001));
    expect(AudioLevelMeter.normalizeRecognizerLevel(10), 1);
    expect(AudioLevelMeter.normalizeRecognizerLevel(-100), 0);
    expect(AudioLevelMeter.normalizeRecognizerLevel(100), 1);
    expect(AudioLevelMeter.normalizeRecognizerLevel(double.nan), 0);
  });

  testWidgets('shows the audio level arc only while Voice Matching is active',
      (tester) async {
    final level = ValueNotifier<double>(-2);
    addTearDown(level.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AudioLevelMeter(level: level, isActive: false),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('camera-audio-level-meter')), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AudioLevelMeter(level: level, isActive: true),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('camera-audio-level-meter')), findsOneWidget);
    expect(find.text('Audio level'), findsOneWidget);

    level.value = 8;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
