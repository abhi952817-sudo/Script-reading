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
class ExcludedClipRange {
  const ExcludedClipRange({required this.startMs, required this.endMs});
  final int startMs;
  final int endMs;
}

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
    List<ExcludedClipRange> excludedRanges = const [],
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
    final validExclusions = excludedRanges
        .where((range) => range.startMs >= 0 && range.endMs > range.startMs)
        .toList()
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    if (validExclusions.isEmpty) return List.unmodifiable(windows);

    // Remove every rejected/pending speech range even when it falls inside a
    // configured pre-roll or post-roll window. This prevents rejected words
    // from leaking into the matched video/audio context.
    final filtered = <MatchedClipWindow>[];
    for (final window in windows) {
      var cursor = window.startMs;
      for (final blocked in validExclusions) {
        if (blocked.endMs <= cursor) continue;
        if (blocked.startMs >= window.endMs) break;
        if (blocked.startMs > cursor) {
          filtered.add(MatchedClipWindow(
            startMs: cursor,
            endMs: blocked.startMs < window.endMs ? blocked.startMs : window.endMs,
            lineIndices: window.lineIndices,
          ));
        }
        if (blocked.endMs > cursor) cursor = blocked.endMs;
        if (cursor >= window.endMs) break;
      }
      if (cursor < window.endMs) {
        filtered.add(MatchedClipWindow(
          startMs: cursor,
          endMs: window.endMs,
          lineIndices: window.lineIndices,
        ));
      }
    }
    return List.unmodifiable(filtered);
  }
}
