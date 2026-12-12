import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/reading_modes_screen.dart';

void main() {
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
}
