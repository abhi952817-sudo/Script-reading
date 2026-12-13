package com.voicereader.voice_reader_camera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ConcurrentCameraPairPolicyTest {
    @Test
    fun selectsOnlyAConcurrentRealtimeFrontRearPair() {
        val pair = ConcurrentCameraPairPolicy.selectRealtimePair(
            concurrentGroups = listOf(setOf("front-1", "back-1")),
            frontCameraIds = setOf("front-1"),
            backCameraIds = setOf("back-1"),
            realtimeTimestampCameraIds = setOf("front-1", "back-1"),
        )
        assertEquals("front-1" to "back-1", pair)
    }

    @Test
    fun rejectsAConcurrentPairWhenEitherSensorClockIsNotRealtime() {
        val pair = ConcurrentCameraPairPolicy.selectRealtimePair(
            concurrentGroups = listOf(setOf("front-1", "back-1")),
            frontCameraIds = setOf("front-1"),
            backCameraIds = setOf("back-1"),
            realtimeTimestampCameraIds = setOf("front-1"),
        )
        assertNull(pair)
    }
}
