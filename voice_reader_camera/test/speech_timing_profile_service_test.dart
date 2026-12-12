import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/services/speech_timing_profile_service.dart';

void main() {
  test('exposes the five analyzed reference cadence patterns', () {
    expect(SpeechTimingProfileService.patterns, hasLength(5));
    expect(
      SpeechTimingProfileService.patternFor('fnjan_phase_2')!.startWpm,
      150,
    );
    expect(
      SpeechTimingProfileService.patternFor('fnjan_phase_2')!.endWpm,
      106,
    );
  });

  test('uses start, middle and end cadence for the current paragraph', () {
    final tokens = List<ScriptToken>.generate(
      9,
      (index) => ScriptToken(
        index: index,
        rawText: 'word$index',
        normalized: 'word$index',
        lineBreaksBefore: index == 0 ? 0 : 0,
      ),
    );

    final start = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 0,
      profileId: 'fnjan_phase_2',
      fallbackSpeed: 32,
    );
    final middle = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 4,
      profileId: 'fnjan_phase_2',
      fallbackSpeed: 32,
    );
    final end = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 8,
      profileId: 'fnjan_phase_2',
      fallbackSpeed: 32,
    );

    expect(start.inMilliseconds, lessThan(middle.inMilliseconds));
    expect(middle.inMilliseconds, lessThan(end.inMilliseconds));
  });

  test('manual speed control scales analyzed timing profiles', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'hello', normalized: 'hello'),
    ];
    final slower = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 0,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 24,
    );
    final neutral = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 0,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 32,
    );
    final faster = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 0,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 40,
    );

    expect(slower, greaterThan(neutral));
    expect(faster, lessThan(neutral));
  });

  test('separates phases at blank paragraph boundaries', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'opening', normalized: 'opening'),
      const ScriptToken(index: 1, rawText: 'middle', normalized: 'middle'),
      const ScriptToken(
        index: 2,
        rawText: 'new',
        normalized: 'new',
        lineBreaksBefore: 2,
      ),
      const ScriptToken(index: 3, rawText: 'paragraph', normalized: 'paragraph'),
    ];

    final duration = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 2,
      profileId: 'fnjan_phase_2',
      fallbackSpeed: 32,
    );

    expect(duration.inMilliseconds, lessThan(600));
  });

  test('adds punctuation pauses without removing punctuation', () {
    final words = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'hello', normalized: 'hello'),
      const ScriptToken(index: 1, rawText: 'hello,', normalized: 'hello'),
      const ScriptToken(index: 2, rawText: 'hello.', normalized: 'hello'),
    ];
    final times = words.map((word) =>
      SpeechTimingProfileService.durationForWord(
        tokens: words,
        index: word.index,
        profileId: 'fnjan_phase_3',
        fallbackSpeed: 32,
      ).inMilliseconds,
    ).toList();

    expect(times[1], greaterThan(times[0]));
    expect(times[2], greaterThan(times[1]));
    expect(words[1].rawText, 'hello,');
  });

  test('punctuation pauses are detected before closing quotation marks', () {
    final words = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'hello', normalized: 'hello'),
      const ScriptToken(index: 1, rawText: 'hello,', normalized: 'hello'),
      const ScriptToken(index: 2, rawText: 'hello.”', normalized: 'hello'),
    ];
    final plain = SpeechTimingProfileService.durationForWord(
      tokens: words,
      index: 0,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 32,
    );
    final comma = SpeechTimingProfileService.durationForWord(
      tokens: words,
      index: 1,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 32,
    );
    final sentenceEnd = SpeechTimingProfileService.durationForWord(
      tokens: words,
      index: 2,
      profileId: 'fnjan_phase_3',
      fallbackSpeed: 32,
    );

    expect(comma, greaterThan(plain));
    expect(sentenceEnd, greaterThan(comma));
  });

  test('falls back to legacy speed when no reference profile is selected', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'word', normalized: 'word'),
    ];
    final duration = SpeechTimingProfileService.durationForWord(
      tokens: tokens,
      index: 0,
      profileId: SpeechTimingProfileService.none,
      fallbackSpeed: 30,
    );

    expect(duration.inMilliseconds, 1000);
  });
}
