import 'package:flutter/widgets.dart';

/// Tracks foreground availability independently from the serialized camera
/// operation queue so in-flight permission and camera operations can fail closed.
class AppForegroundState {
  AppForegroundState({AppLifecycleState? initialState})
      : _isForeground = initialState == null ||
            initialState == AppLifecycleState.resumed;

  bool _isForeground;

  bool get isForeground => _isForeground;

  void update(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
  }
}
