import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/matched_clip_planner.dart';

void main() {
  const planner = MatchedClipPlanner();

  test('adds pre-roll and post-roll around accepted line timings', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 0, startMs: 5000, endMs: 8000),
      ],
      preRollMs: 3000,
      postRollMs: 3000,
    );

    expect(result, hasLength(1));
    expect(result.single.startMs, 2000);
    expect(result.single.endMs, 11000);
    expect(result.single.lineIndices, [0]);
  });

  test('clamps pre-roll to recording start and settings to zero through five seconds', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 1, startMs: 1000, endMs: 2000),
      ],
      preRollMs: 9000,
      postRollMs: -10,
    );

    expect(result.single.startMs, 0);
    expect(result.single.endMs, 2000);
  });

  test('merges overlapping accepted line windows without duplicating media', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 0, startMs: 3000, endMs: 5000),
        AcceptedLineTiming(lineIndex: 1, startMs: 7000, endMs: 9000),
      ],
      preRollMs: 3000,
      postRollMs: 3000,
    );

    expect(result, hasLength(1));
    expect(result.single.startMs, 0);
    expect(result.single.endMs, 12000);
    expect(result.single.lineIndices, [0, 1]);
  });

  test('keeps separated accepted windows separate', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 0, startMs: 10000, endMs: 11000),
        AcceptedLineTiming(lineIndex: 1, startMs: 20000, endMs: 21000),
      ],
      preRollMs: 1000,
      postRollMs: 1000,
    );

    expect(result, hasLength(2));
  });


  test('removes rejected and pending speech even when inside pre/post-roll', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 0, startMs: 10000, endMs: 12000),
      ],
      preRollMs: 5000,
      postRollMs: 3000,
      excludedRanges: const [
        ExcludedClipRange(startMs: 6000, endMs: 9000),
        ExcludedClipRange(startMs: 12500, endMs: 13000),
      ],
    );

    expect(result, hasLength(3));
    expect(result[0].startMs, 5000);
    expect(result[0].endMs, 6000);
    expect(result[1].startMs, 9000);
    expect(result[1].endMs, 12500);
    expect(result[2].startMs, 13000);
    expect(result[2].endMs, 15000);
  });

  test('removes an excluded range covering the entire accepted window', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 0, startMs: 4000, endMs: 6000),
      ],
      preRollMs: 0,
      postRollMs: 0,
      excludedRanges: const [
        ExcludedClipRange(startMs: 3000, endMs: 7000),
      ],
    );

    expect(result, isEmpty);
  });

  test('ignores invalid timing records and sorts accepted lines chronologically', () {
    final result = planner.planAcceptedWindows(
      acceptedLines: const [
        AcceptedLineTiming(lineIndex: 4, startMs: 9000, endMs: 10000),
        AcceptedLineTiming(lineIndex: -1, startMs: 1000, endMs: 2000),
        AcceptedLineTiming(lineIndex: 2, startMs: 5000, endMs: 4000),
        AcceptedLineTiming(lineIndex: 1, startMs: 2000, endMs: 3000),
      ],
      preRollMs: 0,
      postRollMs: 0,
    );

    expect(result.map((window) => window.startMs), [2000, 9000]);
    expect(result.map((window) => window.lineIndices.single), [1, 4]);
  });
}
