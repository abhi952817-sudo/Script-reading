/// Runs asynchronous camera filter changes in the order requested by the user.
class CameraFilterPresetQueue {
  Future<void> _pending = Future<void>.value();

  Future<void> enqueue(Future<void> Function() operation) {
    final current = _pending.then((_) => operation());
    // One failure must not prevent later queued filter changes from running.
    _pending = current.catchError((Object _) {});
    return current;
  }
}
