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

  testWidgets('settings expose shared highlight style and fixed-lane controls',
      (tester) async {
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

    expect(find.text('Position · Auto'), findsOneWidget);
    expect(find.text('1 line'), findsOneWidget);
    final wordStyle = find.byKey(
      const ValueKey('settings-highlight-style-word'),
    );
    await tester.ensureVisible(wordStyle);
    await tester.tap(wordStyle);
    await tester.pump();

    expect(settings.highlightStyle, ScrollingHighlightStyle.wordHighlight);
    expect(find.text('Position · Auto'), findsOneWidget);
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

  testWidgets('Simple Reading settings expose WPM and shared highlight choices',
      (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: settings,
            simpleReadingMode: true,
            showCameraSettings: false,
            showVoiceSettings: true,
            onChanged: (value) => settings = value,
          ),
        ),
      ),
    );
    expect(find.text('Simple Reading Settings'), findsOneWidget);
    expect(find.byKey(const ValueKey('simple-reading-settings-wpm')), findsOneWidget);
    final wordStyle = find.byKey(const ValueKey('settings-highlight-style-word'));
    await tester.ensureVisible(wordStyle);
    await tester.tap(wordStyle);
    await tester.pump();
    expect(settings.highlightStyle, ScrollingHighlightStyle.wordHighlight);
    expect(tester.takeException(), isNull);
  });

}
