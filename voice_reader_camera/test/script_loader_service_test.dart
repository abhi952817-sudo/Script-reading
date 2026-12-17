import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/script_token.dart';
import 'package:voice_reader_camera/services/script_loader_service.dart';

void main() {
  group('ScriptLoaderService.parseFromString', () {
    final loader = ScriptLoaderService();

    test('preserves explicit single-line and blank-paragraph breaks by default', () {
      final tokens = loader.parseFromString(
        '  First paragraph\ncontinues here\n\nSecond paragraph  ',
      );

      expect(tokens.map((token) => token.rawText).toList(), [
        'First',
        'paragraph',
        'continues',
        'here',
        'Second',
        'paragraph',
      ]);
      expect(tokens.map((token) => token.index).toList(), [0, 1, 2, 3, 4, 5]);
      expect(tokens.map((token) => token.lineBreaksBefore).toList(), [
        0,
        0,
        1,
        0,
        2,
        0,
      ]);
    });

    test('normalizes Windows CRLF and preserves blank paragraphs', () {
      final tokens = loader.parseFromString('one\r\ntwo\r\n\r\nthree');

      expect(tokens.map((token) => token.rawText).toList(), [
        'one',
        'two',
        'three',
      ]);
      expect(tokens.map((token) => token.lineBreaksBefore).toList(), [0, 1, 2]);
    });

    test('does not turn spaces or tabs into line breaks', () {
      final tokens = loader.parseFromString('one   two\tthree\tfour');

      expect(tokens.map((token) => token.rawText).toList(), [
        'one',
        'two',
        'three',
        'four',
      ]);
      expect(tokens.every((token) => token.lineBreaksBefore == 0), isTrue);
    });

    test('ignores leading whitespace and returns no tokens for blank scripts', () {
      expect(loader.parseFromString('\n\n  ').isEmpty, isTrue);
      final tokens = loader.parseFromString('\n\n  first');
      expect(tokens.single.rawText, 'first');
      expect(tokens.single.lineBreaksBefore, 0);
    });


    test('reflows hard-wrapped lines only when fixed highlight mode requests it', () {
      final formatted = ScriptLoaderService.normalizeForDisplay(
        '  पहला,   वाक्य\nदूसरी पंक्ति.\n\n  दूसरा   पैराग्राफ,\nतीसरी पंक्ति!  ',
        reflowHardWrappedLines: true,
      );

      expect(
        formatted,
        'पहला, वाक्य दूसरी पंक्ति.\n\nदूसरा पैराग्राफ, तीसरी पंक्ति!',
      );
      expect(formatted.contains(','), isTrue);
      final tokens = loader.parseFromString(formatted);
      expect(tokens.map((token) => token.rawText).first, 'पहला,');
      expect(tokens.firstWhere((token) => token.rawText == 'दूसरा').lineBreaksBefore, 2);
    });

    test('keeps default line metadata for existing ScriptToken callers', () {
      const token = ScriptToken(index: 0, rawText: 'hello', normalized: 'hello');
      expect(token.lineBreaksBefore, 0);
    });
  });

  group('ScriptLoaderService.pickWithMutationGuard', () {
    test('rejects a selected file when recording starts while picker is open', () async {
      final picker = Completer<String?>();
      var mutationBlocked = false;
      var rejectionReported = false;

      final pending = ScriptLoaderService.pickWithMutationGuard<String>(
        pick: () => picker.future,
        isMutationBlocked: () => mutationBlocked,
        onMutationBlocked: () => rejectionReported = true,
      );

      mutationBlocked = true;
      picker.complete('/private/scripts/next.txt');

      expect(await pending, isNull);
      expect(rejectionReported, isTrue);
    });

    test('returns the selected file when the session stays idle', () async {
      var rejectionReported = false;

      final result = await ScriptLoaderService.pickWithMutationGuard<String>(
        pick: () async => '/private/scripts/next.txt',
        isMutationBlocked: () => false,
        onMutationBlocked: () => rejectionReported = true,
      );

      expect(result, '/private/scripts/next.txt');
      expect(rejectionReported, isFalse);
    });

    test('does not run the mutation guard after the picker is cancelled', () async {
      var guardChecked = false;
      var rejectionReported = false;

      final result = await ScriptLoaderService.pickWithMutationGuard<String>(
        pick: () async => null,
        isMutationBlocked: () {
          guardChecked = true;
          return true;
        },
        onMutationBlocked: () => rejectionReported = true,
      );

      expect(result, isNull);
      expect(guardChecked, isFalse);
      expect(rejectionReported, isFalse);
    });
  });

}
