import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/recording_file_store.dart';

void main() {
  late Directory root;
  late Directory cache;
  late RecordingFileStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('reader_documents_');
    cache = await Directory.systemTemp.createTemp('reader_cache_');
    store = RecordingFileStore(
      documentsDirectoryProvider: () async => root,
      timestampProvider: () => 123456789,
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
    if (await cache.exists()) await cache.delete(recursive: true);
  });

  test('copies cache recording to durable documents path and verifies bytes', () async {
    final source = File('${cache.path}/camera_temp.mp4');
    final bytes = List<int>.generate(4096, (index) => index % 256);
    await source.writeAsBytes(bytes);

    final saved = await store.persistRecording(source);

    expect(saved.path, '${root.path}/recordings/recording_123456789.mp4');
    expect(await saved.readAsBytes(), bytes);
    expect(await source.exists(), isFalse);
    expect(await File('${saved.path}.partial').exists(), isFalse);
  });


  test('rejects a path-traversal recording filename prefix', () async {
    final source = File('${cache.path}/camera_segment.mp4');
    await source.writeAsBytes([1, 2, 3]);
    final segmentDirectory = Directory(
      '${root.path}/recordings/.processing/camera_switch_session',
    );

    await expectLater(
      store.persistRecordingToDirectory(
        source,
        segmentDirectory,
        filePrefix: '../../escaped',
      ),
      throwsArgumentError,
    );

    expect(await source.exists(), isTrue);
    expect(await segmentDirectory.exists(), isFalse);
    expect(await File('${root.path}/recordings/escaped_123456789.mp4').exists(),
        isFalse);
  });

  test('persists camera switch segments in a private work directory', () async {
    final source = File('${cache.path}/camera_segment.mp4');
    final bytes = List<int>.generate(2048, (index) => (index * 7) % 256);
    await source.writeAsBytes(bytes);
    final segmentDirectory = Directory(
      '${root.path}/recordings/.processing/camera_switch_session',
    );

    final saved = await store.persistRecordingToDirectory(
      source,
      segmentDirectory,
    );

    expect(saved.parent.path, segmentDirectory.path);
    expect(await saved.readAsBytes(), bytes);
    expect(await source.exists(), isFalse);
    expect(await File('${saved.path}.partial').exists(), isFalse);
    expect(await Directory('${root.path}/recordings').list().toList(), isNotEmpty);
  });

  test('does not overwrite an existing recording when timestamps collide', () async {
    final existing = File('${root.path}/recordings/recording_123456789.mp4');
    await existing.parent.create(recursive: true);
    await existing.writeAsBytes([9, 9, 9]);
    final source = File('${cache.path}/new_recording.mp4');
    await source.writeAsBytes([1, 2, 3, 4]);

    final saved = await store.persistRecording(source);

    expect(saved.path, '${root.path}/recordings/recording_123456789_1.mp4');
    expect(await existing.readAsBytes(), [9, 9, 9]);
    expect(await saved.readAsBytes(), [1, 2, 3, 4]);
  });

  test('uses a safe fallback extension when source has no extension', () async {
    final source = File('${cache.path}/camera_temp');
    await source.writeAsBytes([1, 2, 3]);

    final saved = await store.persistRecording(source);

    expect(saved.path.endsWith('.mp4'), isTrue);
  });

  test('does not remove or report a missing temporary recording as saved', () async {
    final source = File('${cache.path}/missing.mp4');

    await expectLater(
      store.persistRecording(source),
      throwsA(isA<FileSystemException>()),
    );
    expect(await Directory('${root.path}/recordings').exists(), isFalse);
  });

  test('rejects empty temporary recordings', () async {
    final source = File('${cache.path}/empty.mp4');
    await source.writeAsBytes([]);

    await expectLater(
      store.persistRecording(source),
      throwsA(isA<FileSystemException>()),
    );
    expect(await source.exists(), isTrue);
  });
  test('creates unique private processing folders and work files', () async {
    final firstDirectory =
        await store.createProcessingDirectoryPath(prefix: 'live_camera');
    final secondDirectory =
        await store.createProcessingDirectoryPath(prefix: 'live_camera');
    expect(firstDirectory, isNot(secondDirectory));
    expect(firstDirectory, contains('/recordings/.processing/live_camera_123456789'));
    expect(await Directory(firstDirectory).exists(), isTrue);

    final audioOne = await store.createProcessingFilePath(
      prefix: 'live_audio',
      extension: 'm4a',
    );
    final audioTwo = await store.createProcessingFilePath(
      prefix: 'live_audio',
      extension: 'm4a',
    );
    expect(audioOne, isNot(audioTwo));
    expect(audioOne, endsWith('.m4a'));
    expect(audioOne, contains('/recordings/.processing/'));
  });

  test('reserves collision-safe final output paths in the recordings root', () async {
    final first = await store.createOutputFilePath(
      prefix: 'live_original',
      extension: 'mp4',
    );
    final second = await store.createOutputFilePath(
      prefix: 'live_original',
      extension: 'mp4',
    );
    expect(first, isNot(second));
    expect(first, contains('/recordings/live_original_123456789'));
    expect(first, endsWith('.mp4'));
  });

  test('persists a JPEG still photo into the shared recordings directory', () async {
    final source = File('${cache.path}/camera_capture.jpg');
    final bytes = <int>[0xFF, 0xD8, 0xFF, 0xD9];
    await source.writeAsBytes(bytes);

    final saved = await store.persistPhoto(source);

    expect(saved.path, '${root.path}/recordings/photo_123456789.jpg');
    expect(await saved.readAsBytes(), bytes);
    expect(await source.exists(), isFalse);
    expect(await File('${saved.path}.partial').exists(), isFalse);
  });

  test('rejects unsupported and empty camera photo inputs', () async {
    final unsupported = File('${cache.path}/capture.mp4');
    await unsupported.writeAsBytes([1, 2, 3]);
    await expectLater(store.persistPhoto(unsupported), throwsArgumentError);
    expect(await unsupported.exists(), isTrue);

    final empty = File('${cache.path}/empty.jpg');
    await empty.writeAsBytes([]);
    await expectLater(
      store.persistPhoto(empty),
      throwsA(isA<FileSystemException>()),
    );
    expect(await empty.exists(), isTrue);
  });



  test('removes a short partial copy and preserves the source on length mismatch', () async {
    final source = File('${cache.path}/short_copy.mp4');
    await source.writeAsBytes([1, 2, 3, 4]);
    final failingStore = RecordingFileStore(
      documentsDirectoryProvider: () async => root,
      timestampProvider: () => 987654,
      copyFile: (input, destinationPath) async {
        final partial = await input.copy(destinationPath);
        await partial.writeAsBytes([1, 2], flush: true);
        return partial;
      },
    );
    final directory = Directory(
      '${root.path}/recordings/.processing/copy_guard',
    );

    await expectLater(
      failingStore.persistRecordingToDirectory(source, directory),
      throwsA(isA<FileSystemException>()),
    );

    expect(await source.exists(), isTrue);
    expect(await directory.list().toList(), isEmpty);
  });

  test('rolls back a renamed output when final length verification fails', () async {
    final source = File('${cache.path}/bad_rename.mp4');
    await source.writeAsBytes([1, 2, 3, 4]);
    final failingStore = RecordingFileStore(
      documentsDirectoryProvider: () async => root,
      timestampProvider: () => 987655,
      renameFile: (partial, destinationPath) async {
        final saved = await partial.rename(destinationPath);
        await saved.writeAsBytes([1, 2], flush: true);
        return saved;
      },
    );
    final directory = Directory(
      '${root.path}/recordings/.processing/rename_guard',
    );

    await expectLater(
      failingStore.persistRecordingToDirectory(source, directory),
      throwsA(isA<FileSystemException>()),
    );

    expect(await source.exists(), isTrue);
    expect(await directory.list().toList(), isEmpty);
  });

}
