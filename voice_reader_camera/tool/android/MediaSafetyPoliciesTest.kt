package com.voicereader.voice_reader_camera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaSafetyPoliciesTest {
    @Test
    fun selectsOnlyAConcurrentRealtimeFrontRearPair() {
        assertEquals(
            "front-1" to "back-1",
            ConcurrentCameraPairPolicy.selectRealtimePair(
                listOf(setOf("front-1", "back-1")),
                setOf("front-1"), setOf("back-1"), setOf("front-1", "back-1"),
            ),
        )
    }

    @Test
    fun acceptsInputStreamsAtOrBelowThe720pSafetyLimit() {
        assertTrue(
            ConcurrentCameraPairPolicy.has720pCompatibleInput(
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(1280, 720)),
            ),
        )
    }

    @Test
    fun rejectsDualCameraInputsThatWouldExceedThe720pSafetyLimit() {
        assertFalse(
            ConcurrentCameraPairPolicy.has720pCompatibleInput(
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(720, 1280)),
            ),
        )
    }

    @Test
    fun rejectsAConcurrentPairWhenEitherSensorClockIsNotRealtime() {
        assertNull(
            ConcurrentCameraPairPolicy.selectRealtimePair(
                listOf(setOf("front-1", "back-1")),
                setOf("front-1"), setOf("back-1"), setOf("front-1"),
            ),
        )
    }

    @Test
    fun parsesAndSortsValidSegmentsIntoMicroseconds() {
        val parsed = MediaExportMetadataPolicy.parseSegments(
            listOf(
                mapOf("path" to "/tmp/second.mp4", "startMs" to 2L, "endMs" to 4L),
                mapOf("path" to "/tmp/first.mp4", "startMs" to 0L, "endMs" to 2L),
            ),
        )
        assertEquals(0L, parsed.first().startUs)
        assertEquals(2_000L, parsed.first().endUs)
        assertEquals("/tmp/second.mp4", parsed.last().path)
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsSegmentWithMissingMetadata() {
        MediaExportMetadataPolicy.parseSegments(
            listOf(mapOf("path" to "/tmp/segment.mp4", "startMs" to 0L)),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsOverlappingSegments() {
        MediaExportMetadataPolicy.parseSegments(
            listOf(
                mapOf("path" to "/tmp/one.mp4", "startMs" to 0L, "endMs" to 3L),
                mapOf("path" to "/tmp/two.mp4", "startMs" to 2L, "endMs" to 4L),
            ),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsTimestampOverflow() {
        MediaExportMetadataPolicy.parseSegments(
            listOf(
                mapOf(
                    "path" to "/tmp/segment.mp4",
                    "startMs" to 0L,
                    "endMs" to Long.MAX_VALUE,
                ),
            ),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsDuplicateSegmentPaths() {
        MediaExportMetadataPolicy.parseSegments(
            listOf(
                mapOf("path" to "/tmp/same.mp4", "startMs" to 0L, "endMs" to 1L),
                mapOf("path" to "/tmp/same.mp4", "startMs" to 1L, "endMs" to 2L),
            ),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsOverlappingClipWindows() {
        MediaExportMetadataPolicy.parseWindows(
            listOf(
                mapOf("startMs" to 0L, "endMs" to 200L),
                mapOf("startMs" to 100L, "endMs" to 300L),
            ),
        )
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsClipWindowWithMissingEndTime() {
        MediaExportMetadataPolicy.parseWindows(listOf(mapOf("startMs" to 0L)))
    }

    @Test
    fun sortsValidClipWindows() {
        val parsed = MediaExportMetadataPolicy.parseWindows(
            listOf(
                mapOf("startMs" to 200L, "endMs" to 300L),
                mapOf("startMs" to 0L, "endMs" to 100L),
            ),
        )
        assertEquals(0L, parsed.first().startMs)
        assertEquals(200L, parsed.last().startMs)
    }

    @Test
    fun prefersLandscapeOrPortrait1080pOverHigherResolutions() {
        assertEquals(
            CameraVideoSize(1920, 1080),
            StrictLiveVideoSizePolicy.select(
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(1920, 1080), CameraVideoSize(1280, 720)),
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
                listOf(CameraVideoSize(3840, 2160), CameraVideoSize(1280, 720), CameraVideoSize(1440, 1080)),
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

    @Test
    fun exactInstalledLocaleIsPreferred() {
        assertEquals("hi-IN", SpeechLocaleMatchPolicy.match("hi_IN", listOf("hi-IN", "hi-NP")))
    }

    @Test
    fun regionalVariantOfSameLanguageIsAccepted() {
        assertEquals("en-GB", SpeechLocaleMatchPolicy.match("en-IN", listOf("fr-FR", "en-GB")))
    }

    @Test
    fun explicitScriptDoesNotFallBackToDifferentScript() {
        assertEquals(
            "sr-Latn-ME",
            SpeechLocaleMatchPolicy.match("sr-Latn-RS", listOf("sr-Cyrl-RS", "sr-Latn-ME")),
        )
    }

    @Test
    fun invalidRequestedLocaleIsRejected() {
        assertNull(SpeechLocaleMatchPolicy.match("und", listOf("en-US")))
    }
}
