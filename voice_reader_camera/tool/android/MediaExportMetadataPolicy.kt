package com.voicereader.voice_reader_camera

import java.io.File

internal data class MediaVideoSegmentMetadata(
    val path: String,
    val startUs: Long,
    val endUs: Long,
)

internal data class MediaClipWindowMetadata(
    val startMs: Long,
    val endMs: Long,
)

/** Strict, Android-free validation for media metadata crossing the Flutter bridge. */
internal object MediaExportMetadataPolicy {
    private const val MAX_SEGMENTS = 500
    private const val MAX_WINDOWS = 500

    fun parseSegments(rawSegments: List<Map<String, Any>>): List<MediaVideoSegmentMetadata> {
        require(rawSegments.isNotEmpty() && rawSegments.size <= MAX_SEGMENTS) {
            "The rolling buffer returned an invalid number of video segments."
        }
        val parsed = rawSegments.mapIndexed { index, raw ->
            val path = raw["path"] as? String
                ?: throw IllegalArgumentException("Camera2 segment $index has no path.")
            val start = (raw["startMs"] as? Number)?.toLong()
                ?: throw IllegalArgumentException("Camera2 segment $index has no start time.")
            val end = (raw["endMs"] as? Number)?.toLong()
                ?: throw IllegalArgumentException("Camera2 segment $index has no end time.")
            require(path.isNotBlank() && start >= 0L && end > start &&
                start <= Long.MAX_VALUE / 1000L && end <= Long.MAX_VALUE / 1000L
            ) {
                "Camera2 segment $index has invalid timing or path data."
            }
            MediaVideoSegmentMetadata(path, start * 1000L, end * 1000L)
        }.sortedBy { it.startUs }

        require(parsed.map { File(it.path).absolutePath }.toSet().size == parsed.size) {
            "The rolling buffer returned the same video segment more than once."
        }
        for (index in 1 until parsed.size) {
            require(parsed[index].startUs >= parsed[index - 1].endUs) {
                "Camera2 segment metadata is not chronological."
            }
        }
        return parsed
    }

    fun parseWindows(rawWindows: List<Map<String, Any>>): List<MediaClipWindowMetadata> {
        require(rawWindows.isNotEmpty() && rawWindows.size <= MAX_WINDOWS) {
            "The matched export received an invalid number of clip windows."
        }
        val parsed = rawWindows.mapIndexed { index, raw ->
            val start = (raw["startMs"] as? Number)?.toLong()
                ?: throw IllegalArgumentException("Clip window $index has no start time.")
            val end = (raw["endMs"] as? Number)?.toLong()
                ?: throw IllegalArgumentException("Clip window $index has no end time.")
            require(start >= 0L && end > start) {
                "Clip window $index has invalid timing."
            }
            MediaClipWindowMetadata(start, end)
        }.sortedBy { it.startMs }

        for (index in 1 until parsed.size) {
            require(parsed[index].startMs >= parsed[index - 1].endMs) {
                "Clip windows must not overlap."
            }
        }
        return parsed
    }
}
