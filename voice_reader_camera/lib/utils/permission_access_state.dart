import 'package:permission_handler/permission_handler.dart';

/// Normalizes permission_handler states for the app's permission recovery UI.
enum PermissionAccessState {
  granted,
  denied,
  permanentlyDenied,
  restricted,
}

PermissionAccessState permissionAccessState(PermissionStatus status) {
  if (status.isGranted) return PermissionAccessState.granted;
  if (status.isPermanentlyDenied) {
    return PermissionAccessState.permanentlyDenied;
  }
  if (status.isRestricted) return PermissionAccessState.restricted;
  return PermissionAccessState.denied;
}
