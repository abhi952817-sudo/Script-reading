import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/ui/screens/splash_screen.dart';

void main() {
  testWidgets('splash animates logo effects then opens home with all cards',
      (tester) async {
    // The splash-to-home test validates the normal returning-user route.
    // First-launch privacy acknowledgement is covered by AppStartupGate tests.
    SharedPreferences.setMockInitialValues({
      'privacy.advisory_acknowledged.v1': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(initializeServices: () async {}),
      ),
    );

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
    // Home has decorative animations that intentionally remain active.
    // Pump bounded frames to finish navigation and the startup preference read.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.byKey(const ValueKey<String>('home-title')),
      findsOneWidget,
    );
    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-simple')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-audio')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-card-library')), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
