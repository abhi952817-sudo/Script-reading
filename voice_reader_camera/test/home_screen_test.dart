import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';

void main() {
  testWidgets('home shows its logo and preserves all three feature cards',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.byKey(const ValueKey<String>('home-brand-logo')), findsOneWidget);
    expect(find.text('Your reading studio'), findsOneWidget);
    expect(find.text('Reading workspace'), findsOneWidget);
    expect(find.text('Camera recording'), findsOneWidget);
    expect(find.text('Saved library'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
