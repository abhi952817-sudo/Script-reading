import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/ui/screens/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('Settings exposes remote connect and shared reader commands',
      (tester) async {
    var remoteEnabled = false;
    final commands = <ReaderRemoteCommand>[];

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          remoteControlEnabled: remoteEnabled,
          onRemoteControlChanged: (value) => remoteEnabled = value,
          onRemoteCommand: commands.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Remote Control'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.byKey(const ValueKey('remote-control-connect')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('remote-control-connect')));
    await tester.pumpAndSettle();
    expect(remoteEnabled, isTrue);
    expect(find.text('Listening'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);

    await tester.tap(find.text('Play / Pause'));
    await tester.tap(find.text('Scroll Up'));
    await tester.tap(find.text('Scroll Down'));

    expect(commands, [
      ReaderRemoteCommand.togglePlayback,
      ReaderRemoteCommand.scrollUp,
      ReaderRemoteCommand.scrollDown,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings keeps reader and camera controls in separate groups',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          remoteControlEnabled: false,
          onRemoteControlChanged: (_) {},
          onRemoteCommand: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Simple Script Scrolling'));
    await tester.tap(find.text('Simple Script Scrolling'));
    await tester.pumpAndSettle();
    final readerSettingsButton = find.widgetWithText(OutlinedButton, 'Open settings').first;
    await tester.ensureVisible(readerSettingsButton);
    await tester.tap(readerSettingsButton);
    await tester.pumpAndSettle();
    expect(find.text('Reading Settings'), findsOneWidget);
    expect(find.text('Presenter profile'), findsOneWidget);
    await tester.drag(find.byType(BottomSheet).last, const Offset(0, 900));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Camera Recording & Video'));
    await tester.tap(find.text('Camera Recording & Video'));
    await tester.pumpAndSettle();
    final cameraSettingsButton = find.widgetWithText(OutlinedButton, 'Open settings').last;
    await tester.ensureVisible(cameraSettingsButton);
    await tester.tap(cameraSettingsButton);
    await tester.pumpAndSettle();
    expect(find.text('Camera Settings'), findsOneWidget);
    expect(find.text('Advanced Camera Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
