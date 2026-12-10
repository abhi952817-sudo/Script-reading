import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';
import 'package:voice_reader_camera/ui/screens/reading_modes_screen.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';
import 'package:voice_reader_camera/ui/screens/voice_reading_screen.dart';
import 'package:voice_reader_camera/ui/screens/teleprompter_camera_screen.dart';
import 'package:voice_reader_camera/services/local_app_storage.dart';
import 'package:voice_reader_camera/ui/widgets/consented_banner_ad.dart';

void main() {
  void setMockPreferences([Map<String, Object> values = const {}]) {
    SharedPreferences.setMockInitialValues(values);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData(values);
  }

  setUp(() {
    setMockPreferences();
  });

  Future<void> pumpHome(WidgetTester tester, {double width = 393}) async {
    tester.view.physicalSize = Size(width, 845);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                padding: const EdgeInsets.only(top: 24, bottom: 24),
                viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
              ),
              child: const HomeScreen(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('home matches the four-card reference order and three tabs',
      (tester) async {
    await pumpHome(tester);

    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.text('Camera Reading'), findsOneWidget);
    expect(find.text('Audio Only'), findsOneWidget);
    expect(find.text('Final Library'), findsOneWidget);
    expect(find.text('Script + Voice Match'), findsOneWidget);
    expect(find.text('Script on Camera'), findsOneWidget);
    expect(find.text('Voice + Scrolling'), findsOneWidget);
    expect(find.text('Saved Videos'), findsOneWidget);
    expect(find.text('Sponsored Ad'), findsOneWidget);

    // Settings, four card illustrations, two connectors and three navigation
    // glyphs are custom-painted; the native AdMob creative is not painted.
    // Flutter may add internal CustomPaint nodes, so use a lower bound.
    expect(
      find.byType(CustomPaint).evaluate().length,
      greaterThanOrEqualTo(10),
    );

    final leftConnector = find.byKey(
      const ValueKey('home-liquid-connector-left'),
    );
    final rightConnector = find.byKey(
      const ValueKey('home-liquid-connector-right'),
    );
    expect(leftConnector, findsOneWidget);
    expect(rightConnector, findsOneWidget);
    expect(tester.getSize(leftConnector).width, closeTo(40, 0.1));
    expect(tester.getSize(leftConnector).height, closeTo(54.3, 0.1));
    expect(tester.getSize(rightConnector), tester.getSize(leftConnector));

    const artworkSizes = <String, Size>{
      'simple': Size(114, 96),
      'camera': Size(97, 87),
      'audio': Size(100, 89),
      'library': Size(91, 89),
    };
    for (final entry in artworkSizes.entries) {
      expect(
        tester.getSize(
          find.byKey(ValueKey('home-artwork-${entry.key}')),
        ),
        entry.value,
        reason: '${entry.key} illustration must retain its reference scale',
      );
    }

    // The Home slot must mount the existing consent-gated native AdMob
    // banner; it must not present a decorative fake ad as if it were live.
    expect(find.byType(ConsentedBannerAd), findsOneWidget);
    expect(
      find.text('Neat, tidy ad graphic and call-to-action badge'),
      findsNothing,
    );

    final simpleCard = find.byKey(const ValueKey('home-card-simple'));
    final cameraCard = find.byKey(const ValueKey('home-card-camera'));
    final audioCard = find.byKey(const ValueKey('home-card-audio'));
    final libraryCard = find.byKey(const ValueKey('home-card-library'));
    final simple = tester.getRect(simpleCard);
    final camera = tester.getRect(cameraCard);
    final audio = tester.getRect(audioCard);
    final library = tester.getRect(libraryCard);

    // Reference geometry mapped to a 393 × 845 logical-pixel viewport:
    // 18 dp side gutters, 16 dp column gap, 174 dp card height,
    // 24.3 dp row gap, and first card top at 265 dp.
    expect(simple.left, closeTo(18, 1));
    expect(simple.top, closeTo(265, 1.5));
    expect(simple.width, closeTo(170.5, 1));
    expect(simple.height, closeTo(174, 1.2));
    expect(camera.left, closeTo(204.5, 1));
    expect(camera.top, closeTo(265, 1.5));
    expect(audio.left, closeTo(18, 1));
    expect(audio.top, closeTo(463.3, 1.5));
    expect(library.left, closeTo(204.5, 1));
    expect(library.top, closeTo(463.3, 1.5));

    final title = tester.getRect(find.byKey(const ValueKey('home-title')));
    final settings = tester.getRect(
      find.byKey(const ValueKey('home-settings-gear')),
    );
    final ad = tester.getRect(find.byKey(const ValueKey('home-sponsored-ad')));
    final nav = tester.getRect(
      find.byKey(const ValueKey('home-bottom-navigation')),
    );
    expect(title.top, closeTo(82, 1));
    expect(settings.top, closeTo(133, 1.5));
    expect(ad.top, closeTo(670, 2));
    expect(ad.height, closeTo(62, 2));
    expect(nav.top, closeTo(749, 1.5));
    expect(nav.height, closeTo(66, 1));

    // Main screenshot elements share one vertical center axis.
    const screenCenterX = 196.5;
    expect(title.center.dx, closeTo(screenCenterX, 0.5));
    expect(settings.center.dx, closeTo(screenCenterX, 0.5));
    expect(ad.center.dx, closeTo(screenCenterX, 0.5));
    expect(nav.center.dx, closeTo(screenCenterX, 0.5));

    final leftConnectorRect = tester.getRect(leftConnector);
    final rightConnectorRect = tester.getRect(rightConnector);
    expect(leftConnectorRect.center.dx, closeTo(simple.center.dx, 0.1));
    expect(rightConnectorRect.center.dx, closeTo(camera.center.dx, 0.1));

    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('Script Book'), findsOneWidget);
    expect(find.byTooltip('Info'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script tab displays the existing locally saved shared script',
      (tester) async {
    setMockPreferences({
      'last_script_text': 'This is the shared script saved by a reading workflow.',
    });

    await pumpHome(tester);
    await tester.tap(find.byTooltip('Script Book'));
    await tester.pumpAndSettle();

    expect(find.text('Saved Script'), findsOneWidget);
    expect(
      find.text('The latest script loaded in Simple Reading or Camera Reading appears here.'),
      findsNothing,
    );
    expect(
      find.text('This is the shared script saved by a reading workflow.'),
      findsOneWidget,
    );
    // Home's native banner is unmounted while another tab is selected.
    expect(find.byType(ConsentedBannerAd), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading card opens the existing reading modes chooser',
      (tester) async {
    await pumpHome(tester);

    final simpleCardTitle = find.text('Simple Reading').first;
    await tester.ensureVisible(simpleCardTitle);
    await tester.pumpAndSettle();
    await tester.tap(simpleCardTitle);
    await tester.pumpAndSettle();

    expect(find.byType(ReadingModesScreen), findsOneWidget);
    expect(find.text('Choose your reading mode'), findsOneWidget);
    expect(find.text('Voice Reading'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings control opens the existing settings sheet',
      (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const ValueKey('home-settings-gear')));
    await tester.pumpAndSettle();

    expect(find.text('Presenter profile'), findsOneWidget);
    expect(find.text('Auto-scroll by default'), findsOneWidget);
    expect(
      find.text(
        'Profile settings will be added after the profile details and options are finalized.',
      ),
      findsNothing,
    );

    final autoScrollSetting = find.text('Auto-scroll by default');
    await tester.ensureVisible(autoScrollSetting);
    await tester.tap(autoScrollSetting);
    await tester.pumpAndSettle();
    final savedSettings = await LocalAppStorage().loadSettings();
    expect(savedSettings.autoScrollEnabled, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Audio Only opens Voice Reading without narrow-screen overflow',
      (tester) async {
    await pumpHome(tester);
    final title = find.text('Audio Only');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(find.byType(VoiceReadingScreen), findsOneWidget);
    expect(find.text('Voice Reading'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Camera Reading opens camera screen without narrow-screen overflow',
      (tester) async {
    await pumpHome(tester);
    final title = find.text('Camera Reading');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(TeleprompterCameraScreen), findsOneWidget);
    final cameraLayoutError = tester.takeException();
    if (cameraLayoutError != null) {
      debugDumpRenderTree();
    }
    expect(cameraLayoutError, isNull);
  });

  testWidgets('Audio Only remains responsive at 320 dp width', (tester) async {
    await pumpHome(tester, width: 320);
    final title = find.text('Audio Only');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(find.byType(VoiceReadingScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Camera Reading remains responsive at 320 dp width',
      (tester) async {
    await pumpHome(tester, width: 320);
    final title = find.text('Camera Reading');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(TeleprompterCameraScreen), findsOneWidget);
    expect(find.byTooltip('Camera actions'), findsOneWidget);
    final cameraLayoutError = tester.takeException();
    if (cameraLayoutError != null) {
      debugDumpRenderTree();
    }
    expect(cameraLayoutError, isNull);
  });

  testWidgets('Final Library opens the saved videos library', (tester) async {
    await pumpHome(tester);
    final title = find.text('Final Library');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SavedRecordingsScreen), findsOneWidget);
    expect(
      tester
          .widget<SavedRecordingsScreen>(find.byType(SavedRecordingsScreen))
          .filter,
      SavedRecordingsFilter.video,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Info tab shows concise app details without placeholder copy',
      (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byTooltip('Info'));
    await tester.pumpAndSettle();

    expect(find.text('App Info'), findsOneWidget);
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    expect(find.text('Latest updates'), findsNothing);
    expect(find.textContaining('will appear here'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
