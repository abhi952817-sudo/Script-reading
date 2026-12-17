package com.voicereader.voice_reader_camera

import java.io.File
import java.util.Locale

internal data class CameraVideoSize(val width: Int, val height: Int) {
    val pixelCount: Long get() = width.toLong() * height.toLong()
}

internal object ConcurrentCameraPairPolicy {
    fun has720pCompatibleInput(sizes: Collection<CameraVideoSize>): Boolean =
        sizes.any { it.width > 0 && it.height > 0 && it.width <= 1280 && it.height <= 720 }

    fun selectRealtimePair(
        concurrentGroups: Collection<Set<String>>,
        frontCameraIds: Set<String>,
        backCameraIds: Set<String>,
        realtimeTimestampCameraIds: Set<String>,
    ): Pair<String, String>? {
        for (group in concurrentGroups) {
            val front = group.firstOrNull {
                it in frontCameraIds && it in realtimeTimestampCameraIds
            } ?: continue
            val back = group.firstOrNull {
                it in backCameraIds && it in realtimeTimestampCameraIds
            } ?: continue
            return front to back
        }
        return null
    }
}

internal data class MediaVideoSegmentMetadata(
    val path: String,
    val startUs: Long,
    val endUs: Long,
)

internal data class MediaClipWindowMetadata(
    val startMs: Long,
    val endMs: Long,
)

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
            require(
                path.isNotBlank() && start >= 0L && end > start &&
                    start <= Long.MAX_VALUE / 1000L && end <= Long.MAX_VALUE / 1000L,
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

internal object StrictLiveVideoSizePolicy {
    private const val MAX_WIDTH_OR_HEIGHT = 1920
    private const val MAX_PIXELS = 1920L * 1080L

    fun select(sizes: Collection<CameraVideoSize>): CameraVideoSize? {
        val usable = sizes.filter {
            it.width > 0 && it.height > 0 &&
                maxOf(it.width, it.height) <= MAX_WIDTH_OR_HEIGHT &&
                it.pixelCount <= MAX_PIXELS
        }
        return usable.firstOrNull {
            (it.width == 1920 && it.height == 1080) ||
                (it.width == 1080 && it.height == 1920)
        } ?: usable.maxByOrNull { it.pixelCount }
    }
}

internal object SpeechLocaleMatchPolicy {
    fun match(requestedLocale: String, availableLocales: List<String>): String? {
        val requested = parse(requestedLocale) ?: return null
        val exact = availableLocales.firstOrNull { candidate ->
            parse(candidate)?.toLanguageTag() == requested.toLanguageTag()
        }
        if (exact != null) return exact

        return availableLocales.firstOrNull { rawCandidate ->
            val candidate = parse(rawCandidate) ?: return@firstOrNull false
            candidate.language.equals(requested.language, ignoreCase = true) &&
                (requested.script.isEmpty() ||
                    candidate.script.equals(requested.script, ignoreCase = true))
        }
    }

    private fun parse(value: String): Locale? {
        val locale = Locale.forLanguageTag(value.trim().replace('_', '-'))
        return locale.takeIf {
            it.language.isNotBlank() && !it.language.equals("und", ignoreCase = true)
        }
    }
}
