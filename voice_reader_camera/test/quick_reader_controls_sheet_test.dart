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
}

  testWidgets('quick controls explain automatic language detection without a nonfunctional selector', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuickReaderControlsSheet(
            settings: const ReaderSettings(),
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Speech language · Automatic'), findsOneWidget);
    expect(find.text('Speech language'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(tester.takeException(), isNull);
  });
