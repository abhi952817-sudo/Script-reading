import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/script_language_detection_service.dart';

class FakeLanguageIdentificationClient
    implements LanguageIdentificationClient {
  FakeLanguageIdentificationClient(this.result, {this.onIdentify});

  final String result;
  final Future<String> Function(String text)? onIdentify;
  int calls = 0;
  bool closed = false;
  String? lastText;

  @override
  Future<String> identifyLanguage(String text) async {
    calls++;
    lastText = text;
    final callback = onIdentify;
    return callback == null ? result : callback(text);
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

void main() {
  group('ScriptLanguageDetectionService', () {
    test('maps Romanized Hindi text identification to Hindi speech locale', () async {
      final client = FakeLanguageIdentificationClient('hi');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(
        await service.detectLocaleId(
          'namaste dosto aaj hum ek naya vishay samjhenge',
        ),
        'hi_IN',
      );
      expect(client.calls, 1);
      await service.dispose();
      expect(client.closed, isTrue);
    });

    test('maps a language other than Hindi or English', () async {
      final client = FakeLanguageIdentificationClient('fr');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(
        await service.detectLocaleId(
          'bonjour tout le monde nous parlons français aujourd’hui',
        ),
        'fr_FR',
      );
      await service.dispose();
    });

    test('does not guess a locale when ML Kit returns undetermined', () async {
      final client = FakeLanguageIdentificationClient('und');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(await service.detectLocaleId('abcdefghijklmno'), isNull);
      await service.dispose();
    });

    test('does not guess a single language for an ambiguous mixed-language script', () async {
      final client = FakeLanguageIdentificationClient('und');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(
        await service.detectLocaleId(
          'नमस्ते friends आज हम voice recognition के बारे में बात करेंगे',
        ),
        isNull,
      );
      expect(client.calls, 1);
      await service.dispose();
    });

    test('does not call the model for empty, numeric or too-short text', () async {
      final client = FakeLanguageIdentificationClient('en');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(await service.detectLocaleId('  \n  '), isNull);
      expect(await service.detectLocaleId('123456789'), isNull);
      expect(await service.detectLocaleId('abc'), isNull);
      expect(client.calls, 0);
      await service.dispose();
    });

    test('does not identify a language from punctuation-only or URL-only text', () async {
      final client = FakeLanguageIdentificationClient('en');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(
        ScriptLanguageDetectionService.createIdentificationSample(
          r'!@#$%^&*()_+-=[]{};:",.<>?/\\|~',
        ),
        isNull,
      );
      expect(
        ScriptLanguageDetectionService.createIdentificationSample(
          'https://example.com/voice/reader?language=Hindi '
          'www.example.org/speech/model example.net/articles/guide',
        ),
        isNull,
      );
      expect(
        await service.detectLocaleId(
          'https://example.com/voice/reader?language=Hindi '
          'www.example.org/speech/model example.net/articles/guide',
        ),
        isNull,
      );
      expect(client.calls, 0);
      await service.dispose();
    });

    test('keeps natural-language text but excludes embedded URLs from the sample', () async {
      const script =
          'Please read the instructions at https://example.com/voice-reader '
          'before starting your presentation and speak at a natural pace.';
      final client = FakeLanguageIdentificationClient('en');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(await service.detectLocaleId(script), 'en_IN');
      expect(client.calls, 1);
      expect(client.lastText, contains('Please read the instructions'));
      expect(client.lastText, contains('speak at a natural pace'));
      expect(client.lastText, isNot(contains('https://')));
      expect(client.lastText, isNot(contains('example.com')));
      await service.dispose();
    });

    test('keeps quoted foreign phrases inside one script-level decision and fails closed on ambiguity', () async {
      const script =
          'This English script briefly quotes "bonjour tout le monde" as an '
          'example, then continues with the explanation in English.';
      final client = FakeLanguageIdentificationClient('und');
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      expect(await service.detectLocaleId(script), isNull);
      expect(client.calls, 1);
      expect(client.lastText, script);
      await service.dispose();
    });

    test('samples distinct language sections from the beginning, middle and end within bounds', () {
      final beginning = List<String>.filled(100, 'EnglishStart ').join();
      final middle = List<String>.filled(100, 'हिन्दी मध्य ').join();
      final ending = List<String>.filled(100, 'FrenchFinish ').join();
      final text = beginning + middle + ending;
      final sample =
          ScriptLanguageDetectionService.createIdentificationSample(text);

      expect(sample, isNotNull);
      expect(
        sample!.runes.length,
        lessThanOrEqualTo(
          ScriptLanguageDetectionService.maxSampleCharacters + 2,
        ),
      );
      final windows = sample.split('\\n');
      expect(windows, hasLength(3));
      expect(windows[0], contains('EnglishStart'));
      expect(windows[1], contains('हिन्दी मध्य'));
      expect(windows[2], contains('FrenchFinish'));
      expect(windows.every((part) => part.runes.length == 800), isTrue);
    });

    test('a newer detection request supersedes an older in-flight request', () async {
      final first = Completer<String>();
      final client = FakeLanguageIdentificationClient(
        'unused',
        onIdentify: (text) {
          if (text.startsWith('first')) return first.future;
          return Future<String>.value('fr');
        },
      );
      final service = ScriptLanguageDetectionService(
        clientFactory: () => client,
      );

      final oldRequest = service.detectLocaleId(
        'first document with enough words for language detection',
      );
      await Future<void>.delayed(Duration.zero);
      final newRequest = service.detectLocaleId(
        'bonjour tout le monde nous parlons français aujourd’hui',
      );
      first.complete('hi');

      expect(await oldRequest, isNull);
      expect(await newRequest, 'fr_FR');
      expect(client.calls, 2);
      await service.dispose();
    });
  });
}
