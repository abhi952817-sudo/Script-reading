package com.voicereader.voice_reader_camera

/**
 * Pure policy for explaining a Strict Live on-device recognizer failure.
 *
 * Android memory APIs are queried by LiveMatchedAudioEngine; this helper only
 * classifies the resulting snapshot so its user-facing policy can be JVM-tested.
 */
internal object StrictLiveSpeechErrorPolicy {
    fun describeFailure(
        errorCode: Int,
        clientError: Boolean,
        currentLowMemory: Boolean,
        lowRamDevice: Boolean,
    ): String {
        if (currentLowMemory) {
            return "Android reports critically low available memory while the on-device recognizer returned error code " +
                errorCode +
                ". Strict Live matching stopped safely. Close other apps and retry. If this repeats, this phone may not have enough available memory for Strict Live. Normal Video or Simple Reading remains available; no network fallback was used."
        }
        if (clientError && lowRamDevice) {
            return "The on-device recognizer stopped unexpectedly on a phone classified as low-RAM (error code " +
                errorCode +
                "). Available memory may be insufficient for Strict Live. Close other apps and retry. If this repeats, Strict Live may not run reliably on this phone. Normal Video or Simple Reading remains available; no network fallback was used."
        }
        return "The on-device recognizer returned error code " +
            errorCode +
            ". Strict Live matching stopped safely; no network fallback was used. Normal Video or Simple Reading remains available."
    }
}
