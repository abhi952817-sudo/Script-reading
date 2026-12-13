package com.voicereader.voice_reader_camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Rect
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.params.MeteringRectangle
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.os.StatFs
import android.util.Range
import android.util.Size
import android.view.Surface
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Strict-mode native camera path. Camera2 feeds one MediaCodec encoder
 * continuously; finalized keyframe-aligned MP4 segments are written to disk.
 * No complete video or frame sequence is held in application RAM.
 */
class LiveCamera2SegmentEngine(
    private val activity: Activity,
    private val textureRegistry: TextureRegistry,
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : AutoCloseable {
    private val context: Context = activity.applicationContext
    private val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private val mainHandler = Handler(activity.mainLooper)
    private val segmentLock = Any()

    private var cameraThread: HandlerThread? = null
    private var cameraHandler: Handler? = null
    private var textureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var encoderSurface: Surface? = null
    private var cameraDevice: CameraDevice? = null
    private var captureSession: CameraCaptureSession? = null
    private var requestBuilder: CaptureRequest.Builder? = null
    private var encoder: MediaCodec? = null
    private var encoderFormat: MediaFormat? = null
    private var drainThread: Thread? = null

    @Volatile private var active = false
    @Volatile private var recording = false
    private var drainRunning = AtomicBoolean(false)
    @Volatile private var drainError: String? = null
    private val encoderEosSignaled = AtomicBoolean(false)
    private val startupCleanupInProgress = AtomicBoolean(false)
    private val cleanupPending = AtomicBoolean(false)
    private var segmentDirectory: File? = null
    private var keepOriginal = true
    private var ringBufferMs = DEFAULT_RING_BUFFER_MS
    private var storageWarningSent = false
    @Volatile private var videoStartElapsedRealtimeNanos = 0L
    @Volatile private var lastCaptureTimestampNanos = 0L
    @Volatile private var switchBoundaryPtsUs: Long? = null
    private val switchInProgress = AtomicBoolean(false)
    private var sensorTimestampSource = CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_UNKNOWN
    private var firstSensorTimestampNanos: Long? = null
    private var sensorToElapsedRealtimeOffsetNanos = 0L
    private val sensorToElapsedOffsetsNanos = mutableListOf<Long>()
    private var pendingStartResult: MethodChannel.Result? = null
    @Volatile private var startResultSent = false
    private var basePresentationTimeUs: Long? = null
    private var lastPresentationTimeUs = 0L
    private var segmentSequence = 0
    private var totalSegmentsCreated = 0
    private var deletedSegmentCount = 0
    private var currentSegment: Segment? = null
    private var segmentMuxer: MediaMuxer? = null
    private var segmentTrack = -1
    private val segments = mutableListOf<Segment>()
    private val commitWindows = mutableListOf<CommitWindow>()
    private val pendingWindows = linkedMapOf<String, CommitWindow>()

    private var minimumZoom = 1.0
    private var maximumZoom = 1.0
    private var currentZoom = 1.0
    private var minimumExposure = 0.0
    private var maximumExposure = 0.0
    private var exposureStep = 0.0
    private var exposureOffset = 0.0
    private var hasFlash = false
    private var torchEnabled = false
    private var activeArray: Rect? = null
    private var maxAfRegions = 0
    private var maxAeRegions = 0
    private var availableAfModes: Set<Int> = emptySet()
    private var sensorOrientation = 0
    private var lensFacing = CameraCharacteristics.LENS_FACING_BACK
    private var outputWidth = 0
    private var outputHeight = 0
    private var previewWidth = 0
    private var previewHeight = 0
    private var outputRotation = 0
    private var cameraId: String? = null

    private data class Segment(
        val file: File,
        val startPtsUs: Long,
        val startMs: Long,
        var endMs: Long,
        var committed: Boolean = false,
        var complete: Boolean = false,
    )

    private data class CommitWindow(val startMs: Long, val endMs: Long)

    fun startRecording(
        useFrontCamera: Boolean,
        segmentsDirectory: String,
        retainOriginal: Boolean,
        requestedRingBufferMs: Int,
        result: MethodChannel.Result,
    ) {
        if (cleanupPending.get()) {
            result.error("CAMERA2_CLEANUP_IN_PROGRESS", "The previous Camera2 session is still releasing native resources. Retry after cleanup completes.", null)
            return
        }
        if (active || recording) {
            result.error("CAMERA2_ALREADY_ACTIVE", "A native Camera2 capture is already active.", null)
            return
        }
        if (Build.VERSION.SDK_INT < 26) {
            result.error(
                "CAMERA2_SEGMENT_ROTATION_UNAVAILABLE",
                "Strict Live Matched Clips needs Android 8.0 or later for continuous disk segmentation.",
                null,
            )
            return
        }
        if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            result.error("CAMERA_PERMISSION_REQUIRED", "Camera permission has not been granted.", null)
            return
        }
        if (requestedRingBufferMs !in MIN_RING_BUFFER_MS..MAX_RING_BUFFER_MS) {
            result.error("INVALID_RING_BUFFER", "The rolling buffer duration is outside the supported safety range.", null)
            return
        }

        val directory = File(segmentsDirectory)
        if (!directory.exists() && !directory.mkdirs()) {
            result.error("SEGMENT_DIRECTORY_FAILED", "Could not create the private video segment directory.", null)
            return
        }
        val startingFreeBytes = StatFs(directory.absolutePath).availableBytes
        if (startingFreeBytes < MIN_FREE_STORAGE_BYTES) {
            result.error(
                "INSUFFICIENT_STORAGE",
                "Strict Live needs at least 512 MB of free storage before recording can start.",
                null,
            )
            return
        }
        if (startingFreeBytes < STORAGE_WARNING_BYTES) {
            storageWarningSent = true
            emit(mapOf(
                "type" to "storageWarning",
                "availableBytes" to startingFreeBytes,
                "message" to "Recording storage is low. Available space: $startingFreeBytes bytes. Strict Live will stop before the 512 MB safety reserve is consumed.",
            ))
        }
        if (directory.listFiles()?.isNotEmpty() == true) {
            result.error("SEGMENT_DIRECTORY_NOT_EMPTY", "A new, empty segment directory is required.", null)
            return
        }

        try {
            resetSessionState()
            setKeepScreenOn(true)
            segmentDirectory = directory
            keepOriginal = retainOriginal
            ringBufferMs = requestedRingBufferMs
            cameraThread = HandlerThread("strict-camera2").apply { start() }
            cameraHandler = Handler(cameraThread!!.looper)

            val selected = selectCamera(useFrontCamera)
            cameraId = selected.first
            configureCameraCapabilities(selected.second)
            configureOutputSizes(selected.second)

            val entry = textureRegistry.createSurfaceTexture()
            textureEntry = entry
            entry.surfaceTexture().setDefaultBufferSize(previewWidth, previewHeight)
            previewSurface = Surface(entry.surfaceTexture())

            configureEncoder()
            openCamera(result)
        } catch (failure: OutOfMemoryError) {
            failStart(
                result,
                "Android ran out of memory while preparing Camera2 recording. The app will preserve completed segments and release initialized resources.",
            )
        } catch (failure: Exception) {
            failStart(
                result,
                failure.message ?: "Could not start the native Camera2 recording pipeline.",
            )
        }
    }

    fun switchCameraLens(useFrontCamera: Boolean, result: MethodChannel.Result) {
        if (!active || !recording) {
            result.error("CAMERA2_NOT_RECORDING", "Camera2 lens switching requires an active Strict Live recording.", null)
            return
        }
        if (switchBoundaryPtsUs != null) {
            result.error("CAMERA_SWITCH_BUSY", "Wait for the previous lens transition to reach the encoder before switching again.", null)
            return
        }
        if (!switchInProgress.compareAndSet(false, true)) {
            result.error("CAMERA_SWITCH_BUSY", "A camera switch is already in progress.", null)
            return
        }
        val handler = cameraHandler
        if (handler == null) {
            switchInProgress.set(false)
            result.error("CAMERA2_NOT_READY", "The Camera2 worker thread is unavailable.", null)
            return
        }
        handler.post {
            var cameraReleased = false
            try {
                val previousId = cameraId
                    ?: throw IllegalStateException("The active camera identity is unavailable.")
                val target = selectCamera(useFrontCamera)
                if (target.first == previousId) {
                    switchInProgress.set(false)
                    result.success(currentCapabilitiesPayload())
                    return@post
                }
                val targetTimestampSource = target.second.get(
                    CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE,
                ) ?: CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_UNKNOWN
                if (sensorTimestampSource != CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME ||
                    targetTimestampSource != CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME
                ) {
                    throw IllegalStateException(
                        "This device does not expose a shared real-time sensor clock for both lenses. Strict Live cannot switch safely without risking audio/video timestamp drift.",
                    )
                }
                val targetMap = target.second.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                    ?: throw IllegalStateException("The requested camera has no stream configuration map.")
                val targetVideoSizes = targetMap.getOutputSizes(MediaCodec::class.java)
                    ?: throw IllegalStateException("The requested camera has no supported video sizes.")
                if (targetVideoSizes.none { it.width == outputWidth && it.height == outputHeight }) {
                    throw IllegalStateException(
                        "The requested camera does not support the active encoder resolution ${outputWidth}x${outputHeight}. The current recording was not switched.",
                    )
                }

                try { captureSession?.stopRepeating() } catch (_: Exception) {}
                try { captureSession?.abortCaptures() } catch (_: Exception) {}
                try { captureSession?.close() } catch (_: Exception) {}
                captureSession = null
                try { cameraDevice?.close() } catch (_: Exception) {}
                cameraDevice = null
                requestBuilder = null
                cameraReleased = true

                cameraId = target.first
                configureCameraCapabilities(target.second)
                configureOutputSizes(target.second, preserveVideoSize = true)
                textureEntry?.surfaceTexture()?.setDefaultBufferSize(previewWidth, previewHeight)
                openCameraForSwitch(result)
            } catch (failure: OutOfMemoryError) {
                switchInProgress.set(false)
                result.error(
                    "DEVICE_LOW_MEMORY",
                    "Android ran out of memory while preparing the camera switch. Existing segments are being preserved.",
                    null,
                )
                if (cameraReleased) {
                    requestRecoverableStop("Camera switching ran out of memory after releasing the active camera. Existing segments are being finalized.")
                }
            } catch (failure: Exception) {
                switchInProgress.set(false)
                result.error(
                    "CAMERA_SWITCH_UNAVAILABLE",
                    failure.message ?: "The requested camera could not be prepared.",
                    null,
                )
                if (cameraReleased) {
                    requestRecoverableStop(
                        "Strict Live camera switching failed after the active camera was released. Existing video segments and microphone audio are being finalized. " +
                            (failure.message ?: "Camera switch failed."),
                    )
                }
            }
        }
    }

    private fun currentCapabilitiesPayload(): Map<String, Any?> = mapOf(
        "textureId" to (textureEntry?.id() ?: -1L),
        "width" to previewWidth,
        "height" to previewHeight,
        "minimumZoom" to minimumZoom,
        "maximumZoom" to maximumZoom,
        "minimumExposure" to minimumExposure,
        "maximumExposure" to maximumExposure,
        "exposureStep" to exposureStep,
        "hasFlash" to (hasFlash && lensFacing == CameraCharacteristics.LENS_FACING_BACK),
        "rotationDegrees" to outputRotation,
        "isFrontFacing" to (lensFacing == CameraCharacteristics.LENS_FACING_FRONT),
        "videoStartElapsedRealtimeNanos" to videoStartElapsedRealtimeNanos,
    )

    private fun openCameraForSwitch(result: MethodChannel.Result) {
        val handler = cameraHandler ?: throw IllegalStateException("Camera worker thread is unavailable.")
        val id = cameraId ?: throw IllegalStateException("No camera was selected.")
        cameraManager.openCamera(
            id,
            object : CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    cameraDevice = device
                    try {
                        createRecordingSessionForSwitch(device, result)
                    } catch (failure: OutOfMemoryError) {
                        switchInProgress.set(false)
                        result.error(
                            "DEVICE_LOW_MEMORY",
                            "Android ran out of memory while configuring the requested camera. Existing segments are being finalized.",
                            null,
                        )
                        requestRecoverableStop("Camera switching ran out of memory. Existing segments are being finalized.")
                    } catch (failure: Exception) {
                        switchInProgress.set(false)
                        result.error(
                            "CAMERA_SWITCH_SESSION_FAILED",
                            failure.message ?: "Could not configure the requested camera.",
                            null,
                        )
                        requestRecoverableStop(
                            "The requested camera could not configure the active recording session. Existing segments are being finalized.",
                        )
                    }
                }

                override fun onDisconnected(device: CameraDevice) {
                    device.close()
                    cameraDevice = null
                    switchInProgress.set(false)
                    result.error("CAMERA_SWITCH_DISCONNECTED", "The requested camera disconnected during switching.", null)
                    requestRecoverableStop("The requested camera disconnected during Strict Live switching. Existing segments are being finalized.")
                }

                override fun onError(device: CameraDevice, error: Int) {
                    device.close()
                    cameraDevice = null
                    switchInProgress.set(false)
                    result.error("CAMERA_SWITCH_OPEN_FAILED", "Camera2 could not open the requested lens (error $error).", null)
                    requestRecoverableStop("Camera2 could not open the requested lens (error $error). Existing segments are being finalized.")
                }
            },
            handler,
        )
    }

    private fun createRecordingSessionForSwitch(
        device: CameraDevice,
        result: MethodChannel.Result,
    ) {
        val preview = previewSurface ?: throw IllegalStateException("Flutter preview surface is unavailable.")
        val encoded = encoderSurface ?: throw IllegalStateException("Video encoder input surface is unavailable.")
        val handler = cameraHandler ?: throw IllegalStateException("Camera worker thread is unavailable.")
        val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD).apply {
            addTarget(preview)
            addTarget(encoded)
            set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
            set(
                CaptureRequest.CONTROL_AF_MODE,
                when {
                    availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO) ->
                        CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO
                    availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_AUTO) ->
                        CaptureRequest.CONTROL_AF_MODE_AUTO
                    else -> CaptureRequest.CONTROL_AF_MODE_OFF
                },
            )
            set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
            chooseTargetFpsRange()?.let { set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, it) }
            applyZoomToBuilder(this)
            applyExposureToBuilder(this)
        }
        device.createCaptureSession(
            listOf(preview, encoded),
            object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(session: CameraCaptureSession) {
                    captureSession = session
                    requestBuilder = builder
                    try {
                        session.setRepeatingRequest(
                            builder.build(),
                            object : CameraCaptureSession.CaptureCallback() {
                                override fun onCaptureStarted(
                                    session: CameraCaptureSession,
                                    request: CaptureRequest,
                                    timestamp: Long,
                                    frameNumber: Long,
                                ) {
                                    if (timestamp <= 0L || switchBoundaryPtsUs != null) return
                                    val previousTimestamp = lastCaptureTimestampNanos
                                    if (previousTimestamp > 0L && timestamp <= previousTimestamp) {
                                        switchInProgress.set(false)
                                        result.error(
                                            "CAMERA_SWITCH_CLOCK_REGRESSION",
                                            "The new camera's sensor clock was not monotonic with the active recording. Strict Live stopped safely to protect audio/video synchronization.",
                                            null,
                                        )
                                        requestRecoverableStop("The camera sensor clock changed during Strict Live switching. Existing segments are being finalized.")
                                        return
                                    }
                                    lastCaptureTimestampNanos = timestamp
                                    val boundaryPtsUs = timestamp / 1000L
                                    switchBoundaryPtsUs = boundaryPtsUs
                                    handler.postDelayed({
                                        if (switchBoundaryPtsUs == boundaryPtsUs && recording) {
                                            requestRecoverableStop(
                                                "The video encoder did not reach the camera-switch boundary. Existing segments are being finalized safely.",
                                            )
                                        }
                                    }, 5_000L)
                                    try {
                                        encoder?.setParameters(Bundle().apply {
                                            putInt(MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME, 0)
                                        })
                                    } catch (_: Exception) {
                                        // The regular one-second keyframe interval remains the fallback.
                                    }
                                    switchInProgress.set(false)
                                    result.success(currentCapabilitiesPayload())
                                    emit(mapOf(
                                        "type" to "cameraSwitched",
                                        "isFrontFacing" to (lensFacing == CameraCharacteristics.LENS_FACING_FRONT),
                                        "rotationDegrees" to outputRotation,
                                    ))
                                }
                            },
                            handler,
                        )
                        handler.postDelayed({
                            if (switchInProgress.get()) {
                                switchInProgress.set(false)
                                result.error(
                                    "CAMERA_SWITCH_TIMEOUT",
                                    "The requested camera did not produce a first frame within five seconds.",
                                    null,
                                )
                                requestRecoverableStop(
                                    "The requested camera did not produce a frame after switching. Existing segments are being finalized.",
                                )
                            }
                        }, 5_000L)
                    } catch (failure: OutOfMemoryError) {
                        switchInProgress.set(false)
                        result.error("DEVICE_LOW_MEMORY", "Android ran out of memory while starting the camera switch.", null)
                        requestRecoverableStop("Camera switching ran out of memory. Existing segments are being finalized.")
                    } catch (failure: Exception) {
                        switchInProgress.set(false)
                        result.error("CAMERA_SWITCH_SESSION_FAILED", failure.message ?: "Could not start the new camera capture session.", null)
                        requestRecoverableStop("The new Camera2 capture session failed during Strict Live switching. Existing segments are being finalized.")
                    }
                }

                override fun onConfigureFailed(session: CameraCaptureSession) {
                    session.close()
                    switchInProgress.set(false)
                    result.error("CAMERA_SWITCH_CONFIGURE_FAILED", "The requested camera could not configure the existing preview and encoder surfaces.", null)
                    requestRecoverableStop("The requested Camera2 lens could not configure the existing recording surfaces. Existing segments are being finalized.")
                }
            },
            handler,
        )
    }

    private fun resetSessionState() {
        synchronized(segmentLock) {
            segments.clear()
            commitWindows.clear()
            pendingWindows.clear()
            currentSegment = null
            segmentSequence = 0
            totalSegmentsCreated = 0
            deletedSegmentCount = 0
            basePresentationTimeUs = null
            lastPresentationTimeUs = 0L
        }
        drainError = null
        encoderEosSignaled.set(false)
        drainRunning.set(false)
        active = false
        recording = false
        torchEnabled = false
        storageWarningSent = false
        currentZoom = 1.0
        exposureOffset = 0.0
        videoStartElapsedRealtimeNanos = 0L
        lastCaptureTimestampNanos = 0L
        switchBoundaryPtsUs = null
        switchInProgress.set(false)
        sensorTimestampSource = CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_UNKNOWN
        firstSensorTimestampNanos = null
        sensorToElapsedRealtimeOffsetNanos = 0L
        sensorToElapsedOffsetsNanos.clear()
        pendingStartResult = null
        startResultSent = false
        startupCleanupInProgress.set(false)
        encoderEosSignaled.set(false)
    }

    private fun selectCamera(front: Boolean): Pair<String, CameraCharacteristics> {
        val desired = if (front) CameraCharacteristics.LENS_FACING_FRONT
            else CameraCharacteristics.LENS_FACING_BACK
        val id = cameraManager.cameraIdList.firstOrNull { candidate ->
            cameraManager.getCameraCharacteristics(candidate)
                .get(CameraCharacteristics.LENS_FACING) == desired
        } ?: throw IllegalStateException(
            if (front) "The front camera is unavailable." else "The rear camera is unavailable.",
        )
        return id to cameraManager.getCameraCharacteristics(id)
    }

    private fun configureCameraCapabilities(characteristics: CameraCharacteristics) {
        sensorTimestampSource = characteristics.get(CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE)
            ?: CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_UNKNOWN
        lensFacing = characteristics.get(CameraCharacteristics.LENS_FACING)
            ?: CameraCharacteristics.LENS_FACING_BACK
        sensorOrientation = characteristics.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 0
        activeArray = characteristics.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
        maxAfRegions = characteristics.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AF) ?: 0
        maxAeRegions = characteristics.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AE) ?: 0
        availableAfModes = characteristics.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES)
            ?.toSet() ?: emptySet()
        hasFlash = characteristics.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        maximumZoom = (characteristics.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1f)
            .toDouble().coerceAtLeast(1.0)
        minimumZoom = 1.0
        currentZoom = 1.0

        val compensation = characteristics.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE)
        val step = characteristics.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP)
        if (compensation != null && step != null && step.toFloat() > 0f) {
            exposureStep = step.toFloat().toDouble()
            minimumExposure = compensation.lower * exposureStep
            maximumExposure = compensation.upper * exposureStep
        } else {
            exposureStep = 0.0
            minimumExposure = 0.0
            maximumExposure = 0.0
        }
    }

    private fun configureOutputSizes(
        characteristics: CameraCharacteristics,
        preserveVideoSize: Boolean = false,
    ) {
        val map = characteristics.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
            ?: throw IllegalStateException("The selected camera did not expose a stream configuration map.")
        val videoSizes = map.getOutputSizes(MediaCodec::class.java)
            ?: throw IllegalStateException("The selected camera did not expose supported video sizes.")
        val selectedVideo = if (preserveVideoSize) {
            videoSizes.firstOrNull { it.width == outputWidth && it.height == outputHeight }
                ?: throw IllegalStateException(
                    "The requested camera does not support the active encoder resolution ${outputWidth}x${outputHeight}.",
                )
        } else {
            val selectedSize = StrictLiveVideoSizePolicy.select(
                videoSizes.map { CameraVideoSize(it.width, it.height) },
            ) ?: throw IllegalStateException(
                "Strict Live requires a camera video stream at or below 1080p. This device can still use the regular camera recorder.",
            )
            videoSizes.firstOrNull {
                it.width == selectedSize.width && it.height == selectedSize.height
            } ?: throw IllegalStateException("The selected 1080p-compatible camera stream is unavailable.")
        }
        outputWidth = selectedVideo.width
        outputHeight = selectedVideo.height

        val previewSizes = map.getOutputSizes(SurfaceTexture::class.java)
            ?: throw IllegalStateException("The camera does not expose a Flutter preview stream.")
        val ratio = outputWidth.toDouble() / outputHeight.toDouble()
        val preview = previewSizes
            .filter { it.width <= outputWidth && it.height <= outputHeight }
            .minByOrNull {
                abs(it.width.toDouble() / it.height.toDouble() - ratio) * 10000.0 +
                    abs(it.width - outputWidth) + abs(it.height - outputHeight)
            } ?: previewSizes.minByOrNull {
                abs(it.width.toDouble() / it.height.toDouble() - ratio) * 10000.0
            } ?: throw IllegalStateException("No supported preview resolution is available.")
        previewWidth = preview.width
        previewHeight = preview.height

        @Suppress("DEPRECATION")
        val displayRotation = when (activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_0 -> 0
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
        outputRotation = if (lensFacing == CameraCharacteristics.LENS_FACING_FRONT) {
            (sensorOrientation + displayRotation) % 360
        } else {
            (sensorOrientation - displayRotation + 360) % 360
        }
    }

    private fun configureEncoder() {
        val format = MediaFormat.createVideoFormat(
            MediaFormat.MIMETYPE_VIDEO_AVC,
            outputWidth,
            outputHeight,
        ).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            val pixels = outputWidth.toLong() * outputHeight.toLong()
            val bitrate = when {
                pixels >= 3840L * 2160L -> 24_000_000
                pixels >= 1920L * 1080L -> 12_000_000
                else -> 8_000_000
            }
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setInteger(MediaFormat.KEY_FRAME_RATE, TARGET_FRAME_RATE)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            if (Build.VERSION.SDK_INT >= 29) setInteger(MediaFormat.KEY_MAX_B_FRAMES, 0)
        }
        val videoEncoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        encoder = videoEncoder
        videoEncoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        encoderSurface = videoEncoder.createInputSurface()
        videoEncoder.start()
        drainRunning.set(true)
        drainThread = Thread({ drainEncoderLoop(videoEncoder) }, "strict-video-encoder").apply { start() }
    }

    private fun openCamera(result: MethodChannel.Result) {
        val handler = cameraHandler ?: throw IllegalStateException("Camera worker thread is unavailable.")
        cameraManager.openCamera(
            cameraId ?: throw IllegalStateException("No camera was selected."),
            object : CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    cameraDevice = device
                    try {
                        createRecordingSession(device, result)
                    } catch (failure: OutOfMemoryError) {
                        failStart(result, "Android ran out of memory while configuring Camera2. Completed segments will be preserved.")
                    } catch (failure: Exception) {
                        failStart(result, failure.message ?: "Could not configure the Camera2 recording session.")
                    }
                }

                override fun onDisconnected(device: CameraDevice) {
                    device.close()
                    cameraDevice = null
                    val message = "The camera disconnected during Strict Live capture."
                    if (startResultSent) {
                        requestRecoverableStop(message)
                    } else {
                        failStart(result, message)
                    }
                }

                override fun onError(device: CameraDevice, error: Int) {
                    device.close()
                    cameraDevice = null
                    val message = "Camera2 failed during Strict Live capture (error $error)."
                    if (startResultSent) {
                        requestRecoverableStop(message)
                    } else {
                        failStart(result, message)
                    }
                }
            },
            handler,
        )
    }

    private fun createRecordingSession(device: CameraDevice, result: MethodChannel.Result) {
        val preview = previewSurface ?: throw IllegalStateException("Flutter preview surface is unavailable.")
        val encoded = encoderSurface ?: throw IllegalStateException("Video encoder input surface is unavailable.")
        val handler = cameraHandler ?: throw IllegalStateException("Camera worker thread is unavailable.")
        val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD)
        builder.addTarget(preview)
        builder.addTarget(encoded)
        builder.set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
        builder.set(
            CaptureRequest.CONTROL_AF_MODE,
            when {
                availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO) ->
                    CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO
                availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_AUTO) ->
                    CaptureRequest.CONTROL_AF_MODE_AUTO
                else -> CaptureRequest.CONTROL_AF_MODE_OFF
            },
        )
        builder.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
        chooseTargetFpsRange()?.let { builder.set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, it) }
        applyZoomToBuilder(builder)
        applyExposureToBuilder(builder)

        synchronized(segmentLock) {
            pendingStartResult = result
            startResultSent = false
            firstSensorTimestampNanos = null
            sensorToElapsedOffsetsNanos.clear()
        }
        device.createCaptureSession(
            listOf(preview, encoded),
            object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(session: CameraCaptureSession) {
                    captureSession = session
                    requestBuilder = builder
                    try {
                        session.setRepeatingRequest(
                            builder.build(),
                            object : CameraCaptureSession.CaptureCallback() {
                                override fun onCaptureStarted(
                                    session: CameraCaptureSession,
                                    request: CaptureRequest,
                                    timestamp: Long,
                                    frameNumber: Long,
                                ) {
                                    if (timestamp <= 0L) return
                                    lastCaptureTimestampNanos = timestamp
                                    if (startResultSent) return
                                    val elapsedNow = SystemClock.elapsedRealtimeNanos()
                                    synchronized(segmentLock) {
                                        if (firstSensorTimestampNanos == null) {
                                            firstSensorTimestampNanos = timestamp
                                        }
                                        if (sensorTimestampSource !=
                                            CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME &&
                                            sensorToElapsedOffsetsNanos.size < 12
                                        ) {
                                            sensorToElapsedOffsetsNanos.add(elapsedNow - timestamp)
                                        }
                                    }
                                    try {
                                        tryCompleteStartFromSensorClock()
                                    } catch (failure: OutOfMemoryError) {
                                        failStart(result, "Android ran out of memory while calibrating Camera2 recording timestamps.")
                                    }
                                }
                            },
                            handler,
                        )
                        active = true
                        recording = true
                        mainHandler.postDelayed({
                            if (!startResultSent) {
                                failStart(
                                    result,
                                    "Camera2 did not provide calibrated sensor timestamps. Strict Live capture stopped to avoid unsynchronized media.",
                                )
                            }
                        }, 5_000L)
                    } catch (failure: OutOfMemoryError) {
                        failStart(result, "Android ran out of memory while starting the Camera2 repeating request.")
                    } catch (failure: Exception) {
                        failStart(result, failure.message ?: "Could not start the Camera2 repeating request.")
                    }
                }

                override fun onConfigureFailed(session: CameraCaptureSession) {
                    session.close()
                    failStart(result, "The camera could not configure simultaneous preview and encoder surfaces.")
                }
            },
            handler,
        )
    }

    private fun tryCompleteStartFromSensorClock() {
        val result: MethodChannel.Result
        val firstSensorTimestamp: Long
        val sensorOffset: Long
        synchronized(segmentLock) {
            if (startResultSent) return
            result = pendingStartResult ?: return
            firstSensorTimestamp = firstSensorTimestampNanos ?: return
            // Wait until the first encoded frame has established the MP4 PTS origin.
            val firstEncodedPtsUs = basePresentationTimeUs ?: return
            sensorOffset = if (
                sensorTimestampSource ==
                    CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME
            ) {
                0L
            } else {
                if (sensorToElapsedOffsetsNanos.size < 12) return
                sensorToElapsedOffsetsNanos.minOrNull() ?: return
            }
            sensorToElapsedRealtimeOffsetNanos = sensorOffset
            videoStartElapsedRealtimeNanos =
                firstEncodedPtsUs * 1000L + sensorToElapsedRealtimeOffsetNanos
            if (videoStartElapsedRealtimeNanos <= 0L) {
                startResultSent = true
                pendingStartResult = null
                mainHandler.post {
                    result.error(
                        "CAMERA2_CLOCK_CALIBRATION_FAILED",
                        "Camera2 returned an invalid sensor-to-system clock mapping.",
                        null,
                    )
                }
                return
            }
            startResultSent = true
            pendingStartResult = null
        }

        mainHandler.post {
            result.success(
                mapOf(
                    "textureId" to (textureEntry?.id() ?: -1L),
                    "width" to previewWidth,
                    "height" to previewHeight,
                    "minimumZoom" to minimumZoom,
                    "maximumZoom" to maximumZoom,
                    "minimumExposure" to minimumExposure,
                    "maximumExposure" to maximumExposure,
                    "exposureStep" to exposureStep,
                    "hasFlash" to (hasFlash && lensFacing == CameraCharacteristics.LENS_FACING_BACK),
                    "rotationDegrees" to outputRotation,
                    "isFrontFacing" to (lensFacing == CameraCharacteristics.LENS_FACING_FRONT),
                    "videoStartElapsedRealtimeNanos" to videoStartElapsedRealtimeNanos,
                    "sensorTimestampSource" to sensorTimestampSource,
                    "clockCalibrationSamples" to sensorToElapsedOffsetsNanos.size,
                    "firstEncodedVideoPtsUs" to (basePresentationTimeUs ?: 0L),
                ),
            )
            emit(mapOf(
                "type" to "cameraStarted",
                "videoStartElapsedRealtimeNanos" to videoStartElapsedRealtimeNanos,
                "sensorTimestampSource" to sensorTimestampSource,
            ))
        }
    }

    private fun chooseTargetFpsRange(): Range<Int>? {
        val characteristics = cameraId?.let { cameraManager.getCameraCharacteristics(it) } ?: return null
        val ranges = characteristics.get(CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES)
            ?: return null
        return ranges.filter { it.upper <= TARGET_FRAME_RATE && it.upper >= 24 }
            .maxByOrNull { it.upper } ?: ranges.maxByOrNull { it.upper }
    }

    private fun drainEncoderLoop(videoEncoder: MediaCodec) {
        try {
            val info = MediaCodec.BufferInfo()
            var eos = false
            while (drainRunning.get() && !eos) {
                val index = videoEncoder.dequeueOutputBuffer(info, ENCODER_DRAIN_TIMEOUT_US)
                when {
                    index == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                    index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        synchronized(segmentLock) { encoderFormat = videoEncoder.outputFormat }
                    }
                    index >= 0 -> {
                        val encoded = videoEncoder.getOutputBuffer(index)
                        if (encoded != null && info.size > 0 &&
                            info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0
                        ) {
                            synchronized(segmentLock) { writeEncodedSample(encoded, info) }
                        }
                        eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                        videoEncoder.releaseOutputBuffer(index, false)
                    }
                    else -> Unit
                }
            }
        } catch (failure: OutOfMemoryError) {
            drainError = "Android ran out of memory while draining Camera2 video. Completed segments will be preserved."
            emit(mapOf("type" to "encoderError", "message" to drainError))
        } catch (failure: Exception) {
            drainError = failure.message ?: "The video encoder failed while writing a segment."
            emit(mapOf("type" to "encoderError", "message" to drainError))
        } finally {
            drainRunning.set(false)
        }
    }

    private fun writeEncodedSample(source: ByteBuffer, info: MediaCodec.BufferInfo) {
        val ptsUs = info.presentationTimeUs
        val switchBoundary = switchBoundaryPtsUs
        if (switchBoundary != null && ptsUs >= switchBoundary) {
            val baseForBoundary = basePresentationTimeUs ?: ptsUs
            val relativeForBoundary = (ptsUs - baseForBoundary).coerceAtLeast(0L)
            closeCurrentSegment(relativeForBoundary)
            switchBoundaryPtsUs = null
        }
        if (basePresentationTimeUs == null) {
            basePresentationTimeUs = ptsUs
            // Camera2's sensor timestamp is propagated to the encoder input
            // Surface. Anchor the session clock to the first encoded frame,
            // not to the method-call/callback arrival time.
            val mappedFrameStart = ptsUs * 1000L + sensorToElapsedRealtimeOffsetNanos
            if (mappedFrameStart > 0L) videoStartElapsedRealtimeNanos = mappedFrameStart
            tryCompleteStartFromSensorClock()
        }
        val base = basePresentationTimeUs ?: ptsUs
        val relativeUs = (ptsUs - base).coerceAtLeast(0L)
        lastPresentationTimeUs = max(lastPresentationTimeUs, ptsUs)
        val keyFrame = info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME != 0
        val current = currentSegment

        if (current == null) {
            if (!keyFrame) return
            startSegment(ptsUs, relativeUs)
        } else if (keyFrame && ptsUs - current.startPtsUs >= SEGMENT_DURATION_US) {
            closeCurrentSegment(relativeUs)
            startSegment(ptsUs, relativeUs)
        }

        val segment = currentSegment ?: return
        val muxer = segmentMuxer ?: return
        val output = source.duplicate()
        output.position(info.offset)
        output.limit(info.offset + info.size)
        val localInfo = MediaCodec.BufferInfo().apply {
            set(0, info.size, (ptsUs - segment.startPtsUs).coerceAtLeast(0L), info.flags)
        }
        muxer.writeSampleData(segmentTrack, output, localInfo)
        segment.endMs = ((relativeUs + FRAME_DURATION_US) / 1000L)
            .coerceAtLeast(segment.startMs + 1)
    }

    private fun startSegment(startPtsUs: Long, startOffsetUs: Long) {
        val directory = segmentDirectory
            ?: throw IllegalStateException("The segment directory is unavailable.")
        val availableBytes = StatFs(directory.absolutePath).availableBytes
        if (!storageWarningSent && availableBytes < STORAGE_WARNING_BYTES) {
            storageWarningSent = true
            emit(mapOf(
                "type" to "storageWarning",
                "availableBytes" to availableBytes,
                "message" to "Recording storage is getting low. Available space: $availableBytes bytes.",
            ))
        }
        if (availableBytes < MIN_FREE_STORAGE_BYTES) {
            val message =
                "Strict Live recording stopped automatically because free storage reached the 512 MB safety reserve. Existing segments will be finalized."
            emit(mapOf(
                "type" to "storageCritical",
                "availableBytes" to availableBytes,
                "message" to message,
            ))
            requestRecoverableStop(message)
            return
        }
        val format = encoderFormat
            ?: throw IllegalStateException("Video encoder did not provide an output format.")
        val file = File(
            directory,
            "video_segment_" + segmentSequence.toString().padStart(6, '0') + ".mp4",
        )
        segmentSequence++
        val muxer = MediaMuxer(file.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        muxer.setOrientationHint(outputRotation)
        segmentTrack = muxer.addTrack(format)
        muxer.start()
        segmentMuxer = muxer
        val startMs = (startOffsetUs / 1000L).coerceAtLeast(0L)
        currentSegment = Segment(file, startPtsUs, startMs, startMs)
        totalSegmentsCreated++
        emit(mapOf("type" to "segmentStarted", "path" to file.absolutePath, "startMs" to startMs))
    }

    private fun closeCurrentSegment(endOffsetUs: Long) {
        val segment = currentSegment ?: return
        val muxer = segmentMuxer
        segmentMuxer = null
        segmentTrack = -1
        var muxerFinalized = false
        try {
            muxer?.stop()
            muxerFinalized = true
        } catch (failure: Exception) {
            drainError = drainError ?: (
                failure.message ?: "A Camera2 segment could not be finalized."
            )
        } finally {
            try { muxer?.release() } catch (_: Exception) {}
        }
        segment.endMs = (endOffsetUs / 1000L).coerceAtLeast(segment.startMs + 1)
        segment.complete = muxerFinalized && segment.file.isFile && segment.file.length() > 0L
        if (!segment.complete) safeDelete(segment.file)
        segment.committed = keepOriginal || overlapsWindow(segment.startMs, segment.endMs)
        segments.add(segment)
        pruneRingSegments(segment.endMs)
        emit(mapOf(
            "type" to "segmentClosed",
            "startMs" to segment.startMs,
            "endMs" to segment.endMs,
            "committed" to segment.committed,
        ))
        currentSegment = null
    }

    private fun overlapsWindow(startMs: Long, endMs: Long): Boolean =
        commitWindows.any { it.endMs > startMs && it.startMs < endMs }

    private fun overlapsPendingWindow(startMs: Long, endMs: Long): Boolean =
        pendingWindows.values.any { it.endMs > startMs && it.startMs < endMs }

    private fun overlapsCommittedWindow(startMs: Long, endMs: Long): Boolean =
        commitWindows.any { it.endMs > startMs && it.startMs < endMs }

    private fun latestTimelineMs(): Long {
        val base = basePresentationTimeUs ?: lastPresentationTimeUs
        return ((lastPresentationTimeUs - base + FRAME_DURATION_US).coerceAtLeast(0L) / 1000L)
    }

    private fun pruneRingSegments(latestEndMs: Long) {
        if (keepOriginal) return
        val cutoff = latestEndMs - ringBufferMs
        val iterator = segments.iterator()
        while (iterator.hasNext()) {
            val segment = iterator.next()
            // The committed-window ledger is authoritative as a second guard:
            // an accepted clip must never be pruned even if segment metadata is stale.
            if (!segment.committed &&
                !overlapsCommittedWindow(segment.startMs, segment.endMs) &&
                !overlapsPendingWindow(segment.startMs, segment.endMs) &&
                segment.endMs < cutoff
            ) {
                safeDelete(segment.file)
                iterator.remove()
                deletedSegmentCount++
            }
        }
    }

    fun pinPendingWindow(
        id: String,
        startMs: Long,
        endMs: Long,
        result: MethodChannel.Result,
    ) {
        if (!recording) {
            result.error("CAMERA2_NOT_RECORDING", "No active Camera2 recording can pin a pending window.", null)
            return
        }
        if (id.isBlank() || id.length > 80 || startMs < 0L || endMs <= startMs) {
            result.error("INVALID_PENDING_WINDOW", "Pending window identity or timing is invalid.", null)
            return
        }
        // A pending line is temporary. Bound its pinned media to the configured
        // rolling horizon plus the maximum 5s pre-roll and 5s post-roll.
        // If the caller exceeds this guard, release only this temporary pin;
        // committed accepted windows remain protected by pruneRingSegments().
        val maximumPendingWindowMs = ringBufferMs.toLong() + MAX_CLIP_CONTEXT_MS
        if (endMs - startMs > maximumPendingWindowMs) {
            synchronized(segmentLock) {
                pendingWindows.remove(id)
                pruneRingSegments(latestTimelineMs())
            }
            result.error(
                "PENDING_WINDOW_TOO_LONG",
                "This pending line exceeded the safe rolling-window duration and was released without accepting it.",
                null,
            )
            return
        }
        synchronized(segmentLock) {
            pendingWindows[id] = CommitWindow(startMs, endMs)
        }
        result.success(null)
    }

    fun acceptWindow(
        id: String,
        startMs: Long,
        endMs: Long,
        result: MethodChannel.Result,
    ) {
        if (!recording) {
            result.error("CAMERA2_NOT_RECORDING", "No active Camera2 recording can accept a clip window.", null)
            return
        }
        if (id.isBlank() || id.length > 80 || startMs < 0L || endMs <= startMs) {
            result.error("INVALID_CLIP_WINDOW", "Accepted window identity or timing is invalid.", null)
            return
        }
        synchronized(segmentLock) {
            pendingWindows.remove(id)
            var mergedStart = startMs
            var mergedEnd = endMs
            val iterator = commitWindows.iterator()
            while (iterator.hasNext()) {
                val existing = iterator.next()
                if (existing.endMs >= mergedStart && existing.startMs <= mergedEnd) {
                    mergedStart = min(mergedStart, existing.startMs)
                    mergedEnd = max(mergedEnd, existing.endMs)
                    iterator.remove()
                }
            }
            commitWindows.add(CommitWindow(mergedStart, mergedEnd))
            segments.filter { it.endMs > mergedStart && it.startMs < mergedEnd }.forEach {
                it.committed = true
            }
            currentSegment?.let {
                if (it.endMs > mergedStart && it.startMs < mergedEnd) it.committed = true
            }
            pruneRingSegments(latestTimelineMs())
        }
        result.success(null)
    }

    fun releasePendingWindow(id: String, result: MethodChannel.Result) {
        if (id.isBlank() || id.length > 80) {
            result.error("INVALID_PENDING_WINDOW", "Pending window identity is invalid.", null)
            return
        }
        synchronized(segmentLock) {
            pendingWindows.remove(id)
            pruneRingSegments(latestTimelineMs())
        }
        result.success(null)
    }

    /** Compatibility API: a direct commit is treated as an accepted window. */
    fun commitWindow(startMs: Long, endMs: Long, result: MethodChannel.Result) {
        acceptWindow("legacy-$startMs-$endMs", startMs, endMs, result)
    }

    fun setZoomLevel(level: Double, result: MethodChannel.Result) {
        if (!level.isFinite() || level < minimumZoom || level > maximumZoom) {
            result.error("INVALID_ZOOM", "Zoom must be within the active camera's reported range.", null)
            return
        }
        currentZoom = level
        updateCaptureRequest(result)
    }

    fun setExposureOffset(ev: Double, result: MethodChannel.Result) {
        if (!ev.isFinite() || exposureStep <= 0.0 ||
            ev < minimumExposure - 0.0001 || ev > maximumExposure + 0.0001
        ) {
            result.error("INVALID_EXPOSURE", "Exposure is unsupported or outside the active camera's EV range.", null)
            return
        }
        exposureOffset = ev
        updateCaptureRequest(result)
    }

    fun setTorchEnabled(enabled: Boolean, result: MethodChannel.Result) {
        if (enabled && (!hasFlash || lensFacing != CameraCharacteristics.LENS_FACING_BACK)) {
            result.error("TORCH_UNAVAILABLE", "The selected camera does not support a torch.", null)
            return
        }
        torchEnabled = enabled
        updateCaptureRequest(result)
    }

    fun focusAndExposeAt(x: Double, y: Double, result: MethodChannel.Result) {
        if (!x.isFinite() || !y.isFinite() || x !in 0.0..1.0 || y !in 0.0..1.0) {
            result.error("INVALID_METERING_POINT", "Focus coordinates must be normalized between 0 and 1.", null)
            return
        }
        val builder = requestBuilder
        val activeBounds = activeArray
        if (builder == null || activeBounds == null) {
            result.error("CAMERA2_NOT_READY", "The camera is not ready for focus metering.", null)
            return
        }
        try {
            val width = max(1, activeBounds.width() / 10)
            val height = max(1, activeBounds.height() / 10)
            val centerX = activeBounds.left + (x * activeBounds.width()).roundToInt()
            val centerY = activeBounds.top + (y * activeBounds.height()).roundToInt()
            val left = (centerX - width / 2).coerceIn(activeBounds.left, activeBounds.right - width)
            val top = (centerY - height / 2).coerceIn(activeBounds.top, activeBounds.bottom - height)
            val region = MeteringRectangle(
                Rect(left, top, left + width, top + height),
                MeteringRectangle.METERING_WEIGHT_MAX,
            )
            val tapFocusMode = when {
                availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_AUTO) ->
                    CaptureRequest.CONTROL_AF_MODE_AUTO
                availableAfModes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO) ->
                    CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO
                else -> null
            }
            if (maxAfRegions > 0 && tapFocusMode != null) {
                builder.set(CaptureRequest.CONTROL_AF_MODE, tapFocusMode)
                builder.set(CaptureRequest.CONTROL_AF_REGIONS, arrayOf(region))
                if (tapFocusMode == CaptureRequest.CONTROL_AF_MODE_AUTO) {
                    builder.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_START)
                }
            }
            if (maxAeRegions > 0) builder.set(CaptureRequest.CONTROL_AE_REGIONS, arrayOf(region))
            val activeSession = captureSession ?: throw IllegalStateException("Camera capture session is not active.")
            activeSession.setRepeatingRequest(builder.build(), null, cameraHandler)
            activeSession.capture(
                builder.build(),
                object : CameraCaptureSession.CaptureCallback() {
                    override fun onCaptureCompleted(
                        session: CameraCaptureSession,
                        request: CaptureRequest,
                        resultData: android.hardware.camera2.TotalCaptureResult,
                    ) {
                        try {
                            if (tapFocusMode == CaptureRequest.CONTROL_AF_MODE_AUTO) {
                                builder.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_IDLE)
                            }
                            session.setRepeatingRequest(builder.build(), null, cameraHandler)
                        } catch (_: Exception) {}
                    }
                },
                cameraHandler,
            )
            result.success(mapOf(
                "focusSupported" to (maxAfRegions > 0 && tapFocusMode != null),
                "exposureSupported" to (maxAeRegions > 0),
            ))
        } catch (failure: OutOfMemoryError) {
            result.error("DEVICE_LOW_MEMORY", "Android ran out of memory while updating camera metering controls.", null)
        } catch (failure: Exception) {
            result.error("METERING_FAILED", failure.message ?: "Could not set the camera focus/exposure point.", null)
        }
    }

    private fun updateCaptureRequest(result: MethodChannel.Result) {
        try {
            val builder = requestBuilder ?: throw IllegalStateException("Camera preview is not active.")
            applyZoomToBuilder(builder)
            applyExposureToBuilder(builder)
            builder.set(
                CaptureRequest.FLASH_MODE,
                if (torchEnabled) CaptureRequest.FLASH_MODE_TORCH else CaptureRequest.FLASH_MODE_OFF,
            )
            val session = captureSession ?: throw IllegalStateException("Camera2 capture session is not active.")
            session.setRepeatingRequest(builder.build(), null, cameraHandler)
            result.success(null)
        } catch (failure: OutOfMemoryError) {
            result.error("DEVICE_LOW_MEMORY", "Android ran out of memory while updating Camera2 controls.", null)
        } catch (failure: Exception) {
            result.error("CAMERA_CONTROL_FAILED", failure.message ?: "Could not update camera controls.", null)
        }
    }

    private fun applyZoomToBuilder(builder: CaptureRequest.Builder) {
        val bounds = activeArray ?: return
        val ratio = currentZoom.coerceIn(minimumZoom, maximumZoom)
        val width = (bounds.width() / ratio).roundToInt().coerceAtLeast(1)
        val height = (bounds.height() / ratio).roundToInt().coerceAtLeast(1)
        val left = bounds.centerX() - width / 2
        val top = bounds.centerY() - height / 2
        builder.set(CaptureRequest.SCALER_CROP_REGION, Rect(left, top, left + width, top + height))
    }

    private fun applyExposureToBuilder(builder: CaptureRequest.Builder) {
        if (exposureStep <= 0.0) return
        builder.set(
            CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION,
            (exposureOffset / exposureStep).roundToInt(),
        )
    }

    private fun requestRecoverableStop(message: String) {
        if (!recording) return
        recording = false
        drainError = drainError ?: message
        emit(mapOf("type" to "cameraError", "message" to message))
        cameraHandler?.post {
            try { captureSession?.stopRepeating() } catch (_: Exception) {}
            try { captureSession?.abortCaptures() } catch (_: Exception) {}
            if (encoderEosSignaled.compareAndSet(false, true)) {
                try {
                    encoder?.signalEndOfInputStream()
                } catch (failure: Exception) {
                    drainError = drainError ?: failure.message
                    drainRunning.set(false)
                }
            }
        }
    }

    fun stopRecording(result: MethodChannel.Result) {
        if (!active) {
            result.error("CAMERA2_NOT_RECORDING", "No Camera2 recording is active.", null)
            return
        }
        val wasRecording = recording
        recording = false
        synchronized(segmentLock) {
            // Unfinished lines are not accepted clips. Keep only accepted windows
            // outside the rolling horizon; the recent ring tail remains as recovery.
            pendingWindows.clear()
            pruneRingSegments(latestTimelineMs())
        }
        if (wasRecording) {
            try { captureSession?.stopRepeating() } catch (_: Exception) {}
            try { captureSession?.abortCaptures() } catch (_: Exception) {}
        }
        try { captureSession?.close() } catch (_: Exception) {}
        captureSession = null

        if (drainRunning.get() && encoderEosSignaled.compareAndSet(false, true)) {
            try {
                encoder?.signalEndOfInputStream()
            } catch (failure: Exception) {
                drainError = drainError ?: failure.message
                drainRunning.set(false)
            }
        }

        Thread({
            try {
                if (!NativeThreadShutdownGuard.joinUntilStopped(
                        drainThread,
                        ENCODER_STOP_TIMEOUT_MS,
                        CAMERA_FAILURE_CLEANUP_TIMEOUT_MS,
                    )
                ) {
                    drainRunning.set(false)
                    throw IllegalStateException("The Camera2 video encoder did not finish within the shutdown limit; cleanup was deferred until its worker exits.")
                }
                synchronized(segmentLock) {
                    val base = basePresentationTimeUs ?: lastPresentationTimeUs
                    val endOffset = (lastPresentationTimeUs - base + FRAME_DURATION_US).coerceAtLeast(1L)
                    closeCurrentSegment(endOffset)
                }
                val durationMs = synchronized(segmentLock) { segments.maxOfOrNull { it.endMs } ?: 0L }
                val retainedSegments = synchronized(segmentLock) {
                    segments.filter { it.complete && it.file.isFile && it.file.length() > 0L }
                        .sortedBy { it.startMs }
                        .map {
                            mapOf(
                                "path" to it.file.absolutePath,
                                "startMs" to it.startMs,
                                "endMs" to it.endMs,
                                "committed" to it.committed,
                            )
                        }
                }
                if (retainedSegments.isEmpty() || durationMs <= 0L) {
                    throw IllegalStateException("No valid MP4 video segments were finalized.")
                }
                val response = mapOf(
                    "videoStartElapsedRealtimeNanos" to videoStartElapsedRealtimeNanos,
                    "durationMs" to durationMs,
                    "segments" to retainedSegments,
                    "totalSegmentCount" to totalSegmentsCreated,
                    "deletedSegmentCount" to deletedSegmentCount,
                    "retainedOriginal" to keepOriginal,
                    "recordingError" to drainError,
                )
                // Codec, camera and texture teardown can block on OEM drivers.
                // Keep it on this finalizer worker, never on Android's UI thread.
                releaseResources(deleteUncommitted = false)
                mainHandler.post { result.success(response) }
            } catch (failure: Exception) {
                if (drainThread?.isAlive == true) {
                    drainRunning.set(false)
                    deferCleanupUntilDrainStopped()
                } else {
                    releaseResources(deleteUncommitted = false)
                }
                mainHandler.post {
                    result.error(
                        "CAMERA2_FINALIZE_FAILED",
                        failure.message ?: "Camera2 segments could not be finalized. Existing segment files were left in the processing directory.",
                        null,
                    )
                }
            }
        }, "strict-camera2-finalize").start()
    }

    private fun failStart(result: MethodChannel.Result, message: String) {
        synchronized(segmentLock) {
            if (startResultSent || !startupCleanupInProgress.compareAndSet(false, true)) {
                return
            }
            startResultSent = true
            pendingStartResult = null
            recording = false
            active = false
            drainError = drainError ?: message
        }

        Thread({
            try {
                val cameraClosed = CountDownLatch(1)
                val handler = cameraHandler
                if (handler != null) {
                    handler.post {
                        try { captureSession?.stopRepeating() } catch (_: Exception) {}
                        try { captureSession?.abortCaptures() } catch (_: Exception) {}
                        try { captureSession?.close() } catch (_: Exception) {}
                        captureSession = null
                        try { cameraDevice?.close() } catch (_: Exception) {}
                        cameraDevice = null
                        cameraClosed.countDown()
                    }
                    cameraClosed.await(CAMERA_FAILURE_CLEANUP_TIMEOUT_MS, java.util.concurrent.TimeUnit.MILLISECONDS)
                }

                if (drainRunning.get() && encoderEosSignaled.compareAndSet(false, true)) {
                    try { encoder?.signalEndOfInputStream() } catch (failure: Exception) {
                        drainError = drainError ?: failure.message
                        drainRunning.set(false)
                    }
                }
                if (!NativeThreadShutdownGuard.joinUntilStopped(
                        drainThread,
                        ENCODER_STOP_TIMEOUT_MS,
                        CAMERA_FAILURE_CLEANUP_TIMEOUT_MS,
                    )
                ) {
                    drainRunning.set(false)
                    deferCleanupUntilDrainStopped()
                    return@Thread
                }

                // Preserve every valid segment written before the startup/runtime
                // failure. Do not prune or delete user-recoverable camera data here.
                synchronized(segmentLock) {
                    val base = basePresentationTimeUs ?: lastPresentationTimeUs
                    val endOffset = (lastPresentationTimeUs - base + FRAME_DURATION_US).coerceAtLeast(1L)
                    try { closeCurrentSegment(endOffset) } catch (failure: Exception) {
                        drainError = drainError ?: failure.message
                    }
                }
                releaseResources(deleteUncommitted = false)
            } catch (failure: Exception) {
                drainError = drainError ?: failure.message
                // Never release the encoder while its drain worker can still use it.
                if (drainThread?.isAlive == true) {
                    drainRunning.set(false)
                    deferCleanupUntilDrainStopped()
                } else {
                    releaseResources(deleteUncommitted = false)
                }
            } finally {
                mainHandler.post {
                    result.error(
                        "CAMERA2_CONFIGURATION_FAILED",
                        message + (drainError?.let { " Recovery detail: $it" } ?: ""),
                        null,
                    )
                }
            }
        }, "strict-camera2-start-failure-cleanup").start()
    }

    private fun releaseResources(deleteUncommitted: Boolean) {
        if (drainThread?.isAlive == true) {
            deferCleanupUntilDrainStopped()
            return
        }
        setKeepScreenOn(false)
        recording = false
        active = false
        drainRunning.set(false)
        try { captureSession?.close() } catch (_: Exception) {}
        captureSession = null
        try { cameraDevice?.close() } catch (_: Exception) {}
        cameraDevice = null
        try { encoderSurface?.release() } catch (_: Exception) {}
        encoderSurface = null
        try { previewSurface?.release() } catch (_: Exception) {}
        previewSurface = null
        try { textureEntry?.release() } catch (_: Exception) {}
        textureEntry = null
        try { encoder?.stop() } catch (_: Exception) {}
        try { encoder?.release() } catch (_: Exception) {}
        encoder = null
        encoderFormat = null
        try { segmentMuxer?.stop() } catch (_: Exception) {}
        try { segmentMuxer?.release() } catch (_: Exception) {}
        segmentMuxer = null
        currentSegment = null
        if (deleteUncommitted) {
            synchronized(segmentLock) {
                segments.filterNot { keepOriginal || it.committed }.forEach { safeDelete(it.file) }
                segments.filter { !it.file.isFile || it.file.length() <= 0L }.forEach { safeDelete(it.file) }
            }
        }
        cameraThread?.quitSafely()
        cameraThread = null
        cameraHandler = null
        requestBuilder = null
    }

    /** Keep the display awake only while this native capture owns the camera. */
    private fun setKeepScreenOn(enabled: Boolean) {
        mainHandler.post {
            try {
                if (enabled) {
                    activity.window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    activity.window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
            } catch (_: Exception) {
                // Display policy must never prevent media finalization or recovery.
            }
        }
    }

    private fun safeDelete(file: File) {
        try { if (file.exists()) file.delete() } catch (_: Exception) {}
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { emitEvent(event) }
    }

    override fun close() {
        active = false
        if (!cleanupPending.compareAndSet(false, true)) return
        val wasRecording = recording
        recording = false
        if (wasRecording) {
            try { captureSession?.stopRepeating() } catch (_: Exception) {}
            try { captureSession?.abortCaptures() } catch (_: Exception) {}
        }
        try { captureSession?.close() } catch (_: Exception) {}
        captureSession = null
        if (drainRunning.get() && encoderEosSignaled.compareAndSet(false, true)) {
            try { encoder?.signalEndOfInputStream() } catch (_: Exception) {}
        }

        // Activity teardown must not block the UI thread while waiting for
        // MediaCodec. Keep draining briefly, then stop and release only after
        // the encoder worker has actually exited.
        Thread({
            var stopped = NativeThreadShutdownGuard.joinUntilStopped(
                drainThread,
                ENCODER_STOP_TIMEOUT_MS,
                CAMERA_FAILURE_CLEANUP_TIMEOUT_MS,
            )
            if (!stopped) {
                drainRunning.set(false)
                drainThread?.interrupt()
                val thread = drainThread
                while (thread?.isAlive == true) {
                    try {
                        thread.join(CAMERA_FAILURE_CLEANUP_TIMEOUT_MS.toLong())
                    } catch (_: InterruptedException) {
                        Thread.currentThread().interrupt()
                        return@Thread
                    }
                }
                stopped = thread?.isAlive != true
            }
            if (!stopped) return@Thread

            try {
                synchronized(segmentLock) {
                    val base = basePresentationTimeUs ?: lastPresentationTimeUs
                    try {
                        closeCurrentSegment(
                            (lastPresentationTimeUs - base + FRAME_DURATION_US).coerceAtLeast(1L),
                        )
                    } catch (_: Exception) {}
                }
                releaseResources(deleteUncommitted = false)
            } finally {
                cleanupPending.set(false)
            }
        }, "strict-camera2-close-cleanup").apply {
            isDaemon = true
            start()
        }
    }

    private fun deferCleanupUntilDrainStopped() {
        if (!cleanupPending.compareAndSet(false, true)) return
        active = false
        recording = false
        drainRunning.set(false)
        drainThread?.interrupt()
        Thread({
            val thread = drainThread
            while (thread?.isAlive == true) {
                try {
                    thread.join(CAMERA_FAILURE_CLEANUP_TIMEOUT_MS.toLong())
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                    return@Thread
                }
            }
            try {
                synchronized(segmentLock) {
                    val base = basePresentationTimeUs ?: lastPresentationTimeUs
                    val endOffset = (lastPresentationTimeUs - base + FRAME_DURATION_US).coerceAtLeast(1L)
                    try { closeCurrentSegment(endOffset) } catch (_: Exception) {}
                }
                releaseResources(deleteUncommitted = false)
            } finally {
                cleanupPending.set(false)
            }
        }, "strict-camera2-deferred-cleanup").apply {
            isDaemon = true
            start()
        }
    }

    private companion object {
        const val TARGET_FRAME_RATE = 30
        const val SEGMENT_DURATION_US = 2_000_000L
        const val FRAME_DURATION_US = 1_000_000L / TARGET_FRAME_RATE
        const val ENCODER_DRAIN_TIMEOUT_US = 10_000L
        const val ENCODER_STOP_TIMEOUT_MS = 20_000L
        const val CAMERA_FAILURE_CLEANUP_TIMEOUT_MS = 5_000L
        const val MIN_FREE_STORAGE_BYTES = 512L * 1024L * 1024L
        const val STORAGE_WARNING_BYTES = 2L * 1024L * 1024L * 1024L
        const val MIN_RING_BUFFER_MS = 10_000
        const val DEFAULT_RING_BUFFER_MS = 20_000
        const val MAX_RING_BUFFER_MS = 60_000
        const val MAX_CLIP_CONTEXT_MS = 10_000L
    }
}
