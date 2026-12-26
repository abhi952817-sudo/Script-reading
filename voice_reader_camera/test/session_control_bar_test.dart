import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/session_control_bar.dart';

void main() {
  test('camera spacing and script loader height adapt to available height', () {
    expect(CameraScreenLayoutMetrics.topSpacerForHeight(400), 38);
    expect(CameraScreenLayoutMetrics.topSpacerForHeight(1000), 76);
    expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(400), 120);
    expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(1000), 240);
    expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(0), 0);
  });

  test('camera toolbar action targets adapt to compact and regular widths', () {
    expect(CameraToolbarMetrics.actionExtentForWidth(240), 42);
    expect(CameraToolbarMetrics.actionExtentForWidth(320), 42);
    expect(CameraToolbarMetrics.actionExtentForWidth(340), 48);
    expect(CameraToolbarMetrics.actionExtentForWidth(360), 48);
    expect(CameraToolbarMetrics.actionExtentForWidth(393), 48);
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
    VoidCallback? onOpenCameraQuickSettings,
    VoidCallback? onToggleTimingScroll,
    VoidCallback? onIncreaseSpeed,
    VoidCallback? onDecreaseSpeed,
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
                onOpenCameraQuickSettings: onOpenCameraQuickSettings ?? () {},
                onToggleCameraLens: () {},
                onOpenFilters: () {},
                onToggleDpad: () {},
                onToggleTimingScroll: onToggleTimingScroll ?? () {},
                onMovePrevious: () {},
                onMoveNext: () {},
                onIncreaseSpeed: onIncreaseSpeed ?? () {},
                onDecreaseSpeed: onDecreaseSpeed ?? () {},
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

  testWidgets('D-pad Play and speed buttons dispatch their actions', (tester) async {
    var playCount = 0;
    var fasterCount = 0;
    var slowerCount = 0;

    await pumpBar(
      tester,
      dpad: true,
      onToggleTimingScroll: () => playCount++,
      onIncreaseSpeed: () => fasterCount++,
      onDecreaseSpeed: () => slowerCount++,
    );

    await tester.tap(find.byTooltip('Start teleprompter'));
    await tester.tap(find.byTooltip('Increase reading speed'));
    await tester.tap(find.byTooltip('Decrease reading speed'));

    expect(playCount, 1);
    expect(fasterCount, 1);
    expect(slowerCount, 1);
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
        onOpenCameraQuickSettings: () {},
        onToggleCameraLens: () {},
        onOpenFilters: () {},
        onToggleDpad: () {},
        onToggleTimingScroll: () {},
        onMovePrevious: () {},
        onMoveNext: () {},
        onIncreaseSpeed: () {},
        onDecreaseSpeed: () {},
        isPhotoMode: true,
        canTakePhoto: true,
        onTakePhoto: () => captured = true,
      )),
    ));
    await tester.tap(find.byTooltip('Take photo'));
    expect(captured, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('D-pad toggle sits below Photo/Video as in the camera blueprint', (
    tester,
  ) async {
    await pumpBar(tester);

    final openArrow = find.byTooltip('Open D-pad');
    final photoMode = find.text('PHOTO');
    expect(openArrow, findsOneWidget);
    expect(photoMode, findsOneWidget);
    expect(tester.getTopLeft(openArrow).dy, greaterThan(tester.getTopLeft(photoMode).dy));

    await pumpBar(tester, dpad: true);
    expect(find.byTooltip('Close D-pad'), findsOneWidget);
    expect(find.text('PHOTO'), findsNothing);
    expect(find.text('VIDEO'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera middle controls show the two-dot selector and unavailable effects', (
    tester,
  ) async {
    final unavailable = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraFeatureControls(
            lineMode: false,
            onHighlightModeChanged: (_) {},
            onUnavailableFeatureTap: unavailable.add,
          ),
        ),
      ),
    );

    expect(find.byTooltip('Word highlight'), findsOneWidget);
    expect(find.byTooltip('Line highlight'), findsOneWidget);
    expect(find.text('Background Blur'), findsOneWidget);
    expect(find.byTooltip('Background Blur unavailable'), findsOneWidget);
    expect(find.byTooltip('Color Grading unavailable'), findsOneWidget);
    await tester.tap(find.byTooltip('Background Blur unavailable'));
    await tester.tap(find.byTooltip('Color Grading unavailable'));
    expect(unavailable, ['Background Blur', 'Color Grading']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saved recordings action is disabled during capture', (
    tester,
  ) async {
    await pumpBar(tester, canPause: true);

    final galleryButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.photo_library_outlined),
    );
    expect(galleryButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Photo/Video switch disappears while Video remains locked during recording', (
    tester,
  ) async {
    await pumpBar(tester, canPause: true);

    expect(find.text('PHOTO'), findsNothing);
    expect(find.text('VIDEO'), findsNothing);
    expect(find.byTooltip('Open D-pad'), findsOneWidget);
    expect(find.byTooltip('Camera Filters'), findsOneWidget);
    expect(find.byTooltip('Camera Quick Settings'), findsOneWidget);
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

  testWidgets('Camera Quick Settings overflow dispatches its dedicated action',
      (tester) async {
    var opened = 0;
    await pumpBar(
      tester,
      onOpenCameraQuickSettings: () => opened++,
    );

    await tester.tap(find.byTooltip('Camera Quick Settings'));

    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });


  group('CameraScreenLayoutMetrics responsive geometry', () {
    test('keeps the reference top gap on tall screens and reduces it on short screens', () {
      expect(CameraScreenLayoutMetrics.topSpacerForHeight(800), 76);
      expect(CameraScreenLayoutMetrics.topSpacerForHeight(600), closeTo(57, 0.01));
      expect(CameraScreenLayoutMetrics.topSpacerForHeight(320), closeTo(30.4, 0.01));
      expect(CameraScreenLayoutMetrics.topSpacerForHeight(120), 16);
      expect(CameraScreenLayoutMetrics.topSpacerForHeight(double.nan), 16);
    });

    test('caps the expanded loader to a scrollable share of available height', () {
      expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(320), 96);
      expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(600), 180);
      expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(800), 240);
      expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(1200), 240);
      expect(CameraScreenLayoutMetrics.loaderMaxHeightForHeight(double.nan), 0);
    });
  });

}
