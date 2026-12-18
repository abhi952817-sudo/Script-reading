import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';
import 'package:voice_reader_camera/services/recording_file_store.dart';
import 'package:voice_reader_camera/services/simple_voice_recording_service.dart';

class _FakeAudioRecorder implements AudioRecorder {
  bool permissionGranted = true;
  bool supportsAac = true;
  bool failStart = false;
  bool createFileOnStart = true;
  bool writeDataOnStop = true;
  String? activePath;
  RecordConfig? startedConfig;
  int startCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;

  @override
  Future<bool> hasPermission({bool request = true}) async => permissionGranted;

  @override
  Future<bool> isEncoderSupported(AudioEncoder encoder) async =>
      supportsAac && encoder == AudioEncoder.aacLc;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    startCalls++;
    startedConfig = config;
    activePath = path;
    final file = File(path);
    if (createFileOnStart) {
      await file.writeAsBytes([1]);
    } else {
      await file.create(recursive: true);
    }
    if (failStart) throw StateError('Platform start failed');
  }

  @override
  Future<String?> stop() async {
    stopCalls++;
    final path = activePath;
    if (path == null) return null;
    if (writeDataOnStop) await File(path).writeAsBytes([1, 2, 3, 4]);
    return path;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    final path = activePath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    activePath = null;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory documents;
  late RecordingFileStore fileStore;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('simple_voice_recording_test_');
    fileStore = RecordingFileStore(
      documentsDirectoryProvider: () async => documents,
      timestampProvider: () => 1700000000,
    );
  });

  tearDown(() async {
    if (await documents.exists()) {
      await documents.delete(recursive: true);
    }
  });

  test('microphone permission is required before a file is allocated', () async {
    final recorder = _FakeAudioRecorder()..permissionGranted = false;
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await expectLater(service.start(), throwsA(isA<StateError>()));
    expect(recorder.startCalls, 0);
    expect(await Directory('${documents.path}/recordings').exists(), isFalse);
  });

  test('AAC support is checked before recorder start', () async {
    final recorder = _FakeAudioRecorder()..supportsAac = false;
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await expectLater(service.start(), throwsA(isA<UnsupportedError>()));
    expect(recorder.startCalls, 0);
  });

  test('failed platform start removes its partial private file', () async {
    final recorder = _FakeAudioRecorder()..failStart = true;
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await expectLater(service.start(), throwsA(isA<StateError>()));
    expect(recorder.startCalls, 1);
    expect(await File(recorder.activePath!).exists(), isFalse);
  });

  test('completed voice take is promoted from processing to private library', () async {
    final recorder = _FakeAudioRecorder();
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await service.start();
    final processingPath = recorder.activePath!;
    expect(processingPath, contains('/recordings/.processing/'));
    expect(await File(processingPath).exists(), isTrue);

    final saved = await service.stopAndSave();

    expect(recorder.stopCalls, 1);
    expect(saved.path, contains('/recordings/simple_voice_recording_'));
    expect(saved.path, endsWith('.m4a'));
    expect(await saved.exists(), isTrue);
    expect(await saved.length(), 4);
    expect(await File(processingPath).exists(), isFalse);
    expect(recorder.startedConfig?.encoder, AudioEncoder.aacLc);
  });

  test('empty take is rejected and its processing file is removed', () async {
    final recorder = _FakeAudioRecorder()
      ..createFileOnStart = false
      ..writeDataOnStop = false;
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await service.start();
    final processingPath = recorder.activePath!;

    await expectLater(service.stopAndSave(), throwsA(isA<FileSystemException>()));
    expect(await File(processingPath).exists(), isFalse);
  });

  test('cancel discards only the unfinished processing take', () async {
    final recorder = _FakeAudioRecorder();
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await service.start();
    final processingPath = recorder.activePath!;
    await service.cancel();

    expect(recorder.cancelCalls, 1);
    expect(await File(processingPath).exists(), isFalse);
    final libraryEntries = await fileStore.getRecordingsDirectory().then((d) => d.list().toList());
    expect(libraryEntries.whereType<File>(), isEmpty);
  });

  test('dispose finalizes an active take before releasing the recorder', () async {
    final recorder = _FakeAudioRecorder();
    final service = SimpleVoiceRecordingService(recorder: recorder, fileStore: fileStore);

    await service.start();
    await service.dispose();

    final files = await fileStore.getRecordingsDirectory().then((d) => d.list().toList());
    expect(files.whereType<File>().length, 1);
    expect(recorder.stopCalls, 1);
    expect(recorder.disposeCalls, 1);
  });
}
