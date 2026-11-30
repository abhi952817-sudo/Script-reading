import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:voice_reader_camera/utils/permission_access_state.dart';

void main() {
  group('permissionAccessState', () {
    test('recognizes granted permission', () {
      expect(
        permissionAccessState(PermissionStatus.granted),
        PermissionAccessState.granted,
      );
    });

    test('recognizes ordinary denial as retryable', () {
      expect(
        permissionAccessState(PermissionStatus.denied),
        PermissionAccessState.denied,
      );
    });

    test('recognizes permanent denial as requiring Settings recovery', () {
      expect(
        permissionAccessState(PermissionStatus.permanentlyDenied),
        PermissionAccessState.permanentlyDenied,
      );
    });

    test('recognizes restricted permission separately', () {
      expect(
        permissionAccessState(PermissionStatus.restricted),
        PermissionAccessState.restricted,
      );
    });
  });
}
