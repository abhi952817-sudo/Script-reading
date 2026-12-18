package com.voicereader.voice_reader_camera

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class NativeThreadShutdownGuardTest {
    @Test
    fun nullThreadIsAlreadyStopped() {
        assertTrue(NativeThreadShutdownGuard.joinUntilStopped(null, 1L))
    }

    @Test
    fun currentThreadIsNotJoined() {
        assertFalse(NativeThreadShutdownGuard.joinUntilStopped(Thread.currentThread(), 1L))
    }

    @Test
    fun naturallyCompletedThreadIsRecognized() {
        val thread = Thread { }
        thread.start()
        assertTrue(NativeThreadShutdownGuard.joinUntilStopped(thread, 1_000L))
    }

    @Test
    fun interruptibleThreadIsStoppedAfterTimeout() {
        val entered = CountDownLatch(1)
        val thread = Thread {
            entered.countDown()
            try {
                CountDownLatch(1).await()
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
        }
        thread.start()
        assertTrue(entered.await(1L, TimeUnit.SECONDS))
        assertTrue(NativeThreadShutdownGuard.joinUntilStopped(thread, 25L, 1_000L))
    }

    @Test
    fun interruptResistantThreadIsReportedAsStillRunning() {
        val entered = CountDownLatch(1)
        val release = CountDownLatch(1)
        val thread = Thread {
            entered.countDown()
            while (release.count > 0L) {
                try {
                    release.await()
                } catch (_: InterruptedException) {
                    // Deliberately model a native worker that ignores interrupt.
                }
            }
        }
        thread.start()
        try {
            assertTrue(entered.await(1L, TimeUnit.SECONDS))
            assertFalse(NativeThreadShutdownGuard.joinUntilStopped(thread, 25L, 25L))
        } finally {
            release.countDown()
            thread.join(1_000L)
        }
        assertFalse(thread.isAlive)
    }
    @Test
    fun deferredCleanupRunsOnlyAfterEveryWorkerStops() {
        val entered = CountDownLatch(1)
        val release = CountDownLatch(1)
        val cleanupFinished = CountDownLatch(1)
        val worker = Thread {
            entered.countDown()
            while (release.count > 0L) {
                try {
                    release.await()
                } catch (_: InterruptedException) {
                    // The cleanup monitor must keep waiting for this worker.
                }
            }
        }
        worker.start()
        assertTrue(entered.await(1L, TimeUnit.SECONDS))
        val cleanup = NativeThreadShutdownGuard.deferUntilStopped(
            listOf(null, worker, worker),
        ) {
            cleanupFinished.countDown()
        }
        try {
            assertFalse(cleanupFinished.await(50L, TimeUnit.MILLISECONDS))
            assertTrue(cleanup.isAlive)
        } finally {
            release.countDown()
        }
        assertTrue(cleanupFinished.await(1L, TimeUnit.SECONDS))
        worker.join(1_000L)
        cleanup.join(1_000L)
        assertFalse(worker.isAlive)
        assertFalse(cleanup.isAlive)
    }

}
