import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/ui/screens/app_startup_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'first-launch notice opens the app while consent initialization is stalled',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final blockedService = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          home: AppStartupGate(
            initializeServices: () => blockedService.future,
            child: const Scaffold(body: Text('startup-child-ready')),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Privacy information'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('startup-child-ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
