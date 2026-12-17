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


class _FakeRecordingLibrary extends RecordingLibraryService {
  final List<File> recordings = [];
  final List<File> photos = [];
  final List<File> voiceRecordings = [];
  final List<File> audioRecordings = [];

  @override
  Future<List<File>> listRecordings() async => List.unmodifiable(recordings);

  @override
  Future<List<File>> listPhotos() async => List.unmodifiable(photos);

  @override
  Future<List<File>> listVoiceRecordings() async =>
      List.unmodifiable(voiceRecordings);

  @override
  Future<List<File>> listAudioRecordings() async =>
      List.unmodifiable(audioRecordings);

  @override
  Future<void> deleteRecording(File file) async {
    recordings.removeWhere((item) => item.path == file.path);
    photos.removeWhere((item) => item.path == file.path);
    voiceRecordings.removeWhere((item) => item.path == file.path);
    audioRecordings.removeWhere((item) => item.path == file.path);
  }
}

void main() {
  late Directory temporaryDirectory;
  late File previewPhoto;
  late File deletePhoto;
  late File unrelatedVideo;
  late _FakeRecordingLibrary library;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ak_saved_recordings_test_',
    );
    previewPhoto = File(temporaryDirectory.path + '/photo_123.png');
    deletePhoto = File(temporaryDirectory.path + '/photo_456.png');
    unrelatedVideo = File(temporaryDirectory.path + '/recording_789.mp4');
    // Prepare real media fixtures outside the widget-test fake-async zone.
    await previewPhoto.writeAsBytes(base64Decode(_onePixelPng));
    await deletePhoto.writeAsBytes(base64Decode(_onePixelPng));
    await unrelatedVideo.writeAsBytes([1, 2, 3, 4]);
    library = _FakeRecordingLibrary();
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  testWidgets('Saved Recordings lists a photo and opens its viewer',
      (tester) async {
    library.photos.add(previewPhoto);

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
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('photo_123.png'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('Share photo'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Dispose Image.file and its decoder before the temporary directory is
    // removed by tearDown.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Saved Recordings deletes only the selected photo',
      (tester) async {
    library.photos.add(deletePhoto);
    library.recordings.add(unrelatedVideo);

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

    expect(library.photos, isEmpty);
    expect(library.recordings, [unrelatedVideo]);
    expect(find.text('photo_456.png'), findsNothing);
    expect(find.text('recording_789.mp4'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
