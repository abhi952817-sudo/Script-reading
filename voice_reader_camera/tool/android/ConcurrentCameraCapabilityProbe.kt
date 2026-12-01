package com.voicereader.voice_reader_camera

import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.MediaCodec
import android.os.Build

/**
 * Reports whether Android advertises a front + rear camera pair that may be
 * configured concurrently. This is a capability preflight only: it does not
 * open either camera or promise that every stream-size combination works.
 */
object ConcurrentCameraCapabilityProbe {
    fun probe(context: Context): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return unavailable(
                supported = false,
                reason = "Concurrent front/rear camera discovery requires Android 11 (API 30) or newer.",
                apiLevel = Build.VERSION.SDK_INT,
            )
        }

        return try {
            val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
            val cameraIds = manager.cameraIdList
            val frontIds = mutableSetOf<String>()
            val backIds = mutableSetOf<String>()

            cameraIds.forEach { id ->
                val facing = manager.getCameraCharacteristics(id).get(
                    CameraCharacteristics.LENS_FACING,
                )
                when (facing) {
                    CameraCharacteristics.LENS_FACING_FRONT -> frontIds.add(id)
                    CameraCharacteristics.LENS_FACING_BACK -> backIds.add(id)
                }
            }

            val concurrentPair = manager.concurrentCameraIds
                .asSequence()
                .mapNotNull { group ->
                    val front = group.firstOrNull { it in frontIds }
                    val back = group.firstOrNull { it in backIds }
                    if (front != null && back != null) front to back else null
                }
                .firstOrNull()

            if (concurrentPair == null) {
                unavailable(
                    supported = false,
                    reason = "Android does not advertise a concurrently usable front/rear camera pair on this device.",
                    apiLevel = Build.VERSION.SDK_INT,
                    cameraCount = cameraIds.size,
                )
            } else {
                val frontSizes = videoSizes(manager, concurrentPair.first)
                val backSizes = videoSizes(manager, concurrentPair.second)
                mapOf(
                    "supported" to true,
                    "apiLevel" to Build.VERSION.SDK_INT,
                    "cameraCount" to cameraIds.size,
                    "frontCameraId" to concurrentPair.first,
                    "backCameraId" to concurrentPair.second,
                    "frontVideoSizes" to frontSizes,
                    "backVideoSizes" to backSizes,
                    "reason" to "Android advertises a concurrent front/rear camera pair. The selected dual-stream sizes and frame rates still require session preflight.",
                    "captureImplemented" to false,
                )
            }
        } catch (error: SecurityException) {
            unavailable(
                supported = false,
                reason = "Camera access is required to inspect concurrent camera capabilities.",
                apiLevel = Build.VERSION.SDK_INT,
            )
        } catch (error: Exception) {
            unavailable(
                supported = false,
                reason = error.message ?: "Concurrent camera capabilities could not be inspected.",
                apiLevel = Build.VERSION.SDK_INT,
            )
        }
    }

    private fun videoSizes(manager: CameraManager, cameraId: String): List<Map<String, Int>> {
        val map = manager.getCameraCharacteristics(cameraId).get(
            CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP,
        ) ?: return emptyList()
        return map.getOutputSizes(MediaCodec::class.java)
            ?.map { size -> mapOf("width" to size.width, "height" to size.height) }
            ?.sortedByDescending { it.getValue("width").toLong() * it.getValue("height") }
            ?: emptyList()
    }

    private fun unavailable(
        supported: Boolean,
        reason: String,
        apiLevel: Int,
        cameraCount: Int = 0,
    ): Map<String, Any?> = mapOf(
        "supported" to supported,
        "apiLevel" to apiLevel,
        "cameraCount" to cameraCount,
        "frontCameraId" to null,
        "backCameraId" to null,
        "frontVideoSizes" to emptyList<Map<String, Int>>(),
        "backVideoSizes" to emptyList<Map<String, Int>>(),
        "reason" to reason,
        "captureImplemented" to false,
    )
}
