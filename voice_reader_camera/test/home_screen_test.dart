import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';

void main() {
  testWidgets('home renders the PDF page-one content and navigation',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-settings-control')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-settings-gear')), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey<String>('home-settings-gear'))),
      const Size(64, 64),
    );
    expect(find.byKey(const ValueKey<String>('home-artwork-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-artwork-library')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-library')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-sponsored-ad-icon')), findsOneWidget);
    expect(find.text('Sponsored Ad'), findsOneWidget);
    expect(find.text('Ad text goes here'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-bottom-navigation')), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home navigation remains within the viewport on compact width',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();

    final nav = tester.getRect(
      find.byKey(const ValueKey<String>('home-bottom-navigation')),
    );
    expect(nav.left, greaterThanOrEqualTo(0));
    expect(nav.right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('home bottom navigation opens the Info tab and returns Home',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();
    expect(find.text('App Info'), findsOneWidget);
    expect(find.text('Script History'), findsNothing);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
