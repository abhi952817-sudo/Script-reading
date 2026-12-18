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
    /**
     * Waits off-thread for every supplied worker to terminate, then runs cleanup.
     * A daemon monitor may wait indefinitely rather than releasing resources still
     * in use by an interrupt-resistant media worker.
     */
    fun deferUntilStopped(
        threads: Collection<Thread?>,
        onStopped: () -> Unit,
    ): Thread {
        val workers = threads.filterNotNull()
            .distinct()
            .filter { it !== Thread.currentThread() }
        return Thread({
            var interrupted = false
            try {
                workers.forEach { worker ->
                    while (worker.isAlive) {
                        try {
                            worker.join(250L)
                        } catch (_: InterruptedException) {
                            interrupted = true
                        }
                    }
                }
                onStopped()
            } finally {
                if (interrupted) Thread.currentThread().interrupt()
            }
        }, "native-media-deferred-cleanup").apply {
            isDaemon = true
            start()
        }
    }

}
