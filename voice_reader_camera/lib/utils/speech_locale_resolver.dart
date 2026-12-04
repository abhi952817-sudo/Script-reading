/// Resolves a selected speech locale using the locale list exposed by the
/// device's speech recognizer. On Android this list describes on-device
/// support and is not a complete list of network-recognition locales.
class SpeechLocaleResolver {
  const SpeechLocaleResolver._();

  static String normalize(String localeId) =>
      localeId.trim().replaceAll('-', '_').toLowerCase();

  /// Picks a recognizer locale from the script's writing system when Auto is
  /// selected. This is a script heuristic, not semantic language detection.
  static String detectLocaleId(String text) {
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
        locale = 'ur_IN';
      } else if ((rune >= 0x0041 && rune <= 0x024F) ||
          (rune >= 0x1E00 && rune <= 0x1EFF)) {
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
      if (locale != null) counts.update(locale, (value) => value + 1,
          ifAbsent: () => 1);
    }
    if (counts.isEmpty) return 'hi_IN';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static String preferredLocaleForText({
    required String selectedLocaleId,
    required String scriptText,
  }) {
    return selectedLocaleId == 'auto'
        ? detectLocaleId(scriptText)
        : selectedLocaleId;
  }

  static String languageLabel(String localeId) => switch (localeId) {
        'hi_IN' => 'Hindi',
        'en_IN' || 'en_US' || 'en_GB' => 'English',
        'bn_IN' => 'Bengali',
        'pa_IN' => 'Punjabi',
        'gu_IN' => 'Gujarati',
        'or_IN' => 'Odia',
        'ta_IN' => 'Tamil',
        'te_IN' => 'Telugu',
        'kn_IN' => 'Kannada',
        'ml_IN' => 'Malayalam',
        'ur_IN' => 'Urdu',
        'ja_JP' => 'Japanese',
        'zh_CN' => 'Chinese',
        'ko_KR' => 'Korean',
        'th_TH' => 'Thai',
        _ => localeId,
      };

  static String? resolve({
    required String preferredLocaleId,
    required List<String> availableLocaleIds,
    String? systemLocaleId,
    bool allowUnlistedPreferredLocale = false,
  }) {
    final preferredValue = preferredLocaleId.trim();
    if (preferredValue.isEmpty) return null;

    final available = availableLocaleIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    // The platform API only reports on-device locales on Android. When the
    // user explicitly allows network recognition, keep their requested locale
    // even if it is not in that incomplete list.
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

    // A same-language regional variant is safe; silently changing languages
    // is not. Preserve provider ordering when no system-locale preference exists.
    return sameLanguage.first;
  }
}
