import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/ui/screens/settings_screen.dart';
import 'package:voice_reader_camera/ui/widgets/settings_filter_sheet.dart';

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

  testWidgets('SettingsFilterSheet renders the reader and camera groups independently',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(),
            showReaderSettings: false,
            showVoiceSettings: false,
            showCameraSettings: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera Settings'), findsOneWidget);
    final cameraEffects = find.text('Camera & Effects');
    await tester.ensureVisible(cameraEffects);
    expect(cameraEffects, findsOneWidget);
    await tester.tap(cameraEffects);
    await tester.pumpAndSettle();
    expect(find.text('Use front camera'), findsOneWidget);
    expect(find.text('Video quality (Normal Video)'), findsOneWidget);
    expect(find.text('Presenter profile'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reader settings do not render camera-only controls',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsFilterSheet(
            settings: const ReaderSettings(),
            showReaderSettings: true,
            showVoiceSettings: true,
            showCameraSettings: false,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reading Settings'), findsOneWidget);
    expect(find.text('Presenter profile'), findsOneWidget);
    expect(find.text('Advanced Camera Settings'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('local profile name and email persist only on this device',
      (tester) async {
    Widget screen() => MaterialApp(
          home: SettingsScreen(
            remoteControlEnabled: false,
            onRemoteControlChanged: (_) {},
            onRemoteCommand: (_) {},
          ),
        );

    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();

    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('AK'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('local-profile-card')));
    await tester.pumpAndSettle();
    expect(find.text('Local Profile'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('local-profile-name')),
      'Abhishek Kumar',
    );
    await tester.enterText(
      find.byKey(const ValueKey('local-profile-email')),
      'abhishek@example.com',
    );
    await tester.tap(find.byKey(const ValueKey('local-profile-save')));
    await tester.pumpAndSettle();

    expect(find.text('Abhishek Kumar'), findsOneWidget);
    expect(find.text('abhishek@example.com'), findsOneWidget);
    expect(find.text('AK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();

    expect(find.text('Abhishek Kumar'), findsOneWidget);
    expect(find.text('abhishek@example.com'), findsOneWidget);

    // The same app-data clear operation used by Delete App Data also removes
    // the optional profile fields from local preferences.
    await LocalAppStorage().clearAll();
    expect(await LocalAppStorage().loadProfileName(), isNull);
    expect(await LocalAppStorage().loadProfileEmail(), isNull);
    expect(tester.takeException(), isNull);
  });


}
