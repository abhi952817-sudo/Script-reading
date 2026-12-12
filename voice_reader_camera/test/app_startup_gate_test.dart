import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/ui/screens/app_startup_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('startup gate does not wait for ad consent before showing app',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'privacy.advisory_acknowledged.v1': true,
    });

    final blockedService = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: AppStartupGate(
          initializeServices: () => blockedService.future,
          child: const Scaffold(body: Text('startup-child-ready')),
        ),
      ),
    );

    // This future deliberately never completes, simulating a stalled UMP/Ads
    // SDK callback. It must not hold the user behind the startup gate.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('startup-child-ready'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
