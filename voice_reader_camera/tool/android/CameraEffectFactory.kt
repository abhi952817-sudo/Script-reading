package com.voicereader.voice_reader_camera

import androidx.media3.common.Effect
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.RgbFilter
import androidx.media3.effect.RgbMatrix

/**
 * One source of truth for saved-video color effects across normal and matched exports.
 * Preview rendering remains in the Flutter camera pipeline.
 */
internal object CameraEffectFactory {
    @OptIn(UnstableApi::class)
    fun create(preset: String): Effect? = when (preset) {
        "none" -> null
        "mono" -> RgbFilter.createGrayscaleFilter()
        "vivid" -> diagonalRgbMatrix(1.12f, 1.12f, 1.12f)
        "warm" -> diagonalRgbMatrix(1.08f, 1.0f, 0.94f)
        "cool" -> diagonalRgbMatrix(0.96f, 1.0f, 1.08f)
        else -> throw IllegalArgumentException("Unsupported camera filter: $preset")
    }

    @OptIn(UnstableApi::class)
    private fun diagonalRgbMatrix(red: Float, green: Float, blue: Float): RgbMatrix =
        object : RgbMatrix {
            override fun getMatrix(presentationTimeUs: Long, useHdr: Boolean): FloatArray =
                floatArrayOf(
                    red, 0f, 0f, 0f,
                    0f, green, 0f, 0f,
                    0f, 0f, blue, 0f,
                    0f, 0f, 0f, 1f,
                )
        }
}
