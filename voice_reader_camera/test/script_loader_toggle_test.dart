import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:voice_reader_camera/ui/widgets/script_loader_toggle.dart';

void main() {
  testWidgets('loader starts collapsed with only its transparent arrow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScriptLoaderToggle(
            onPickFile: () {},
            onLoadText: (_) {},
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('script-loader-arrow')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-loader-input')), findsNothing);
    expect(find.byKey(const ValueKey('script-loader-upload')), findsNothing);
    expect(find.byKey(const ValueKey('script-loader-load')), findsNothing);
  });

  testWidgets('arrow opens loader actions and closes them completely', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScriptLoaderToggle(
            onPickFile: () {},
            onLoadText: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('script-loader-arrow')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('script-loader-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-loader-upload')), findsOneWidget);
    expect(find.byKey(const ValueKey('script-loader-load')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('script-loader-arrow')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('script-loader-input')), findsNothing);
    expect(find.byKey(const ValueKey('script-loader-upload')), findsNothing);
    expect(find.byKey(const ValueKey('script-loader-load')), findsNothing);
    expect(find.byKey(const ValueKey('script-loader-arrow')), findsOneWidget);
  });

  testWidgets('Load on Screen sends the pasted script to its callback', (tester) async {
    String? loadedText;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScriptLoaderToggle(
            onPickFile: () {},
            onLoadText: (value) => loadedText = value,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('script-loader-arrow')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('script-loader-input')),
      'नमस्ते दुनिया',
    );
    await tester.tap(find.byKey(const ValueKey('script-loader-load')));
    await tester.pump();

    expect(loadedText, 'नमस्ते दुनिया');
  });
  testWidgets('Gallery / Upload calls the file-picker callback', (tester) async {
    var pickCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScriptLoaderToggle(
            onPickFile: () => pickCalled = true,
            onLoadText: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('script-loader-arrow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('script-loader-upload')));

    expect(pickCalled, isTrue);
  });

}
