import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/session_control_bar.dart';

void main() {
  test('camera toolbar action targets adapt to compact and regular widths', () {
    expect(CameraToolbarMetrics.actionExtentForWidth(320), 42);
    expect(CameraToolbarMetrics.actionExtentForWidth(340), 48);
    expect(CameraToolbarMetrics.actionExtentForWidth(400), 48);
    expect(CameraToolbarMetrics.actionExtentForWidth(double.nan), 42);
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    bool dpad = false,
    bool canPause = false,
    bool paused = false,
    VoidCallback? onPause,
    bool photoMode = false,
    bool canTakePhoto = false,
    ValueChanged<bool>? onCaptureModeChanged,
    VoidCallback? onTakePhoto,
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
                isPhotoMode: photoMode,
                canTakePhoto: canTakePhoto,
                onCaptureModeChanged: onCaptureModeChanged,
                onTakePhoto: onTakePhoto,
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

  testWidgets('Photo and Video selectors switch mode and photo shutter is actionable', (tester) async {
    var selectedPhotoMode = false;
    var captured = false;
    await pumpBar(tester,
      canTakePhoto: true,
      onCaptureModeChanged: (value) => selectedPhotoMode = value,
      onTakePhoto: () => captured = true,
    );
    await tester.tap(find.text('PHOTO'));
    expect(selectedPhotoMode, isTrue);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SessionControlBar(
        isRecording: false,
        recordButtonEnabled: true,
        canPause: false,
        isPaused: false,
        isDpadExpanded: false,
        isTimingScrollRunning: false,
        onToggleRecord: () {},
        onTogglePause: null,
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
        isPhotoMode: true,
        canTakePhoto: true,
        onTakePhoto: () => captured = true,
      )),
    ));
    await tester.tap(find.byTooltip('Take photo'));
    expect(captured, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pause and Resume are only shown for an active recording', (tester) async {
    await pumpBar(tester, canPause: true);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    await pumpBar(tester, canPause: true, paused: true);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Word and Line highlight dots are direct accessible controls',
      (tester) async {
    var selectedLineMode = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WordLineHighlightToggle(
            lineMode: selectedLineMode,
            onChanged: (value) => selectedLineMode = value,
          ),
        ),
      ),
    );

    final wordButton = find.byTooltip('Word highlight');
    final lineButton = find.byTooltip('Line highlight');
    expect(wordButton, findsOneWidget);
    expect(lineButton, findsOneWidget);
    expect(tester.getSize(wordButton), const Size(48, 48));
    expect(tester.getSize(lineButton), const Size(48, 48));

    await tester.tap(lineButton);
    expect(selectedLineMode, isTrue);

    await tester.tap(wordButton);
    expect(selectedLineMode, isFalse);
    expect(tester.takeException(), isNull);
  });


  testWidgets('camera icon actions keep 48dp touch targets on compact width',
      (tester) async {
    await pumpBar(tester);

    for (final tooltip in [
      'Camera Filters',
      'Camera Quick Settings',
      'Saved recordings',
      'Switch front / rear camera',
    ]) {
      expect(
        tester.getSize(find.byTooltip(tooltip)),
        const Size(48, 48),
        reason: '$tooltip should retain a 48dp tap target',
      );
    }
    expect(tester.takeException(), isNull);
  });


  test('camera top toolbar uses larger tap areas when width allows', () {
    expect(CameraToolbarMetrics.actionExtentForWidth(393), 48);
    expect(CameraToolbarMetrics.actionExtentForWidth(360), 48);
  });

  test('camera top toolbar preserves compact sizing on narrow widths', () {
    expect(CameraToolbarMetrics.actionExtentForWidth(320), 42);
    expect(CameraToolbarMetrics.actionExtentForWidth(240), 42);
    expect(CameraToolbarMetrics.actionExtentForWidth(double.nan), 42);
  });

}
