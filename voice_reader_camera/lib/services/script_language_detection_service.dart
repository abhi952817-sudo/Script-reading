import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';

import '../utils/speech_locale_resolver.dart';

/// Small adapter so language detection can be tested without native plugins.
abstract interface class LanguageIdentificationClient {
  Future<String> identifyLanguage(String text);
  Future<void> close();
}

typedef LanguageIdentificationClientFactory =
    LanguageIdentificationClient Function();

/// Detects one dominant language for the loaded script on the device.
///
/// This is deliberately a per-script decision, not per-paragraph language
/// switching. Mixed-language text may resolve to its dominant language or to
/// null when confidence is insufficient; callers must never guess or silently
/// change languages during a reading session.
///
/// The ML Kit model is created lazily and reused for this controller's
/// lifetime. Calls are serialized, and newer script requests supersede older
/// queued requests so rapid edits do not load several models concurrently.
class ScriptLanguageDetectionService {
  ScriptLanguageDetectionService({
    LanguageIdentificationClientFactory? clientFactory,
    this.confidenceThreshold = 0.65,
  }) : _clientFactory = clientFactory;

  static const int maxSampleCharacters = 2400;
  static const int sampleWindowCharacters = 800;
  static const int minimumLetterCount = 4;

  static final RegExp _letterRegex = RegExp(r'\p{L}', unicode: true);
  // URLs contain alphabetic characters but are not reliable language evidence.
  // Remove explicit and bare-domain links before selecting script samples.
  static final RegExp _urlPattern = RegExp(
    r'(?:https?://|www\.)[^\s<>()]+|(?:[a-z0-9-]+\.)+[a-z]{2,}(?:/[^\s<>()]*)?',
    caseSensitive: false,
  );

  final LanguageIdentificationClientFactory? _clientFactory;
  final double confidenceThreshold;

  LanguageIdentificationClient? _client;
  Future<void> _operationQueue = Future<void>.value();
  String? _cachedSample;
  String? _cachedLocaleId;
  int _requestGeneration = 0;
  bool _disposed = false;

  /// Returns a preferred BCP-47-style locale (for example, hi_IN or en_IN).
  /// Null means the language could not be identified with enough confidence.
  Future<String?> detectLocaleId(String scriptText) {
    if (_disposed) return Future<String?>.value(null);

    // Every load supersedes older work, including a short/empty new script.
    final requestGeneration = ++_requestGeneration;
    final sample = createIdentificationSample(scriptText);
    if (sample == null) {
      _cachedSample = null;
      _cachedLocaleId = null;
      return Future<String?>.value(null);
    }
    if (_cachedSample == sample) {
      return Future<String?>.value(_cachedLocaleId);
    }


    final completer = Completer<String?>();

    _operationQueue = _operationQueue.then((_) async {
      if (_disposed || requestGeneration != _requestGeneration) {
        completer.complete(null);
        return;
      }

      try {
        _client ??= _createClient();
        final languageCode = await _client!.identifyLanguage(sample);
        if (_disposed || requestGeneration != _requestGeneration) {
          completer.complete(null);
          return;
        }

        final localeId =
            SpeechLocaleResolver.localeIdForLanguageTag(languageCode);
        _cachedSample = sample;
        _cachedLocaleId = localeId;
        completer.complete(localeId);
      } catch (_) {
        // Do not log script text or silently guess a different language.
        completer.complete(null);
      }
    });

    return completer.future;
  }

  LanguageIdentificationClient _createClient() {
    final factory = _clientFactory;
    if (factory != null) return factory();

    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError(
        'On-device language identification is available on Android and iOS.',
      );
    }

    return _MlKitLanguageIdentificationClient(
      LanguageIdentifier(confidenceThreshold: confidenceThreshold),
    );
  }

  /// Selects bounded text from the beginning, middle and end of a long script.
  /// This avoids feeding a huge document to the language model while still
  /// sampling more than just its opening sentence.
  static String? createIdentificationSample(String text) {
    final languageText = text.replaceAll(_urlPattern, ' ');
    final runes = languageText.trim().runes.toList(growable: false);
    if (runes.isEmpty) return null;

    late final String sample;
    if (runes.length <= maxSampleCharacters) {
      sample = String.fromCharCodes(runes);
    } else {
      final first = String.fromCharCodes(
        runes.take(sampleWindowCharacters),
      );
      final middleStart = ((runes.length - sampleWindowCharacters) / 2).floor();
      final middle = String.fromCharCodes(
        runes.skip(middleStart).take(sampleWindowCharacters),
      );
      final last = String.fromCharCodes(
        runes.skip(runes.length - sampleWindowCharacters),
      );
      sample = '$first\n$middle\n$last';
    }

    final letterCount = _letterRegex.allMatches(sample).length;
    if (letterCount < minimumLetterCount) return null;
    return sample;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _requestGeneration++;
    await _operationQueue;
    final client = _client;
    _client = null;
    if (client != null) {
      try {
        await client.close();
      } catch (_) {
        // Native cleanup must not prevent the reader controller from closing.
      }
    }
  }
}

class _MlKitLanguageIdentificationClient
    implements LanguageIdentificationClient {
  _MlKitLanguageIdentificationClient(this._identifier);

  final LanguageIdentifier _identifier;

  @override
  Future<String> identifyLanguage(String text) =>
      _identifier.identifyLanguage(text);

  @override
  Future<void> close() => _identifier.close();
}
