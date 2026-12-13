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
    fun acceptsInputStreamsAtOrBelowThe720pSafetyLimit() {
        assertEquals(
            true,
            ConcurrentCameraPairPolicy.has720pCompatibleInput(
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(1280, 720)),
            ),
        )
    }

    @Test
    fun rejectsDualCameraInputsThatWouldExceedThe720pSafetyLimit() {
        assertEquals(
            false,
            ConcurrentCameraPairPolicy.has720pCompatibleInput(
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(720, 1280)),
            ),
        )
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
