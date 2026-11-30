/// Resolves a user-selected speech locale against locales actually exposed
/// by the device's active speech-recognition provider.
class SpeechLocaleResolver {
  const SpeechLocaleResolver._();

  static String normalize(String localeId) =>
      localeId.trim().replaceAll('-', '_').toLowerCase();

  static String? resolve({
    required String preferredLocaleId,
    required List<String> availableLocaleIds,
    String? systemLocaleId,
  }) {
    final available = availableLocaleIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (available.isEmpty) return null;

    final preferred = normalize(preferredLocaleId);
    for (final locale in available) {
      if (normalize(locale) == preferred) return locale;
    }

    final language = preferred.split('_').first;
    final sameLanguage = available
        .where((locale) => normalize(locale).split('_').first == language)
        .toList(growable: false);
    if (sameLanguage.isEmpty) return null;

    if (systemLocaleId != null &&
        normalize(systemLocaleId).split('_').first == language) {
      final system = normalize(systemLocaleId);
      for (final locale in sameLanguage) {
        if (normalize(locale) == system) return locale;
      }
    }

    // A same-language regional variant is safe; switching languages silently
    // is not. Prefer the Indian locale when it is available for Indian users.
    for (final locale in sameLanguage) {
      if (normalize(locale).endsWith('_in')) return locale;
    }
    return sameLanguage.first;
  }
}
