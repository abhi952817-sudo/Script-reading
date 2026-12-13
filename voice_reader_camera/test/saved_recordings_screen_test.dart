import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/services/recording_library_service.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=';

Future<void> popCurrentRoute(WidgetTester tester) async {
  // Dispatch the platform back event without assuming a Cupertino/Material
  // navigation-bar back button exists in the destination UI.
  await tester.binding.handlePopRoute();
  await pumpUi(tester);
}

Future<void> pumpUiWithFileIo(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await pumpUi(tester);
}

Future<void> pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

class _MemoryRecordingLibrary extends RecordingLibraryService {
  _MemoryRecordingLibrary({required Future<Directory> Function() provider})
      : super(documentsDirectoryProvider: provider);

  final List<File> photos = [];
  final List<File> videos = [];

  @override
  Future<List<File>> listPhotos() async => List.unmodifiable(photos);

  @override
  Future<List<File>> listRecordings() async => List.unmodifiable(videos);

  @override
  Future<List<File>> listVoiceRecordings() async => const [];

  @override
  Future<List<File>> listAudioRecordings() async => const [];

  @override
  Future<void> deleteRecording(File file) async {
    photos.removeWhere((item) => item.path == file.path);
    videos.removeWhere((item) => item.path == file.path);
    await file.delete();
  }
}

class _DelayedDeleteLibrary extends _MemoryRecordingLibrary {
  _DelayedDeleteLibrary({required super.provider});

  final Completer<void> deleteGate = Completer<void>();

  @override
  Future<void> deleteRecording(File file) async {
    await deleteGate.future;
    await super.deleteRecording(file);
  }
}

void main() {
  late Directory temporaryDirectory;
  late _MemoryRecordingLibrary library;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ak_saved_recordings_test_',
    );
    library = _MemoryRecordingLibrary(
      provider: () async => temporaryDirectory,
    );
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  testWidgets('Saved Recordings lists a photo and opens its viewer',
      (tester) async {
    late final Directory recordings;
    await tester.runAsync(() async {
      recordings = await library.getRecordingsDirectory();
      final photo = File('${recordings.path}/photo_123.png');
      await photo.writeAsBytes(base64Decode(_onePixelPng));
      library.photos.add(photo);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library),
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
    expect(find.text('photo_123.png'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(SavedPhotoPreviewScreen),
        matching: find.byTooltip('Share photo'),
      ),
      findsOneWidget,
    );

    // Close the preview so the Future returned by Navigator.push resolves
    // before the widget test tears down the route.
    await popCurrentRoute(tester);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saved Recordings deletes only the selected photo',
      (tester) async {
    late final File photo;
    late final File video;
    await tester.runAsync(() async {
      final recordings = await library.getRecordingsDirectory();
      photo = File('${recordings.path}/photo_456.png');
      video = File('${recordings.path}/recording_789.mp4');
      await photo.writeAsBytes(base64Decode(_onePixelPng));
      await video.writeAsBytes([1, 2, 3, 4]);
      library.photos.add(photo);
      library.videos.add(video);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(library: library),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.byTooltip('Delete photo'));
    await pumpUi(tester);
    expect(find.text('Delete photo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUiWithFileIo(tester);

    final fileStates = await tester.runAsync(() async => (
      await photo.exists(),
      await video.exists(),
    ));
    expect(fileStates?.$1, isFalse);
    expect(fileStates?.$2, isTrue);
    expect(find.text('photo_456.png'), findsNothing);
    expect(find.text('recording_789.mp4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'does not refresh Final Library after delete completes on a disposed route',
    (tester) async {
    late final File video;
    await tester.runAsync(() async {
      final recordings = await library.getRecordingsDirectory();
      video = File('${recordings.path}/recording_321.mp4');
      await video.writeAsBytes([1, 2, 3, 4]);
    });
    final delayedLibrary = _DelayedDeleteLibrary(
      provider: () async => temporaryDirectory,
    )..videos.add(video);

    await tester.pumpWidget(
      MaterialApp(home: SavedRecordingsScreen(library: delayedLibrary)),
    );
    await pumpUiWithFileIo(tester);
    expect(find.text('recording_321.mp4'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete recording'));
    await pumpUi(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pump();

    // Dispose the route while deletion is still waiting on the fake store.
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    delayedLibrary.deleteGate.complete();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    final deleted = await tester.runAsync(() => video.exists());
    expect(deleted, isFalse);
    expect(tester.takeException(), isNull);
    },
  );
}
