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


  testWidgets('fixed highlight settings expose one line only', (tester) async {
    const settings = ReaderSettings(focusLineMode: true, focusLineCount: 3);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: settings,
            onChanged: (_) {},
            showCameraSettings: false,
            showVoiceSettings: false,
          ),
        ),
      ),
    );

    expect(find.text('One line at a time · only the current word changes color'),
        findsOneWidget);
    expect(find.text('2 lines'), findsNothing);
    expect(find.text('3 lines'), findsNothing);
    expect(find.text('Reading progression mode'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual pace remains adjustable when auto-scroll by default is off',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(
              focusLineMode: true,
              autoScrollEnabled: false,
              timingProfileId: 'none',
            ),
            onChanged: (_) {},
            showCameraSettings: false,
            showVoiceSettings: false,
          ),
        ),
      ),
    );

    expect(find.text('Manual pace · ~64 WPM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('analyzed timing profile hides the unrelated manual pace slider',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(
              focusLineMode: true,
              timingProfileId: 'fnjan_phase_2',
            ),
            onChanged: (_) {},
            showCameraSettings: false,
            showVoiceSettings: false,
          ),
        ),
      ),
    );

    expect(find.text('Manual pace · ~64 WPM'), findsNothing);
    expect(find.textContaining('Fast start · easing down'), findsWidgets);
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
    expect(find.text('One line at a time · only the current word changes color'), findsOneWidget);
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

}
