import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/settings_filter_sheet.dart';

void main() {
  testWidgets('reading settings remain scrollable on a compact screen with large text', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const viewports = [
      (size: Size(240, 420), scale: 2.0),
      (size: Size(360, 800), scale: 1.0),
      (size: Size(800, 600), scale: 1.5),
    ];

    for (final viewport in viewports) {
      tester.view.physicalSize = viewport.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: viewport.size,
              textScaler: TextScaler.linear(viewport.scale),
            ),
            child: Scaffold(
              body: SettingsFilterSheet(
                settings: const ReaderSettings(focusLineMode: true),
                onChanged: (_) {},
                showCameraSettings: false,
                showVoiceSettings: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Position · Auto'), findsOneWidget);
      expect(find.text('Auto'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'viewport=${viewport.size}');
    }
  });


  testWidgets('one and two line highlight chips update the selected setting', (tester) async {
    var settings = const ReaderSettings(focusLineMode: true);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SettingsFilterSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
              showCameraSettings: false,
              showVoiceSettings: false,
            ),
          ),
        ),
      ),
    );

    expect(settings.focusLineCount, 1);
    await tester.ensureVisible(find.text('2 lines'));
    await tester.tap(find.text('2 lines'));
    await tester.pump();
    expect(settings.focusLineCount, 2);

    await tester.ensureVisible(find.text('3 lines'));
    await tester.tap(find.text('3 lines'));
    await tester.pump();
    expect(settings.focusLineCount, 3);

    await tester.ensureVisible(find.text('1 line'));
    await tester.tap(find.text('1 line'));
    await tester.pump();
    expect(settings.focusLineCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fixed highlight controls stay hidden until Fixed Highlight Scroll is enabled', (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SettingsFilterSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
              showCameraSettings: false,
              showVoiceSettings: false,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Position · Auto'), findsNothing);
    expect(find.text('1 line'), findsNothing);

    await tester.ensureVisible(find.text('Fixed Highlight Scroll'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixed Highlight Scroll'));
    await tester.pump();

    expect(settings.focusLineMode, isTrue);
    expect(find.text('Position · Auto'), findsOneWidget);
    expect(find.text('1 line'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual lane slider disables auto and reset restores auto', (tester) async {
    var settings = const ReaderSettings(focusLineMode: true);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SettingsFilterSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
              showCameraSettings: false,
              showVoiceSettings: false,
            ),
          ),
        ),
      ),
    );

    final anchorSlider = tester.widget<Slider>(find.byType(Slider).at(2));
    anchorSlider.onChanged!(0.7);
    await tester.pump();

    expect(settings.focusAnchorAuto, isFalse);
    expect(settings.focusAnchorPosition, 0.7);
    expect(find.text('Position · 70%'), findsOneWidget);

    await tester.ensureVisible(find.text('Auto'));
    await tester.tap(find.text('Auto'));
    await tester.pump();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.7);
    expect(
      find.text('Position · Auto'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });


  testWidgets('Simple Reading settings hide Voice Matching and keep auto-scroll speed available', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(
              progressionMode: ReaderProgressionMode.voiceMatching,
              autoScrollEnabled: true,
            ),
            onChanged: (_) {},
            showCameraSettings: false,
            showVoiceSettings: false,
          ),
        ),
      ),
    );

    expect(find.text('Reading progression mode'), findsNothing);
    expect(find.text('Voice Matching'), findsNothing);
    expect(find.text('Auto-scroll speed: 32'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Camera Quick Settings heading is visible without reader, lens or filter duplicates',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(),
            onChanged: (_) {},
            showReadingSettings: false,
            showCameraSettings: true,
            showVoiceSettings: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera Quick Settings'), findsOneWidget);
    expect(find.text('Presenter profile'), findsNothing);
    expect(find.text('Use front camera'), findsNothing);
    expect(find.text('Camera effect'), findsNothing);
    expect(find.text('Video quality (Normal Video)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Camera Quick Settings updates encoded video aspect ratio and crop mode', (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SettingsFilterSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
              showReadingSettings: false,
              showCameraSettings: true,
              showVoiceSettings: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final ratioDropdown = find.byWidgetPredicate(
      (widget) => widget is DropdownButtonFormField<CameraAspectRatio>,
    );
    await tester.ensureVisible(ratioDropdown);
    await tester.tap(ratioDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('9:16 · Shorts / Reels').last);
    await tester.pumpAndSettle();
    expect(settings.cameraAspectRatio, CameraAspectRatio.portrait9x16);

    final cropDropdown = find.byWidgetPredicate(
      (widget) => widget is DropdownButtonFormField<CameraCropMode>,
    );
    await tester.ensureVisible(cropDropdown);
    await tester.tap(cropDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fill · crop to frame').last);
    await tester.pumpAndSettle();
    expect(settings.cameraCropMode, CameraCropMode.fill);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Camera Quick Settings remain scrollable across compact and landscape viewports', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const viewports = [
      (size: Size(240, 420), scale: 1.0),
      (size: Size(320, 568), scale: 1.3),
      (size: Size(360, 800), scale: 1.0),
      (size: Size(800, 480), scale: 1.2),
    ];
    for (final viewport in viewports) {
      tester.view.physicalSize = viewport.size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: viewport.size,
              textScaler: TextScaler.linear(viewport.scale),
            ),
            child: Scaffold(
              body: SettingsFilterSheet(
                settings: const ReaderSettings(
                  dualCameraLayout: DualCameraLayoutPreference.pictureInPicture,
                ),
                onChanged: (_) {},
                showReadingSettings: false,
                showCameraSettings: true,
                showVoiceSettings: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Camera Quick Settings'), findsOneWidget);
      expect(find.text('Video quality (Normal Video)'), findsOneWidget);
      expect(find.text('Encoded video aspect ratio'), findsOneWidget);
      expect(find.text('Composition'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'viewport=\${viewport.size}, textScale=\${viewport.scale}');
    }
  });

}
