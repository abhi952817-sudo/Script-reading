import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/session_control_bar.dart';

void main() {
  testWidgets('session actions wrap without overflow on narrow screens with large text',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 420);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 420),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: SizedBox(
              width: 240,
              child: SingleChildScrollView(
                child: SessionControlBar(
                  isListening: false,
                  isRecording: false,
                  onPickFile: () {},
                  onToggleListen: () {},
                  onToggleRecord: () {},
                  onOpenSettings: () {},
                  onOpenRecordings: () {},
                  onOpenQuickControls: () {},
                  canPause: true,
                  isPaused: false,
                  onTogglePause: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PHOTO'), findsOneWidget);
    expect(find.text('VIDEO'), findsOneWidget);
    expect(find.byTooltip('Filters'), findsOneWidget);
    expect(find.byTooltip('Quick controls'), findsOneWidget);
    expect(find.byTooltip('Saved recordings'), findsOneWidget);
    expect(find.byTooltip('Pause recording'), findsOneWidget);
    expect(find.bySemanticsLabel('Start video recording'), findsOneWidget);
    expect(find.byTooltip('Switch camera'), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
    expect(find.byIcon(Icons.cameraswitch_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
