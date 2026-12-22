/// Maps a language identifier from on-device text language detection to a
/// locale request for the platform speech recognizer.
///
/// Language identification returns a language tag, not a guarantee that the
/// device has a speech model for that language. [resolve] separately checks
/// the recognizer's advertised locales and never substitutes another language.
class SpeechLocaleResolver {
  const SpeechLocaleResolver._();

  static const Map<String, String> _defaultRegions = {
    'ar': 'SA',
    'bn': 'IN',
    'de': 'DE',
    'en': 'IN',
    'es': 'ES',
    'fa': 'IR',
    'fr': 'FR',
    'gu': 'IN',
    'hi': 'IN',
    'it': 'IT',
    'ja': 'JP',
    'kn': 'IN',
    'ko': 'KR',
    'ml': 'IN',
    'mr': 'IN',
    'ms': 'MY',
    'ne': 'NP',
    'nl': 'NL',
    'or': 'IN',
    'pa': 'IN',
    'pt': 'BR',
    'ru': 'RU',
    'ta': 'IN',
    'te': 'IN',
    'th': 'TH',
    'tr': 'TR',
    'ur': 'PK',
    'vi': 'VN',
    'zh': 'CN',
  };

  static const Map<String, String> _languageNames = {
    'ar': 'Arabic',
    'bn': 'Bengali',
    'de': 'German',
    'en': 'English',
    'es': 'Spanish',
    'fa': 'Persian',
    'fr': 'French',
    'gu': 'Gujarati',
    'hi': 'Hindi',
    'it': 'Italian',
    'ja': 'Japanese',
    'kn': 'Kannada',
    'ko': 'Korean',
    'ml': 'Malayalam',
    'mr': 'Marathi',
    'ms': 'Malay',
    'ne': 'Nepali',
    'nl': 'Dutch',
    'or': 'Odia',
    'pa': 'Punjabi',
    'pt': 'Portuguese',
    'ru': 'Russian',
    'ta': 'Tamil',
    'te': 'Telugu',
    'th': 'Thai',
    'tr': 'Turkish',
    'ur': 'Urdu',
    'vi': 'Vietnamese',
    'zh': 'Chinese',
  };

  static String normalize(String localeId) =>
      localeId.trim().replaceAll('-', '_').toLowerCase();

  /// Auto/undetermined sentinels are not valid recognizer locales.
  static bool isResolvedLocaleId(String localeId) {
    final value = normalize(localeId);
    return value.isNotEmpty && !{'auto', 'und', 'mul', 'zxx'}.contains(value);
  }

  /// Convert an ML Kit language tag into a speech-recognizer locale.
  ///
  /// 'und' means the text model could not identify a language. It must never
  /// become an arbitrary default such as Hindi or the device system language.
  static String? localeIdForLanguageTag(String languageTag) {
    final value = languageTag.trim().replaceAll('_', '-');
    if (value.isEmpty || value.toLowerCase() == 'und') return null;

    final parts = value.split('-').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final language = parts.first.toLowerCase();
    if (language == 'und' || language == 'mul' || language == 'zxx') {
      return null;
    }

    String? region;
    for (final part in parts.skip(1)) {
      if (part.length == 2 && RegExp(r'^[a-zA-Z]{2}$').hasMatch(part)) {
        region = part.toUpperCase();
        break;
      }
    }
    region ??= _defaultRegions[language];

    return region == null ? language : '${language}_$region';
  }

  /// Legacy script-only heuristic. Production Auto mode uses ML Kit text
  /// language identification instead, because writing-system counts cannot
  /// distinguish Latin-script languages such as Romanized Hindi and English.
  static String? detectLocaleId(String text) {
    final counts = <String, int>{};
    for (final rune in text.runes) {
      String? locale;
      if ((rune >= 0x0900 && rune <= 0x097F) ||
          (rune >= 0xA8E0 && rune <= 0xA8FF)) {
        locale = 'hi_IN';
      } else if (rune >= 0x0980 && rune <= 0x09FF) {
        locale = 'bn_IN';
      } else if (rune >= 0x0A00 && rune <= 0x0A7F) {
        locale = 'pa_IN';
      } else if (rune >= 0x0A80 && rune <= 0x0AFF) {
        locale = 'gu_IN';
      } else if (rune >= 0x0B00 && rune <= 0x0B7F) {
        locale = 'or_IN';
      } else if (rune >= 0x0B80 && rune <= 0x0BFF) {
        locale = 'ta_IN';
      } else if (rune >= 0x0C00 && rune <= 0x0C7F) {
        locale = 'te_IN';
      } else if (rune >= 0x0C80 && rune <= 0x0CFF) {
        locale = 'kn_IN';
      } else if (rune >= 0x0D00 && rune <= 0x0D7F) {
        locale = 'ml_IN';
      } else if (rune >= 0x0600 && rune <= 0x06FF) {
        locale = 'ur_PK';
      } else if ((rune >= 0x0041 && rune <= 0x024F) ||
          (rune >= 0x1E00 && rune <= 0x1EFF)) {
        // Legacy Latin-script fallback only. Production Auto mode uses ML Kit,
        // which can distinguish Romanized Hindi from English.
        locale = 'en_IN';
      } else if (rune >= 0x3040 && rune <= 0x30FF) {
        locale = 'ja_JP';
      } else if (rune >= 0x4E00 && rune <= 0x9FFF) {
        locale = 'zh_CN';
      } else if (rune >= 0xAC00 && rune <= 0xD7AF) {
        locale = 'ko_KR';
      } else if (rune >= 0x0E00 && rune <= 0x0E7F) {
        locale = 'th_TH';
      }
      if (locale != null) {
        counts.update(locale, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static String? preferredLocaleForText({
    required String selectedLocaleId,
    required String scriptText,
  }) {
    return selectedLocaleId == 'auto' ? detectLocaleId(scriptText) : selectedLocaleId;
  }

  static String languageLabel(String localeId) {
    final language = normalize(localeId).split('_').first;
    return _languageNames[language] ?? language.toUpperCase();
  }

  static String? resolve({
    required String preferredLocaleId,
    required List<String> availableLocaleIds,
    String? systemLocaleId,
    bool allowUnlistedPreferredLocale = false,
  }) {
    final preferredValue = preferredLocaleId.trim();
    if (!isResolvedLocaleId(preferredValue)) return null;

    final available = availableLocaleIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    // Android's on-device locale list can be incomplete for network-enabled
    // services. Only explicit network opt-in may bypass that list.
    if (available.isEmpty) {
      return allowUnlistedPreferredLocale ? preferredValue : null;
    }

    final preferred = normalize(preferredValue);
    for (final locale in available) {
      if (normalize(locale) == preferred) return locale;
    }

    final language = preferred.split('_').first;
    final sameLanguage = available
        .where((locale) => normalize(locale).split('_').first == language)
        .toList(growable: false);
    if (sameLanguage.isEmpty) {
      return allowUnlistedPreferredLocale ? preferredValue : null;
    }

    if (systemLocaleId != null &&
        normalize(systemLocaleId).split('_').first == language) {
      final system = normalize(systemLocaleId);
      for (final locale in sameLanguage) {
        if (normalize(locale) == system) return locale;
      }
    }

    // A regional variant of the same language is acceptable; changing the
    // language itself is not. Preserve provider order otherwise.
    return sameLanguage.first;
  }
}
