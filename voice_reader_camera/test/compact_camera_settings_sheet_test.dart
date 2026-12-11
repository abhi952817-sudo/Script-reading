import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/models/reader_settings.dart';
import '../lib/ui/widgets/compact_camera_settings_sheet.dart';

void main() {
  testWidgets('shows compact supported camera controls and More Settings',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: CompactCameraSettingsSheet(
            settings: const ReaderSettings(),
            supportedFrameRates: const [24, 30],
            supportedStabilizationModes: const [
              CameraStabilizationMode.off,
              CameraStabilizationMode.level1,
            ],
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Advanced Camera Settings'), findsOneWidget);
    expect(find.text('Video Quality'), findsOneWidget);
    expect(find.text('Frame Rate'), findsOneWidget);
    expect(find.text('Stabilization'), findsOneWidget);
    expect(find.text('Aspect Ratio'), findsOneWidget);
    expect(find.text('More Settings'), findsOneWidget);
    expect(find.text('Object Tracking'), findsNothing);
    expect(find.text('Color Grading'), findsNothing);

    await tester.tap(find.text('More Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Recording Limit'), findsOneWidget);
    expect(find.text('Dual Camera Layout'), findsNothing);
    expect(find.text('PiP Size'), findsNothing);
  });
}
