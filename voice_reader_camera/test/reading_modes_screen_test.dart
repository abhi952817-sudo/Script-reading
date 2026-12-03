import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/reading_modes_screen.dart';

void main() {
  testWidgets('reading workspace presents simple and voice modes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ReadingModesScreen()),
    );

    expect(find.text('Reading workspace'), findsOneWidget);
    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.text('Voice Reading'), findsOneWidget);
    expect(find.textContaining('1–3 focus lines'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
