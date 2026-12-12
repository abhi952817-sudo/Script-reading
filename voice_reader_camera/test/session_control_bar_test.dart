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

    expect(find.text('फ़ाइल जोड़ें'), findsOneWidget);
    expect(find.text('आवाज़ से चलाएँ'), findsOneWidget);
    expect(find.text('रोकें'), findsOneWidget);
    expect(find.text('रिकॉर्ड करें'), findsOneWidget);
    expect(find.text('रिकॉर्डिंग'), findsOneWidget);
    expect(find.text('सेटिंग'), findsOneWidget);
    expect(find.text('Quick'), findsOneWidget);
    expect(find.byIcon(Icons.note_add_outlined), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(find.byIcon(Icons.fiber_manual_record), findsOneWidget);
    expect(find.byIcon(Icons.video_library_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
