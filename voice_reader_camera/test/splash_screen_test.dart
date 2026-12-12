import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/splash_screen.dart';

class _SplashNavigationObserver extends NavigatorObserver {
  bool didReplaceHome = false;

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    didReplaceHome = true;
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

void main() {
  testWidgets('splash animates logo effects then opens home with all cards',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen(showBannerAd: false)));

    expect(find.byKey(const ValueKey<String>('splash-brand-logo')), findsOneWidget);
    expect(find.text('Your reading studio'), findsNothing);

    // Inspect the painted logo sparkle while the splash animation is active,
    // before the route is replaced by Home.
    await tester.pump(const Duration(milliseconds: 2800));
    expect(
      find.byKey(const ValueKey<String>('script-reader-particle-flight')),
      findsOneWidget,
    );

    // Wait for the Home title instead of pumpAndSettle: Home has persistent
    // decorative animations, and the route replacement is callback-driven.
    for (var attempt = 0; attempt < 60; attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('AK TELEPROMP RECORDER').evaluate().isNotEmpty) break;
    }
    await tester.pump();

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
