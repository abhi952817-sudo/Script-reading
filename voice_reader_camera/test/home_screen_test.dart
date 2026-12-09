import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';

void main() {
  void setMockPreferences([Map<String, Object> values = const {}]) {
    SharedPreferences.setMockInitialValues(values);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData(values);
  }

  setUp(() {
    setMockPreferences();
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(432, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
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

    // Settings, four card illustrations, connector, ad thumbnail and
    // composite navigation glyphs are custom-painted. Flutter may add
    // its own CustomPaint nodes, so assert a lower bound rather than equality.
    expect(
      find.byType(CustomPaint).evaluate().length,
      greaterThanOrEqualTo(10),
    );

    final simple = tester.getTopLeft(find.text('Simple Reading'));
    final camera = tester.getTopLeft(find.text('Camera Reading'));
    final audio = tester.getTopLeft(find.text('Audio Only'));
    final library = tester.getTopLeft(find.text('Final Library'));
    expect(simple.dx, lessThan(camera.dx));
    expect(audio.dx, lessThan(library.dx));
    expect(simple.dy, lessThan(audio.dy));
    expect(camera.dy, lessThan(library.dy));

    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('Script'), findsOneWidget);
    expect(find.byTooltip('Updates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Script tab displays the existing locally saved shared script',
      (tester) async {
    setMockPreferences({
      'last_script_text': 'This is the shared script saved by a reading workflow.',
    });

    await pumpHome(tester);
    await tester.tap(find.byTooltip('Script'));
    await tester.pumpAndSettle();

    expect(
      find.text('This is the shared script saved by a reading workflow.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Simple Reading card opens the existing Simple Reading screen',
      (tester) async {
    await pumpHome(tester);

    final simpleCardTitle = find.text('Simple Reading').first;
    await tester.ensureVisible(simpleCardTitle);
    await tester.pumpAndSettle();
    await tester.tap(simpleCardTitle);
    await tester.pumpAndSettle();

    expect(find.text('Paste book text or script'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Updates tab explains where future releases and links will appear',
      (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byTooltip('Updates'));
    await tester.pumpAndSettle();

    expect(find.text('App Updates'), findsOneWidget);
    expect(find.text('Latest updates'), findsOneWidget);
    expect(find.text('App information'), findsOneWidget);
    expect(
      find.textContaining('There are no published updates yet.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
