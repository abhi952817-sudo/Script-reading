import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/recording_library_service.dart';

void main() {
  late Directory temporaryDirectory;
  late RecordingLibraryService service;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('voice_reader_test_');
    service = RecordingLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
    );
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('lists supported video files and ignores unrelated files', () async {
    final directory = await service.getRecordingsDirectory();
    final first = File('${directory.path}/first.mp4');
    final second = File('${directory.path}/second.mov');
    final ignored = File('${directory.path}/notes.txt');
    await first.writeAsBytes([1, 2, 3]);
    await second.writeAsBytes([4, 5, 6]);
    await ignored.writeAsString('not a video');

    final recordings = await service.listRecordings();

    expect(recordings.length, 2);
    expect(recordings.map((file) => file.uri.pathSegments.last).toSet(),
        {'first.mp4', 'second.mov'});
  });

  test('deletes a recording inside the app recordings directory', () async {
    final directory = await service.getRecordingsDirectory();
    final recording = File('${directory.path}/remove.mp4');
    await recording.writeAsBytes([1]);

    await service.deleteRecording(recording);

    expect(await recording.exists(), isFalse);
  });

  test('refuses to delete files outside the recordings directory', () async {
    final outsideFile = File('${temporaryDirectory.path}/keep.mp4');
    await outsideFile.writeAsBytes([1]);

    await expectLater(
      service.deleteRecording(outsideFile),
      throwsArgumentError,
    );
    expect(await outsideFile.exists(), isTrue);
  });

  test('rejects a traversal path that resolves outside the recordings directory', () async {
    final outsideFile = File('${temporaryDirectory.path}/keep.mp4');
    await outsideFile.writeAsBytes([1]);

    final traversal = File('${(await service.getRecordingsDirectory()).path}/../keep.mp4');
    await expectLater(
      service.deleteRecording(traversal),
      throwsArgumentError,
    );
    expect(await outsideFile.exists(), isTrue);
  });

  test('rejects symbolic links in the recordings directory', () async {
    final directory = await service.getRecordingsDirectory();
    final outsideFile = File('${temporaryDirectory.path}/outside.mp4');
    await outsideFile.writeAsBytes([1]);
    final link = Link('${directory.path}/linked.mp4');
    await link.create(outsideFile.path);

    await expectLater(
      service.deleteRecording(File(link.path)),
      throwsArgumentError,
    );
    expect(await outsideFile.exists(), isTrue);
    expect(await link.exists(), isTrue);
  });

  test('sorts recordings newest first using asynchronous file metadata', () async {
    final directory = await service.getRecordingsDirectory();
    final older = File('${directory.path}/older.mp4');
    final newer = File('${directory.path}/newer.mp4');
    await older.writeAsBytes([1]);
    await newer.writeAsBytes([2]);
    await older.setLastModified(DateTime.utc(2024, 1, 1));
    await newer.setLastModified(DateTime.utc(2025, 1, 1));

    final recordings = await service.listRecordings();

    expect(recordings.map((file) => file.uri.pathSegments.last).toList(),
        ['newer.mp4', 'older.mp4']);
  });


}
