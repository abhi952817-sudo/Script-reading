package com.voicereader.voice_reader_camera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SpeechLocaleMatchPolicyTest {
    @Test
    fun exactInstalledLocaleIsPreferred() {
        assertEquals(
            "hi-IN",
            SpeechLocaleMatchPolicy.match("hi_IN", listOf("hi-IN", "hi-NP")),
        )
    }

    @Test
    fun regionalVariantOfSameLanguageIsAccepted() {
        assertEquals(
            "en-GB",
            SpeechLocaleMatchPolicy.match("en-IN", listOf("fr-FR", "en-GB")),
        )
    }

    @Test
    fun explicitScriptDoesNotFallBackToDifferentScript() {
        assertEquals(
            "sr-Latn-ME",
            SpeechLocaleMatchPolicy.match(
                "sr-Latn-RS",
                listOf("sr-Cyrl-RS", "sr-Latn-ME"),
            ),
        )
    }

    @Test
    fun invalidRequestedLocaleIsRejected() {
        assertNull(SpeechLocaleMatchPolicy.match("und", listOf("en-US")))
    }
}
