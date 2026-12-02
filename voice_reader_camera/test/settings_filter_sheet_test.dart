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
      await tester.view.setPhysicalSize(viewport.size);
      await tester.view.setDevicePixelRatio(1);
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
}
