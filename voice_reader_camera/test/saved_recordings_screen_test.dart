import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voice_reader_camera/services/recording_library_service.dart';
import 'package:voice_reader_camera/ui/screens/saved_recordings_screen.dart';

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

class _InMemoryRecordingLibrary implements RecordingLibraryStore {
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
    recordings.remove(file);
    photos.remove(file);
    voiceRecordings.remove(file);
    audioRecordings.remove(file);
  }
}

Widget _testPhotoImage(BuildContext context, File file) {
  return Image.memory(base64Decode(_onePixelPng), fit: BoxFit.contain);
}

Future<void> pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

class _RecordingNavigatorObserver extends NavigatorObserver {
  int didPopCount = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    didPopCount++;
    super.didPop(route, previousRoute);
  }
}

void main() {
  late _InMemoryRecordingLibrary library;

  setUp(() {
    library = _InMemoryRecordingLibrary();
  });

  testWidgets('Saved Recordings lists a photo and opens its viewer',
      (tester) async {
    final photo = File('photo_123.png');
    library.photos.add(photo);

    final navigatorObserver = _RecordingNavigatorObserver();

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [navigatorObserver],
        home: SavedRecordingsScreen(
          library: library,
          showBannerAd: false,
          showFileMetadata: false,
          photoImageBuilder: _testPhotoImage,
        ),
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
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);

    final previewBackButton = find.descendant(
      of: find.byType(SavedPhotoPreviewScreen),
      matching: find.byTooltip('Close photo preview'),
    );
    expect(previewBackButton, findsOneWidget);
    await tester.tap(previewBackButton);
    await tester.pumpAndSettle();

    // Verify that the explicit close action removes the preview route.
    expect(navigatorObserver.didPopCount, 1);
    expect(find.byType(SavedPhotoPreviewScreen), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('Saved Recordings deletes only the selected photo',
      (tester) async {
    final photo = File('photo_456.png');
    final video = File('recording_789.mp4');
    library.photos.add(photo);
    library.recordings.add(video);

    await tester.pumpWidget(
      MaterialApp(
        home: SavedRecordingsScreen(
          library: library,
          showBannerAd: false,
          showFileMetadata: false,
          photoImageBuilder: _testPhotoImage,
        ),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.byTooltip('Delete photo'));
    await pumpUi(tester);
    expect(find.text('Delete photo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUi(tester);

    expect(library.photos, isEmpty);
    expect(library.recordings, contains(video));
    expect(find.text('photo_456.png'), findsNothing);
    expect(find.text('recording_789.mp4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
