import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:voice_reader_camera/services/recording_share_service.dart';

void main() {
  late Directory temp;
  setUp(() async { temp = await Directory.systemTemp.createTemp('share_test_'); });
  tearDown(() async { if (await temp.exists()) await temp.delete(recursive: true); });

  test('rejects missing files without invoking platform share', () async {
    var called = false;
    final service = RecordingShareService(shareAction: (_) async { called = true; });
    await expectLater(service.share(File('${temp.path}/missing.mp4'),
      subject: 'Recording', title: 'Share'), throwsA(isA<FileSystemException>()));
    expect(called, isFalse);
  });

  test('rejects empty files without invoking platform share', () async {
    final file = File('${temp.path}/empty.mp4'); await file.writeAsBytes([]);
    var called = false;
    final service = RecordingShareService(shareAction: (_) async { called = true; });
    await expectLater(service.share(file, subject: 'Recording', title: 'Share'),
      throwsA(isA<FileSystemException>()));
    expect(called, isFalse);
  });

  test('shares non-empty file with supplied metadata', () async {
    final file = File('${temp.path}/valid.mp4'); await file.writeAsBytes([1, 2, 3]);
    ShareParams? captured;
    final service = RecordingShareService(shareAction: (params) async { captured = params; });
    await service.share(file, subject: 'Voice Reader recording', title: 'Share recording');
    expect(captured!.files!.single.path, file.path);
    expect(captured!.subject, 'Voice Reader recording');
    expect(captured!.title, 'Share recording');
  });
}
