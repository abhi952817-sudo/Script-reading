package com.voicereader.voice_reader_camera

/**
 * Bounded shutdown for native media workers.
 *
 * A timed join alone does not prove a worker has stopped. Callers must retain
 * native resources until this returns true.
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
