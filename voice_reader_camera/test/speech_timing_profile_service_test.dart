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

  test('manual speed still scales analyzed timing profiles outside Simple Reading', () {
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

  test('shared WPM gives 429ms per word at 140 WPM', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'one', normalized: 'one'),
      const ScriptToken(index: 1, rawText: 'two', normalized: 'two'),
      const ScriptToken(index: 2, rawText: 'three', normalized: 'three'),
    ];
    final durations = List.generate(
      tokens.length,
      (index) => SpeechTimingProfileService.durationForWpm(
        tokens: tokens, index: index, wordsPerMinute: 140,
      ),
    );
    expect(durations.map((value) => value.inMilliseconds), everyElement(429));
    expect(durations.fold<int>(0, (sum, value) => sum + value.inMilliseconds), 1287);
  });

  test('Phrase groups dwell for three words and stop at sentence boundaries', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'one', normalized: 'one'),
      const ScriptToken(index: 1, rawText: 'two', normalized: 'two'),
      const ScriptToken(index: 2, rawText: 'three', normalized: 'three'),
      const ScriptToken(index: 3, rawText: 'four.', normalized: 'four'),
      const ScriptToken(index: 4, rawText: 'five', normalized: 'five'),
      const ScriptToken(index: 5, rawText: 'six', normalized: 'six'),
      const ScriptToken(index: 6, rawText: 'new', normalized: 'new', lineBreaksBefore: 1),
    ];

    expect(
      SpeechTimingProfileService.phraseWordCount(tokens: tokens, index: 0),
      3,
    );
    expect(
      SpeechTimingProfileService.durationForWpmGroup(
        tokens: tokens, index: 0, wordsPerMinute: 140,
      ).inMilliseconds,
      1287,
    );
    expect(
      SpeechTimingProfileService.phraseWordCount(tokens: tokens, index: 3),
      1,
    );
    expect(
      SpeechTimingProfileService.phraseWordCount(tokens: tokens, index: 4),
      2,
    );
    expect(
      SpeechTimingProfileService.phraseWordCount(tokens: tokens, index: 5),
      1,
    );
  });

  test('shared WPM adds English and Hindi punctuation and paragraph pauses', () {
    final tokens = <ScriptToken>[
      const ScriptToken(index: 0, rawText: 'comma,', normalized: 'comma'),
      const ScriptToken(index: 1, rawText: 'semicolon;', normalized: 'semicolon'),
      const ScriptToken(index: 2, rawText: 'Hindi।', normalized: 'Hindi'),
      const ScriptToken(index: 3, rawText: 'question?', normalized: 'question'),
      const ScriptToken(index: 4, rawText: 'paragraph', normalized: 'paragraph'),
      const ScriptToken(index: 5, rawText: 'next', normalized: 'next', lineBreaksBefore: 2),
    ];
    final values = List.generate(
      tokens.length,
      (index) => SpeechTimingProfileService.durationForWpm(
        tokens: tokens, index: index, wordsPerMinute: 140,
      ).inMilliseconds,
    );
    expect(values[0], 549);
    expect(values[1], 649);
    expect(values[2], 779);
    expect(values[3], 779);
    expect(values[4], 979);
    expect(tokens[2].rawText, 'Hindi।');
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
