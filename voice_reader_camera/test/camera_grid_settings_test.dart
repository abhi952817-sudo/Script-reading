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
      const ReaderSettings(
        cameraGridEnabled: true,
        recordingCountdownSeconds: 5,
      ),
    );

    final restored = await storage.loadSettings();
    expect(restored.cameraGridEnabled, isTrue);
    expect(restored.recordingCountdownSeconds, 5);
    expect(
      restored.copyWith(cameraGridEnabled: false).cameraGridEnabled,
      isFalse,
    );
    expect(
      restored.copyWith(recordingCountdownSeconds: 0)
          .recordingCountdownSeconds,
      0,
    );
  });

  test('camera frame ratio and crop mode survive local settings persistence', () async {
    final storage = LocalAppStorage();
    await storage.saveSettings(
      const ReaderSettings(
        cameraAspectRatio: CameraAspectRatio.portrait9x16,
        cameraCropMode: CameraCropMode.fill,
      ),
    );

    final restored = await storage.loadSettings();
    expect(restored.cameraAspectRatio, CameraAspectRatio.portrait9x16);
    expect(restored.cameraCropMode, CameraCropMode.fill);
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
  testWidgets('camera More Settings exposes the shared Self Timer and capability notes',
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
    final selfTimer = find.byKey(const ValueKey('camera-self-timer'));
    expect(selfTimer, findsOneWidget);
    await tester.tap(selfTimer);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 seconds').last);
    await tester.pumpAndSettle();
    expect(settings.recordingCountdownSeconds, 5);

    final notes = find.byKey(const ValueKey('camera-capability-notes'));
    await tester.ensureVisible(notes);
    await tester.tap(notes);
    await tester.pumpAndSettle();
    expect(find.text('RAW / JPEG'), findsOneWidget);
    expect(find.text('White Balance'), findsOneWidget);
    expect(find.text('Night Vision'), findsOneWidget);
    expect(find.text('Background Blur'), findsOneWidget);
    expect(find.text('Microphone Source'), findsOneWidget);
    expect(find.text('JPEG only'), findsOneWidget);
    expect(find.text('Unavailable'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });


}
