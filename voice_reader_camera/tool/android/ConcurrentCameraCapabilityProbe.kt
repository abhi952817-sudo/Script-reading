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
            val realtimeTimestampIds = mutableSetOf<String>()

            cameraIds.forEach { id ->
                val characteristics = manager.getCameraCharacteristics(id)
                when (characteristics.get(CameraCharacteristics.LENS_FACING)) {
                    CameraCharacteristics.LENS_FACING_FRONT -> frontIds.add(id)
                    CameraCharacteristics.LENS_FACING_BACK -> backIds.add(id)
                }
                if (
                    characteristics.get(CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE) ==
                    CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME
                ) {
                    realtimeTimestampIds.add(id)
                }
            }

            val concurrentPair = ConcurrentCameraPairPolicy.selectRealtimePair(
                concurrentGroups = manager.concurrentCameraIds,
                frontCameraIds = frontIds,
                backCameraIds = backIds,
                realtimeTimestampCameraIds = realtimeTimestampIds,
            )

            if (concurrentPair == null) {
                unavailable(
                    supported = false,
                    reason = "Android does not advertise a concurrent front/rear pair with compatible real-time sensor timestamps on this device.",
                    apiLevel = Build.VERSION.SDK_INT,
                    cameraCount = cameraIds.size,
                )
            } else {
                val frontSizes = videoSizes(manager, concurrentPair.first)
                val backSizes = videoSizes(manager, concurrentPair.second)
                val frontHasSafeInput = ConcurrentCameraPairPolicy.has720pCompatibleInput(
                    frontSizes.map { CameraVideoSize(it.getValue("width"), it.getValue("height")) },
                )
                val backHasSafeInput = ConcurrentCameraPairPolicy.has720pCompatibleInput(
                    backSizes.map { CameraVideoSize(it.getValue("width"), it.getValue("height")) },
                )
                if (!frontHasSafeInput || !backHasSafeInput) {
                    unavailable(
                        supported = false,
                        reason = "The concurrent camera pair does not expose front and rear input streams within the 720p dual-camera safety limit. Use Normal Video on this device.",
                        apiLevel = Build.VERSION.SDK_INT,
                        cameraCount = cameraIds.size,
                    )
                } else {
                    mapOf(
                        "supported" to true,
                        "apiLevel" to Build.VERSION.SDK_INT,
                        "cameraCount" to cameraIds.size,
                        "frontCameraId" to concurrentPair.first,
                        "backCameraId" to concurrentPair.second,
                        "frontVideoSizes" to frontSizes,
                        "backVideoSizes" to backSizes,
                        "reason" to "Android advertises a concurrent real-time front/rear camera pair with supported 720p-or-lower input streams. Capture still requires session preflight.",
                        "captureImplemented" to true,
                    )
                }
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


/**
 * Reads standard recording FPS targets for the selected camera ID.
 * High-speed 90/120/240 FPS needs a separate HighSpeedVideoSession and is
 * deliberately not inferred from ordinary AE target ranges.
 */
object CameraRecordingCapabilityProbe {
    fun inspect(context: Context, cameraId: String): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP || cameraId.isBlank()) {
            return mapOf(
                "supportedFrameRates" to emptyList<Int>(),
                "reason" to "Camera2 frame-rate capability inspection is unavailable.",
            )
        }
        return try {
            val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
            val ranges = manager.getCameraCharacteristics(cameraId).get(
                CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES,
            )?.toList().orEmpty()
            val supported = listOf(24, 30, 60).filter { fps ->
                ranges.any { range -> range.lower <= fps && range.upper >= fps }
            }
            mapOf(
                "supportedFrameRates" to supported,
                "reason" to "Rates are filtered from the active camera's Camera2 AE ranges.",
            )
        } catch (error: Exception) {
            mapOf(
                "supportedFrameRates" to emptyList<Int>(),
                "reason" to (error.message ?: "Camera capabilities could not be inspected."),
            )
        }
    }
}
