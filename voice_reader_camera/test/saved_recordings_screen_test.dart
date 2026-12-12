import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/services/recording_library_service.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

Future<void> pumpUi(WidgetTester tester) async {
  // The gallery reads real local files. Let those I/O futures complete outside
  // Flutter's fake-async clock before advancing the widget tree.
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 60; attempt++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  expect(finder, findsOneWidget);
}

Future<void> pumpUntilAbsent(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 60; attempt++) {
    if (finder.evaluate().isEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  expect(finder, findsNothing);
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
    final recordings = (await tester.runAsync(() => library.getRecordingsDirectory()))!;
    final photo = File('${recordings.path}/photo_123.png');
    await tester.runAsync(() => photo.writeAsBytes(base64Decode(_onePixelPng)));
    expect(await tester.runAsync(() => library.listPhotos()), hasLength(1));

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library, showBannerAd: false),
      ),
    );
    await pumpUi(tester);
    await pumpUntilFound(tester, find.text('Photos'));

    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('photo_123.png'), findsOneWidget);
    expect(find.byTooltip('Share photo'), findsOneWidget);
    expect(find.byTooltip('Delete photo'), findsOneWidget);

    await tester.tap(find.text('photo_123.png'));
    await pumpUi(tester);
    await pumpUntilFound(tester, find.byType(InteractiveViewer));

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SavedPhotoPreviewScreen),
        matching: find.text('photo_123.png'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(SavedPhotoPreviewScreen),
        matching: find.byTooltip('Share photo'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saved Recordings deletes only the selected photo',
      (tester) async {
    final recordings = (await tester.runAsync(() => library.getRecordingsDirectory()))!;
    final photo = File('${recordings.path}/photo_456.png');
    final video = File('${recordings.path}/recording_789.mp4');
    await tester.runAsync(() => photo.writeAsBytes(base64Decode(_onePixelPng)));
    await tester.runAsync(() => video.writeAsBytes([1, 2, 3, 4]));
    expect(await tester.runAsync(() => library.listPhotos()), hasLength(1));
    expect(await tester.runAsync(() => library.listRecordings()), hasLength(1));

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library, showBannerAd: false),
      ),
    );
    await pumpUi(tester);
    await pumpUntilFound(tester, find.text('Photos'));

    await tester.tap(find.byTooltip('Delete photo'));
    await pumpUi(tester);
    expect(find.text('Delete photo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUi(tester);
    await pumpUntilAbsent(tester, find.text('photo_456.png'));
    await pumpUntilFound(tester, find.text('recording_789.mp4'));

    expect(await tester.runAsync(() => photo.exists()), isFalse);
    expect(await tester.runAsync(() => video.exists()), isTrue);
    expect(find.text('photo_456.png'), findsNothing);
    expect(find.text('recording_789.mp4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
