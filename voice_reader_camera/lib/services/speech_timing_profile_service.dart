import '../models/script_token.dart';

class SpeechTimingPattern {
  const SpeechTimingPattern({
    required this.id,
    required this.label,
    required this.startWpm,
    required this.middleWpm,
    required this.endWpm,
    required this.sampleCount,
  });

  final String id;
  final String label;
  final int startWpm;
  final int middleWpm;
  final int endWpm;
  final int sampleCount;

  int rateForPhase(int phase) => switch (phase) {
        0 => startWpm,
        1 => middleWpm,
        _ => endWpm,
      };
}

/// Applies the selected, caption-derived reference cadence to a new script.
/// WPM values are distilled from the checked-in reference JSON; that raw
/// research dataset stays in the repository for audit provenance and is not
/// bundled into the APK because runtime timing uses these compiled constants.
/// Source SRT intervals are caption-level measurements; per-word durations are
/// estimates distributed from each selected phase's words-per-minute rate.
class SpeechTimingProfileService {
  const SpeechTimingProfileService._();

  static const String none = 'none';

  static const List<SpeechTimingPattern> patterns = [
    SpeechTimingPattern(
      id: 'fnjan_phase_1',
      label: 'Slow · steady',
      startWpm: 108,
      middleWpm: 111,
      endWpm: 114,
      sampleCount: 12,
    ),
    SpeechTimingPattern(
      id: 'fnjan_phase_2',
      label: 'Fast start · easing down',
      startWpm: 150,
      middleWpm: 129,
      endWpm: 106,
      sampleCount: 11,
    ),
    SpeechTimingPattern(
      id: 'fnjan_phase_3',
      label: 'Medium · flexible',
      startWpm: 142,
      middleWpm: 133,
      endWpm: 145,
      sampleCount: 18,
    ),
    SpeechTimingPattern(
      id: 'fnjan_phase_4',
      label: 'Brisk · steady',
      startWpm: 157,
      middleWpm: 161,
      endWpm: 150,
      sampleCount: 19,
    ),
    SpeechTimingPattern(
      id: 'fnjan_phase_5',
      label: 'Fast · rising',
      startWpm: 179,
      middleWpm: 184,
      endWpm: 189,
      sampleCount: 8,
    ),
  ];

  static SpeechTimingPattern? patternFor(String id) {
    for (final pattern in patterns) {
      if (pattern.id == id) return pattern;
    }
    return null;
  }

  static bool isKnownProfile(String id) =>
      id == none || patternFor(id) != null;

  /// One token's dwell time at the shared Simple Reading WPM.
  /// Phrase and line groups retain focus for the sum of their token intervals.
  static Duration durationForWpm({
    required List<ScriptToken> tokens,
    required int index,
    required int wordsPerMinute,
  }) {
    if (tokens.isEmpty || index < 0 || index >= tokens.length) {
      return Duration.zero;
    }
    final safeWpm = wordsPerMinute.clamp(80, 190);
    var milliseconds = (60000 / safeWpm).round();
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'["\u0027\u201d\u2019\u00bb\)\]\}]+    required List<ScriptToken> tokens,
    required int index,
    required String profileId,
    required double fallbackSpeed,
  }) {
    final pattern = patternFor(profileId);
    if (pattern == null || tokens.isEmpty || index < 0 || index >= tokens.length) {
      final safeSpeed = fallbackSpeed.isFinite
          ? fallbackSpeed.clamp(5.0, 100.0).toDouble()
          : 32.0;
      final milliseconds = (30000 / safeSpeed).round().clamp(300, 6000).toInt();
      return Duration(milliseconds: milliseconds);
    }

    var paragraphStart = index;
    while (paragraphStart > 0 &&
        tokens[paragraphStart].lineBreaksBefore < 2) {
      paragraphStart--;
    }
    var paragraphEnd = index + 1;
    while (paragraphEnd < tokens.length &&
        tokens[paragraphEnd].lineBreaksBefore < 2) {
      paragraphEnd++;
    }

    final paragraphLength = paragraphEnd - paragraphStart;
    final progress = paragraphLength <= 1
        ? 0.0
        : (index - paragraphStart) / paragraphLength;
    final phase = progress < 1 / 3 ? 0 : progress < 2 / 3 ? 1 : 2;
    final wordsPerMinute = pattern.rateForPhase(phase).clamp(60, 240);
    var milliseconds = 60000 / wordsPerMinute;

    // Preserve punctuation and give natural extra time at its end.
    // Ignore closing quotes/brackets so punctuation before them still pauses.
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'[\u0022\u0027\u201d\u2019\u00bb\)\]\}]+$'),
      '',
    );
    if (RegExp(r'[,،]$').hasMatch(word)) {
      milliseconds *= 1.20;
    } else if (RegExp(r'[;:؛]$').hasMatch(word)) {
      milliseconds *= 1.32;
    } else if (RegExp(r'[.!?؟।…]$').hasMatch(word)) {
      milliseconds *= 1.55;
    }

    return Duration(
      milliseconds: milliseconds.round().clamp(120, 2500).toInt(),
    );
  }
}
),
      '',
    );
    if (RegExp(r'[,،]    required List<ScriptToken> tokens,
    required int index,
    required String profileId,
    required double fallbackSpeed,
  }) {
    final pattern = patternFor(profileId);
    if (pattern == null || tokens.isEmpty || index < 0 || index >= tokens.length) {
      final safeSpeed = fallbackSpeed.isFinite
          ? fallbackSpeed.clamp(5.0, 100.0).toDouble()
          : 32.0;
      final milliseconds = (30000 / safeSpeed).round().clamp(300, 6000).toInt();
      return Duration(milliseconds: milliseconds);
    }

    var paragraphStart = index;
    while (paragraphStart > 0 &&
        tokens[paragraphStart].lineBreaksBefore < 2) {
      paragraphStart--;
    }
    var paragraphEnd = index + 1;
    while (paragraphEnd < tokens.length &&
        tokens[paragraphEnd].lineBreaksBefore < 2) {
      paragraphEnd++;
    }

    final paragraphLength = paragraphEnd - paragraphStart;
    final progress = paragraphLength <= 1
        ? 0.0
        : (index - paragraphStart) / paragraphLength;
    final phase = progress < 1 / 3 ? 0 : progress < 2 / 3 ? 1 : 2;
    final wordsPerMinute = pattern.rateForPhase(phase).clamp(60, 240);
    var milliseconds = 60000 / wordsPerMinute;

    // Preserve punctuation and give natural extra time at its end.
    // Ignore closing quotes/brackets so punctuation before them still pauses.
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'[\u0022\u0027\u201d\u2019\u00bb\)\]\}]+$'),
      '',
    );
    if (RegExp(r'[,،]$').hasMatch(word)) {
      milliseconds *= 1.20;
    } else if (RegExp(r'[;:؛]$').hasMatch(word)) {
      milliseconds *= 1.32;
    } else if (RegExp(r'[.!?؟।…]$').hasMatch(word)) {
      milliseconds *= 1.55;
    }

    return Duration(
      milliseconds: milliseconds.round().clamp(120, 2500).toInt(),
    );
  }
}
).hasMatch(word)) {
      milliseconds += 120;
    } else if (RegExp(r'[;:؛]    required List<ScriptToken> tokens,
    required int index,
    required String profileId,
    required double fallbackSpeed,
  }) {
    final pattern = patternFor(profileId);
    if (pattern == null || tokens.isEmpty || index < 0 || index >= tokens.length) {
      final safeSpeed = fallbackSpeed.isFinite
          ? fallbackSpeed.clamp(5.0, 100.0).toDouble()
          : 32.0;
      final milliseconds = (30000 / safeSpeed).round().clamp(300, 6000).toInt();
      return Duration(milliseconds: milliseconds);
    }

    var paragraphStart = index;
    while (paragraphStart > 0 &&
        tokens[paragraphStart].lineBreaksBefore < 2) {
      paragraphStart--;
    }
    var paragraphEnd = index + 1;
    while (paragraphEnd < tokens.length &&
        tokens[paragraphEnd].lineBreaksBefore < 2) {
      paragraphEnd++;
    }

    final paragraphLength = paragraphEnd - paragraphStart;
    final progress = paragraphLength <= 1
        ? 0.0
        : (index - paragraphStart) / paragraphLength;
    final phase = progress < 1 / 3 ? 0 : progress < 2 / 3 ? 1 : 2;
    final wordsPerMinute = pattern.rateForPhase(phase).clamp(60, 240);
    var milliseconds = 60000 / wordsPerMinute;

    // Preserve punctuation and give natural extra time at its end.
    // Ignore closing quotes/brackets so punctuation before them still pauses.
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'[\u0022\u0027\u201d\u2019\u00bb\)\]\}]+$'),
      '',
    );
    if (RegExp(r'[,،]$').hasMatch(word)) {
      milliseconds *= 1.20;
    } else if (RegExp(r'[;:؛]$').hasMatch(word)) {
      milliseconds *= 1.32;
    } else if (RegExp(r'[.!?؟।…]$').hasMatch(word)) {
      milliseconds *= 1.55;
    }

    return Duration(
      milliseconds: milliseconds.round().clamp(120, 2500).toInt(),
    );
  }
}
).hasMatch(word)) {
      milliseconds += 220;
    } else if (RegExp(r'[.!?؟।…]    required List<ScriptToken> tokens,
    required int index,
    required String profileId,
    required double fallbackSpeed,
  }) {
    final pattern = patternFor(profileId);
    if (pattern == null || tokens.isEmpty || index < 0 || index >= tokens.length) {
      final safeSpeed = fallbackSpeed.isFinite
          ? fallbackSpeed.clamp(5.0, 100.0).toDouble()
          : 32.0;
      final milliseconds = (30000 / safeSpeed).round().clamp(300, 6000).toInt();
      return Duration(milliseconds: milliseconds);
    }

    var paragraphStart = index;
    while (paragraphStart > 0 &&
        tokens[paragraphStart].lineBreaksBefore < 2) {
      paragraphStart--;
    }
    var paragraphEnd = index + 1;
    while (paragraphEnd < tokens.length &&
        tokens[paragraphEnd].lineBreaksBefore < 2) {
      paragraphEnd++;
    }

    final paragraphLength = paragraphEnd - paragraphStart;
    final progress = paragraphLength <= 1
        ? 0.0
        : (index - paragraphStart) / paragraphLength;
    final phase = progress < 1 / 3 ? 0 : progress < 2 / 3 ? 1 : 2;
    final wordsPerMinute = pattern.rateForPhase(phase).clamp(60, 240);
    var milliseconds = 60000 / wordsPerMinute;

    // Preserve punctuation and give natural extra time at its end.
    // Ignore closing quotes/brackets so punctuation before them still pauses.
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'[\u0022\u0027\u201d\u2019\u00bb\)\]\}]+$'),
      '',
    );
    if (RegExp(r'[,،]$').hasMatch(word)) {
      milliseconds *= 1.20;
    } else if (RegExp(r'[;:؛]$').hasMatch(word)) {
      milliseconds *= 1.32;
    } else if (RegExp(r'[.!?؟।…]$').hasMatch(word)) {
      milliseconds *= 1.55;
    }

    return Duration(
      milliseconds: milliseconds.round().clamp(120, 2500).toInt(),
    );
  }
}
).hasMatch(word)) {
      milliseconds += 350;
    }
    if (index + 1 < tokens.length &&
        tokens[index + 1].lineBreaksBefore >= 2) {
      milliseconds += 550;
    }
    return Duration(milliseconds: milliseconds);
  }

  static Duration durationForWord({
    required List<ScriptToken> tokens,
    required int index,
    required String profileId,
    required double fallbackSpeed,
  }) {
    final pattern = patternFor(profileId);
    if (pattern == null || tokens.isEmpty || index < 0 || index >= tokens.length) {
      final safeSpeed = fallbackSpeed.isFinite
          ? fallbackSpeed.clamp(5.0, 100.0).toDouble()
          : 32.0;
      final milliseconds = (30000 / safeSpeed).round().clamp(300, 6000).toInt();
      return Duration(milliseconds: milliseconds);
    }

    var paragraphStart = index;
    while (paragraphStart > 0 &&
        tokens[paragraphStart].lineBreaksBefore < 2) {
      paragraphStart--;
    }
    var paragraphEnd = index + 1;
    while (paragraphEnd < tokens.length &&
        tokens[paragraphEnd].lineBreaksBefore < 2) {
      paragraphEnd++;
    }

    final paragraphLength = paragraphEnd - paragraphStart;
    final progress = paragraphLength <= 1
        ? 0.0
        : (index - paragraphStart) / paragraphLength;
    final phase = progress < 1 / 3 ? 0 : progress < 2 / 3 ? 1 : 2;
    final wordsPerMinute = pattern.rateForPhase(phase).clamp(60, 240);
    var milliseconds = 60000 / wordsPerMinute;

    // Preserve punctuation and give natural extra time at its end.
    // Ignore closing quotes/brackets so punctuation before them still pauses.
    final word = tokens[index].rawText.replaceFirst(
      RegExp(r'[\u0022\u0027\u201d\u2019\u00bb\)\]\}]+$'),
      '',
    );
    if (RegExp(r'[,،]$').hasMatch(word)) {
      milliseconds *= 1.20;
    } else if (RegExp(r'[;:؛]$').hasMatch(word)) {
      milliseconds *= 1.32;
    } else if (RegExp(r'[.!?؟।…]$').hasMatch(word)) {
      milliseconds *= 1.55;
    }

    return Duration(
      milliseconds: milliseconds.round().clamp(120, 2500).toInt(),
    );
  }
}
