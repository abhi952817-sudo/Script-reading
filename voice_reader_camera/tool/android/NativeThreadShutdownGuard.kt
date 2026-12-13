package com.voicereader.voice_reader_camera

/**
 * Bounded thread shutdown for native media pipelines.
 *
 * A timed join is not proof that a thread stopped. Callers must not release
 * codecs, muxers, recorders, or surfaces still owned by a live worker.
 */
internal object NativeThreadShutdownGuard {
    fun joinUntilStopped(
        thread: Thread?,
        timeoutMs: Long,
        interruptTimeoutMs: Long = timeoutMs,
    ): Boolean {
        if (thread == null) return true
        if (thread === Thread.currentThread()) return false

        try {
            thread.join(timeoutMs.coerceAtLeast(1L))
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            return false
        }
        if (!thread.isAlive) return true

        thread.interrupt()
        try {
            thread.join(interruptTimeoutMs.coerceAtLeast(1L))
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            return false
        }
        return !thread.isAlive
    }
}
