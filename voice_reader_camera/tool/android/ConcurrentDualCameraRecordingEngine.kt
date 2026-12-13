package com.voicereader.voice_reader_camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.MediaCodec
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.os.Build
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
import java.nio.ByteOrder
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * A single owner for simultaneous front/rear Camera2 capture and GPU composition.
 *
 * Each camera produces into its own SurfaceTexture. One EGL renderer samples both
 * external textures and writes the composed frame to the MediaCodec input Surface
 * and to one Flutter preview texture. MediaMuxer writes one MP4 video track.
 *
 * A microphone AudioRecord source is encoded as AAC-LC and muxed with the composed
 * H.264 video track. Both encoder formats must be registered before the MP4 muxer starts.
 * Audio PTS advances from captured PCM sample counts; video and audio share a zero-based
 * timeline. Pause stops both camera requests and microphone capture; resume continues
 * both timelines without including the paused interval. The Flutter recording-screen
 * integration, fallback and lifecycle recovery are maintained by the host app.
 */
class ConcurrentDualCameraRecordingEngine(
    private val activity: Activity,
    private val textureRegistry: TextureRegistry,
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : AutoCloseable {
    private val context: Context = activity.applicationContext
    private val cameraManager =
        context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private val mainHandler = Handler(activity.mainLooper)

    private var workerThread: HandlerThread? = null
    private var worker: Handler? = null
    private var frontDevice: CameraDevice? = null
    private var backDevice: CameraDevice? = null
    private var frontSession: CameraCaptureSession? = null
    private var backSession: CameraCaptureSession? = null
    private var frontRecordRequest: CaptureRequest? = null
    private var backRecordRequest: CaptureRequest? = null
    private var frontInputSurface: Surface? = null
    private var backInputSurface: Surface? = null
    private var previewEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var compositor: DualCameraGlCompositor? = null

    private var encoder: MediaCodec? = null
    private var encoderInputSurface: Surface? = null
    private var audioEncoder: MediaCodec? = null
    private var audioRecord: AudioRecord? = null
    private var audioInputThread: Thread? = null
    private var audioDrainThread: Thread? = null
    private val audioInputRunning = AtomicBoolean(false)
    private val audioDrainRunning = AtomicBoolean(false)
    private var muxer: MediaMuxer? = null
    private var muxerTrack = -1
    private var audioMuxerTrack = -1
    @Volatile private var muxerStarted = false
    private val muxerLock = Object()
    private var drainThread: Thread? = null
    private val drainRunning = AtomicBoolean(false)
    private val cleanupPending = AtomicBoolean(false)
    private val frameCount = AtomicLong(0L)

    @Volatile private var active = false
    @Volatile private var recording = false
    @Volatile private var paused = false
    @Volatile private var audioNextPresentationTimeUs = 0L
    private var pauseStartedNanos = 0L
    @Volatile private var totalPausedNanos = 0L
    @Volatile private var fatalError: String? = null
    private var startResult: MethodChannel.Result? = null
    private var stopResult: MethodChannel.Result? = null
    private var outputFile: File? = null
    private var startedAtNanos = 0L
    private var outputWidth = DEFAULT_OUTPUT_WIDTH
    private var outputHeight = DEFAULT_OUTPUT_HEIGHT
    private var layout = LAYOUT_SPLIT
    private var cropMode = CROP_FIT
    private var pipScale = 0.34f
    private var pipX = 0.98f
    private var pipY = 0.98f
    private var frontCameraId: String? = null
    private var backCameraId: String? = null
    private var frontStreamSize: Size? = null
    private var backStreamSize: Size? = null
    private var configuredSessionCount = 0
    private var openedCameraCount = 0
    private val resultLock = Any()
    private val storageMonitor = object : Runnable {
        override fun run() {
            if (!active || !recording || paused) return
            val freeBytes = try {
                availableOutputStorageBytes()
            } catch (failure: Exception) {
                failActive(
                    "STORAGE_CHECK_FAILED",
                    failure.message ?: "Available recording storage could not be checked during dual-camera capture.",
                )
                return
            }
            if (freeBytes < MIN_FREE_STORAGE_BYTES) {
                failActive(
                    "INSUFFICIENT_STORAGE",
                    "Dual-camera recording stopped before the remaining app storage fell below the 512 MB safety reserve. The partial recording was preserved.",
                )
                return
            }
            worker?.postDelayed(this, STORAGE_CHECK_INTERVAL_MS)
        }
    }

    fun startRecording(
        outputPath: String,
        requestedLayout: String,
        requestedAspectRatio: Float,
        requestedCropMode: String,
        requestedPipScale: Float,
        requestedPipX: Float,
        requestedPipY: Float,
        result: MethodChannel.Result,
    ) {
        if (cleanupPending.get()) {
            result.error("DUAL_CAMERA_CLEANUP_IN_PROGRESS", "The previous dual-camera session is still releasing native resources. Retry after cleanup completes.", null)
            return
        }
        if (active || startResult != null) {
            result.error("DUAL_CAMERA_ALREADY_ACTIVE", "A simultaneous dual-camera recording is already active.", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            result.error("DUAL_CAMERA_API_UNSUPPORTED", "Simultaneous front/rear capture requires Android 11 (API 30) or newer.", null)
            return
        }
        if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            result.error("CAMERA_PERMISSION_REQUIRED", "Camera permission has not been granted.", null)
            return
        }
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("MICROPHONE_PERMISSION_REQUIRED", "Microphone permission has not been granted.", null)
            return
        }
        if (outputPath.isBlank()) {
            result.error("INVALID_OUTPUT_PATH", "A private MP4 output path is required.", null)
            return
        }
        if (requestedLayout !in setOf(LAYOUT_SPLIT, LAYOUT_PIP)) {
            result.error("INVALID_DUAL_CAMERA_LAYOUT", "Layout must be 'split' or 'pip'.", null)
            return
        }
        if (!requestedAspectRatio.isFinite() || requestedAspectRatio < 0.25f || requestedAspectRatio > 4f) {
            result.error("INVALID_ASPECT_RATIO", "The requested dual-camera output ratio is invalid.", null)
            return
        }
        if (requestedCropMode !in setOf(CROP_FIT, CROP_FILL)) {
            result.error("INVALID_CROP_MODE", "Crop mode must be fit or fill.", null)
            return
        }
        if (!requestedPipScale.isFinite() || requestedPipScale !in 0.18f..0.48f ||
            !requestedPipX.isFinite() || requestedPipX !in 0.02f..0.98f ||
            !requestedPipY.isFinite() || requestedPipY !in 0.02f..0.98f) {
            result.error("INVALID_PIP_LAYOUT", "PiP size or position is outside its supported range.", null)
            return
        }

        val output = File(outputPath)
        val canonicalOutput = try {
            output.canonicalFile
        } catch (failure: Exception) {
            result.error("INVALID_OUTPUT_PATH", "The output path could not be resolved safely.", null)
            return
        }
        val privateRoot = try {
            File(context.applicationInfo.dataDir).canonicalPath + File.separator
        } catch (failure: Exception) {
            result.error("PRIVATE_STORAGE_UNAVAILABLE", "The app-private storage location could not be verified.", null)
            return
        }
        if (!canonicalOutput.path.startsWith(privateRoot)) {
            result.error("OUTPUT_NOT_PRIVATE", "Dual-camera output must be written inside the app-private storage directory.", null)
            return
        }
        if (!canonicalOutput.name.endsWith(".mp4", ignoreCase = true)) {
            result.error("INVALID_OUTPUT_EXTENSION", "Dual-camera output must use the .mp4 extension.", null)
            return
        }
        if (canonicalOutput.exists()) {
            result.error("OUTPUT_ALREADY_EXISTS", "The output file already exists; choose a new private file path.", null)
            return
        }
        val parent = canonicalOutput.parentFile
        if (parent == null || (!parent.exists() && !parent.mkdirs()) || !parent.isDirectory) {
            result.error("OUTPUT_DIRECTORY_UNAVAILABLE", "Could not prepare the private output directory.", null)
            return
        }
        val freeBytes = try {
            StatFs(parent.absolutePath).availableBytes
        } catch (failure: Exception) {
            result.error("STORAGE_CHECK_FAILED", "Available recording storage could not be checked.", null)
            return
        }
        if (freeBytes < MIN_FREE_STORAGE_BYTES) {
            result.error(
                "INSUFFICIENT_STORAGE",
                "Dual-camera recording requires at least 512 MB of free app storage.",
                null,
            )
            return
        }

        worker?.removeCallbacks(storageMonitor)
        startResult = result
        outputFile = output
        layout = requestedLayout
        cropMode = requestedCropMode
        pipScale = requestedPipScale
        pipX = requestedPipX
        pipY = requestedPipY
        val safeRatio = if (requestedAspectRatio <= 0f) (16f / 9f) else requestedAspectRatio
        if (safeRatio > 1.001f) {
            outputWidth = 1280
            outputHeight = ((outputWidth / safeRatio).toInt() / 2) * 2
        } else if (safeRatio < 0.999f) {
            outputHeight = 1280
            outputWidth = ((outputHeight * safeRatio).toInt() / 2) * 2
        } else {
            outputWidth = 720
            outputHeight = 720
        }
        // Keep the long edge at 720p-class for every supported aspect ratio.
        // A malformed ultra-tall ratio must not silently allocate a 2K/4K canvas.
        outputWidth = outputWidth.coerceIn(270, 1280)
        outputHeight = outputHeight.coerceIn(270, 1280)
        active = true
        recording = true
        paused = false
        pauseStartedNanos = 0L
        totalPausedNanos = 0L
        fatalError = null
        frameCount.set(0L)
        configuredSessionCount = 0
        openedCameraCount = 0

        workerThread = HandlerThread("concurrent-dual-camera").apply { start() }
        worker = Handler(workerThread!!.looper)
        worker?.post {
            try {
                initializePipeline()
                openConcurrentPair()
                worker?.postDelayed({
                    if (startResult != null) {
                        failStart(
                            "DUAL_CAMERA_START_TIMEOUT",
                            "Both cameras did not configure within 12 seconds. No recording was saved.",
                        )
                    }
                }, START_TIMEOUT_MS)
            } catch (failure: OutOfMemoryError) {
                failStart(
                    "DEVICE_LOW_MEMORY",
                    "Android ran out of memory while preparing simultaneous camera recording. The app will release any initialized resources; use the single-camera recorder on this device.",
                )
            } catch (failure: Exception) {
                failStart(
                    "DUAL_CAMERA_START_FAILED",
                    failure.message ?: "Could not initialize simultaneous camera recording.",
                )
            }
        }
    }

    private fun initializePipeline() {
        val pair = findConcurrentFrontRearPair()
            ?: throw IllegalStateException("Android does not advertise a concurrent front/rear camera pair.")
        frontCameraId = pair.first
        backCameraId = pair.second

        frontStreamSize = chooseCameraStreamSize(pair.first)
        backStreamSize = chooseCameraStreamSize(pair.second)
        val frontSize = frontStreamSize
            ?: throw IllegalStateException("The front camera has no supported SurfaceTexture output size.")
        val backSize = backStreamSize
            ?: throw IllegalStateException("The rear camera has no supported SurfaceTexture output size.")

        configureVideoEncoder()
        configureAudioCapture()
        val preview = textureRegistry.createSurfaceTexture()
        previewEntry = preview
        preview.surfaceTexture().setDefaultBufferSize(outputWidth, outputHeight)
        previewSurface = Surface(preview.surfaceTexture())

        val renderer = DualCameraGlCompositor(
            encoderSurface = encoderInputSurface
                ?: throw IllegalStateException("Video encoder input surface is unavailable."),
            previewSurface = previewSurface
                ?: throw IllegalStateException("Composed preview surface is unavailable."),
            frontSize = frontSize,
            backSize = backSize,
            outputWidth = outputWidth,
            outputHeight = outputHeight,
            layout = layout,
            cropMode = cropMode,
            pipScale = pipScale,
            pipX = pipX,
            pipY = pipY,
            onFrameRendered = { firstVideoFrameElapsedNanos ->
                frameCount.incrementAndGet()
                worker?.post { completeStartAfterFirstFrame(firstVideoFrameElapsedNanos) }
            },
            onFatalError = { message ->
                worker?.post { failActive("DUAL_CAMERA_RENDER_FAILED", message) }
            },
        )
        compositor = renderer
        val inputSurfaces = renderer.start()
        frontInputSurface = inputSurfaces.first
        backInputSurface = inputSurfaces.second
        startEncoderDrain()
    }

    private fun configureVideoEncoder() {
        val output = outputFile ?: throw IllegalStateException("Output file is unavailable.")
        val videoFormat = MediaFormat.createVideoFormat(
            MediaFormat.MIMETYPE_VIDEO_AVC,
            outputWidth,
            outputHeight,
        ).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface,
            )
            setInteger(MediaFormat.KEY_BIT_RATE, DEFAULT_BIT_RATE)
            setInteger(MediaFormat.KEY_FRAME_RATE, DEFAULT_FRAME_RATE)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                setInteger(MediaFormat.KEY_BITRATE_MODE, MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_VBR)
            }
        }
        val videoEncoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        // Publish ownership immediately so every later setup failure is covered
        // by cleanupWithoutFinalize(), including configure/surface/start errors.
        encoder = videoEncoder
        videoEncoder.configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        encoderInputSurface = videoEncoder.createInputSurface()
        videoEncoder.start()
        muxer = MediaMuxer(output.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    private fun configureAudioCapture() {
        val sampleRate = AUDIO_SAMPLE_RATE
        val channelConfig = AudioFormat.CHANNEL_IN_MONO
        val minBuffer = AudioRecord.getMinBufferSize(
            sampleRate,
            channelConfig,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minBuffer <= 0) throw IllegalStateException("The microphone does not support the required PCM audio format.")
        val bufferSize = max(minBuffer * 2, AUDIO_PCM_CHUNK_BYTES)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            sampleRate,
            channelConfig,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferSize,
        )
        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            throw IllegalStateException("Android could not initialize microphone capture.")
        }
        val format = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, AUDIO_BIT_RATE)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, bufferSize)
        }
        val codec = try {
            MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        } catch (failure: Exception) {
            recorder.release()
            throw failure
        }
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
        } catch (failure: Exception) {
            codec.release()
            recorder.release()
            throw failure
        }
        audioRecord = recorder
        audioEncoder = codec
    }

    private fun startAudioPipelines() {
        val recorder = audioRecord ?: throw IllegalStateException("Microphone recorder is unavailable.")
        val codec = audioEncoder ?: throw IllegalStateException("AAC encoder is unavailable.")
        audioInputRunning.set(true)
        audioDrainRunning.set(true)
        audioNextPresentationTimeUs = 0L
        recorder.startRecording()
        if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
            throw IllegalStateException("Android did not start microphone capture.")
        }
        // Anchor the first captured PCM sample to the same elapsed-realtime
        // origin used by the composed video track, then advance by sample count.
        audioNextPresentationTimeUs =
            ((SystemClock.elapsedRealtimeNanos() - startedAtNanos).coerceAtLeast(0L) / 1_000L)
        audioInputThread = Thread({
            try {
                val pcm = ByteArray(AUDIO_PCM_CHUNK_BYTES)
                while (audioInputRunning.get()) {
                    if (paused) {
                        try { Thread.sleep(12L) } catch (_: InterruptedException) { Thread.currentThread().interrupt(); break }
                        continue
                    }
                    if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                        try {
                            recorder.startRecording()
                        } catch (failure: OutOfMemoryError) {
                            if (audioInputRunning.get() && !paused) {
                                worker?.post {
                                    failActive(
                                        "DEVICE_LOW_MEMORY",
                                        "Android ran out of memory while restarting dual-camera microphone capture.",
                                    )
                                }
                            }
                            break
                        } catch (failure: Exception) {
                            if (audioInputRunning.get() && !paused) throw failure
                        }
                        if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) continue
                    }
                    val count = recorder.read(pcm, 0, pcm.size, AudioRecord.READ_BLOCKING)
                    if (count <= 0) {
                        if (!paused && audioInputRunning.get()) throw IllegalStateException("Microphone PCM capture failed (code $count).")
                        continue
                    }
                    var offset = 0
                    while (offset < count && audioInputRunning.get() && !paused) {
                        val inputIndex = codec.dequeueInputBuffer(AUDIO_CODEC_TIMEOUT_US)
                        if (inputIndex < 0) continue
                        if (paused || !audioInputRunning.get()) {
                            codec.queueInputBuffer(inputIndex, 0, 0, audioNextPresentationTimeUs, 0)
                            break
                        }
                        val input = codec.getInputBuffer(inputIndex)
                            ?: throw IllegalStateException("AAC encoder input buffer is unavailable.")
                        input.clear()
                        val chunk = min(count - offset, input.remaining())
                        input.put(pcm, offset, chunk)
                        codec.queueInputBuffer(inputIndex, 0, chunk, audioNextPresentationTimeUs, 0)
                        audioNextPresentationTimeUs += (chunk.toLong() * 1_000_000L) /
                            (AUDIO_SAMPLE_RATE.toLong() * 2L)
                        offset += chunk
                    }
                }
            } catch (failure: OutOfMemoryError) {
                if (audioInputRunning.get() && !paused) {
                    worker?.post {
                        failActive(
                            "DEVICE_LOW_MEMORY",
                            "Android ran out of memory during dual-camera microphone capture. The recording will be stopped safely.",
                        )
                    }
                }
            } catch (failure: Exception) {
                if (audioInputRunning.get() && !paused) {
                    worker?.post { failActive("DUAL_CAMERA_AUDIO_CAPTURE_FAILED", failure.message ?: "Microphone capture failed.") }
                }
            }
        }, "dual-camera-audio-input").apply { isDaemon = true; start() }
        audioDrainThread = Thread({
            var eos = false
            try {
                val info = MediaCodec.BufferInfo()
                while (audioDrainRunning.get() && !eos) {
                    val index = codec.dequeueOutputBuffer(info, DRAIN_TIMEOUT_US)
                    when {
                        index == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                        index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            synchronized(muxerLock) {
                                if (audioMuxerTrack >= 0) throw IllegalStateException("AAC encoder changed its output format more than once.")
                                audioMuxerTrack = muxer?.addTrack(codec.outputFormat)
                                    ?: throw IllegalStateException("MP4 muxer is unavailable for audio.")
                                startMuxerIfReadyLocked()
                            }
                        }
                        index >= 0 -> {
                            val buffer = codec.getOutputBuffer(index)
                            if (buffer != null && info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                                awaitMuxerStarted()
                                synchronized(muxerLock) {
                                    buffer.position(info.offset)
                                    buffer.limit(info.offset + info.size)
                                    muxer?.writeSampleData(audioMuxerTrack, buffer, info)
                                }
                            }
                            eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                            codec.releaseOutputBuffer(index, false)
                        }
                    }
                }
            } catch (failure: OutOfMemoryError) {
                worker?.post {
                    failActive(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while draining dual-camera audio. The recording will be stopped safely.",
                    )
                }
            } catch (failure: Exception) {
                worker?.post { failActive("DUAL_CAMERA_AUDIO_ENCODER_FAILED", failure.message ?: "AAC encoding failed.") }
            } finally { audioDrainRunning.set(false) }
        }, "dual-camera-audio-drain").apply { isDaemon = true; start() }
    }

    private fun startMuxerIfReadyLocked() {
        if (!muxerStarted && muxerTrack >= 0 && audioMuxerTrack >= 0) {
            muxer?.start() ?: throw IllegalStateException("MP4 muxer is unavailable.")
            muxerStarted = true
            muxerLock.notifyAll()
        }
    }

    private fun awaitMuxerStarted() {
        synchronized(muxerLock) {
            val deadline = SystemClock.elapsedRealtime() + MUXER_START_TIMEOUT_MS
            while (!muxerStarted && active && SystemClock.elapsedRealtime() < deadline) {
                muxerLock.wait(100L)
            }
            if (!muxerStarted) throw IllegalStateException("MP4 muxer did not receive both audio and video formats in time.")
        }
    }

    private fun findConcurrentFrontRearPair(): Pair<String, String>? {
        val ids = cameraManager.cameraIdList
        val frontIds = mutableSetOf<String>()
        val backIds = mutableSetOf<String>()
        val realtimeTimestampIds = mutableSetOf<String>()
        ids.forEach { id ->
            val characteristics = cameraManager.getCameraCharacteristics(id)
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
        return ConcurrentCameraPairPolicy.selectRealtimePair(
            concurrentGroups = cameraManager.concurrentCameraIds,
            frontCameraIds = frontIds,
            backCameraIds = backIds,
            realtimeTimestampCameraIds = realtimeTimestampIds,
        )
    }

    private fun availableOutputStorageBytes(): Long {
        val parent = outputFile?.parentFile
            ?: throw IllegalStateException("The private dual-camera output directory is unavailable.")
        if (!parent.isDirectory) {
            throw IllegalStateException("The private dual-camera output directory is no longer available.")
        }
        return StatFs(parent.absolutePath).availableBytes
    }

    private fun chooseCameraStreamSize(cameraId: String): Size {
        val characteristics = cameraManager.getCameraCharacteristics(cameraId)
        val map = characteristics.get(
            CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP,
        ) ?: throw IllegalStateException("Camera $cameraId has no stream configuration map.")
        val choices = map.getOutputSizes(SurfaceTexture::class.java)?.toList().orEmpty()
        if (choices.isEmpty()) {
            throw IllegalStateException("Camera $cameraId cannot output to a GPU SurfaceTexture.")
        }
        val bounded = choices.filter {
            it.width <= MAX_INPUT_WIDTH && it.height <= MAX_INPUT_HEIGHT &&
                it.width >= MIN_INPUT_WIDTH && it.height >= MIN_INPUT_HEIGHT
        }
        val sixteenByNine = bounded.filter {
            abs((it.width.toDouble() / it.height) - TARGET_ASPECT_RATIO) <= MAX_ASPECT_ERROR
        }
        return sixteenByNine.maxByOrNull { it.width.toLong() * it.height }
            ?: bounded.maxByOrNull { it.width.toLong() * it.height }
            ?: choices.filter { it.width <= MAX_INPUT_WIDTH && it.height <= MAX_INPUT_HEIGHT }
                .maxByOrNull { it.width.toLong() * it.height }
            ?: throw IllegalStateException(
                "Camera $cameraId has no supported input stream at or below the dual-camera 720p safety limit. Use the normal single-camera recorder on this device.",
            )
    }

    private fun openConcurrentPair() {
        val handler = worker ?: throw IllegalStateException("Camera worker thread is unavailable.")
        val frontId = frontCameraId ?: throw IllegalStateException("Front camera identity is missing.")
        val backId = backCameraId ?: throw IllegalStateException("Rear camera identity is missing.")

        cameraManager.openCamera(frontId, cameraStateCallback(isFront = true), handler)
        cameraManager.openCamera(backId, cameraStateCallback(isFront = false), handler)
    }

    private fun cameraStateCallback(isFront: Boolean) = object : CameraDevice.StateCallback() {
        override fun onOpened(camera: CameraDevice) {
            if (!active) {
                camera.close()
                return
            }
            if (isFront) frontDevice = camera else backDevice = camera
            openedCameraCount++
            if (openedCameraCount == 2) configureBothCaptureSessions()
        }

        override fun onDisconnected(camera: CameraDevice) {
            camera.close()
            failActive(
                "DUAL_CAMERA_DISCONNECTED",
                "One camera disconnected during simultaneous capture. The recording is being finalized if possible.",
            )
        }

        override fun onError(camera: CameraDevice, error: Int) {
            camera.close()
            failActive(
                "DUAL_CAMERA_OPEN_ERROR",
                "Camera2 failed to open one of the concurrent cameras (error $error).",
            )
        }
    }

    private fun configureBothCaptureSessions() {
        try {
            val handler = worker ?: throw IllegalStateException("Camera worker thread is unavailable.")
            val front = frontDevice ?: throw IllegalStateException("Front camera did not open.")
            val back = backDevice ?: throw IllegalStateException("Rear camera did not open.")
            val frontSurface = frontInputSurface ?: throw IllegalStateException("Front GPU input surface is unavailable.")
            val backSurface = backInputSurface ?: throw IllegalStateException("Rear GPU input surface is unavailable.")

            front.createCaptureSession(
                listOf(frontSurface),
                captureSessionCallback(isFront = true),
                handler,
            )
            back.createCaptureSession(
                listOf(backSurface),
                captureSessionCallback(isFront = false),
                handler,
            )
        } catch (failure: OutOfMemoryError) {
            failStart(
                "DEVICE_LOW_MEMORY",
                "Android ran out of memory while configuring the concurrent camera sessions. Use the single-camera recorder on this device.",
            )
        } catch (failure: Exception) {
            failStart(
                "DUAL_CAMERA_SESSION_FAILED",
                failure.message ?: "Could not configure both concurrent Camera2 sessions.",
            )
        }
    }

    private fun captureSessionCallback(isFront: Boolean) =
        object : CameraCaptureSession.StateCallback() {
            override fun onConfigured(session: CameraCaptureSession) {
                if (!active) {
                    session.close()
                    return
                }
                try {
                    val device = (if (isFront) frontDevice else backDevice)
                        ?: throw IllegalStateException("A concurrent camera device was released.")
                    val target = (if (isFront) frontInputSurface else backInputSurface)
                        ?: throw IllegalStateException("A camera GPU input surface was released.")
                    val request = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD).apply {
                        addTarget(target)
                        set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
                        set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
                        chooseFpsRange(device)?.let {
                            set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, it)
                        }
                    }
                    val builtRequest = request.build()
                    session.setRepeatingRequest(builtRequest, null, worker)
                    if (isFront) {
                        frontSession = session
                        frontRecordRequest = builtRequest
                    } else {
                        backSession = session
                        backRecordRequest = builtRequest
                    }
                    configuredSessionCount++
                    if (configuredSessionCount == 2) onBothSessionsReady()
                } catch (failure: OutOfMemoryError) {
                    session.close()
                    failStart(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while starting a concurrent camera session. Use the single-camera recorder on this device.",
                    )
                } catch (failure: Exception) {
                    session.close()
                    failStart(
                        "DUAL_CAMERA_SESSION_START_FAILED",
                        failure.message ?: "Could not start both camera capture sessions.",
                    )
                }
            }

            override fun onConfigureFailed(session: CameraCaptureSession) {
                session.close()
                failStart(
                    "DUAL_CAMERA_CONFIGURATION_REJECTED",
                    "Android rejected a concurrent camera stream combination. Use the existing single-camera recorder on this device.",
                )
            }
        }

    private fun chooseFpsRange(device: CameraDevice): Range<Int>? {
        val id = device.id
        val ranges = cameraManager.getCameraCharacteristics(id).get(
            CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES,
        ).orEmpty()
        return ranges
            .filter { it.lower <= DEFAULT_FRAME_RATE && it.upper >= DEFAULT_FRAME_RATE }
            .minByOrNull { it.upper - it.lower }
    }

    private fun onBothSessionsReady() {
        emit(mapOf("type" to "sessionsConfigured", "layout" to layout))
    }

    /** Do not report Start as successful until both camera streams have supplied a frame. */
    private fun completeStartAfterFirstFrame(firstVideoFrameElapsedNanos: Long) {
        if (!active || frameCount.get() <= 0L || firstVideoFrameElapsedNanos <= 0L) return
        val result = synchronized(resultLock) {
            val pending = startResult
            startResult = null
            pending
        } ?: return
        // Use the exact first composed video-frame origin for the audio PTS
        // offset. Starting the microphone after the first frame must not shift
        // its samples back to zero and introduce an A/V sync error.
        startedAtNanos = firstVideoFrameElapsedNanos
        try {
            startAudioPipelines()
        } catch (failure: OutOfMemoryError) {
            val message = "Android ran out of memory while starting dual-camera audio capture. Use the single-camera recorder on this device."
            mainHandler.post { result.error("DEVICE_LOW_MEMORY", message, null) }
            failActive("DEVICE_LOW_MEMORY", message)
            return
        } catch (failure: Exception) {
            val message = failure.message ?: "Could not start synchronized microphone capture."
            mainHandler.post {
                result.error("DUAL_CAMERA_AUDIO_START_FAILED", message, null)
            }
            failActive("DUAL_CAMERA_AUDIO_START_FAILED", message)
            return
        }
        worker?.removeCallbacks(storageMonitor)
        worker?.postDelayed(storageMonitor, STORAGE_CHECK_INTERVAL_MS)
        mainHandler.post {
            result.success(
                mapOf(
                    "textureId" to (previewEntry?.id() ?: -1L),
                    "width" to outputWidth,
                    "height" to outputHeight,
                    "frontCameraId" to frontCameraId,
                    "backCameraId" to backCameraId,
                    "frontStreamWidth" to (frontStreamSize?.width ?: 0),
                    "frontStreamHeight" to (frontStreamSize?.height ?: 0),
                    "backStreamWidth" to (backStreamSize?.width ?: 0),
                    "backStreamHeight" to (backStreamSize?.height ?: 0),
                    "layout" to layout,
                    "hasAudio" to true,
                    "videoStartElapsedRealtimeNanos" to startedAtNanos,
                ),
            )
        }
        emit(mapOf(
            "type" to "started",
            "layout" to layout,
            "width" to outputWidth,
            "height" to outputHeight,
            "hasAudio" to true,
            "firstComposedFrame" to true,
        ))
    }

    private fun startEncoderDrain() {
        val codec = encoder ?: throw IllegalStateException("Video encoder is unavailable.")
        drainRunning.set(true)
        drainThread = Thread({
            var eos = false
            try {
                val info = MediaCodec.BufferInfo()
                while (drainRunning.get() && !eos) {
                    val index = codec.dequeueOutputBuffer(info, DRAIN_TIMEOUT_US)
                    when {
                        index == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                        index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            synchronized(muxerLock) {
                                if (muxerTrack >= 0) throw IllegalStateException("Video encoder changed its output format more than once.")
                                muxerTrack = muxer?.addTrack(codec.outputFormat)
                                    ?: throw IllegalStateException("MP4 muxer is unavailable.")
                                startMuxerIfReadyLocked()
                            }
                        }
                        index >= 0 -> {
                            val buffer = codec.getOutputBuffer(index)
                            if (buffer != null && info.size > 0 &&
                                info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0
                            ) {
                                awaitMuxerStarted()
                                synchronized(muxerLock) {
                                    buffer.position(info.offset)
                                    buffer.limit(info.offset + info.size)
                                    muxer?.writeSampleData(muxerTrack, buffer, info)
                                }
                            }
                            eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                            codec.releaseOutputBuffer(index, false)
                        }
                    }
                }
            } catch (failure: OutOfMemoryError) {
                worker?.post {
                    failActive(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while draining dual-camera video. The recording will be stopped safely.",
                    )
                }
            } catch (failure: Exception) {
                worker?.post {
                    failActive(
                        "DUAL_CAMERA_ENCODER_FAILED",
                        failure.message ?: "The composed video encoder failed.",
                    )
                }
            } finally {
                drainRunning.set(false)
            }
        }, "dual-camera-video-drain").apply {
            isDaemon = true
            start()
        }
    }

    fun stopRecording(result: MethodChannel.Result) {
        if (!active) {
            result.error("DUAL_CAMERA_NOT_RECORDING", "No simultaneous dual-camera recording is active.", null)
            return
        }
        if (stopResult != null) {
            result.error("DUAL_CAMERA_STOP_BUSY", "The dual-camera recording is already being finalized.", null)
            return
        }
        stopResult = result
        worker?.post { finalizeRecording(fatalError) }
            ?: result.error("DUAL_CAMERA_NOT_READY", "The dual-camera worker thread is unavailable.", null)
    }

    fun pauseRecording(result: MethodChannel.Result) {
        val handler = worker
        if (!active || !recording) {
            result.error("DUAL_CAMERA_NOT_RECORDING", "There is no active dual-camera recording to pause.", null)
            return
        }
        if (paused) {
            result.error("DUAL_CAMERA_ALREADY_PAUSED", "The dual-camera recording is already paused.", null)
            return
        }
        handler?.post {
            try {
                handler?.removeCallbacks(storageMonitor)
                frontSession?.stopRepeating()
                backSession?.stopRepeating()
                paused = true
                pauseStartedNanos = SystemClock.elapsedRealtimeNanos()
                try { audioRecord?.stop() } catch (_: Exception) {}
                compositor?.setRecordingPaused(true)
                emit(mapOf("type" to "paused"))
                mainHandler.post { result.success(null) }
            } catch (failure: OutOfMemoryError) {
                failActive("DEVICE_LOW_MEMORY", "Android ran out of memory while pausing dual-camera capture.")
                mainHandler.post { result.error("DEVICE_LOW_MEMORY", "Android ran out of memory while pausing dual-camera capture.", null) }
            } catch (failure: Exception) {
                failActive("DUAL_CAMERA_PAUSE_FAILED", failure.message ?: "Could not pause both camera streams.")
                mainHandler.post { result.error("DUAL_CAMERA_PAUSE_FAILED", failure.message, null) }
            }
        } ?: result.error("DUAL_CAMERA_NOT_READY", "The dual-camera worker thread is unavailable.", null)
    }

    fun resumeRecording(result: MethodChannel.Result) {
        val handler = worker
        if (!active || !recording || !paused) {
            result.error("DUAL_CAMERA_NOT_PAUSED", "The dual-camera recording is not paused.", null)
            return
        }
        handler?.post {
            try {
                val freeBytes = availableOutputStorageBytes()
                if (freeBytes < MIN_FREE_STORAGE_BYTES) {
                    val message = "Dual-camera recording cannot resume because the 512 MB app-storage safety reserve is no longer available."
                    failActive("INSUFFICIENT_STORAGE", message)
                    mainHandler.post { result.error("INSUFFICIENT_STORAGE", message, null) }
                    return@post
                }
                val front = frontSession ?: throw IllegalStateException("Front camera session is unavailable.")
                val back = backSession ?: throw IllegalStateException("Rear camera session is unavailable.")
                front.setRepeatingRequest(
                    frontRecordRequest ?: throw IllegalStateException("Front camera request is unavailable."),
                    null,
                    worker,
                )
                back.setRepeatingRequest(
                    backRecordRequest ?: throw IllegalStateException("Rear camera request is unavailable."),
                    null,
                    worker,
                )
                val now = SystemClock.elapsedRealtimeNanos()
                totalPausedNanos += (now - pauseStartedNanos).coerceAtLeast(0L)
                pauseStartedNanos = 0L
                paused = false
                compositor?.setRecordingPaused(false)
                worker?.removeCallbacks(storageMonitor)
                worker?.postDelayed(storageMonitor, STORAGE_CHECK_INTERVAL_MS)
                emit(mapOf("type" to "resumed"))
                mainHandler.post { result.success(null) }
            } catch (failure: OutOfMemoryError) {
                failActive("DEVICE_LOW_MEMORY", "Android ran out of memory while resuming dual-camera capture.")
                mainHandler.post { result.error("DEVICE_LOW_MEMORY", "Android ran out of memory while resuming dual-camera capture.", null) }
            } catch (failure: Exception) {
                failActive("DUAL_CAMERA_RESUME_FAILED", failure.message ?: "Could not resume both camera streams.")
                mainHandler.post { result.error("DUAL_CAMERA_RESUME_FAILED", failure.message, null) }
            }
        } ?: result.error("DUAL_CAMERA_NOT_READY", "The dual-camera worker thread is unavailable.", null)
    }

    private fun finalizeRecording(failureMessage: String?) {
        worker?.removeCallbacks(storageMonitor)
        recording = false
        if (paused && pauseStartedNanos > 0L) {
            totalPausedNanos += (SystemClock.elapsedRealtimeNanos() - pauseStartedNanos).coerceAtLeast(0L)
            pauseStartedNanos = 0L
        }
        paused = false
        audioInputRunning.set(false)
        try { audioRecord?.stop() } catch (_: Exception) {}
        if (!NativeThreadShutdownGuard.joinUntilStopped(
                audioInputThread,
                AUDIO_THREAD_STOP_TIMEOUT_MS,
                STOP_DRAIN_TIMEOUT_MS,
            )
        ) {
            deferFinalizeBecauseThreadsStillRunning(
                "The microphone input thread did not stop safely. The partial recording was preserved and not reported as saved.",
            )
            return
        }
        audioEncoder?.let { codec ->
            try {
                val eosDeadline = SystemClock.elapsedRealtime() + AUDIO_EOS_TIMEOUT_MS
                var queuedEos = false
                while (!queuedEos && SystemClock.elapsedRealtime() < eosDeadline) {
                    val inputIndex = codec.dequeueInputBuffer(AUDIO_CODEC_TIMEOUT_US)
                    if (inputIndex >= 0) {
                        codec.queueInputBuffer(
                            inputIndex,
                            0,
                            0,
                            audioNextPresentationTimeUs,
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                        )
                        queuedEos = true
                    }
                }
            } catch (_: Exception) {}
        }
        closeCameraInputs()
        try {
            compositor?.stop()
        } catch (_: Exception) {
        }
        compositor = null
        try {
            encoder?.signalEndOfInputStream()
        } catch (_: Exception) {
        }

        val audioDrainStopped = NativeThreadShutdownGuard.joinUntilStopped(
            audioDrainThread,
            STOP_DRAIN_TIMEOUT_MS,
            STOP_DRAIN_TIMEOUT_MS,
        )
        val videoDrainStopped = NativeThreadShutdownGuard.joinUntilStopped(
            drainThread,
            STOP_DRAIN_TIMEOUT_MS,
            STOP_DRAIN_TIMEOUT_MS,
        )
        if (!audioDrainStopped || !videoDrainStopped) {
            deferFinalizeBecauseThreadsStillRunning(
                "An audio/video encoder drain thread did not stop safely. The partial recording was preserved and not reported as saved.",
            )
            return
        }
        audioDrainRunning.set(false)
        drainRunning.set(false)

        val bothTracksMuxed = synchronized(muxerLock) {
            muxerStarted && muxerTrack >= 0 && audioMuxerTrack >= 0
        }
        try {
            synchronized(muxerLock) { if (muxerStarted) muxer?.stop(); muxerStarted = false; muxerLock.notifyAll() }
        } catch (_: Exception) { muxerStarted = false }
        try {
            muxer?.release()
        } catch (_: Exception) {
        }
        muxer = null
        try { audioEncoder?.stop() } catch (_: Exception) {}
        try { audioEncoder?.release() } catch (_: Exception) {}
        audioEncoder = null
        try { audioRecord?.release() } catch (_: Exception) {}
        audioRecord = null
        audioInputThread = null
        audioDrainThread = null
        try {
            encoder?.stop()
        } catch (_: Exception) {
        }
        try {
            encoder?.release()
        } catch (_: Exception) {
        }
        encoder = null
        try {
            encoderInputSurface?.release()
        } catch (_: Exception) {
        }
        encoderInputSurface = null

        val file = outputFile
        val elapsedMs = if (startedAtNanos > 0L) {
            ((SystemClock.elapsedRealtimeNanos() - startedAtNanos - totalPausedNanos) / 1_000_000L).coerceAtLeast(0L)
        } else 0L
        val validOutput = bothTracksMuxed && file?.isFile == true &&
            (file.length() > MIN_VALID_OUTPUT_BYTES)
        active = false
        releasePreview()
        workerThread?.quitSafely()
        workerThread = null
        worker = null

        val pendingStart = synchronized(resultLock) {
            val pending = startResult
            startResult = null
            pending
        }
        if (pendingStart != null) {
            mainHandler.post {
                pendingStart.error(
                    "DUAL_CAMERA_START_ABORTED",
                    failureMessage ?: "The dual-camera recording stopped before both camera sessions became ready.",
                    null,
                )
            }
        }

        val pendingStop = stopResult
        stopResult = null
        if (pendingStop != null) {
            mainHandler.post {
                if (failureMessage != null) {
                    pendingStop.error("DUAL_CAMERA_FINALIZE_FAILED", failureMessage, null)
                } else if (!validOutput) {
                    pendingStop.error(
                        "DUAL_CAMERA_OUTPUT_INVALID",
                        "The encoder did not produce a valid MP4. No output is reported as saved.",
                        null,
                    )
                } else {
                    pendingStop.success(
                        mapOf(
                            "path" to file!!.absolutePath,
                            "durationMs" to elapsedMs,
                            "width" to outputWidth,
                            "height" to outputHeight,
                            "frameCount" to frameCount.get(),
                            "hasAudio" to true,
                            "layout" to layout,
                        ),
                    )
                }
            }
        }
        emit(mapOf(
            "type" to "stopped",
            "durationMs" to elapsedMs,
            "hasAudio" to true,
            "outputValid" to validOutput,
            "error" to failureMessage,
        ))
    }

    private fun failStart(code: String, message: String) {
        val result = synchronized(resultLock) {
            val pending = startResult
            startResult = null
            pending
        }
        cleanupWithoutFinalize()
        result?.let { mainHandler.post { it.error(code, message, null) } }
    }

    private fun failActive(code: String, message: String) {
        if (!active) return
        fatalError = message
        emit(mapOf("type" to "error", "code" to code, "message" to message))
        if (startResult != null) {
            failStart(code, message)
        } else if (stopResult == null) {
            finalizeRecording(message)
        }
    }

    private fun cleanupWithoutFinalize() {
        worker?.removeCallbacks(storageMonitor)
        active = false
        recording = false
        paused = false
        closeCameraInputs()
        try { compositor?.stop() } catch (_: Exception) {}
        compositor = null
        drainRunning.set(false)
        audioInputRunning.set(false)
        audioDrainRunning.set(false)
        try { audioRecord?.stop() } catch (_: Exception) {}

        val threads = listOf(audioInputThread, audioDrainThread, drainThread)
        var allStopped = true
        for (thread in threads) {
            if (!NativeThreadShutdownGuard.joinUntilStopped(
                    thread,
                    STOP_DRAIN_TIMEOUT_MS,
                    STOP_DRAIN_TIMEOUT_MS,
                )
            ) {
                allStopped = false
            }
        }
        if (!allStopped) {
            deferCleanupUntilThreadsStop(threads)
            return
        }

        try { if (muxerStarted) muxer?.stop() } catch (_: Exception) {}
        muxerStarted = false
        try { muxer?.release() } catch (_: Exception) {}
        muxer = null
        try { audioEncoder?.stop() } catch (_: Exception) {}
        try { audioEncoder?.release() } catch (_: Exception) {}
        audioEncoder = null
        try { audioRecord?.release() } catch (_: Exception) {}
        audioRecord = null
        audioInputThread = null
        audioDrainThread = null
        try { encoder?.stop() } catch (_: Exception) {}
        try { encoder?.release() } catch (_: Exception) {}
        encoder = null
        try { encoderInputSurface?.release() } catch (_: Exception) {}
        encoderInputSurface = null
        outputFile?.let { if (it.exists() && it.length() <= MIN_VALID_OUTPUT_BYTES) it.delete() }
        releasePreview()
        workerThread?.quitSafely()
        workerThread = null
        worker = null
    }

    private fun deferFinalizeBecauseThreadsStillRunning(message: String) {
        fatalError = message
        active = false
        recording = false
        paused = false
        audioInputRunning.set(false)
        audioDrainRunning.set(false)
        drainRunning.set(false)
        try { audioRecord?.stop() } catch (_: Exception) {}
        closeCameraInputs()
        try { compositor?.stop() } catch (_: Exception) {}
        compositor = null

        val pendingStart = synchronized(resultLock) {
            val pending = startResult
            startResult = null
            pending
        }
        val pendingStop = stopResult
        stopResult = null
        mainHandler.post {
            pendingStart?.error("DUAL_CAMERA_START_ABORTED", message, null)
            pendingStop?.error("DUAL_CAMERA_FINALIZE_FAILED", message, null)
        }
        emit(
            mapOf(
                "type" to "stopped",
                "durationMs" to 0L,
                "hasAudio" to false,
                "outputValid" to false,
                "error" to message,
            ),
        )
        deferCleanupUntilThreadsStop(listOf(audioInputThread, audioDrainThread, drainThread))
    }

    private fun deferCleanupUntilThreadsStop(threads: List<Thread?>) {
        if (!cleanupPending.compareAndSet(false, true)) return
        Thread({
            for (thread in threads) {
                if (thread == null || thread === Thread.currentThread()) continue
                while (thread.isAlive) {
                    try {
                        thread.join(STOP_DRAIN_TIMEOUT_MS)
                    } catch (_: InterruptedException) {
                        Thread.currentThread().interrupt()
                        return@Thread
                    }
                }
            }
            val cleanup = Runnable {
                try {
                    cleanupWithoutFinalize()
                } finally {
                    cleanupPending.set(false)
                }
            }
            val handler = worker
            if (handler == null || !handler.post(cleanup)) {
                try {
                    cleanupWithoutFinalize()
                } finally {
                    cleanupPending.set(false)
                }
            }
        }, "dual-camera-deferred-cleanup").apply {
            isDaemon = true
            start()
        }
    }

    private fun closeCameraInputs() {
        try { frontSession?.stopRepeating() } catch (_: Exception) {}
        try { backSession?.stopRepeating() } catch (_: Exception) {}
        try { frontSession?.abortCaptures() } catch (_: Exception) {}
        try { backSession?.abortCaptures() } catch (_: Exception) {}
        try { frontSession?.close() } catch (_: Exception) {}
        try { backSession?.close() } catch (_: Exception) {}
        frontSession = null
        backSession = null
        frontRecordRequest = null
        backRecordRequest = null
        try { frontDevice?.close() } catch (_: Exception) {}
        try { backDevice?.close() } catch (_: Exception) {}
        frontDevice = null
        backDevice = null
        // The EGL compositor owns and releases these Surface wrappers.
        // Camera sessions are closed above before the compositor tears down.
        frontInputSurface = null
        backInputSurface = null
    }

    private fun releasePreview() {
        try { previewSurface?.release() } catch (_: Exception) {}
        previewSurface = null
        try { previewEntry?.release() } catch (_: Exception) {}
        previewEntry = null
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { emitEvent(event) }
    }

    override fun close() {
        if (cleanupPending.get()) return
        val handler = worker
        if (handler == null) {
            cleanupWithoutFinalize()
            return
        }
        handler.post {
            if (active) finalizeRecording("The activity closed before the dual-camera recording was explicitly stopped.")
            else cleanupWithoutFinalize()
        }
    }

    companion object {
        private const val DEFAULT_OUTPUT_WIDTH = 1280
        private const val DEFAULT_OUTPUT_HEIGHT = 720
        private const val MAX_INPUT_WIDTH = 1280
        private const val MAX_INPUT_HEIGHT = 720
        private const val MIN_INPUT_WIDTH = 640
        private const val MIN_INPUT_HEIGHT = 360
        private const val MAX_ASPECT_ERROR = 0.08
        private const val DEFAULT_FRAME_RATE = 30
        private const val AUDIO_SAMPLE_RATE = 48_000
        private const val AUDIO_BIT_RATE = 128_000
        private const val AUDIO_PCM_CHUNK_BYTES = 4_096
        private const val AUDIO_CODEC_TIMEOUT_US = 10_000L
        private const val AUDIO_THREAD_STOP_TIMEOUT_MS = 2_000L
        private const val AUDIO_EOS_TIMEOUT_MS = 2_000L
        private const val MUXER_START_TIMEOUT_MS = 5_000L
        private const val DEFAULT_BIT_RATE = 6_000_000
        private const val TARGET_ASPECT_RATIO = 16.0 / 9.0
        private const val START_TIMEOUT_MS = 12_000L
        private const val STOP_DRAIN_TIMEOUT_MS = 8_000L
        private const val DRAIN_TIMEOUT_US = 10_000L
        private const val MIN_VALID_OUTPUT_BYTES = 1_024L
        private const val MIN_FREE_STORAGE_BYTES = 512L * 1024L * 1024L
        private const val STORAGE_CHECK_INTERVAL_MS = 10_000L
        const val LAYOUT_SPLIT = "split"
        const val LAYOUT_PIP = "pip"
        const val CROP_FIT = "fit"
        const val CROP_FILL = "fill"
    }
}

/**
 * EGL compositor shared by recording and live preview. It owns camera SurfaceTextures,
 * samples both OES textures on one GL thread and renders identical composition to the
 * encoder and Flutter texture surfaces.
 */
private class DualCameraGlCompositor(
    private val encoderSurface: Surface,
    private val previewSurface: Surface,
    private val frontSize: Size,
    private val backSize: Size,
    private val outputWidth: Int,
    private val outputHeight: Int,
    private val layout: String,
    private val cropMode: String,
    private val pipScale: Float,
    private val pipX: Float,
    private val pipY: Float,
    private val onFrameRendered: (Long) -> Unit,
    private val onFatalError: (String) -> Unit,
) {
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var display = android.opengl.EGL14.EGL_NO_DISPLAY
    private var context = android.opengl.EGL14.EGL_NO_CONTEXT
    private var config: android.opengl.EGLConfig? = null
    private var encoderEglSurface = android.opengl.EGL14.EGL_NO_SURFACE
    private var previewEglSurface = android.opengl.EGL14.EGL_NO_SURFACE
    private var program = 0
    private var positionLocation = -1
    private var texCoordLocation = -1
    private var matrixLocation = -1
    private var mirrorLocation = -1
    private var cropLocation = -1
    private var frontTexture = 0
    private var backTexture = 0
    private var frontTextureSource: SurfaceTexture? = null
    private var backTextureSource: SurfaceTexture? = null
    private var frontSurface: Surface? = null
    private var backSurface: Surface? = null
    private val frontPending = AtomicBoolean(false)
    private val backPending = AtomicBoolean(false)
    private val running = AtomicBoolean(false)
    private var firstFrameNanos = 0L
    private var renderScheduled = false
    private var consecutiveTimestampSkews = 0
    @Volatile private var recordingPaused = false
    private var pauseStartedElapsedNs = 0L
    private var accumulatedPauseNs = 0L
    private val positionBuffer = ByteBuffer.allocateDirect(8 * 4)
        .order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
            put(floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f))
            position(0)
        }
    private val coordinateBuffer = ByteBuffer.allocateDirect(8 * 4)
        .order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
            put(floatArrayOf(0f, 0f, 1f, 0f, 0f, 1f, 1f, 1f))
            position(0)
        }

    fun setRecordingPaused(paused: Boolean) {
        val target = handler ?: return
        target.post {
            if (paused && !recordingPaused) {
                recordingPaused = true
                pauseStartedElapsedNs = SystemClock.elapsedRealtimeNanos()
            } else if (!paused && recordingPaused) {
                accumulatedPauseNs += (SystemClock.elapsedRealtimeNanos() - pauseStartedElapsedNs).coerceAtLeast(0L)
                pauseStartedElapsedNs = 0L
                recordingPaused = false
            }
        }
    }

    fun start(): Pair<Surface, Surface> {
        val latch = CountDownLatch(1)
        var error: Throwable? = null
        thread = HandlerThread("dual-camera-egl").apply { start() }
        handler = Handler(thread!!.looper)
        handler!!.post {
            try {
                initializeEgl()
                frontTexture = createExternalTexture()
                backTexture = createExternalTexture()
                frontTextureSource = SurfaceTexture(frontTexture).apply {
                    setDefaultBufferSize(frontSize.width, frontSize.height)
                    setOnFrameAvailableListener({
                        frontPending.set(true)
                        scheduleRender()
                    }, handler)
                }
                backTextureSource = SurfaceTexture(backTexture).apply {
                    setDefaultBufferSize(backSize.width, backSize.height)
                    setOnFrameAvailableListener({
                        backPending.set(true)
                        scheduleRender()
                    }, handler)
                }
                frontSurface = Surface(frontTextureSource)
                backSurface = Surface(backTextureSource)
                running.set(true)
            } catch (failure: Throwable) {
                error = failure
            } finally {
                latch.countDown()
            }
        }
        if (!latch.await(GL_INIT_TIMEOUT_MS, TimeUnit.MILLISECONDS)) {
            stop()
            throw IllegalStateException("GPU compositor initialization timed out.")
        }
        error?.let {
            stop()
            throw IllegalStateException(
                it.message ?: "Could not initialize the GPU compositor.",
                it,
            )
        }
        return Pair(
            frontSurface ?: throw IllegalStateException("Front compositor input is unavailable."),
            backSurface ?: throw IllegalStateException("Rear compositor input is unavailable."),
        )
    }

    private fun initializeEgl() {
        display = android.opengl.EGL14.eglGetDisplay(android.opengl.EGL14.EGL_DEFAULT_DISPLAY)
        if (display == android.opengl.EGL14.EGL_NO_DISPLAY) {
            throw IllegalStateException("EGL display is unavailable.")
        }
        val versions = IntArray(2)
        if (!android.opengl.EGL14.eglInitialize(display, versions, 0, versions, 1)) {
            throw IllegalStateException("Could not initialize EGL.")
        }
        val attributes = intArrayOf(
            android.opengl.EGL14.EGL_RED_SIZE, 8,
            android.opengl.EGL14.EGL_GREEN_SIZE, 8,
            android.opengl.EGL14.EGL_BLUE_SIZE, 8,
            android.opengl.EGL14.EGL_ALPHA_SIZE, 8,
            android.opengl.EGL14.EGL_RENDERABLE_TYPE, android.opengl.EGL14.EGL_OPENGL_ES2_BIT,
            EGL_RECORDABLE_ANDROID, 1,
            android.opengl.EGL14.EGL_NONE,
        )
        val configs = arrayOfNulls<android.opengl.EGLConfig>(1)
        val count = IntArray(1)
        if (!android.opengl.EGL14.eglChooseConfig(display, attributes, 0, configs, 0, 1, count, 0) ||
            count[0] <= 0
        ) {
            throw IllegalStateException("No recordable EGL configuration is available.")
        }
        config = configs[0]
        context = android.opengl.EGL14.eglCreateContext(
            display,
            config,
            android.opengl.EGL14.EGL_NO_CONTEXT,
            intArrayOf(android.opengl.EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, android.opengl.EGL14.EGL_NONE),
            0,
        )
        if (context == android.opengl.EGL14.EGL_NO_CONTEXT) {
            throw IllegalStateException("Could not create the EGL OpenGL ES context.")
        }
        encoderEglSurface = createWindowSurface(encoderSurface)
        previewEglSurface = createWindowSurface(previewSurface)
        makeCurrent(encoderEglSurface)
        program = createProgram(VERTEX_SHADER, FRAGMENT_SHADER)
        positionLocation = android.opengl.GLES20.glGetAttribLocation(program, "aPosition")
        texCoordLocation = android.opengl.GLES20.glGetAttribLocation(program, "aTexCoord")
        matrixLocation = android.opengl.GLES20.glGetUniformLocation(program, "uTexMatrix")
        mirrorLocation = android.opengl.GLES20.glGetUniformLocation(program, "uMirror")
        cropLocation = android.opengl.GLES20.glGetUniformLocation(program, "uCrop")
        checkGl("shader initialization")
    }

    private fun createWindowSurface(surface: Surface): android.opengl.EGLSurface {
        val result = android.opengl.EGL14.eglCreateWindowSurface(
            display,
            config,
            surface,
            intArrayOf(android.opengl.EGL14.EGL_NONE),
            0,
        )
        if (result == android.opengl.EGL14.EGL_NO_SURFACE) {
            throw IllegalStateException("Could not create an EGL output surface.")
        }
        return result
    }

    private fun makeCurrent(surface: android.opengl.EGLSurface) {
        if (!android.opengl.EGL14.eglMakeCurrent(display, surface, surface, context)) {
            throw IllegalStateException("Could not make the EGL output surface current.")
        }
    }

    private fun createExternalTexture(): Int {
        val values = IntArray(1)
        android.opengl.GLES20.glGenTextures(1, values, 0)
        android.opengl.GLES20.glBindTexture(
            android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            values[0],
        )
        android.opengl.GLES20.glTexParameteri(
            android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            android.opengl.GLES20.GL_TEXTURE_MIN_FILTER,
            android.opengl.GLES20.GL_LINEAR,
        )
        android.opengl.GLES20.glTexParameteri(
            android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            android.opengl.GLES20.GL_TEXTURE_MAG_FILTER,
            android.opengl.GLES20.GL_LINEAR,
        )
        android.opengl.GLES20.glTexParameteri(
            android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            android.opengl.GLES20.GL_TEXTURE_WRAP_S,
            android.opengl.GLES20.GL_CLAMP_TO_EDGE,
        )
        android.opengl.GLES20.glTexParameteri(
            android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            android.opengl.GLES20.GL_TEXTURE_WRAP_T,
            android.opengl.GLES20.GL_CLAMP_TO_EDGE,
        )
        checkGl("external texture creation")
        return values[0]
    }

    private fun scheduleRender() {
        val target = handler ?: return
        if (!running.get() || renderScheduled) return
        renderScheduled = true
        target.postDelayed({
            renderScheduled = false
            if (running.get()) {
                try {
                    renderFrame()
                    scheduleRender()
                } catch (failure: OutOfMemoryError) {
                    running.set(false)
                    onFatalError("Android ran out of memory while rendering the dual-camera preview.")
                } catch (failure: Exception) {
                    running.set(false)
                    onFatalError(failure.message ?: "The dual-camera GPU compositor failed.")
                }
            }
        }, RENDER_INTERVAL_MS)
    }

    private fun renderFrame() {
        val frontSource = frontTextureSource ?: return
        val backSource = backTextureSource ?: return
        if (frontPending.getAndSet(false)) frontSource.updateTexImage()
        if (backPending.getAndSet(false)) backSource.updateTexImage()
        val frontTimestamp = frontSource.timestamp
        val backTimestamp = backSource.timestamp
        if (frontTimestamp <= 0L || backTimestamp <= 0L) return
        if (abs(frontTimestamp - backTimestamp) > MAX_SENSOR_TIMESTAMP_SKEW_NS) {
            consecutiveTimestampSkews++
            if (consecutiveTimestampSkews >= MAX_CONSECUTIVE_TIMESTAMP_SKEWS) {
                running.set(false)
                onFatalError(
                    "The front and rear sensor timestamps drifted too far apart to compose a synchronized dual-camera frame.",
                )
            }
            return
        }
        consecutiveTimestampSkews = 0

        if (firstFrameNanos == 0L) firstFrameNanos = SystemClock.elapsedRealtimeNanos()
        if (!recordingPaused) {
            val now = SystemClock.elapsedRealtimeNanos()
            val pausedSoFar = accumulatedPauseNs +
                if (pauseStartedElapsedNs > 0L) (now - pauseStartedElapsedNs).coerceAtLeast(0L) else 0L
            val presentationTimeNs =
                (now - firstFrameNanos - pausedSoFar).coerceAtLeast(1L)
            drawToSurface(encoderEglSurface, presentationTimeNs)
            // The video and audio tracks share the exact first composed-frame
            // elapsed-realtime origin, even though microphone startup follows it.
            onFrameRendered(firstFrameNanos)
            drawToSurface(previewEglSurface, null)
        }
    }

    private fun drawToSurface(
        target: android.opengl.EGLSurface,
        presentationTimeNs: Long?,
    ) {
        makeCurrent(target)
        val width = IntArray(1)
        val height = IntArray(1)
        android.opengl.EGL14.eglQuerySurface(display, target, android.opengl.EGL14.EGL_WIDTH, width, 0)
        android.opengl.EGL14.eglQuerySurface(display, target, android.opengl.EGL14.EGL_HEIGHT, height, 0)
        val w = max(1, width[0])
        val h = max(1, height[0])
        android.opengl.GLES20.glViewport(0, 0, w, h)
        android.opengl.GLES20.glClearColor(0f, 0f, 0f, 1f)
        android.opengl.GLES20.glClear(android.opengl.GLES20.GL_COLOR_BUFFER_BIT)

        val frontMatrix = FloatArray(16)
        val backMatrix = FloatArray(16)
        frontTextureSource?.getTransformMatrix(frontMatrix)
        backTextureSource?.getTransformMatrix(backMatrix)
        val fill = cropMode == ConcurrentDualCameraRecordingEngine.CROP_FILL
        if (layout == ConcurrentDualCameraRecordingEngine.LAYOUT_PIP) {
            drawTexture(backTexture, backMatrix, backSize, mirror = false, 0, 0, w, h, fill)
            val shortSide = min(w, h).toFloat()
            val insetWidth = (shortSide * pipScale).toInt().coerceIn(1, w)
            val frontAspect = frontSize.width.toFloat() / frontSize.height.toFloat()
            val insetHeight = (insetWidth / frontAspect).toInt().coerceIn(1, h)
            val left = ((w - insetWidth) * pipX).toInt().coerceIn(0, w - insetWidth)
            val top = ((h - insetHeight) * pipY).toInt().coerceIn(0, h - insetHeight)
            drawTexture(
                frontTexture,
                frontMatrix,
                frontSize,
                mirror = true,
                left,
                h - top - insetHeight,
                insetWidth,
                insetHeight,
                fill,
            )
        } else {
            val leftWidth = w / 2
            drawTexture(backTexture, backMatrix, backSize, mirror = false, 0, 0, leftWidth, h, fill)
            drawTexture(frontTexture, frontMatrix, frontSize, mirror = true, leftWidth, 0, w - leftWidth, h, fill)
        }

        if (presentationTimeNs != null &&
            !android.opengl.EGLExt.eglPresentationTimeANDROID(display, target, presentationTimeNs)
        ) {
            throw IllegalStateException("The EGL encoder surface rejected the frame presentation timestamp.")
        }
        if (!android.opengl.EGL14.eglSwapBuffers(display, target)) {
            throw IllegalStateException("Could not submit a composed frame to the output surface.")
        }
    }

    private fun drawTexture(
        texture: Int,
        textureMatrix: FloatArray,
        sourceSize: Size,
        mirror: Boolean,
        x: Int,
        y: Int,
        width: Int,
        height: Int,
        fill: Boolean,
    ) {
        // Fit the complete camera frame inside its composition cell unless
        // the user explicitly selects Fill, in which case crop to the cell.
        // center-crop path used the full sensor ratio against a narrow split
        // viewport, cutting off faces/objects near either edge. A centered
        // letterbox is preferable to cropping or distorting the source.
        var fittedX = x
        var fittedY = y
        var fittedWidth = width
        var fittedHeight = height
        val sourceAspect = sourceSize.width.toFloat() / sourceSize.height.toFloat()
        val targetAspect = width.toFloat() / height.toFloat()
        var cropX = 1f
        var cropY = 1f
        if (fill) {
            if (sourceAspect > targetAspect) cropX = targetAspect / sourceAspect
            else if (sourceAspect < targetAspect) cropY = sourceAspect / targetAspect
        } else {
            if (sourceAspect > targetAspect) {
                fittedHeight = (width / sourceAspect).toInt().coerceAtLeast(1)
                fittedY += (height - fittedHeight) / 2
            } else if (sourceAspect < targetAspect) {
                fittedWidth = (height * sourceAspect).toInt().coerceAtLeast(1)
                fittedX += (width - fittedWidth) / 2
            }
        }
        android.opengl.GLES20.glViewport(fittedX, fittedY, fittedWidth, fittedHeight)
        android.opengl.GLES20.glUseProgram(program)
        positionBuffer.position(0)
        coordinateBuffer.position(0)
        android.opengl.GLES20.glEnableVertexAttribArray(positionLocation)
        android.opengl.GLES20.glVertexAttribPointer(positionLocation, 2, android.opengl.GLES20.GL_FLOAT, false, 0, positionBuffer)
        android.opengl.GLES20.glEnableVertexAttribArray(texCoordLocation)
        android.opengl.GLES20.glVertexAttribPointer(texCoordLocation, 2, android.opengl.GLES20.GL_FLOAT, false, 0, coordinateBuffer)
        android.opengl.GLES20.glUniformMatrix4fv(matrixLocation, 1, false, textureMatrix, 0)
        android.opengl.GLES20.glUniform1f(mirrorLocation, if (mirror) 1f else 0f)
        android.opengl.GLES20.glUniform2f(cropLocation, cropX, cropY)
        android.opengl.GLES20.glActiveTexture(android.opengl.GLES20.GL_TEXTURE0)
        android.opengl.GLES20.glBindTexture(android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture)
        android.opengl.GLES20.glDrawArrays(android.opengl.GLES20.GL_TRIANGLE_STRIP, 0, 4)
        android.opengl.GLES20.glDisableVertexAttribArray(positionLocation)
        android.opengl.GLES20.glDisableVertexAttribArray(texCoordLocation)
    }

    fun stop() {
        val target = handler
        val glThread = thread
        if (glThread == null) {
            if (target == null) releaseGlResources()
            handler = null
            return
        }

        if (Thread.currentThread() === glThread) {
            running.set(false)
            releaseGlResources()
            glThread.quitSafely()
            handler = null
            thread = null
            return
        }

        val latch = CountDownLatch(1)
        val cleanupPosted = target?.post {
            running.set(false)
            try {
                releaseGlResources()
            } finally {
                latch.countDown()
            }
        } == true
        if (!cleanupPosted) {
            // The Looper is already shutting down. Wait until its current GL
            // task exits before the caller releases the dependent surfaces.
            glThread.quitSafely()
            var interrupted = false
            while (glThread.isAlive) {
                try {
                    glThread.join()
                } catch (_: InterruptedException) {
                    interrupted = true
                }
            }
            handler = null
            thread = null
            if (interrupted) Thread.currentThread().interrupt()
            return
        }

        // This method is called by the native worker/finalizer, not Android's
        // UI thread. Never release encoder/preview surfaces while the EGL
        // thread may still be drawing to them. A timed-out wait is not proof
        // that the GL worker stopped.
        var interrupted = false
        while (true) {
            try {
                latch.await()
                break
            } catch (_: InterruptedException) {
                interrupted = true
            }
        }

        glThread.quitSafely()
        while (glThread.isAlive) {
            try {
                glThread.join()
            } catch (_: InterruptedException) {
                interrupted = true
            }
        }
        handler = null
        thread = null
        if (interrupted) Thread.currentThread().interrupt()
    }

    private fun releaseGlResources() {
        try { frontSurface?.release() } catch (_: Exception) {}
        try { backSurface?.release() } catch (_: Exception) {}
        frontSurface = null
        backSurface = null
        try { frontTextureSource?.release() } catch (_: Exception) {}
        try { backTextureSource?.release() } catch (_: Exception) {}
        frontTextureSource = null
        backTextureSource = null
        if (display != android.opengl.EGL14.EGL_NO_DISPLAY) {
            try {
                if (context != android.opengl.EGL14.EGL_NO_CONTEXT) {
                    android.opengl.EGL14.eglMakeCurrent(display, encoderEglSurface, encoderEglSurface, context)
                    android.opengl.GLES20.glDeleteTextures(
                        2,
                        intArrayOf(frontTexture, backTexture),
                        0,
                    )
                }
            } catch (_: Exception) {}
            try {
                android.opengl.EGL14.eglMakeCurrent(
                    display,
                    android.opengl.EGL14.EGL_NO_SURFACE,
                    android.opengl.EGL14.EGL_NO_SURFACE,
                    android.opengl.EGL14.EGL_NO_CONTEXT,
                )
            } catch (_: Exception) {}
            try { if (encoderEglSurface != android.opengl.EGL14.EGL_NO_SURFACE) android.opengl.EGL14.eglDestroySurface(display, encoderEglSurface) } catch (_: Exception) {}
            try { if (previewEglSurface != android.opengl.EGL14.EGL_NO_SURFACE) android.opengl.EGL14.eglDestroySurface(display, previewEglSurface) } catch (_: Exception) {}
            try { if (context != android.opengl.EGL14.EGL_NO_CONTEXT) android.opengl.EGL14.eglDestroyContext(display, context) } catch (_: Exception) {}
            try { android.opengl.EGL14.eglReleaseThread() } catch (_: Exception) {}
            try { android.opengl.EGL14.eglTerminate(display) } catch (_: Exception) {}
        }
        display = android.opengl.EGL14.EGL_NO_DISPLAY
        context = android.opengl.EGL14.EGL_NO_CONTEXT
        encoderEglSurface = android.opengl.EGL14.EGL_NO_SURFACE
        previewEglSurface = android.opengl.EGL14.EGL_NO_SURFACE
        frontTexture = 0
        backTexture = 0
        program = 0
    }

    private fun checkGl(operation: String) {
        val error = android.opengl.GLES20.glGetError()
        if (error != android.opengl.GLES20.GL_NO_ERROR) {
            throw IllegalStateException("OpenGL error $error during $operation.")
        }
    }

    private fun createProgram(vertexSource: String, fragmentSource: String): Int {
        val vertex = compileShader(android.opengl.GLES20.GL_VERTEX_SHADER, vertexSource)
        val fragment = compileShader(android.opengl.GLES20.GL_FRAGMENT_SHADER, fragmentSource)
        val result = android.opengl.GLES20.glCreateProgram()
        android.opengl.GLES20.glAttachShader(result, vertex)
        android.opengl.GLES20.glAttachShader(result, fragment)
        android.opengl.GLES20.glLinkProgram(result)
        val status = IntArray(1)
        android.opengl.GLES20.glGetProgramiv(result, android.opengl.GLES20.GL_LINK_STATUS, status, 0)
        android.opengl.GLES20.glDeleteShader(vertex)
        android.opengl.GLES20.glDeleteShader(fragment)
        if (status[0] == 0) {
            val message = android.opengl.GLES20.glGetProgramInfoLog(result)
            android.opengl.GLES20.glDeleteProgram(result)
            throw IllegalStateException("Could not link GPU compositor shader: $message")
        }
        return result
    }

    private fun compileShader(type: Int, source: String): Int {
        val shader = android.opengl.GLES20.glCreateShader(type)
        android.opengl.GLES20.glShaderSource(shader, source)
        android.opengl.GLES20.glCompileShader(shader)
        val status = IntArray(1)
        android.opengl.GLES20.glGetShaderiv(shader, android.opengl.GLES20.GL_COMPILE_STATUS, status, 0)
        if (status[0] == 0) {
            val message = android.opengl.GLES20.glGetShaderInfoLog(shader)
            android.opengl.GLES20.glDeleteShader(shader)
            throw IllegalStateException("Could not compile GPU compositor shader: $message")
        }
        return shader
    }

    companion object {
        private const val EGL_RECORDABLE_ANDROID = 0x3142
        private const val GL_INIT_TIMEOUT_MS = 5_000L
        private const val RENDER_INTERVAL_MS = 33L
        private const val MAX_SENSOR_TIMESTAMP_SKEW_NS = 500_000_000L
        private const val MAX_CONSECUTIVE_TIMESTAMP_SKEWS = 90
        private const val VERTEX_SHADER = """
            attribute vec4 aPosition;
            attribute vec2 aTexCoord;
            uniform mat4 uTexMatrix;
            uniform float uMirror;
            uniform vec2 uCrop;
            varying vec2 vTexCoord;
            void main() {
                gl_Position = aPosition;
                vec2 coordinate = aTexCoord;
                if (uMirror > 0.5) coordinate.x = 1.0 - coordinate.x;
                coordinate = (coordinate - vec2(0.5, 0.5)) * uCrop + vec2(0.5, 0.5);
                vTexCoord = (uTexMatrix * vec4(coordinate, 0.0, 1.0)).xy;
            }
        """
        private const val FRAGMENT_SHADER = """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            uniform samplerExternalOES sTexture;
            varying vec2 vTexCoord;
            void main() {
                gl_FragColor = texture2D(sTexture, vTexCoord);
            }
        """
    }
}
