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
                settings: const ReaderSettings(),
                onChanged: (_) {},
                showCameraSettings: false,
                showVoiceSettings: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reading position: Automatic (screen-adaptive)'), findsOneWidget);
      expect(find.text('Use automatic position'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'viewport=${viewport.size}');
    }
  });

  testWidgets('manual lane slider disables auto and reset restores auto', (tester) async {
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

    final anchorSlider = tester.widget<Slider>(find.byType(Slider).at(2));
    anchorSlider.onChanged!(0.7);
    await tester.pump();

    expect(settings.focusAnchorAuto, isFalse);
    expect(settings.focusAnchorPosition, 0.7);
    expect(find.text('Reading position: 70% from top'), findsOneWidget);

    await tester.ensureVisible(find.text('Use automatic position'));
    await tester.tap(find.text('Use automatic position'));
    await tester.pump();

    expect(settings.focusAnchorAuto, isTrue);
    expect(settings.focusAnchorPosition, 0.7);
    expect(
      find.text('Reading position: Automatic (screen-adaptive)'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

}
