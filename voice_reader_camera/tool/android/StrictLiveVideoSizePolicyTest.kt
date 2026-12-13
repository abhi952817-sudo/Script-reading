package com.voicereader.voice_reader_camera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class StrictLiveVideoSizePolicyTest {
    @Test
    fun prefersLandscapeOrPortrait1080pOverHigherResolutions() {
        assertEquals(
            CameraVideoSize(1920, 1080),
            StrictLiveVideoSizePolicy.select(
                listOf(
                    CameraVideoSize(3840, 2160),
                    CameraVideoSize(1920, 1080),
                    CameraVideoSize(1280, 720),
                ),
            ),
        )
        assertEquals(
            CameraVideoSize(1080, 1920),
            StrictLiveVideoSizePolicy.select(
                listOf(CameraVideoSize(2160, 3840), CameraVideoSize(1080, 1920)),
            ),
        )
    }

    @Test
    fun selectsLargestAvailableResolutionAtOrBelow1080p() {
        assertEquals(
            CameraVideoSize(1440, 1080),
            StrictLiveVideoSizePolicy.select(
                listOf(
                    CameraVideoSize(3840, 2160),
                    CameraVideoSize(1280, 720),
                    CameraVideoSize(1440, 1080),
                ),
            ),
        )
    }

    @Test
    fun rejectsDevicesThatOnlyAdvertiseAbove1080pStreams() {
        assertNull(
            StrictLiveVideoSizePolicy.select(
                listOf(CameraVideoSize(2560, 1440), CameraVideoSize(3840, 2160)),
            ),
        )
    }

    @Test
    fun ignoresInvalidStreamDimensions() {
        assertEquals(
            CameraVideoSize(1280, 720),
            StrictLiveVideoSizePolicy.select(
                listOf(CameraVideoSize(0, 1080), CameraVideoSize(1280, 720)),
            ),
        )
    }
}
