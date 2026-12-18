import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/controllers/reader_session_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/reading_modes_screen.dart';
import 'package:voice_reader_camera/ui/screens/simple_reading_screen.dart';
import 'package:voice_reader_camera/ui/screens/teleprompter_camera_screen.dart';

class _RouteCaptureObserver extends NavigatorObserver {
  Route<dynamic>? lastPushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushed = route;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('reading workspace presents Simple Reading and Video modes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ReadingModesScreen()),
    );

    expect(find.text('Reading workspace'), findsOneWidget);
    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.textContaining('smooth auto-scroll or Voice Match'), findsOneWidget);
    expect(find.text('Create Video'), findsOneWidget);
    expect(
      find.textContaining('record your script as a video'),
      findsOneWidget,
    );
    expect(find.text('Choose your reading mode'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Simple Reading choice opens the Simple Reading screen',
      (tester) async {
    final observer = _RouteCaptureObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const ReadingModesScreen(),
      ),
    );

    await tester.tap(find.text('Simple Reading'));
    await tester.pump();

    final route = observer.lastPushed;
    expect(route, isA<MaterialPageRoute<void>>());
    final context = tester.element(find.byType(ReadingModesScreen));
    expect(
      (route! as MaterialPageRoute<void>).builder(context),
      isA<SimpleReadingScreen>(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading displays the same selected shared script',
      (tester) async {
    const scriptText = 'SelectedScriptVisible';
    final session = ReaderSessionController.shared;
    await session.clearScript();
    await session.loadScriptFromText(scriptText);

    await tester.pumpWidget(
      const MaterialApp(home: ReadingModesScreen()),
    );
    await tester.tap(find.text('Simple Reading'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(SimpleReadingScreen), findsOneWidget);
    expect(find.text(scriptText).last, findsOneWidget);
    expect(session.lastScriptText, scriptText);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Create Video choice opens Camera with the shared saved script',
      (tester) async {
    const scriptText = 'The same saved script must remain in Camera Reading.';
    await ReaderSessionController.shared.clearScript();
    await ReaderSessionController.shared.loadScriptFromText(scriptText);
    final observer = _RouteCaptureObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const ReadingModesScreen(),
      ),
    );

    await tester.tap(find.text('Create Video'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final route = observer.lastPushed;
    expect(route, isA<MaterialPageRoute<void>>());
    final context = tester.element(find.byType(ReadingModesScreen));
    expect(
      (route! as MaterialPageRoute<void>).builder(context),
      isA<TeleprompterCameraScreen>(),
    );
    expect(ReaderSessionController.shared.lastScriptText, scriptText);
    expect(tester.takeException(), isNull);
  });


}
