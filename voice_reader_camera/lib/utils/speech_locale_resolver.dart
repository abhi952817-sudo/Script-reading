/// Resolves a selected speech locale using the locale list exposed by the
/// device's speech recognizer. On Android this list describes on-device
/// support and is not a complete list of network-recognition locales.
class SpeechLocaleResolver {
  const SpeechLocaleResolver._();

  static String normalize(String localeId) =>
      localeId.trim().replaceAll('-', '_').toLowerCase();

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
