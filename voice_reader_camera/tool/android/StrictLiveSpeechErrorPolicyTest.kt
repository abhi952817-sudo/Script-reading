package com.voicereader.voice_reader_camera

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StrictLiveSpeechErrorPolicyTest {
    @Test
    fun currentLowMemoryIsReportedEvenWhenDeviceIsNotClassifiedLowRam() {
        val message = StrictLiveSpeechErrorPolicy.describeFailure(
            errorCode = 5,
            clientError = true,
            currentLowMemory = true,
            lowRamDevice = false,
        )

        assertTrue(message.contains("critically low available memory"))
        assertTrue(message.contains("may not have enough available memory"))
        assertTrue(message.contains("no network fallback was used"))
    }

    @Test
    fun lowRamClientErrorWarnsWithoutPermanentlyBlockingThePhone() {
        val message = StrictLiveSpeechErrorPolicy.describeFailure(
            errorCode = 5,
            clientError = true,
            currentLowMemory = false,
            lowRamDevice = true,
        )

        assertTrue(message.contains("classified as low-RAM"))
        assertTrue(message.contains("may not run reliably"))
        assertTrue(message.contains("Normal Video or Simple Reading remains available"))
        assertTrue(message.contains("no network fallback was used"))
        assertFalse(message.contains("permanently unsupported"))
    }

    @Test
    fun lowRamClassificationAloneDoesNotTurnEveryProviderErrorIntoMemoryFailure() {
        val message = StrictLiveSpeechErrorPolicy.describeFailure(
            errorCode = 8,
            clientError = false,
            currentLowMemory = false,
            lowRamDevice = true,
        )

        assertTrue(message.contains("returned error code 8"))
        assertFalse(message.contains("classified as low-RAM"))
        assertTrue(message.contains("no network fallback was used"))
    }

    @Test
    fun ordinaryPhoneClientErrorDoesNotClaimThePhoneIsLowRam() {
        val message = StrictLiveSpeechErrorPolicy.describeFailure(
            errorCode = 5,
            clientError = true,
            currentLowMemory = false,
            lowRamDevice = false,
        )

        assertTrue(message.contains("returned error code 5"))
        assertFalse(message.contains("classified as low-RAM"))
        assertTrue(message.contains("Normal Video or Simple Reading remains available"))
    }
}
