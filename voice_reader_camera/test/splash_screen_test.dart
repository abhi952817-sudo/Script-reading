import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/ui/screens/splash_screen.dart';

void main() {
  testWidgets('splash animates logo effects then opens home with all cards',
      (tester) async {
    // Keep this UI-flow test independent of Android UMP platform callbacks.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.byKey(const ValueKey<String>('splash-brand-logo')), findsOneWidget);
    expect(find.text('Your reading studio'), findsNothing);

    // Inspect the painted logo sparkle while the splash animation is active,
    // before the route is replaced by Home.
    await tester.pump(const Duration(milliseconds: 2800));
    expect(
      find.byKey(const ValueKey<String>('script-reader-particle-flight')),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1600));
    // Splash transitions to Home, whose decorative artwork keeps animating.
    // Pump the route hand-off explicitly instead of waiting for idle forever.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    // First launch must pass the real privacy-information gate before Home.
    expect(find.text('Privacy information'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.byKey(const ValueKey<String>('home-title')),
      findsOneWidget,
    );
    expect(find.text('AK TELEPROMPT RECORDER'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-library')), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
