/// Timing data for a line that has already passed strict whole-line matching.
///
/// Times are offsets from one monotonic recording timeline, in milliseconds.
class AcceptedLineTiming {
  const AcceptedLineTiming({
    required this.lineIndex,
    required this.startMs,
    required this.endMs,
  });

  final int lineIndex;
  final int startMs;
  final int endMs;
}

/// A single output window. Overlapping accepted-line windows are merged so
/// the same audio/video frames are never appended twice.
class MatchedClipWindow {
  const MatchedClipWindow({
    required this.startMs,
    required this.endMs,
    required this.lineIndices,
  });

  final int startMs;
  final int endMs;
  final List<int> lineIndices;
}

/// Plans output windows only from accepted lines. Pending and rejected lines
/// must never be passed to this service.
class MatchedClipPlanner {
  const MatchedClipPlanner();

  List<MatchedClipWindow> planAcceptedWindows({
    required List<AcceptedLineTiming> acceptedLines,
    required int preRollMs,
    required int postRollMs,
  }) {
    final before = preRollMs.clamp(0, 5000).toInt();
    final after = postRollMs.clamp(0, 5000).toInt();
    final sorted = acceptedLines
        .where((line) =>
            line.lineIndex >= 0 &&
            line.startMs >= 0 &&
            line.endMs > line.startMs)
        .toList()
      ..sort((a, b) {
        final byStart = a.startMs.compareTo(b.startMs);
        return byStart != 0 ? byStart : a.lineIndex.compareTo(b.lineIndex);
      });

    final windows = <MatchedClipWindow>[];
    for (final line in sorted) {
      final start = (line.startMs - before).clamp(0, line.startMs).toInt();
      final end = line.endMs + after;
      if (windows.isEmpty || start > windows.last.endMs) {
        windows.add(MatchedClipWindow(
          startMs: start,
          endMs: end,
          lineIndices: [line.lineIndex],
        ));
        continue;
      }

      final previous = windows.removeLast();
      final mergedIndices = [...previous.lineIndices, line.lineIndex]..sort();
      windows.add(MatchedClipWindow(
        startMs: previous.startMs,
        endMs: end > previous.endMs ? end : previous.endMs,
        lineIndices: mergedIndices,
      ));
    }
    return List.unmodifiable(windows);
  }
}
