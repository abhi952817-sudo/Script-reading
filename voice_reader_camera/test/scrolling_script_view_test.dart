import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/ui/widgets/scrolling_script_view.dart';

void main() {
  final sampleTokens = <ScriptToken>[
    const ScriptToken(index: 0, rawText: 'पहला', normalized: 'पहला'),
    const ScriptToken(index: 1, rawText: 'पैराग्राफ', normalized: 'पैराग्राफ'),
    const ScriptToken(index: 2, rawText: 'यहाँ', normalized: 'यहाँ', lineBreaksBefore: 1),
    const ScriptToken(index: 3, rawText: 'आगे', normalized: 'आगे'),
    const ScriptToken(index: 4, rawText: 'दूसरा', normalized: 'दूसरा', lineBreaksBefore: 2),
    const ScriptToken(index: 5, rawText: 'पैराग्राफ', normalized: 'पैराग्राफ'),
    const ScriptToken(index: 6, rawText: 'English', normalized: 'english'),
    const ScriptToken(index: 7, rawText: 'words', normalized: 'words'),
  ];

  Widget buildHarness({
    required double fontSize,
    required double systemScale,
    required FocusContentMode mode,
    required double width,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 760),
          textScaler: TextScaler.linear(systemScale),
        ),
        child: Scaffold(
          body: SizedBox(
            width: width,
            height: 600,
            child: ScrollingScriptView(
              tokens: sampleTokens,
              currentIndex: 3,
              settings: ReaderSettings(
                fontSize: fontSize,
                focusLineMode: true,
                focusContentMode: mode,
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final mode in FocusContentMode.values) {
    testWidgets('renders $mode at small and large font/system scales', (tester) async {
      await tester.pumpWidget(
        buildHarness(
          fontSize: 16,
          systemScale: 1,
          mode: mode,
          width: 320,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        buildHarness(
          fontSize: 42,
          systemScale: 1.8,
          mode: mode,
          width: 360,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('updates layout when Android system text scaling changes', (tester) async {
    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 1,
        mode: FocusContentMode.automatic,
        width: 360,
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      buildHarness(
        fontSize: 24,
        systemScale: 2,
        mode: FocusContentMode.automatic,
        width: 360,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
