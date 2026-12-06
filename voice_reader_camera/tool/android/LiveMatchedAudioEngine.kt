package com.voicereader.voice_reader_camera

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTimestamp
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognitionPart
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Small fixed-memory 48 kHz -> 16 kHz FIR decimator.
 * A 31-tap Hamming-window low-pass suppresses content above the 16 kHz
 * output Nyquist limit before dropping two of every three input frames.
 */
private class SpeechPcmDownsampler {
    private val history = ShortArray(TAP_COUNT)
    private val coefficients = buildCoefficients()
    private var writeIndex = 0
    private var phase = 0

    fun process(input: ShortArray, count: Int): ByteArray {
        require(count in 0..input.size)
        val maximumOutputFrames = (phase + count) / DECIMATION
        val output = ByteArray(maximumOutputFrames * 2)
        var outputOffset = 0

        for (index in 0 until count) {
            history[writeIndex] = input[index]
            writeIndex = (writeIndex + 1) % TAP_COUNT
            phase++
            if (phase != DECIMATION) continue
            phase = 0

            var accumulator = 0.0
            var historyIndex = (writeIndex - 1 + TAP_COUNT) % TAP_COUNT
            for (tap in coefficients.indices) {
                accumulator += history[historyIndex].toDouble() * coefficients[tap]
                historyIndex = (historyIndex - 1 + TAP_COUNT) % TAP_COUNT
            }
            val sample = accumulator.roundToInt()
                .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
            output[outputOffset++] = (sample and 0xff).toByte()
            output[outputOffset++] = ((sample shr 8) and 0xff).toByte()
        }
        return if (outputOffset == output.size) output else output.copyOf(outputOffset)
    }

    private fun buildCoefficients(): DoubleArray {
        val center = (TAP_COUNT - 1) / 2.0
        val coefficients = DoubleArray(TAP_COUNT)
        var sum = 0.0
        for (index in coefficients.indices) {
            val distance = index - center
            val ideal = if (abs(distance) < 1e-9) {
                2.0 * CUTOFF_CYCLES_PER_SAMPLE
            } else {
                sin(2.0 * PI * CUTOFF_CYCLES_PER_SAMPLE * distance) /
                    (PI * distance)
            }
            val window = 0.54 - 0.46 * cos(2.0 * PI * index / (TAP_COUNT - 1))
            coefficients[index] = ideal * window
            sum += coefficients[index]
        }
        for (index in coefficients.indices) coefficients[index] /= sum
        return coefficients
    }

    private companion object {
        const val TAP_COUNT = 31
        const val DECIMATION = 3
        const val CUTOFF_CYCLES_PER_SAMPLE = 0.145
    }
}

/**
 * Single-owner microphone capture for Strict Matched Clips.
 *
 * AudioRecord writes high-quality PCM to a disk-backed AAC file and, through
 * a bounded queue, downsampled PCM to the on-device recognizer. Camera capture
 * must have audio disabled while this engine is running.
 */
class LiveMatchedAudioEngine(
    context: Context,
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : AutoCloseable {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val stateLock = Any()
    private var active: Session? = null

    private class Session(
        val audioPath: File,
        val recognizer: SpeechRecognizer,
        val readPipe: ParcelFileDescriptor,
        val writePipe: ParcelFileDescriptor,
        val recorder: AudioRecord,
        val encoder: MediaCodec,
    ) {
        val speechQueue = ArrayBlockingQueue<ByteArray>(24)
        val speechEnd = ByteArray(0)
        val recognitionEnded = CountDownLatch(1)
        val sawFinalSegment = AtomicBoolean(false)
        val running = AtomicBoolean(false)
        val recognitionFailed = AtomicBoolean(false)
        val captureFailed = AtomicBoolean(false)
        val captureResourcesReleased = AtomicBoolean(false)

        @Volatile var audioStartNanos = 0L
        @Volatile var recognitionSessionStartNanos = 0L
        @Volatile var capturedFrames = 0L
        @Volatile var recognitionError: String? = null
        @Volatile var captureError: String? = null
        @Volatile var captureThread: Thread? = null
        @Volatile var pipeThread: Thread? = null
        @Volatile var muxer: MediaMuxer? = null
        @Volatile var muxerTrack = -1
        @Volatile var muxerStarted = false
    }

    fun start(audioPath: String, localeId: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 34) {
            result.error(
                "LIVE_WORD_TIMING_UNAVAILABLE",
                "Live strict matching requires Android 14+ word-timing APIs. Normal video recording remains available.",
                null,
            )
            return
        }
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(appContext)) {
            result.error(
                "ON_DEVICE_RECOGNITION_UNAVAILABLE",
                "No on-device speech recognizer is available. No network fallback will be used.",
                null,
            )
            return
        }

        // Strict Live uses camera, microphone, AAC encoder and recognizer
        // concurrently. Gate only on Android's current low-memory signal;
        // the low-RAM device class is advisory, not a permanent blocker.
        val activityManager =
            appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memoryInfo = ActivityManager.MemoryInfo()
        val memoryInfoAvailable = activityManager != null &&
            runCatching { activityManager.getMemoryInfo(memoryInfo) }.isSuccess
        if (memoryInfoAvailable && memoryInfo.lowMemory) {
            result.error(
                "DEVICE_LOW_MEMORY",
                "Android reports critically low available memory. Strict Live needs the camera, microphone, audio encoder and on-device speech recognizer together. Close other apps and retry, or use Normal Video / Voice Matching.",
                null,
            )
            return
        }
        val lowRamDevice = runCatching {
            activityManager?.isLowRamDevice == true
        }.getOrDefault(false)

        synchronized(stateLock) {
            if (active != null) {
                result.error("LIVE_CAPTURE_ALREADY_ACTIVE", "A strict audio capture is already active.", null)
                return
            }
        }

        var recorder: AudioRecord? = null
        var encoder: MediaCodec? = null
        var recognizer: SpeechRecognizer? = null
        var pipes: Array<ParcelFileDescriptor>? = null
        var startingSession: Session? = null
        try {
            val output = File(audioPath)
            val directory = output.parentFile
            if (directory != null && !directory.exists() && !directory.mkdirs()) {
                throw IllegalStateException("Could not create the private audio directory.")
            }
            if (output.exists() && !output.delete()) {
                throw IllegalStateException("Could not prepare the temporary audio file.")
            }

            val minBuffer = AudioRecord.getMinBufferSize(
                CAPTURE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            if (minBuffer <= 0) {
                throw IllegalStateException("The microphone does not support the required PCM format.")
            }
            val audioRecorder = AudioRecord.Builder()
                .setAudioSource(MediaRecorder.AudioSource.MIC)
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setSampleRate(CAPTURE_RATE)
                        .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .build(),
                )
                .setBufferSizeInBytes(maxOf(minBuffer * 2, CAPTURE_RATE))
                .build()
            recorder = audioRecorder
            if (audioRecorder.state != AudioRecord.STATE_INITIALIZED) {
                throw IllegalStateException("The microphone recorder could not be initialized.")
            }

            val format = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC,
                CAPTURE_RATE,
                1,
            ).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, AAC_BIT_RATE)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16 * 1024)
            }
            val aacEncoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            encoder = aacEncoder
            aacEncoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            aacEncoder.start()

            val descriptors = ParcelFileDescriptor.createPipe()
            pipes = descriptors
            val onDeviceRecognizer =
                SpeechRecognizer.createOnDeviceSpeechRecognizer(appContext)
            recognizer = onDeviceRecognizer
            val session = Session(
                output,
                onDeviceRecognizer,
                descriptors[0],
                descriptors[1],
                audioRecorder,
                aacEncoder,
            )
            startingSession = session

            onDeviceRecognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: android.os.Bundle?) {
                    emit(mapOf("type" to "recognitionReady"))
                }
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onPartialResults(partialResults: android.os.Bundle?) {
                    // Interim hypotheses are ignored. Only finalized segment words count.
                }
                override fun onEvent(eventType: Int, params: android.os.Bundle?) {}

                override fun onError(error: Int) {
                    val message = describeRecognizerFailure(
                        errorCode = error,
                        activityManager = activityManager,
                        lowRamDevice = lowRamDevice,
                    )
                    if (session.recognitionFailed.compareAndSet(false, true) ||
                        session.recognitionError == null
                    ) {
                        session.recognitionError = message
                        emit(mapOf(
                            "type" to "recognitionError",
                            "message" to message,
                            "errorCode" to error,
                        ))
                    }
                    session.recognitionEnded.countDown()
                }

                override fun onResults(results: android.os.Bundle?) {
                    // A single final bundle is not live matching. Require at least
                    // one finalized segment callback; otherwise fail closed and
                    // preserve the complete original rather than silently running
                    // post-capture recognition under the Strict Live label.
                    if (!session.sawFinalSegment.get()) {
                        session.recognitionFailed.set(true)
                        session.recognitionError =
                            "The on-device speech service did not return live segmented results. Strict Live matching is not supported by this recognizer."
                        emit(mapOf(
                            "type" to "recognitionError",
                            "message" to session.recognitionError,
                        ))
                    }
                    emit(mapOf("type" to "recognitionResults"))
                    session.recognitionEnded.countDown()
                }

                override fun onSegmentResults(segmentResults: android.os.Bundle) {
                    session.sawFinalSegment.set(true)
                    val parts = readRecognitionParts(segmentResults)
                    if (parts.isEmpty()) {
                        session.recognitionFailed.set(true)
                        session.recognitionError = "The speech service returned a segment without word timing."
                        emit(mapOf("type" to "recognitionError", "message" to session.recognitionError))
                    } else {
                        parts.forEach { emitWordPart(it.first, it.second) }
                        emit(mapOf("type" to "segmentFinalized"))
                    }
                }

                override fun onEndOfSegmentedSession() {
                    emit(mapOf("type" to "recognitionEnded"))
                    session.recognitionEnded.countDown()
                }

                private fun readRecognitionParts(bundle: android.os.Bundle): List<Pair<String, Long>> {
                    val parts = try {
                        bundle.getParcelableArrayList<RecognitionPart>(SpeechRecognizer.RECOGNITION_PARTS)
                    } catch (_: Exception) {
                        null
                    } ?: return emptyList()
                    return parts.mapNotNull { part ->
                        val text = part.rawText.trim()
                        val time = part.timestampMillis
                        if (text.isEmpty() || time < 0L) null else text to time
                    }
                }

                private fun emitWordPart(text: String, timeMs: Long) {
                    emit(mapOf(
                        "type" to "wordPart",
                        "text" to text,
                        "timestampMs" to timeMs,
                    ))
                }
            })

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeId)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, session.readPipe)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, SPEECH_RATE)
                putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE)
                putExtra(RecognizerIntent.EXTRA_REQUEST_WORD_TIMING, true)
            }
            session.recognitionSessionStartNanos = SystemClock.elapsedRealtimeNanos()
            onDeviceRecognizer.startListening(intent)

            session.running.set(true)
            session.pipeThread = Thread({ writeSpeechPipe(session) }, "live-speech-pipe").apply { start() }
            audioRecorder.startRecording()
            if (audioRecorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                throw IllegalStateException("The microphone did not enter the recording state.")
            }
            session.audioStartNanos = readAudioStreamOriginNanos(audioRecorder, CAPTURE_RATE)
            session.captureThread = Thread({ captureAudio(session) }, "live-audio-capture").apply { start() }

            synchronized(stateLock) { active = session }
            result.success(mapOf(
                "audioPath" to output.absolutePath,
                "audioStartElapsedRealtimeNanos" to session.audioStartNanos,
                "recognitionSessionStartElapsedRealtimeNanos" to session.recognitionSessionStartNanos,
                "sampleRate" to CAPTURE_RATE,
                "recognitionMode" to "on-device-injected-pcm",
                "lowRamDevice" to lowRamDevice,
            ))
            emit(mapOf(
                "type" to "captureStarted",
                "audioStartElapsedRealtimeNanos" to session.audioStartNanos,
            ))
        } catch (failure: OutOfMemoryError) {
            val session = startingSession
            if (session != null) {
                session.running.set(false)
                try { session.recorder.stop() } catch (_: Exception) {}
                try { session.recognizer.cancel() } catch (_: Exception) {}
                session.speechQueue.clear()
                session.speechQueue.offer(session.speechEnd)
                try { session.writePipe.close() } catch (_: Exception) {}
                try { session.captureThread?.join(1_000L) } catch (_: Exception) {}
                try { session.pipeThread?.join(1_000L) } catch (_: Exception) {}
                session.captureThread?.interrupt()
                session.pipeThread?.interrupt()

                if (session.captureThread?.isAlive != true &&
                    session.captureResourcesReleased.compareAndSet(false, true)
                ) {
                    try { session.recorder.release() } catch (_: Exception) {}
                    try { session.encoder.stop() } catch (_: Exception) {}
                    try { session.encoder.release() } catch (_: Exception) {}
                    try { session.muxer?.stop() } catch (_: Exception) {}
                    try { session.muxer?.release() } catch (_: Exception) {}
                    session.muxer = null
                }
                synchronized(stateLock) {
                    if (active === session) active = null
                }
                try { session.recognizer.destroy() } catch (_: Exception) {}
                try { session.readPipe.close() } catch (_: Exception) {}
                try { session.writePipe.close() } catch (_: Exception) {}
            } else {
                try { recorder?.stop() } catch (_: Exception) {}
                try { recorder?.release() } catch (_: Exception) {}
                try { encoder?.stop() } catch (_: Exception) {}
                try { encoder?.release() } catch (_: Exception) {}
                pipes?.forEach { descriptor ->
                    try { descriptor.close() } catch (_: Exception) {}
                }
                try { recognizer?.destroy() } catch (_: Exception) {}
            }
            result.error(
                "DEVICE_LOW_MEMORY",
                "Android ran out of memory while starting Strict Live. Close other apps and retry. If this repeats, this phone may not have enough free memory for simultaneous camera, microphone, audio encoding and on-device recognition. Normal Video or Simple Reading can be used instead.",
                null,
            )
        } catch (failure: Exception) {
            val session = startingSession
            Thread({
                if (session != null) {
                    session.running.set(false)
                    try { session.recorder.stop() } catch (_: Exception) {}
                    try { session.recognizer.cancel() } catch (_: Exception) {}
                    session.speechQueue.clear()
                    session.speechQueue.offer(session.speechEnd)
                    try { session.writePipe.close() } catch (_: Exception) {}

                    try { session.captureThread?.join(5_000L) } catch (_: Exception) {}
                    try { session.pipeThread?.join(3_000L) } catch (_: Exception) {}
                    session.captureThread?.interrupt()
                    session.pipeThread?.interrupt()

                    val captureStillRunning = session.captureThread?.isAlive == true
                    if (!captureStillRunning &&
                        session.captureResourcesReleased.compareAndSet(false, true)
                    ) {
                        try { session.recorder.release() } catch (_: Exception) {}
                        try { session.encoder.stop() } catch (_: Exception) {}
                        try { session.encoder.release() } catch (_: Exception) {}
                        try { session.muxer?.stop() } catch (_: Exception) {}
                        try { session.muxer?.release() } catch (_: Exception) {}
                    }
                    synchronized(stateLock) {
                        if (active === session) active = null
                    }
                    mainHandler.post {
                        try { session.recognizer.destroy() } catch (_: Exception) {}
                        try { session.readPipe.close() } catch (_: Exception) {}
                        try { session.writePipe.close() } catch (_: Exception) {}
                        result.error(
                            "LIVE_AUDIO_START_FAILED",
                            failure.message ?: "Could not start live audio capture.",
                            null,
                        )
                    }
                } else {
                    try { recorder?.stop() } catch (_: Exception) {}
                    try { recorder?.release() } catch (_: Exception) {}
                    try { encoder?.stop() } catch (_: Exception) {}
                    try { encoder?.release() } catch (_: Exception) {}
                    pipes?.forEach { descriptor ->
                        try { descriptor.close() } catch (_: Exception) {}
                    }
                    mainHandler.post {
                        try { recognizer?.destroy() } catch (_: Exception) {}
                        result.error(
                            "LIVE_AUDIO_START_FAILED",
                            failure.message ?: "Could not start live audio capture.",
                            null,
                        )
                    }
                }
            }, "live-audio-start-cleanup").start()
        }
    }

    private fun cleanupSessionAfterFailure(
        session: Session,
        reason: String,
        result: MethodChannel.Result?,
    ) {
        session.running.set(false)
        try { session.recorder.stop() } catch (_: Exception) {}
        try { session.recognizer.cancel() } catch (_: Exception) {}
        session.speechQueue.clear()
        session.speechQueue.offer(session.speechEnd)
        try { session.writePipe.close() } catch (_: Exception) {}

        Thread({
            try { session.captureThread?.join(5_000L) } catch (_: Exception) {}
            try { session.pipeThread?.join(3_000L) } catch (_: Exception) {}
            session.captureThread?.interrupt()
            session.pipeThread?.interrupt()

            if (session.captureThread?.isAlive != true &&
                session.captureResourcesReleased.compareAndSet(false, true)
            ) {
                try { session.recorder.release() } catch (_: Exception) {}
                try { session.encoder.stop() } catch (_: Exception) {}
                try { session.encoder.release() } catch (_: Exception) {}
                try { session.muxer?.stop() } catch (_: Exception) {}
                try { session.muxer?.release() } catch (_: Exception) {}
                session.muxer = null
            }

            synchronized(stateLock) {
                if (active === session) active = null
            }
            mainHandler.post {
                try { session.recognizer.destroy() } catch (_: Exception) {}
                try { session.readPipe.close() } catch (_: Exception) {}
                try { session.writePipe.close() } catch (_: Exception) {}
                // Keep any partial AAC source. It may be the only remaining
                // recovery media if the encoder had already written samples.
                result?.error(
                    "LIVE_AUDIO_STOP_FAILED",
                    reason + (if (session.audioPath.isFile && session.audioPath.length() > 0L)
                        " Partial audio was preserved at " + session.audioPath.absolutePath
                        else ""),
                    null,
                )
            }
        }, "live-audio-failure-cleanup").start()
    }

    fun stop(result: MethodChannel.Result) {
        val session = synchronized(stateLock) { active }
        if (session == null) {
            result.error("LIVE_CAPTURE_NOT_ACTIVE", "No live audio capture is active.", null)
            return
        }
        session.running.set(false)
        try { session.recorder.stop() } catch (_: Exception) {}

        Thread({
            try {
                session.captureThread?.join(CAPTURE_STOP_TIMEOUT_MS)
                if (session.captureThread?.isAlive == true) {
                    throw IllegalStateException("Audio capture did not stop within the safety timeout.")
                }
                session.pipeThread?.join(PIPE_STOP_TIMEOUT_MS)
                if (session.pipeThread?.isAlive == true) {
                    throw IllegalStateException("The bounded recognition pipe did not close within the safety timeout.")
                }
                val recognizerEnded = session.recognitionEnded.await(RECOGNITION_END_TIMEOUT_MS, TimeUnit.MILLISECONDS)
                if (!recognizerEnded) {
                    session.recognitionFailed.set(true)
                    // Preserve the first actionable provider/OOM message rather
                    // than replacing it with a generic finalization timeout.
                    if (session.recognitionError == null) {
                        session.recognitionError =
                            "The recognizer did not finalize its segmented session after the PCM pipe closed."
                    }
                }
                val fileReady = session.audioPath.isFile && session.audioPath.length() > 0L
                val durationMs = session.capturedFrames * 1000L / CAPTURE_RATE

                mainHandler.post {
                    try { session.recognizer.destroy() } catch (_: Exception) {}
                    try { session.readPipe.close() } catch (_: Exception) {}
                    try { session.writePipe.close() } catch (_: Exception) {}
                    synchronized(stateLock) { if (active === session) active = null }

                    if (!fileReady || session.captureFailed.get()) {
                        result.error(
                            "LIVE_AUDIO_CAPTURE_FAILED",
                            session.captureError ?: "The separate audio source did not finalize safely.",
                            null,
                        )
                    } else {
                        result.success(mapOf(
                            "audioPath" to session.audioPath.absolutePath,
                            "durationMs" to durationMs,
                            "audioStartElapsedRealtimeNanos" to session.audioStartNanos,
                            "recognitionSessionStartElapsedRealtimeNanos" to session.recognitionSessionStartNanos,
                            "recognitionComplete" to (recognizerEnded && !session.recognitionFailed.get()),
                            "recognitionError" to session.recognitionError,
                            "captureError" to session.captureError,
                            "capturedFrames" to session.capturedFrames,
                        ))
                    }
                }
            } catch (failure: Exception) {
                cleanupSessionAfterFailure(
                    session,
                    failure.message ?: "Could not finalize live audio.",
                    result,
                )
            }
        }, "live-audio-finalize").start()
    }

    private fun readAudioStreamOriginNanos(
        recorder: AudioRecord,
        sampleRate: Int,
    ): Long {
        val timestamp = AudioTimestamp()
        repeat(20) {
            val status = recorder.getTimestamp(timestamp, AudioTimestamp.TIMEBASE_BOOTTIME)
            if (status == AudioRecord.SUCCESS && timestamp.framePosition >= 0L &&
                timestamp.nanoTime > 0L
            ) {
                val elapsedFramesNanos =
                    timestamp.framePosition * 1_000_000_000L / sampleRate
                val originNanos = timestamp.nanoTime - elapsedFramesNanos
                if (originNanos > 0L) return originNanos
            }
            Thread.sleep(10L)
        }
        throw IllegalStateException(
            "AudioRecord did not provide a BOOTTIME frame timestamp. Strict Live capture stopped to avoid unsynchronized audio/video.",
        )
    }

    fun monotonicTimeNanos(): Long = SystemClock.elapsedRealtimeNanos()

    private fun captureAudio(session: Session) {
        val samples = ShortArray(FRAMES_PER_READ)
        var totalFrames = 0L
        val speechDownsampler = SpeechPcmDownsampler()
        try {
            while (session.running.get()) {
                val count = session.recorder.read(samples, 0, samples.size, AudioRecord.READ_BLOCKING)
                if (count < 0) {
                    if (session.running.get()) throw IllegalStateException("Microphone read failed: " + count)
                    break
                }
                if (count == 0) continue

                var inputIndex = session.encoder.dequeueInputBuffer(ENCODER_INPUT_TIMEOUT_US)
                while (inputIndex < 0 && session.running.get()) {
                    drainEncoder(session, false)
                    inputIndex = session.encoder.dequeueInputBuffer(ENCODER_INPUT_TIMEOUT_US)
                }
                if (inputIndex < 0) break
                val input = session.encoder.getInputBuffer(inputIndex)
                    ?: throw IllegalStateException("AAC encoder returned no input buffer.")
                input.clear()
                for (index in 0 until count) input.putShort(samples[index])
                val ptsUs = totalFrames * 1_000_000L / CAPTURE_RATE
                session.encoder.queueInputBuffer(inputIndex, 0, count * 2, ptsUs, 0)
                totalFrames += count
                session.capturedFrames = totalFrames
                drainEncoder(session, false)

                val speechPcm = speechDownsampler.process(samples, count)

                if (speechPcm.isNotEmpty() && !session.recognitionFailed.get()) {
                    if (!session.speechQueue.offer(speechPcm)) {
                        session.recognitionFailed.set(true)
                        session.recognitionError = "The bounded speech queue overflowed; live matching stopped to protect audio capture."
                        emit(mapOf("type" to "recognitionError", "message" to session.recognitionError))
                        session.speechQueue.clear()
                        try { session.writePipe.close() } catch (_: Exception) {}
                    }
                }
            }
            var eosIndex = -1
            var eosAttempts = 0
            while (eosIndex < 0 && eosAttempts < MAX_ENCODER_EOS_POLLS) {
                eosIndex = session.encoder.dequeueInputBuffer(ENCODER_INPUT_TIMEOUT_US)
                if (eosIndex < 0) {
                    drainEncoder(session, false)
                    eosAttempts++
                }
            }
            if (eosIndex < 0) {
                throw IllegalStateException("AAC encoder did not accept end-of-stream.")
            }
            session.encoder.queueInputBuffer(
                eosIndex,
                0,
                0,
                totalFrames * 1_000_000L / CAPTURE_RATE,
                MediaCodec.BUFFER_FLAG_END_OF_STREAM,
            )
            drainEncoder(session, true)
        } catch (failure: OutOfMemoryError) {
            session.captureFailed.set(true)
            session.recognitionFailed.set(true)
            session.captureError =
                "Android ran out of memory during Strict Live audio capture. The capture was stopped and incomplete audio will not be treated as verified. Close other apps and retry."
            session.recognitionError = session.captureError
            session.running.set(false)
            session.speechQueue.clear()
            session.speechQueue.offer(session.speechEnd)
            try { session.recognizer.cancel() } catch (_: Exception) {}
            try { session.writePipe.close() } catch (_: Exception) {}
            // The recognizer is being cancelled because the audio capture has
            // failed. Do not make stop() wait for a provider callback that may
            // never arrive after an OOM.
            session.recognitionEnded.countDown()
            emit(mapOf("type" to "captureError", "message" to session.captureError))
        } catch (failure: Exception) {
            session.captureFailed.set(true)
            session.captureError = failure.message ?: "Live microphone capture failed."
            session.running.set(false)
            emit(mapOf("type" to "captureError", "message" to session.captureError))
        } finally {
            session.capturedFrames = totalFrames
            if (session.captureResourcesReleased.compareAndSet(false, true)) {
                try { session.recorder.release() } catch (_: Exception) {}
                try { session.encoder.stop() } catch (_: Exception) {}
                try { session.encoder.release() } catch (_: Exception) {}
                try { session.muxer?.stop() } catch (_: Exception) {}
                try { session.muxer?.release() } catch (_: Exception) {}
                session.muxer = null
            }
            try {
                if (!session.speechQueue.offer(session.speechEnd, 3, TimeUnit.SECONDS)) {
                    session.recognitionFailed.set(true)
                    session.recognitionError = "The recognizer pipe did not drain before shutdown."
                    session.speechQueue.clear()
                    session.speechQueue.offer(session.speechEnd)
                    try { session.writePipe.close() } catch (_: Exception) {}
                }
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                session.speechQueue.clear()
                session.speechQueue.offer(session.speechEnd)
            }
        }
    }

    private fun drainEncoder(session: Session, endOfStream: Boolean) {
        val info = MediaCodec.BufferInfo()
        var eos = false
        var idlePolls = 0
        while (!eos) {
            val index = session.encoder.dequeueOutputBuffer(
                info,
                if (endOfStream) ENCODER_INPUT_TIMEOUT_US else 0L,
            )
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!endOfStream) return
                    idlePolls++
                    if (idlePolls > MAX_ENCODER_EOS_POLLS) {
                        throw IllegalStateException("AAC encoder did not flush its final audio packets.")
                    }
                }
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    if (session.muxerStarted) {
                        throw IllegalStateException("AAC output format changed after muxing started.")
                    }
                    val muxer = MediaMuxer(
                        session.audioPath.absolutePath,
                        MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4,
                    )
                    session.muxerTrack = muxer.addTrack(session.encoder.outputFormat)
                    muxer.start()
                    session.muxer = muxer
                    session.muxerStarted = true
                }
                index >= 0 -> {
                    val buffer = session.encoder.getOutputBuffer(index)
                    if (buffer != null && info.size > 0 && session.muxerStarted) {
                        buffer.position(info.offset)
                        buffer.limit(info.offset + info.size)
                        session.muxer?.writeSampleData(session.muxerTrack, buffer, info)
                    }
                    eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                    session.encoder.releaseOutputBuffer(index, false)
                }
            }
        }
    }

    private fun describeRecognizerFailure(
        errorCode: Int,
        activityManager: ActivityManager?,
        lowRamDevice: Boolean,
    ): String {
        val memoryInfo = ActivityManager.MemoryInfo()
        val memoryInfoAvailable = activityManager != null &&
            runCatching { activityManager.getMemoryInfo(memoryInfo) }.isSuccess

        if (memoryInfoAvailable && memoryInfo.lowMemory) {
            return "Android reports critically low available memory while the on-device recognizer returned error code " +
                errorCode +
                ". Strict Live matching stopped safely. Close other apps and retry. If this repeats, this phone may not have enough available memory for Strict Live. Normal Video or Simple Reading remains available; no network fallback was used."
        }
        if (errorCode == SpeechRecognizer.ERROR_CLIENT && lowRamDevice) {
            return "The on-device recognizer stopped unexpectedly on a phone classified as low-RAM (error code " +
                errorCode +
                "). Available memory may be insufficient for Strict Live. Close other apps and retry. If this repeats, Strict Live may not run reliably on this phone. Normal Video or Simple Reading remains available; no network fallback was used."
        }
        return "The on-device recognizer returned error code " +
            errorCode +
            ". Strict Live matching stopped safely; no network fallback was used. Normal Video or Simple Reading remains available."
    }

    private fun writeSpeechPipe(session: Session) {
        val output = ParcelFileDescriptor.AutoCloseOutputStream(session.writePipe)
        try {
            while (true) {
                val chunk = session.speechQueue.poll(200, TimeUnit.MILLISECONDS) ?: continue
                if (chunk === session.speechEnd || chunk.isEmpty()) break
                output.write(chunk)
            }
            output.flush()
        } catch (failure: OutOfMemoryError) {
            if (session.recognitionFailed.compareAndSet(false, true) ||
                session.recognitionError == null
            ) {
                session.recognitionError =
                    "Android ran out of memory while streaming audio to the on-device recognizer. Strict Live matching stopped safely; camera/audio capture can continue. Close other apps and retry. If this repeats, Strict Live may not run reliably on this phone. Normal Video or Simple Reading remains available; no network fallback was used."
                emit(mapOf(
                    "type" to "recognitionError",
                    "message" to session.recognitionError,
                ))
            }
            // Stop only recognition. Keep the AAC source capture alive so
            // already-accepted lines and the original recording can be saved.
            session.speechQueue.clear()
            try { session.recognizer.cancel() } catch (_: Exception) {}
            session.recognitionEnded.countDown()
        } catch (failure: IOException) {
            if (!session.recognitionFailed.get()) {
                session.recognitionFailed.set(true)
                session.recognitionError = "The on-device recognizer stopped reading PCM: " + (failure.message ?: "pipe error")
                emit(mapOf("type" to "recognitionError", "message" to session.recognitionError))
            }
        } catch (failure: InterruptedException) {
            Thread.currentThread().interrupt()
        } finally {
            try { output.close() } catch (_: Exception) {}
        }
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { emitEvent(event) }
    }

    override fun close() {
        val session = synchronized(stateLock) { active } ?: return
        cleanupSessionAfterFailure(
            session,
            "The Android recording Activity closed before live capture could finish normally.",
            null,
        )
    }

    private companion object {
        const val CAPTURE_RATE = 48_000
        const val SPEECH_RATE = 16_000
        const val AAC_BIT_RATE = 128_000
        const val FRAMES_PER_READ = 3_072
        const val ENCODER_INPUT_TIMEOUT_US = 10_000L
        const val MAX_ENCODER_EOS_POLLS = 500
        const val CAPTURE_STOP_TIMEOUT_MS = 20_000L
        const val PIPE_STOP_TIMEOUT_MS = 10_000L
        const val RECOGNITION_END_TIMEOUT_MS = 15_000L
    }
}
