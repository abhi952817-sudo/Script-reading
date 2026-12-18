import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/widgets/recording_countdown_overlay.dart';

void main() {
  testWidgets('countdown overlay displays the remaining time and cancel action',
      (tester) async {
    var cancelCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RecordingCountdownOverlay(
              secondsRemaining: 5,
              onCancel: () => cancelCalls++,
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('recording-countdown-overlay')), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.byTooltip('Cancel recording countdown'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(cancelCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
