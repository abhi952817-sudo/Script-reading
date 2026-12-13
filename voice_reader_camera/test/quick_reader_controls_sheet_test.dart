import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/quick_reader_controls_sheet.dart';

void main() {
  testWidgets('quick controls stay scrollable on a narrow screen', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 420);
    tester.view.devicePixelRatio = 1;

    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(240, 420),
            textScaler: TextScaler.linear(1.4),
          ),
          child: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: QuickReaderControlsSheet(
                settings: settings,
                onChanged: (next) => setState(() => settings = next),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quick controls'), findsOneWidget);
    expect(find.text('Presenter profile'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<PresenterProfile>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Instagram Reels / Shorts').last);
    await tester.pumpAndSettle();

    expect(settings.presenterProfile, PresenterProfile.instagramReels);
    expect(settings.focusAnchorAuto, isTrue);

    await tester.ensureVisible(find.text('3 lines'));
    await tester.tap(find.text('3 lines'));
    await tester.pump();
    expect(settings.focusLineCount, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick controls expose existing typography, focus and timing settings',
      (tester) async {
    var settings = const ReaderSettings(focusLineMode: true);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: QuickReaderControlsSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Font weight'), findsOneWidget);
    expect(find.textContaining('Line spacing'), findsOneWidget);
    expect(find.text('Focus content'), findsOneWidget);
    expect(find.text('Analyzed timing profile'), findsOneWidget);

    await tester.ensureVisible(find.text('Focus content'));
    await tester.tap(find.byType(DropdownButtonFormField<FocusContentMode>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paragraph').last);
    await tester.pumpAndSettle();
    expect(settings.focusContentMode, FocusContentMode.paragraph);

    await tester.ensureVisible(find.text('Analyzed timing profile'));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slow · steady').last);
    await tester.pumpAndSettle();
    expect(settings.timingProfileId, 'fnjan_phase_1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera quick controls update the shared reading highlight style',
      (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: QuickReaderControlsSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
            ),
          ),
        ),
      ),
    );

    final wordStyle = find.byKey(
      const ValueKey('quick-reader-highlight-word'),
    );
    await tester.ensureVisible(wordStyle);
    await tester.tap(wordStyle);
    await tester.pump();

    expect(settings.highlightStyle, ScrollingHighlightStyle.wordHighlight);
    expect(
      tester.widget<ChoiceChip>(wordStyle).selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('voice controls show automatic language detection only in Voice Matching mode', (tester) async {
    var settings = const ReaderSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: QuickReaderControlsSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Voice recognition'), findsNothing);
    await tester.tap(find.text('Voice match'));
    await tester.pump();
    expect(settings.progressionMode, ReaderProgressionMode.voiceMatching);
    expect(find.text('Speech language · Automatic'), findsOneWidget);
    expect(find.text('Speech language'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus-only quick controls stay hidden until Highlight Mode is enabled', (tester) async {
    var settings = const ReaderSettings(focusLineMode: false);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: QuickReaderControlsSheet(
              settings: settings,
              onChanged: (next) => setState(() => settings = next),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Highlight words · 3'), findsNothing);
    expect(find.text('Top'), findsNothing);
    expect(find.text('1 line'), findsNothing);

    await tester.ensureVisible(find.text('Highlight Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Highlight Mode'));
    await tester.pump();
    expect(find.text('Highlight words · 3'), findsOneWidget);
    expect(find.text('Top'), findsOneWidget);
    expect(find.text('1 line'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
