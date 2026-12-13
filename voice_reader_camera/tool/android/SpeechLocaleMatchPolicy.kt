package com.voicereader.voice_reader_camera

import java.util.Locale

/** Matches offline recognizer locales without crossing an explicitly requested script. */
internal object SpeechLocaleMatchPolicy {
    fun match(requestedLocale: String, availableLocales: List<String>): String? {
        val requested = parse(requestedLocale) ?: return null
        val exact = availableLocales.firstOrNull { candidate ->
            parse(candidate)?.toLanguageTag() == requested.toLanguageTag()
        }
        if (exact != null) return exact

        return availableLocales.firstOrNull { rawCandidate ->
            val candidate = parse(rawCandidate) ?: return@firstOrNull false
            candidate.language.equals(requested.language, ignoreCase = true) &&
                (requested.script.isEmpty() ||
                    candidate.script.equals(requested.script, ignoreCase = true))
        }
    }

    private fun parse(value: String): Locale? {
        val locale = Locale.forLanguageTag(value.trim().replace('_', '-'))
        return locale.takeIf {
            it.language.isNotBlank() && !it.language.equals("und", ignoreCase = true)
        }
    }
}
