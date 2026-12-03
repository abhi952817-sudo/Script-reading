import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/home_screen.dart';

void main() {
  testWidgets('home presents the three main work areas', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Your reading studio'), findsOneWidget);
    expect(find.text('Reading workspace'), findsOneWidget);
    expect(find.text('Camera recording'), findsOneWidget);
    expect(find.text('Saved library'), findsOneWidget);
    expect(find.text('Local-first by design'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
