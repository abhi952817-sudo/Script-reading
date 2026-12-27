import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/compact_camera_settings_sheet.dart';

void main() {
  testWidgets('shows compact supported camera controls and More Settings',
      (tester) async {
    var settings = const ReaderSettings();
    var dualCameraEnabled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
          body: CompactCameraSettingsSheet(
            settings: settings,
            supportedFrameRates: const [24, 30],
            supportedStabilizationModes: const [
              CameraStabilizationMode.off,
              CameraStabilizationMode.level1,
            ],
            dualCameraAvailable: true,
            dualCameraModeEnabled: dualCameraEnabled,
            onDualCameraModeChanged: (enabled) =>
                setState(() => dualCameraEnabled = enabled),
            onChanged: (updated) => setState(() => settings = updated),
          ),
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
    expect(find.text('Dual Camera recording'), findsOneWidget);
    expect(find.text('Dual Camera Layout'), findsNothing);
    expect(find.text('PiP Size'), findsNothing);
    expect(find.text('Recording Mode'), findsOneWidget);
    await tester.tap(find.text('Dual Camera recording'));
    await tester.pumpAndSettle();
    expect(dualCameraEnabled, isTrue);
    expect(find.text('Composition'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<DualCameraLayoutPreference>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Picture in Picture').last);
    await tester.pumpAndSettle();
    expect(settings.dualCameraLayout, DualCameraLayoutPreference.pictureInPicture);
    expect(find.textContaining('PiP size'), findsOneWidget);
    await tester.ensureVisible(find.text('Strict Matched Clips'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Strict Matched Clips'));
    await tester.pumpAndSettle();
    expect(settings.matchedRecordingMode, MatchedRecordingMode.strictMatchedClips);
    expect(dualCameraEnabled, isFalse);
    expect(find.text('Pre-roll · 3s'), findsOneWidget);
    expect(find.text('Post-roll · 3s'), findsOneWidget);
    expect(find.text('Keep original recording'), findsOneWidget);
  });
  testWidgets('camera More Settings stay scrollable at 240px with large text',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 420);
    tester.view.devicePixelRatio = 1;

    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 420),
            textScaler: TextScaler.linear(2),
          ),
          child: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: CompactCameraSettingsSheet(
                settings: settings,
                supportedFrameRates: const [24, 30],
                supportedStabilizationModes: const [
                  CameraStabilizationMode.off,
                  CameraStabilizationMode.level1,
                ],
                onChanged: (updated) => setState(() => settings = updated),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Advanced Camera Settings'), findsOneWidget);
    expect(find.text('Video Quality'), findsOneWidget);
    expect(find.text('Frame Rate'), findsOneWidget);
    expect(find.text('Aspect Ratio'), findsOneWidget);
    expect(find.text('More Settings'), findsOneWidget);

    await tester.ensureVisible(find.text('More Settings'));
    await tester.tap(find.text('More Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('camera-self-timer')));
    expect(find.byKey(const ValueKey('camera-self-timer')), findsOneWidget);

    final notes = find.byKey(const ValueKey('camera-capability-notes'));
    await tester.ensureVisible(notes);
    await tester.tap(notes);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Background Blur'));
    expect(find.text('RAW / JPEG'), findsOneWidget);
    expect(
      find.textContaining(
        'The selected frame ratio and Fit/Fill handling are applied before saving;',
      ),
      findsOneWidget,
    );

    expect(find.text('White Balance'), findsOneWidget);
    expect(find.text('Night Vision'), findsOneWidget);
    expect(find.text('Background Blur'), findsOneWidget);
    expect(find.text('Microphone Source'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });



  testWidgets('Self Timer selection updates the Photo and Video countdown setting',
      (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: CompactCameraSettingsSheet(
              settings: settings,
              supportedFrameRates: const [24, 30],
              supportedStabilizationModes: const [
                CameraStabilizationMode.off,
                CameraStabilizationMode.level1,
              ],
              onChanged: (updated) => setState(() => settings = updated),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('More Settings'));
    await tester.pumpAndSettle();
    final timer = find.byKey(const ValueKey('camera-self-timer'));
    await tester.ensureVisible(timer);
    await tester.tap(timer);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 seconds').last);
    await tester.pumpAndSettle();

    expect(settings.recordingCountdownSeconds, 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locks frame ratio and frame handling during recording',
      (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: CompactCameraSettingsSheet(
            settings: settings,
            supportedFrameRates: const [24, 30],
            supportedStabilizationModes: const [
              CameraStabilizationMode.off,
              CameraStabilizationMode.level1,
            ],
            isRecording: true,
            onChanged: (updated) => settings = updated,
          ),
        ),
      ),
    );

    final aspectRatio = tester.widget<DropdownButton<CameraAspectRatio>>(
      find.byType(DropdownButton<CameraAspectRatio>),
    );
    expect(aspectRatio.onChanged, isNull);

    await tester.tap(find.text('More Settings'));
    await tester.pumpAndSettle();
    final frameHandling = tester.widget<DropdownButton<CameraCropMode>>(
      find.byType(DropdownButton<CameraCropMode>),
    );
    expect(frameHandling.onChanged, isNull);
    expect(tester.takeException(), isNull);
  });

}
