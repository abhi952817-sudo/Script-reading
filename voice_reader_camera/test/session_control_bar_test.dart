import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/ui/widgets/session_control_bar.dart';

void main() {
  testWidgets('compact camera controls fit narrow screens with large text',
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
                  onToggleTimingScroll: () {},
                  onAdjustAutoScrollSpeed: (_) {},
                  onAdjustScriptFontSize: (_) {},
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

    expect(find.text('PHOTO'), findsNothing);
    expect(find.text('VIDEO'), findsNothing);
    expect(find.byTooltip('Filters'), findsOneWidget);
    expect(find.byTooltip('Quick controls'), findsOneWidget);
    expect(find.byTooltip('Final Library'), findsOneWidget);
    expect(find.byTooltip('Pause recording'), findsOneWidget);
    expect(find.bySemanticsLabel('Start video recording'), findsOneWidget);
    expect(find.byTooltip('Switch camera'), findsOneWidget);
    expect(find.byTooltip('Start Auto Scroll'), findsOneWidget);
    expect(find.byTooltip('Increase reading speed'), findsOneWidget);
    expect(find.byTooltip('Decrease reading speed'), findsOneWidget);
    expect(find.byTooltip('Decrease script text size'), findsOneWidget);
    expect(find.byTooltip('Increase script text size'), findsOneWidget);
    expect(find.byIcon(Icons.photo_library_outlined), findsOneWidget);
    expect(find.byIcon(Icons.cameraswitch_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Filters action invokes its supplied filter-sheet handler',
      (tester) async {
    var filtersOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionControlBar(
            isListening: false,
            isRecording: false,
            onPickFile: () {},
            onToggleListen: () {},
            onToggleRecord: () {},
            onOpenSettings: () => filtersOpened = true,
            onOpenRecordings: () {},
            onOpenQuickControls: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Filters'));
    expect(filtersOpened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('D-pad is centered directly above the record button',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionControlBar(
            isListening: false,
            isRecording: false,
            onPickFile: () {},
            onToggleListen: () {},
            onToggleRecord: () {},
            onOpenSettings: () {},
            onOpenRecordings: () {},
            onToggleTimingScroll: () {},
            onAdjustAutoScrollSpeed: (_) {},
            onAdjustScriptFontSize: (_) {},
          ),
        ),
      ),
    );

    final dPadCenter = tester.getCenter(find.byTooltip('Start Auto Scroll'));
    final recordCenter =
        tester.getCenter(find.bySemanticsLabel('Start video recording'));
    expect((dPadCenter.dx - recordCenter.dx).abs(), lessThan(1));
  });

  testWidgets('D-pad directions call the matching adjustment actions',
      (tester) async {
    final speedChanges = <double>[];
    final fontChanges = <double>[];
    var toggleCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionControlBar(
            isListening: false,
            isRecording: false,
            onPickFile: () {},
            onToggleListen: () {},
            onToggleRecord: () {},
            onOpenSettings: () {},
            onOpenRecordings: () {},
            onToggleTimingScroll: () => toggleCount++,
            onAdjustAutoScrollSpeed: speedChanges.add,
            onAdjustScriptFontSize: fontChanges.add,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Increase reading speed'));
    await tester.tap(find.byTooltip('Decrease reading speed'));
    await tester.tap(find.byTooltip('Decrease script text size'));
    await tester.tap(find.byTooltip('Increase script text size'));
    await tester.tap(find.byTooltip('Start Auto Scroll'));

    expect(speedChanges, [2, -2]);
    expect(fontChanges, [-1, 1]);
    expect(toggleCount, 1);
  });
  testWidgets('Photo and Video modes route the shared shutter correctly',
      (tester) async {
    var photoMode = false;
    var photoCount = 0;
    var videoCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SessionControlBar(
              isListening: false,
              isRecording: false,
              isPhotoMode: photoMode,
              canTakePhoto: true,
              onCaptureModeChanged: (value) =>
                  setState(() => photoMode = value),
              onTakePhoto: () => photoCount++,
              onPickFile: () {},
              onToggleListen: () {},
              onToggleRecord: () => videoCount++,
              onOpenSettings: () {},
              onOpenRecordings: () {},
              onOpenQuickControls: () {},
              onSwitchCamera: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('camera-capture-mode')), findsOneWidget);
    expect(find.bySemanticsLabel('Start video recording'), findsOneWidget);

    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(photoMode, isTrue);
    expect(find.bySemanticsLabel('Take photo'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Take photo'));
    expect(photoCount, 1);
    expect(videoCount, 0);

    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(photoMode, isFalse);
    await tester.tap(find.bySemanticsLabel('Start video recording'));
    expect(videoCount, 1);
    expect(photoCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Photo shutter stays disabled when the active camera cannot capture stills',
      (tester) async {
    var photoMode = false;
    var photoCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SessionControlBar(
              isListening: false,
              isRecording: false,
              isPhotoMode: photoMode,
              canTakePhoto: false,
              onCaptureModeChanged: (value) =>
                  setState(() => photoMode = value),
              onTakePhoto: () => photoCount++,
              onPickFile: () {},
              onToggleListen: () {},
              onToggleRecord: () {},
              onOpenSettings: () {},
              onOpenRecordings: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final photoSegment = find.descendant(
      of: find.byKey(const ValueKey('camera-capture-mode')),
      matching: find.text('Photo'),
    );
    expect(photoSegment, findsOneWidget);
    await tester.tap(photoSegment);
    await tester.pumpAndSettle();
    expect(photoMode, isTrue);
    expect(find.bySemanticsLabel('Photo capture unavailable'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Photo capture unavailable'),
        warnIfMissed: false);
    expect(photoCount, 0);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Photo and Video selector and controls fit 240px at large text scale',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 420);
    tester.view.devicePixelRatio = 1;

    var photoMode = true;
    var photos = 0;
    var videos = 0;

    Widget buildBar() => MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(240, 420),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SizedBox(
                width: 240,
                child: SingleChildScrollView(
                  child: StatefulBuilder(
                    builder: (context, setState) => SessionControlBar(
                      isListening: false,
                      isRecording: false,
                      isPhotoMode: photoMode,
                      canTakePhoto: true,
                      onCaptureModeChanged: (value) =>
                          setState(() => photoMode = value),
                      onTakePhoto: () => photos++,
                      onPickFile: () {},
                      onToggleListen: () {},
                      onToggleRecord: () => videos++,
                      onOpenSettings: () {},
                      onOpenRecordings: () {},
                      onOpenQuickControls: () {},
                      onSwitchCamera: () {},
                      onToggleTimingScroll: () {},
                      onAdjustAutoScrollSpeed: (_) {},
                      onAdjustScriptFontSize: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    await tester.pumpWidget(buildBar());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('camera-capture-mode')), findsOneWidget);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.bySemanticsLabel('Take photo'), findsOneWidget);
    expect(find.byTooltip('Final Library'), findsOneWidget);
    expect(find.byTooltip('Switch camera'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(photoMode, isFalse);
    await tester.tap(find.bySemanticsLabel('Start video recording'));
    expect(videos, 1);

    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(photoMode, isTrue);
    await tester.tap(find.bySemanticsLabel('Take photo'));
    expect(photos, 1);
    expect(tester.takeException(), isNull);
  });


}
