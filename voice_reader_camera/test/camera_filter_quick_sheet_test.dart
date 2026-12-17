import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/ui/widgets/camera_filter_quick_sheet.dart';

void main() {
  testWidgets('filter choices update the selected camera preset', (tester) async {
    ReaderSettings? changed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraFilterQuickSheet(
            settings: const ReaderSettings(filterPreset: CameraFilterPreset.none),
            isRecording: false,
            onChanged: (settings) => changed = settings,
          ),
        ),
      ),
    );

    expect(find.byType(ChoiceChip), findsNWidgets(CameraFilterPreset.values.length));
    await tester.tap(find.text('Warm'));
    expect(changed?.filterPreset, CameraFilterPreset.warm);
  });

  testWidgets('filter choices remain enabled while recording', (tester) async {
    ReaderSettings? changed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraFilterQuickSheet(
            settings: const ReaderSettings(),
            isRecording: true,
            onChanged: (settings) => changed = settings,
          ),
        ),
      ),
    );

    expect(find.textContaining('during final export'), findsOneWidget);
    expect(find.textContaining('next clip segment'), findsNothing);
    await tester.tap(find.text('Warm'));
    expect(changed?.filterPreset, CameraFilterPreset.warm);
  });

  testWidgets('segmented CameraX recording explains the next clip segment',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraFilterQuickSheet(
            settings: const ReaderSettings(),
            isRecording: true,
            isSegmentedRecording: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.textContaining('next clip segment'), findsOneWidget);
    expect(find.textContaining('during final export'), findsNothing);
  });
}
