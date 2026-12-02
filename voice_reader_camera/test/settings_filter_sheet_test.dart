import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/settings_filter_sheet.dart';

void main() {
  testWidgets('reading settings remain scrollable on a compact screen with large text', (tester) async {
    await tester.view.setPhysicalSize(const Size(240, 420));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 420),
            textScaler: TextScaler.linear(2),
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
    expect(tester.takeException(), isNull);
  });
}
