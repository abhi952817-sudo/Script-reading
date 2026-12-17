import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/services/recording_library_service.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC';

Future<void> pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

void main() {
  late Directory temporaryDirectory;
  late RecordingLibraryService library;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ak_saved_recordings_test_',
    );
    library = RecordingLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
    );
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  testWidgets('Saved Recordings lists a photo and opens its viewer',
      (tester) async {
    final recordings = await library.getRecordingsDirectory();
    final photo = File('${recordings.path}/photo_123.png');
    await photo.writeAsBytes(base64Decode(_onePixelPng));

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library, showBannerAd: false),
      ),
    );
    await pumpUi(tester);

    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('photo_123.png'), findsOneWidget);
    expect(find.byTooltip('Share photo'), findsOneWidget);
    expect(find.byTooltip('Delete photo'), findsOneWidget);

    await tester.tap(find.text('photo_123.png'));
    await pumpUi(tester);

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('photo_123.png'), findsOneWidget);
    expect(find.byTooltip('Share photo'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Dispose Image.file and its decoder before the temporary directory is
    // removed by tearDown.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Saved Recordings deletes only the selected photo',
      (tester) async {
    final recordings = await library.getRecordingsDirectory();
    final photo = File('${recordings.path}/photo_456.png');
    final video = File('${recordings.path}/recording_789.mp4');
    await photo.writeAsBytes(base64Decode(_onePixelPng));
    await video.writeAsBytes([1, 2, 3, 4]);

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library, showBannerAd: false),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.byTooltip('Delete photo'));
    await pumpUi(tester);
    expect(find.text('Delete photo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUi(tester);

    expect(await photo.exists(), isFalse);
    expect(await video.exists(), isTrue);
    expect(find.text('photo_456.png'), findsNothing);
    expect(find.text('recording_789.mp4'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
