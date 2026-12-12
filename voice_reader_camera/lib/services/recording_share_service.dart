import 'dart:io';
import 'package:share_plus/share_plus.dart';

typedef RecordingShareAction = Future<void> Function(ShareParams params);

/// Validates a saved recording before handing it to the platform share sheet.
class RecordingShareService {
  RecordingShareService({RecordingShareAction? shareAction})
      : _shareAction = shareAction ?? _shareWithPlatform;
  final RecordingShareAction _shareAction;

  static Future<void> _shareWithPlatform(ShareParams params) async {
    await SharePlus.instance.share(params);
  }

  Future<void> share(File file, {required String subject, required String title}) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file) {
      throw FileSystemException('Recording file is missing or is not a regular file', file.path);
    }
    final stat = await file.stat();
    if (stat.size <= 0) throw FileSystemException('Recording file is empty', file.path);
    await _shareAction(ShareParams(files: [XFile(file.path)], subject: subject, title: title));
  }
}
