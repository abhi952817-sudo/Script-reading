import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/ui/widgets/compact_camera_settings_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('camera grid preference survives local settings persistence', () async {
    final storage = LocalAppStorage();
    await storage.saveSettings(
      const ReaderSettings(cameraGridEnabled: true),
    );

    final restored = await storage.loadSettings();
    expect(restored.cameraGridEnabled, isTrue);
    expect(
      restored.copyWith(cameraGridEnabled: false).cameraGridEnabled,
      isFalse,
    );
  });

  testWidgets('camera More Settings exposes a functional 3x3 grid switch',
      (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: CompactCameraSettingsSheet(
              settings: settings,
              onChanged: (updated) => setState(() => settings = updated),
              supportedFrameRates: const [],
              supportedStabilizationModes: const [],
              isRecording: false,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('More Settings'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('camera-grid-toggle')), findsOneWidget);
    expect(settings.cameraGridEnabled, isFalse);

    await tester.tap(find.byKey(const ValueKey('camera-grid-toggle')));
    await tester.pumpAndSettle();
    expect(settings.cameraGridEnabled, isTrue);
    expect(tester.takeException(), isNull);
  });
}
