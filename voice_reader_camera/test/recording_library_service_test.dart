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


  test('ignores zero-byte video placeholders in the visible library', () async {
    final directory = await service.getRecordingsDirectory();
    final empty = File('${directory.path}/unfinished.mp4');
    final valid = File('${directory.path}/saved.mp4');
    await empty.writeAsBytes([]);
    await valid.writeAsBytes([1, 2, 3]);

    final recordings = await service.listRecordings();

    expect(recordings.map((file) => file.uri.pathSegments.last), ['saved.mp4']);
    expect(await empty.exists(), isTrue);
  });

  test('lists clean audio exports separately and ignores non-audio files', () async {
    final directory = await service.getRecordingsDirectory();
    final audio = File('${directory.path}/clean_audio.m4a');
    final wav = File('${directory.path}/voice.wav');
    final ignored = File('${directory.path}/notes.txt');
    final video = File('${directory.path}/matched.mp4');
    await audio.writeAsBytes([1, 2, 3]);
    await wav.writeAsBytes([4, 5, 6]);
    await ignored.writeAsString('not audio');
    await video.writeAsBytes([7, 8, 9]);

    final audioFiles = await service.listAudioRecordings();

    expect(audioFiles.map((file) => file.uri.pathSegments.last).toSet(),
        {'clean_audio.m4a', 'voice.wav'});
  });

  test('keeps Simple Reading voice recordings separate from clean audio exports', () async {
    final directory = await service.getRecordingsDirectory();
    final voice = File('${directory.path}/simple_voice_recording_123.m4a');
    final clean = File('${directory.path}/clean_audio_456.m4a');
    await voice.writeAsBytes([1, 2, 3]);
    await clean.writeAsBytes([4, 5, 6]);

    final voiceFiles = await service.listVoiceRecordings();
    final cleanFiles = await service.listAudioRecordings();

    expect(voiceFiles.map((file) => file.uri.pathSegments.last),
        ['simple_voice_recording_123.m4a']);
    expect(cleanFiles.map((file) => file.uri.pathSegments.last),
        ['clean_audio_456.m4a']);
  });

  test('deletes clean audio exports using the same private-folder guard', () async {
    final directory = await service.getRecordingsDirectory();
    final audio = File('${directory.path}/clean_audio.m4a');
    await audio.writeAsBytes([1, 2, 3]);

    await service.deleteRecording(audio);

    expect(await audio.exists(), isFalse);
  });

  test('restores the original recording after an interrupted filter export swap', () async {
    final directory = await service.getRecordingsDirectory();
    final backup = File('${directory.path}/recover.mp4.original.tmp');
    await backup.writeAsBytes([7, 8, 9]);

    final recordings = await service.listRecordings();
    final restored = File('${directory.path}/recover.mp4');

    expect(await restored.readAsBytes(), [7, 8, 9]);
    expect(await backup.exists(), isFalse);
    expect(recordings.any((file) => file.path == restored.path), isTrue);
  });

  test('removes an obsolete original backup after a filtered file was committed', () async {
    final directory = await service.getRecordingsDirectory();
    final filtered = File('${directory.path}/finished.mp4');
    final backup = File('${filtered.path}.original.tmp');
    await filtered.writeAsBytes([1, 2, 3]);
    await backup.writeAsBytes([7, 8, 9]);

    await service.listRecordings();

    expect(await filtered.readAsBytes(), [1, 2, 3]);
    expect(await backup.exists(), isFalse);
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



  test('inventories retained Strict Live camera and audio media without modifying them', () async {
    final recordings = await service.getRecordingsDirectory();
    final processing = Directory('${recordings.path}/.processing');
    final cameraDirectory = Directory('${processing.path}/live_camera_session');
    final segment = File('${cameraDirectory.path}/segment_001.mp4');
    final partial = File('${cameraDirectory.path}/segment_002.mp4.partial');
    final audio = File('${processing.path}/live_audio_session.m4a');

    await segment.parent.create(recursive: true);
    await segment.writeAsBytes([1, 2, 3, 4]);
    await partial.writeAsBytes([5, 6]);
    await audio.writeAsBytes([7, 8, 9]);

    final items = await service.listProcessingRecoveryItems();
    final byName = {for (final item in items) item.name: item};

    expect(byName.keys, containsAll(['live_camera_session', 'live_audio_session.m4a']));

    final camera = byName['live_camera_session']!;
    expect(camera.kind, RecordingRecoveryArtifactKind.liveCameraSegments);
    expect(camera.isDirectory, isTrue);
    expect(camera.fileCount, 2);
    expect(camera.totalBytes, 6);
    expect(camera.containsPartialFiles, isTrue);
    expect(camera.scanComplete, isTrue);
    expect(camera.canResumeMatchedClipsAutomatically, isFalse);
    expect(camera.recoveryNote, contains('timing'));

    final microphone = byName['live_audio_session.m4a']!;
    expect(microphone.kind, RecordingRecoveryArtifactKind.liveAudioSource);
    expect(microphone.isDirectory, isFalse);
    expect(microphone.fileCount, 1);
    expect(microphone.totalBytes, 3);
    expect(microphone.scanComplete, isTrue);
    expect(microphone.canResumeMatchedClipsAutomatically, isFalse);

    // Inventory is read-only: original source files and bytes remain intact.
    expect(await segment.readAsBytes(), [1, 2, 3, 4]);
    expect(await partial.readAsBytes(), [5, 6]);
    expect(await audio.readAsBytes(), [7, 8, 9]);
  });

  test('does not follow symlinks in the private processing inventory', () async {
    final recordings = await service.getRecordingsDirectory();
    final processing = Directory('${recordings.path}/.processing');
    await processing.create(recursive: true);
    final outsideDirectory = Directory('${temporaryDirectory.path}/outside');
    final outsideFile = File('${outsideDirectory.path}/private.mp4');
    await outsideFile.parent.create(recursive: true);
    await outsideFile.writeAsBytes([1, 2, 3, 4]);

    final link = Link('${processing.path}/live_camera_external');
    await link.create(outsideDirectory.path);

    final items = await service.listProcessingRecoveryItems();

    expect(items, isEmpty);
    expect(await outsideFile.readAsBytes(), [1, 2, 3, 4]);
    expect(await link.exists(), isTrue);
  });

  test('returns an empty recovery inventory when no processing area exists', () async {
    await service.getRecordingsDirectory();

    expect(await service.listProcessingRecoveryItems(), isEmpty);
  });

  test('ordinary library deletion cannot remove retained processing recovery media', () async {
    final recordings = await service.getRecordingsDirectory();
    final processing = Directory('${recordings.path}/.processing/live_camera_keep');
    final segment = File('${processing.path}/segment.mp4');
    await segment.parent.create(recursive: true);
    await segment.writeAsBytes([1, 2, 3]);

    await expectLater(
      service.deleteRecording(segment),
      throwsArgumentError,
    );

    expect(await segment.readAsBytes(), [1, 2, 3]);
  });


  test('lists saved camera photos separately from recordings and audio', () async {
    final directory = await service.getRecordingsDirectory();
    final photo = File('${directory.path}/photo_123.jpg');
    final image = File('${directory.path}/photo_456.png');
    final unrelated = File('${directory.path}/notes.jpg');
    final video = File('${directory.path}/recording_789.mp4');
    await photo.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
    await image.writeAsBytes([1, 2, 3]);
    await unrelated.writeAsBytes([4, 5, 6]);
    await video.writeAsBytes([7, 8, 9]);

    final photos = await service.listPhotos();

    expect(
      photos.map((file) => file.uri.pathSegments.last).toSet(),
      {'photo_123.jpg', 'photo_456.png'},
    );
    expect(
      (await service.listRecordings())
          .map((file) => file.uri.pathSegments.last)
          .toList(),
      ['recording_789.mp4'],
    );
  });


}
