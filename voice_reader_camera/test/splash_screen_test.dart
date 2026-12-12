import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/ui/screens/splash_screen.dart';

void main() {
  testWidgets('splash animates logo effects then opens home with all cards',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.byKey(const ValueKey<String>('splash-brand-logo')), findsOneWidget);
    expect(find.text('AK Teleprompt Recorder'), findsNothing);

    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('AK Teleprompt Recorder'), findsOneWidget);
    expect(find.text('Simple Reading'), findsOneWidget);
    expect(find.text('Camera Reading'), findsOneWidget);
    expect(find.text('Script + Voice Match'), findsOneWidget);
    expect(find.text('Script on Camera'), findsOneWidget);
    expect(find.text('Voice + Scrolling'), findsOneWidget);
    expect(find.text('Saved Videos'), findsOneWidget);
    expect(find.text('Audio Only'), findsOneWidget);
    expect(find.text('Final Library'), findsOneWidget);
    expect(find.byTooltip('Home'), findsOneWidget);
    expect(find.byTooltip('Script Book'), findsOneWidget);
    expect(find.byTooltip('Info'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Script Book'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
