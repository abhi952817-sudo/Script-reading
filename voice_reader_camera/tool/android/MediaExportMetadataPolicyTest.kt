package com.voicereader.voice_reader_camera

import org.junit.Assert.assertEquals
import org.junit.Test

class MediaExportMetadataPolicyTest {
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
        MediaExportMetadataPolicy.parseWindows(
            listOf(mapOf("startMs" to 0L)),
        )
    }

    @Test
    fun sortsValidClipWindowsAndRejectsOverlap() {
        val parsed = MediaExportMetadataPolicy.parseWindows(
            listOf(
                mapOf("startMs" to 200L, "endMs" to 300L),
                mapOf("startMs" to 0L, "endMs" to 100L),
            ),
        )
        assertEquals(0L, parsed.first().startMs)
        assertEquals(200L, parsed.last().startMs)
    }
}
