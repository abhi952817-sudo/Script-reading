import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/session_control_bar.dart';

void main() {
  Future<void> pumpBar(
    WidgetTester tester, {
    bool dpad = false,
    bool canPause = false,
    bool paused = false,
    VoidCallback? onPause,
  }) async {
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
            body: SingleChildScrollView(
              child: SessionControlBar(
                isRecording: canPause,
                recordButtonEnabled: true,
                canPause: canPause,
                isPaused: paused,
                isDpadExpanded: dpad,
                isTimingScrollRunning: false,
                onToggleRecord: () {},
                onTogglePause: onPause ?? () {},
                onOpenRecordings: () {},
                onOpenQuickControls: () {},
                onToggleCameraLens: () {},
                onOpenFilters: () {},
                onToggleDpad: () {},
                onToggleTimingScroll: () {},
                onMovePrevious: () {},
                onMoveNext: () {},
                onIncreaseSpeed: () {},
                onDecreaseSpeed: () {},
                onPhotoUnavailable: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('compact camera toolbar shows Photo, Video, overflow and bottom actions',
      (tester) async {
    await pumpBar(tester);
    expect(find.text('PHOTO'), findsOneWidget);
    expect(find.text('VIDEO'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
    expect(find.byIcon(Icons.flip_camera_android_outlined), findsNothing);
    expect(find.byIcon(Icons.cameraswitch_outlined), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);
    expect(find.byIcon(Icons.fiber_manual_record), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening D-pad replaces Photo/Video and overflow controls', (tester) async {
    await pumpBar(tester, dpad: true);
    expect(find.text('PHOTO'), findsNothing);
    expect(find.text('VIDEO'), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_left_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pause and Resume are only shown for an active recording', (tester) async {
    await pumpBar(tester, canPause: true);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await pumpBar(tester, canPause: true, paused: true);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
