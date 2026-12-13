package com.voicereader.voice_reader_camera

internal data class CameraVideoSize(val width: Int, val height: Int) {
    val pixelCount: Long get() = width.toLong() * height.toLong()
}

/** Strict Live is capped at the PDF's 1080p target to protect the 4 GB baseline. */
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
