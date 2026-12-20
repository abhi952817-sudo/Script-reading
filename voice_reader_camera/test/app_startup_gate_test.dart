import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_reader_camera/ui/screens/app_startup_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('first launch requires notice acknowledgement before splash',
      (tester) async {
    var initializerCalls = 0;
    final initializer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: AppStartupGate(
          child: const Text('Splash content'),
          initializeServices: () {
            initializerCalls++;
            return initializer.future;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Privacy information'), findsOneWidget);
    expect(find.text('Splash content'), findsNothing);
    expect(tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    ).onPressed, isNull);

    await tester.tap(find.text('I have read and understood this information.'));
    await tester.pump();
    expect(tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    ).onPressed, isNotNull);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // The splash is released without waiting for the UMP/ads initializer.
    expect(find.text('Splash content'), findsOneWidget);
    expect(initializerCalls, 1);
    expect(tester.takeException(), isNull);

    initializer.complete();
  });

  testWidgets('acknowledged launch enters splash while consent is pending',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'privacy.advisory_acknowledged.v1': true,
    });
    final initializer = Completer<void>();
    var initializerCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: AppStartupGate(
          child: const Text('Splash content'),
          initializeServices: () {
            initializerCalls++;
            return initializer.future;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Privacy information'), findsNothing);
    expect(find.text('Splash content'), findsOneWidget);
    expect(initializerCalls, 1);
    expect(tester.takeException(), isNull);

    initializer.complete();
  });

  testWidgets('service initialization failure does not block splash',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'privacy.advisory_acknowledged.v1': true,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: AppStartupGate(
          child: const Text('Splash content'),
          initializeServices: () async {
            throw StateError('simulated UMP initialization failure');
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Splash content'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
