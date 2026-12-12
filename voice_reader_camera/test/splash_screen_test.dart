import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/splash_screen.dart';

void main() {
  testWidgets('splash animates logo effects then opens home with all cards',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.byKey(const ValueKey<String>('splash-brand-logo')), findsOneWidget);
    expect(find.text('Your reading studio'), findsNothing);

    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pump(const Duration(milliseconds: 420));
    expect(
      find.byKey(const ValueKey<String>('script-reader-particle-flight')),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 520));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('home-brand-logo')), findsOneWidget);
    expect(find.text('Your reading studio'), findsOneWidget);
    expect(find.text('Reading workspace'), findsOneWidget);
    expect(find.text('Camera recording'), findsOneWidget);
    expect(find.text('Saved library'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
