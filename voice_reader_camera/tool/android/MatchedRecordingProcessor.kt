package com.voicereader.voice_reader_camera

import android.annotation.TargetApi
import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.StatFs
import android.speech.RecognitionListener
import android.speech.RecognitionPart
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Effects
import androidx.media3.effect.Presentation
import androidx.media3.effect.RgbFilter
import androidx.media3.effect.RgbMatrix
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteOrder
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.atomic.AtomicBoolean

private data class DecodedPcm(
    val file: File,
    val sampleRate: Int,
    val channelCount: Int,
    val audioOffsetMs: Long,
    val mediaDurationMs: Long,
)

private data class ClipWindow(val startMs: Long, val endMs: Long)

class MatchedRecordingProcessor(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val activeTransformers = java.util.concurrent.ConcurrentHashMap<String, Transformer>()

    fun recognizeRecording(inputPath: String, localeId: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 34) {
            result.error(
                "WORD_TIMING_UNAVAILABLE",
                "Strict Matched Clips needs Android 14 or later for word-level timing. Normal video recording remains available; the source recording was kept.",
                null,
            )
            return
        }
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) {
            result.error(
                "ON_DEVICE_RECOGNITION_UNAVAILABLE",
                "This device does not report an available on-device speech recognizer. No network fallback was used; the source recording was kept.",
                null,
            )
            return
        }

        val source = File(inputPath)
        if (!source.isFile || source.length() <= 0L) {
            result.error("SOURCE_NOT_FOUND", "The source recording is missing or empty.", null)
            return
        }

        Thread {
            var decoded: DecodedPcm? = null
            try {
                val processingDirectory = File(source.parentFile, ".processing")
                if (!processingDirectory.exists() && !processingDirectory.mkdirs()) {
                    throw IllegalStateException("Could not create the private processing directory.")
                }
                cleanupStaleProcessingFiles(processingDirectory)
                val pcmFile = File(processingDirectory, "speech_${System.nanoTime()}.pcm")
                val pcm = try {
                    decodeAudioToPcm(source, pcmFile)
                } catch (failure: Exception) {
                    safeDelete(pcmFile)
                    throw failure
                }
                decoded = pcm
                mainHandler.post { startOnDeviceRecognition(pcm, localeId, result) }
            } catch (failure: Exception) {
                decoded?.file?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "AUDIO_DECODE_FAILED",
                        "${failure.message ?: "Could not decode the source audio."} The original recording was kept.",
                        null,
                    )
                }
            }
        }.start()
    }

    private fun getTrackTimeline(source: File, mediaType: String): Pair<Long, Long>? {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(source.absolutePath)
            for (index in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith(mediaType)) continue
                if (!format.containsKey(MediaFormat.KEY_DURATION)) continue
                val durationUs = format.getLong(MediaFormat.KEY_DURATION)
                extractor.selectTrack(index)
                val firstSampleUs = extractor.sampleTime
                val startUs = if (firstSampleUs >= 0L) firstSampleUs else 0L
                if (durationUs > 0L) return startUs to durationUs
            }
            return null
        } finally {
            extractor.release()
        }
    }

    private fun decodeAudioToPcm(source: File, output: File): DecodedPcm {
        val audioTimeline = getTrackTimeline(source, "audio/")
            ?: throw IllegalStateException("The source video contains no readable audio track.")
        val videoTimeline = getTrackTimeline(source, "video/")
            ?: throw IllegalStateException("The source recording contains no readable video track.")
        val overallStartUs = minOf(audioTimeline.first, videoTimeline.first)
        val overallEndUs = maxOf(
            audioTimeline.first + audioTimeline.second,
            videoTimeline.first + videoTimeline.second,
        )
        val mediaDurationMs = ((overallEndUs - overallStartUs).coerceAtLeast(0L) / 1000L)
        val audioOffsetMs = ((audioTimeline.first - overallStartUs).coerceAtLeast(0L) / 1000L)

        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        try {
            extractor.setDataSource(source.absolutePath)
            var audioTrackIndex = -1
            var inputFormat: MediaFormat? = null
            for (index in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = index
                    inputFormat = format
                    break
                }
            }
            if (audioTrackIndex < 0 || inputFormat == null) {
                throw IllegalStateException("The source audio track disappeared during decoding.")
            }
            val mime = inputFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("The source audio codec is unknown.")
            extractor.selectTrack(audioTrackIndex)
            val activeDecoder = MediaCodec.createDecoderByType(mime)
            decoder = activeDecoder
            activeDecoder.configure(inputFormat, null, null, 0)
            activeDecoder.start()

            val estimatedSampleRate = inputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            val estimatedChannelCount = inputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            val estimatedPcmBytes = mediaDurationMs * estimatedSampleRate.toLong() *
                estimatedChannelCount.toLong() * 2L / 1000L
            val requiredBytes = estimatedPcmBytes + source.length() * 2L + 24L * 1024L * 1024L
            val availableBytes = StatFs(source.parentFile?.absolutePath ?: context.filesDir.absolutePath)
                .availableBytes
            if (availableBytes < requiredBytes) {
                throw IllegalStateException(
                    "There is not enough free storage for safe local matching/export. Free space and retry; the original recording is preserved.",
                )
            }

            var inputDone = false
            var outputDone = false
            var outputFormat: MediaFormat? = null
            val bufferInfo = MediaCodec.BufferInfo()
            FileOutputStream(output, false).use { stream ->
                while (!outputDone) {
                    if (!inputDone) {
                        val inputIndex = activeDecoder.dequeueInputBuffer(10_000)
                        if (inputIndex >= 0) {
                            val inputBuffer = activeDecoder.getInputBuffer(inputIndex)
                                ?: throw IllegalStateException("Audio decoder input buffer was unavailable.")
                            inputBuffer.clear()
                            val size = extractor.readSampleData(inputBuffer, 0)
                            if (size < 0) {
                                activeDecoder.queueInputBuffer(
                                    inputIndex, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                )
                                inputDone = true
                            } else {
                                val presentationTimeUs = extractor.sampleTime.coerceAtLeast(0L)
                                activeDecoder.queueInputBuffer(inputIndex, 0, size, presentationTimeUs, 0)
                                extractor.advance()
                            }
                        }
                    }

                    val outputIndex = activeDecoder.dequeueOutputBuffer(bufferInfo, 10_000)
                    when {
                        outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            outputFormat = activeDecoder.outputFormat
                        }
                        outputIndex >= 0 -> {
                            val outputBuffer = activeDecoder.getOutputBuffer(outputIndex)
                            if (outputBuffer != null && bufferInfo.size > 0) {
                                val format = outputFormat ?: activeDecoder.outputFormat
                                val encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                    format.getInteger(MediaFormat.KEY_PCM_ENCODING)
                                } else {
                                    AudioFormat.ENCODING_PCM_16BIT
                                }
                                val bytes = outputBuffer.duplicate().apply {
                                    position(bufferInfo.offset)
                                    limit(bufferInfo.offset + bufferInfo.size)
                                }
                                when (encoding) {
                                    AudioFormat.ENCODING_PCM_16BIT -> {
                                        val chunk = ByteArray(bytes.remaining())
                                        bytes.get(chunk)
                                        stream.write(chunk)
                                    }
                                    AudioFormat.ENCODING_PCM_FLOAT -> {
                                        val floats = bytes.order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer()
                                        val pcmBytes = ByteBuffer.allocate(floats.remaining() * 2)
                                            .order(ByteOrder.LITTLE_ENDIAN)
                                        while (floats.hasRemaining()) {
                                            val sample = floats.get().coerceIn(-1.0f, 1.0f)
                                            pcmBytes.putShort((sample * Short.MAX_VALUE).toInt().toShort())
                                        }
                                        stream.write(pcmBytes.array())
                                    }
                                    else -> throw IllegalStateException(
                                        "The audio decoder returned an unsupported PCM encoding.",
                                    )
                                }
                            }
                            if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                                outputDone = true
                            }
                            activeDecoder.releaseOutputBuffer(outputIndex, false)
                        }
                    }
                }
                stream.flush()
            }

            val format = outputFormat ?: activeDecoder.outputFormat
            val sampleRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            val channelCount = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            val pcmLength = output.length()
            val bytesPerFrame = channelCount.toLong() * 2L
            if (sampleRate <= 0 || channelCount !in 1..2 || pcmLength <= 0L ||
                pcmLength % bytesPerFrame != 0L
            ) {
                throw IllegalStateException("Decoded audio format or duration is invalid.")
            }
            return DecodedPcm(
                file = output,
                sampleRate = sampleRate,
                channelCount = channelCount,
                audioOffsetMs = audioOffsetMs,
                mediaDurationMs = mediaDurationMs,
            )
        } finally {
            try { decoder?.stop() } catch (_: Exception) {}
            try { decoder?.release() } catch (_: Exception) {}
            extractor.release()
        }
    }

    @TargetApi(34)
    private fun startOnDeviceRecognition(pcm: DecodedPcm, localeId: String, result: MethodChannel.Result) {
        val recognizer = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } catch (failure: Exception) {
            safeDelete(pcm.file)
            result.error(
                "ON_DEVICE_RECOGNIZER_START_FAILED",
                "The on-device recognizer could not be created: ${failure.message}. The original was kept.",
                null,
            )
            return
        }
        val descriptor = try {
            ParcelFileDescriptor.open(pcm.file, ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (failure: Exception) {
            recognizer.destroy()
            safeDelete(pcm.file)
            result.error(
                "PCM_SOURCE_OPEN_FAILED",
                "The local audio source could not be opened: ${failure.message}. The original was kept.",
                null,
            )
            return
        }

        val completed = AtomicBoolean(false)
        val segments = mutableListOf<List<Map<String, Any>>>()
        val timeout = Runnable {
            finishRecognition(
                recognizer, descriptor, pcm, completed, segments, result,
                "On-device recognition timed out before complete timestamped segments arrived.",
            )
        }

        fun partsFrom(bundle: android.os.Bundle): List<Map<String, Any>> {
            val parts = try {
                bundle.getParcelableArrayList<RecognitionPart>(SpeechRecognizer.RECOGNITION_PARTS)
            } catch (_: Exception) {
                null
            } ?: return emptyList()
            return parts.mapNotNull { part ->
                val text = part.rawText.trim()
                val timestamp = part.timestampMillis
                if (text.isEmpty() || timestamp < 0L) null else mapOf(
                    "text" to text,
                    "timestampMs" to (timestamp + pcm.audioOffsetMs),
                )
            }
        }

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeId)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, descriptor)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, pcm.channelCount)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, pcm.sampleRate)
            // Android's segmented-session contract expects the audio-source
            // extra's key, not a Boolean. This keeps one recognition session
            // open until the supplied ParcelFileDescriptor reaches EOF.
            putExtra(
                RecognizerIntent.EXTRA_SEGMENTED_SESSION,
                RecognizerIntent.EXTRA_AUDIO_SOURCE,
            )
            putExtra(RecognizerIntent.EXTRA_REQUEST_WORD_TIMING, true)
        }

        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: android.os.Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onError(error: Int) {
                mainHandler.removeCallbacks(timeout)
                finishRecognition(
                    recognizer, descriptor, pcm, completed, segments, result,
                    "The installed on-device speech service could not provide complete timestamped segments (error $error).",
                )
            }
            override fun onResults(results: android.os.Bundle?) {
                mainHandler.removeCallbacks(timeout)
                if (segments.isEmpty()) {
                    val finalParts = results?.let { partsFrom(it) } ?: emptyList()
                    if (finalParts.isNotEmpty()) segments.add(finalParts)
                }
                finishRecognition(recognizer, descriptor, pcm, completed, segments, result, null)
            }
            override fun onPartialResults(partialResults: android.os.Bundle?) {}
            override fun onEvent(eventType: Int, params: android.os.Bundle?) {}
            override fun onSegmentResults(segmentResults: android.os.Bundle) {
                val segment = partsFrom(segmentResults)
                if (segment.isNotEmpty()) segments.add(segment)
            }
            override fun onEndOfSegmentedSession() {
                mainHandler.removeCallbacks(timeout)
                finishRecognition(recognizer, descriptor, pcm, completed, segments, result, null)
            }
        })

        // Recognition consumes the injected recording, so a fixed two-minute
        // wall-clock timeout incorrectly aborts longer (30–60 minute) files.
        // Allow the media duration plus a bounded grace period for slow services.
        val timeoutMs = if (pcm.mediaDurationMs > Long.MAX_VALUE - 120_000L) {
            Long.MAX_VALUE
        } else {
            maxOf(120_000L, pcm.mediaDurationMs + 120_000L)
        }
        mainHandler.postDelayed(timeout, timeoutMs)
        try {
            recognizer.startListening(intent)
        } catch (failure: Exception) {
            mainHandler.removeCallbacks(timeout)
            finishRecognition(
                recognizer, descriptor, pcm, completed, segments, result,
                "The on-device recognizer rejected the injected local audio source: ${failure.message}",
            )
        }
    }

    private fun finishRecognition(
        recognizer: SpeechRecognizer,
        descriptor: ParcelFileDescriptor,
        pcm: DecodedPcm,
        completed: AtomicBoolean,
        segments: List<List<Map<String, Any>>>,
        result: MethodChannel.Result,
        error: String?,
    ) {
        if (!completed.compareAndSet(false, true)) return
        try { recognizer.destroy() } catch (_: Exception) {}
        try { descriptor.close() } catch (_: Exception) {}
        safeDelete(pcm.file)
        if (error != null) {
            result.error("TIMESTAMPED_RECOGNITION_FAILED", "$error The original recording was preserved.", null)
        } else if (segments.isEmpty()) {
            result.error(
                "SEGMENTED_WORD_TIMING_UNAVAILABLE",
                "The speech service did not provide timestamped segments. No approximate fallback was used; the original was preserved.",
                null,
            )
        } else {
            result.success(mapOf("segments" to segments, "durationMs" to pcm.mediaDurationMs))
        }
    }

    @OptIn(UnstableApi::class)
    fun mergeCameraXSegments(
        rawPaths: List<String>,
        outputPath: String,
        result: MethodChannel.Result,
    ) {
        val segments = rawPaths.map { raw -> File(raw) }
        if (segments.isEmpty() || segments.size > 500) {
            result.error(
                "INVALID_CAMERA_SEGMENTS",
                "Camera switch merge needs between 1 and 500 completed segments.",
                null,
            )
            return
        }
        if (segments.any { !it.isFile || it.length() <= 0L }) {
            result.error(
                "CAMERA_SEGMENT_NOT_FOUND",
                "A camera switch segment is missing or empty. Original segments were preserved.",
                null,
            )
            return
        }
        val output = File(outputPath)
        if (segments.any { it.absolutePath == output.absolutePath }) {
            result.error("INVALID_OUTPUT_PATH", "The merged output must not overwrite a source segment.", null)
            return
        }

        Thread({
            var temporary: File? = null
            try {
                val firstExtractor = MediaExtractor()
                val firstFormat: MediaFormat
                try {
                    firstExtractor.setDataSource(segments.first().absolutePath)
                    var selected: MediaFormat? = null
                    for (index in 0 until firstExtractor.trackCount) {
                        val candidate = firstExtractor.getTrackFormat(index)
                        val mime = candidate.getString(MediaFormat.KEY_MIME) ?: continue
                        if (mime.startsWith("video/")) {
                            selected = candidate
                            break
                        }
                    }
                    firstFormat = selected
                        ?: throw IllegalStateException("The first CameraX segment has no readable video track.")
                } finally {
                    firstExtractor.release()
                }

                val rawWidth = firstFormat.getInteger(MediaFormat.KEY_WIDTH)
                val rawHeight = firstFormat.getInteger(MediaFormat.KEY_HEIGHT)
                val rotation = if (firstFormat.containsKey("rotation-degrees")) {
                    firstFormat.getInteger("rotation-degrees")
                } else 0
                val outputWidth = if (rotation == 90 || rotation == 270) rawHeight else rawWidth
                val outputHeight = if (rotation == 90 || rotation == 270) rawWidth else rawHeight
                if (outputWidth <= 0 || outputHeight <= 0) {
                    throw IllegalStateException("The first CameraX segment returned invalid video dimensions.")
                }

                val editedItems = segments.map { segment ->
                    val mediaItem = MediaItem.fromUri(Uri.fromFile(segment))
                    val presentation = Presentation.createForWidthAndHeight(
                        outputWidth,
                        outputHeight,
                        Presentation.LAYOUT_SCALE_TO_FIT,
                    )
                    EditedMediaItem.Builder(mediaItem)
                        .setEffects(Effects(emptyList(), listOf(presentation)))
                        .build()
                }
                val sequence = EditedMediaItemSequence.Builder(editedItems).build()
                val composition = Composition.Builder(sequence).build()

                val parent = output.parentFile ?: context.filesDir
                if (!parent.exists() && !parent.mkdirs()) {
                    throw IllegalStateException("Could not create the final recordings directory.")
                }
                val tempOutput = File(
                    parent,
                    output.nameWithoutExtension + ".partial.mp4",
                )
                temporary = tempOutput
                safeDelete(tempOutput, output)

                mainHandler.post {
                    try {
                        val transformer = Transformer.Builder(context)
                            .addListener(object : Transformer.Listener {
                                override fun onCompleted(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                ) {
                                    activeTransformers.remove(output.absolutePath)
                                    try {
                                        if (!tempOutput.isFile || tempOutput.length() <= 0L) {
                                            throw IllegalStateException("Media3 completed without a usable MP4.")
                                        }
                                        if (output.exists() && !output.delete()) {
                                            throw IllegalStateException("Could not replace the reserved output file.")
                                        }
                                        if (!tempOutput.renameTo(output)) {
                                            throw IllegalStateException("Could not finalize the merged camera recording.")
                                        }
                                        result.success(mapOf(
                                            "status" to "success",
                                            "outputPath" to output.absolutePath,
                                            "segmentCount" to segments.size,
                                            "sizeBytes" to output.length(),
                                        ))
                                    } catch (failure: Exception) {
                                        safeDelete(tempOutput)
                                        result.error(
                                            "CAMERA_SEGMENT_FINALIZE_FAILED",
                                            (failure.message ?: "Could not finalize the merged camera recording.") +
                                                " Original segments were preserved.",
                                            null,
                                        )
                                    }
                                }

                                override fun onError(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                    exportException: ExportException,
                                ) {
                                    activeTransformers.remove(output.absolutePath)
                                    safeDelete(tempOutput)
                                    result.error(
                                        "CAMERA_SEGMENT_MERGE_FAILED",
                                        (exportException.message ?: "Media3 could not merge the CameraX segments.") +
                                            " Original segments were preserved.",
                                        null,
                                    )
                                }
                            })
                            .build()
                        activeTransformers[output.absolutePath] = transformer
                        transformer.start(composition, tempOutput.absolutePath)
                    } catch (failure: Exception) {
                        activeTransformers.remove(output.absolutePath)
                        safeDelete(tempOutput)
                        result.error(
                            "CAMERA_SEGMENT_MERGE_FAILED",
                            (failure.message ?: "Could not start the CameraX segment merge.") +
                                " Original segments were preserved.",
                            null,
                        )
                    }
                }
            } catch (failure: Exception) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "CAMERA_SEGMENT_MERGE_FAILED",
                        (failure.message ?: "Could not merge CameraX recording segments.") +
                            " Original segments were preserved.",
                        null,
                    )
                }
            }
        }, "camera-x-segment-merge").start()
    }

    fun mergeVideoSegmentsWithAudio(
        rawSegments: List<Map<String, Any>>,
        audioPath: String,
        outputPath: String,
        audioOffsetUs: Long,
        result: MethodChannel.Result,
    ) {
        if (audioOffsetUs < 0L) {
            result.error("INVALID_AUDIO_OFFSET", "Audio must start at or after the camera timeline origin.", null)
            return
        }
        val segments = rawSegments.mapNotNull { raw ->
            val path = raw["path"] as? String ?: return@mapNotNull null
            val start = (raw["startMs"] as? Number)?.toLong() ?: return@mapNotNull null
            val end = (raw["endMs"] as? Number)?.toLong() ?: return@mapNotNull null
            if (path.isBlank() || start < 0L || end <= start) null
            else VideoSegmentSource(File(path), start * 1000L, end * 1000L)
        }.sortedBy { it.startUs }
        if (segments.isEmpty()) {
            result.error("NO_VIDEO_SEGMENTS", "The rolling buffer contains no finalized video segments.", null)
            return
        }
        for (index in segments.indices) {
            val segment = segments[index]
            if (!segment.file.isFile || segment.file.length() <= 0L) {
                result.error("SEGMENT_NOT_FOUND", "A pinned Camera2 video segment is missing or empty.", null)
                return
            }
            if (index > 0 && segment.startUs < segments[index - 1].endUs) {
                result.error("OVERLAPPING_SEGMENTS", "Camera2 segment metadata is not chronological.", null)
                return
            }
        }

        val audio = File(audioPath)
        val output = File(outputPath)
        if (!audio.isFile || audio.length() <= 0L) {
            result.error("AUDIO_SOURCE_NOT_FOUND", "The separate live microphone source is missing or empty.", null)
            return
        }
        if (output.absolutePath == audio.absolutePath ||
            segments.any { it.file.absolutePath == output.absolutePath }
        ) {
            result.error("INVALID_OUTPUT_PATH", "The synchronized source must not overwrite any input file.", null)
            return
        }

        Thread({
            var temporary: File? = null
            try {
                val parentDirectory = output.parentFile ?: context.filesDir
                if (!parentDirectory.exists() && !parentDirectory.mkdirs()) {
                    throw IllegalStateException("Could not create the final recording directory.")
                }
                temporary = File(parentDirectory, output.name + ".partial")
                safeDelete(temporary, output)
                val normalizedSegments = normalizeSegmentsForMux(segments)
                val durationMs = try {
                    muxVideoSegmentsAndAudio(
                        videoSegments = normalizedSegments,
                        audioSource = audio,
                        output = temporary,
                        audioOffsetUs = audioOffsetUs,
                    )
                } finally {
                    normalizedSegments
                        .filter { normalized -> segments.none { it.file == normalized.file } }
                        .forEach { normalized -> safeDelete(normalized.file) }
                }
                if (!temporary.isFile || temporary.length() <= 0L) {
                    throw IllegalStateException("The synchronized source file was empty.")
                }
                if (!temporary.renameTo(output)) {
                    throw IllegalStateException("Could not finalize the synchronized source file.")
                }
                mainHandler.post {
                    result.success(mapOf(
                        "status" to "success",
                        "outputPath" to output.absolutePath,
                        "durationMs" to durationMs,
                        "videoSegmentCount" to segments.size,
                        "sizeBytes" to output.length(),
                    ))
                }
            } catch (failure: Exception) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "SEGMENT_MUX_FAILED",
                        (failure.message ?: "Could not join rolling video segments with the separate microphone source.") +
                            " Original segment and audio files were preserved.",
                        null,
                    )
                }
            }
        }, "live-segment-av-mux").start()
    }

    private data class VideoSegmentSource(
        val file: File,
        val startUs: Long,
        val endUs: Long,
    )

    private data class SegmentVideoFormat(
        val mime: String,
        val width: Int,
        val height: Int,
        val rotation: Int,
    )

    /**
     * Camera2 front and rear sensors can report different MP4 rotation metadata.
     * A single final MP4 cannot carry a different orientation hint per segment.
     * When formats/orientation differ, normalize every segment through Media3
     * before the timestamp-preserving mux. Original segments are never modified.
     */
    @OptIn(UnstableApi::class)
    private fun normalizeSegmentsForMux(
        segments: List<VideoSegmentSource>,
    ): List<VideoSegmentSource> {
        val formats = segments.map { readSegmentVideoFormat(it.file) }
        val first = formats.first()
        val needsNormalization = formats.any {
            it.mime != first.mime ||
                it.width != first.width ||
                it.height != first.height ||
                it.rotation != first.rotation
        }
        if (!needsNormalization) return segments

        val outputWidth = if (first.rotation == 90 || first.rotation == 270) {
            first.height
        } else {
            first.width
        }
        val outputHeight = if (first.rotation == 90 || first.rotation == 270) {
            first.width
        } else {
            first.height
        }
        if (outputWidth <= 0 || outputHeight <= 0) {
            throw IllegalStateException("The first Camera2 segment has invalid oriented dimensions.")
        }

        val normalized = mutableListOf<VideoSegmentSource>()
        try {
            segments.forEachIndexed { index, segment ->
                val parent = segment.file.parentFile ?: context.cacheDir
                val temporary = File(
                    parent,
                    "normalized_" + System.nanoTime().toString() + "_" + index.toString() + ".mp4",
                )
                safeDelete(temporary)
                val presentation = Presentation.createForWidthAndHeight(
                    outputWidth,
                    outputHeight,
                    Presentation.LAYOUT_SCALE_TO_FIT,
                )
                val edited = EditedMediaItem.Builder(
                    MediaItem.fromUri(Uri.fromFile(segment.file)),
                )
                    .setRemoveAudio(true)
                    .setEffects(Effects(emptyList(), listOf(presentation)))
                    .build()
                val completed = CountDownLatch(1)
                val started = CountDownLatch(1)
                var exportFailure: Exception? = null
                var startFailure: Exception? = null
                var transformer: Transformer? = null
                mainHandler.post {
                    try {
                        val created = Transformer.Builder(context)
                            .addListener(object : Transformer.Listener {
                                override fun onCompleted(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                ) {
                                    activeTransformers.remove(temporary.absolutePath)
                                    completed.countDown()
                                }

                                override fun onError(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                    exportException: ExportException,
                                ) {
                                    activeTransformers.remove(temporary.absolutePath)
                                    exportFailure = exportException
                                    completed.countDown()
                                }
                            })
                            .build()
                        transformer = created
                        activeTransformers[temporary.absolutePath] = created
                        created.start(edited, temporary.absolutePath)
                    } catch (failure: Exception) {
                        startFailure = failure
                        completed.countDown()
                    } finally {
                        started.countDown()
                    }
                }
                try {
                    if (!started.await(10, java.util.concurrent.TimeUnit.SECONDS)) {
                        throw IllegalStateException("Media3 could not start segment normalization on the application thread.")
                    }
                    startFailure?.let { throw it }
                    if (!completed.await(120, java.util.concurrent.TimeUnit.SECONDS)) {
                        val cancelled = CountDownLatch(1)
                        mainHandler.post {
                            try { transformer?.cancel() } catch (_: Exception) {}
                            finally { cancelled.countDown() }
                        }
                        cancelled.await(5, java.util.concurrent.TimeUnit.SECONDS)
                        throw IllegalStateException("Media3 timed out while normalizing a switched-camera segment.")
                    }
                    exportFailure?.let { throw it }
                    if (!temporary.isFile || temporary.length() <= 0L) {
                        throw IllegalStateException("Media3 returned an empty normalized camera segment.")
                    }
                    normalized.add(
                        VideoSegmentSource(
                            file = temporary,
                            startUs = segment.startUs,
                            endUs = segment.endUs,
                        ),
                    )
                } catch (failure: Exception) {
                    activeTransformers.remove(temporary.absolutePath)
                    safeDelete(temporary)
                    throw failure
                }
            }
            return normalized
        } catch (failure: Exception) {
            normalized.forEach { safeDelete(it.file) }
            throw failure
        }
    }

    private fun readSegmentVideoFormat(file: File): SegmentVideoFormat {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(file.absolutePath)
            for (index in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith("video/")) continue
                val width = format.getInteger(MediaFormat.KEY_WIDTH)
                val height = format.getInteger(MediaFormat.KEY_HEIGHT)
                val rotation = if (format.containsKey("rotation-degrees")) {
                    format.getInteger("rotation-degrees")
                } else 0
                return SegmentVideoFormat(mime, width, height, rotation)
            }
            throw IllegalStateException("A Camera2 segment has no readable video track.")
        } finally {
            extractor.release()
        }
    }

    private fun muxVideoSegmentsAndAudio(
        videoSegments: List<VideoSegmentSource>,
        audioSource: File,
        output: File,
        audioOffsetUs: Long,
    ): Long {
        val audioExtractor = MediaExtractor()
        var videoExtractor: MediaExtractor? = null
        var muxer: MediaMuxer? = null
        try {
            audioExtractor.setDataSource(audioSource.absolutePath)
            var audioTrackIndex = -1
            var audioFormat: MediaFormat? = null
            for (index in 0 until audioExtractor.trackCount) {
                val candidate = audioExtractor.getTrackFormat(index)
                val mime = candidate.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = index
                    audioFormat = candidate
                    break
                }
            }
            if (audioTrackIndex < 0 || audioFormat == null) {
                throw IllegalStateException("The live microphone file has no readable audio track.")
            }
            audioExtractor.selectTrack(audioTrackIndex)

            var videoFormat: MediaFormat? = null
            var firstVideoTrack = -1
            val firstExtractor = MediaExtractor()
            try {
                firstExtractor.setDataSource(videoSegments.first().file.absolutePath)
                for (index in 0 until firstExtractor.trackCount) {
                    val candidate = firstExtractor.getTrackFormat(index)
                    val mime = candidate.getString(MediaFormat.KEY_MIME) ?: continue
                    if (mime.startsWith("video/")) {
                        firstVideoTrack = index
                        videoFormat = candidate
                        break
                    }
                }
            } finally {
                firstExtractor.release()
            }
            if (firstVideoTrack < 0 || videoFormat == null) {
                throw IllegalStateException("The first Camera2 segment has no readable video track.")
            }
            val expectedMime = videoFormat.getString(MediaFormat.KEY_MIME)
            val expectedWidth = if (videoFormat.containsKey(MediaFormat.KEY_WIDTH)) {
                videoFormat.getInteger(MediaFormat.KEY_WIDTH)
            } else -1
            val expectedHeight = if (videoFormat.containsKey(MediaFormat.KEY_HEIGHT)) {
                videoFormat.getInteger(MediaFormat.KEY_HEIGHT)
            } else -1

            val activeMuxer = MediaMuxer(
                output.absolutePath,
                MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4,
            )
            muxer = activeMuxer
            val muxVideoTrack = activeMuxer.addTrack(videoFormat)
            val muxAudioTrack = activeMuxer.addTrack(audioFormat)
            val rotation = if (videoFormat.containsKey("rotation-degrees")) {
                videoFormat.getInteger("rotation-degrees")
            } else 0
            if (rotation == 90 || rotation == 180 || rotation == 270) {
                activeMuxer.setOrientationHint(rotation)
            }
            activeMuxer.start()

            val videoBuffer = ByteBuffer.allocateDirect(sampleBufferCapacity(videoFormat))
            val audioBuffer = ByteBuffer.allocateDirect(sampleBufferCapacity(audioFormat))
            val videoInfo = MediaCodec.BufferInfo()
            val audioInfo = MediaCodec.BufferInfo()

            // Ring-buffer retention can begin well after the original start.
            // Rebase the joined source to its first retained segment so its MP4
            // starts at PTS zero; Dart subtracts this same origin from clip windows.
            val timelineOriginUs = videoSegments.first().startUs
            var segmentIndex = 0
            var segmentStartUs = 0L
            var segmentEndUs = 0L
            var firstLocalVideoPtsUs = 0L
            var videoSize = -1
            var videoGlobalTimeUs = Long.MAX_VALUE
            var videoTimeUs = Long.MAX_VALUE

            fun openNextVideoSegment(): Boolean {
                try { videoExtractor?.release() } catch (_: Exception) {}
                videoExtractor = null
                while (segmentIndex < videoSegments.size) {
                    val segment = videoSegments[segmentIndex++]
                    val extractor = MediaExtractor()
                    try {
                        extractor.setDataSource(segment.file.absolutePath)
                        var trackIndex = -1
                        var formatForSegment: MediaFormat? = null
                        for (index in 0 until extractor.trackCount) {
                            val candidate = extractor.getTrackFormat(index)
                            val mime = candidate.getString(MediaFormat.KEY_MIME) ?: continue
                            if (mime.startsWith("video/")) {
                                trackIndex = index
                                formatForSegment = candidate
                                break
                            }
                        }
                        if (trackIndex < 0 || formatForSegment == null) {
                            extractor.release()
                            throw IllegalStateException("A Camera2 segment has no video track.")
                        }
                        val mime = formatForSegment.getString(MediaFormat.KEY_MIME)
                        val width = if (formatForSegment.containsKey(MediaFormat.KEY_WIDTH)) {
                            formatForSegment.getInteger(MediaFormat.KEY_WIDTH)
                        } else -1
                        val height = if (formatForSegment.containsKey(MediaFormat.KEY_HEIGHT)) {
                            formatForSegment.getInteger(MediaFormat.KEY_HEIGHT)
                        } else -1
                        if (mime != expectedMime || width != expectedWidth || height != expectedHeight) {
                            extractor.release()
                            throw IllegalStateException("Camera2 video format changed between rolling segments.")
                        }
                        extractor.selectTrack(trackIndex)
                        videoBuffer.clear()
                        val size = extractor.readSampleData(videoBuffer, 0)
                        if (size < 0) {
                            extractor.release()
                            continue
                        }
                        videoExtractor = extractor
                        segmentStartUs = segment.startUs
                        segmentEndUs = segment.endUs
                        firstLocalVideoPtsUs = extractor.sampleTime.coerceAtLeast(0L)
                        videoSize = size
                        videoGlobalTimeUs = segmentStartUs
                        videoTimeUs = segmentStartUs - timelineOriginUs
                        return true
                    } catch (failure: Exception) {
                        try { extractor.release() } catch (_: Exception) {}
                        throw failure
                    }
                }
                videoSize = -1
                videoTimeUs = Long.MAX_VALUE
                return false
            }

            fun advanceVideoSample() {
                val extractor = videoExtractor ?: run {
                    openNextVideoSegment()
                    return
                }
                videoBuffer.clear()
                if (!extractor.advance()) {
                    openNextVideoSegment()
                    return
                }
                val size = extractor.readSampleData(videoBuffer, 0)
                if (size < 0) {
                    openNextVideoSegment()
                    return
                }
                val localPts = extractor.sampleTime
                val globalPts = segmentStartUs + (localPts - firstLocalVideoPtsUs).coerceAtLeast(0L)
                if (globalPts >= segmentEndUs) {
                    openNextVideoSegment()
                    return
                }
                videoSize = size
                videoGlobalTimeUs = globalPts
                videoTimeUs = globalPts - timelineOriginUs
            }

            // Audio PTS is monotonic. Advance one interval cursor instead
            // of scanning every retained segment for every AAC sample.
            var audioCoverageIndex = 0
            fun audioIsWithinRetainedVideo(timeUs: Long): Boolean {
                while (audioCoverageIndex < videoSegments.size &&
                    videoSegments[audioCoverageIndex].endUs <= timeUs
                ) {
                    audioCoverageIndex++
                }
                if (audioCoverageIndex >= videoSegments.size) return false
                val segment = videoSegments[audioCoverageIndex]
                return timeUs >= segment.startUs && timeUs < segment.endUs
            }

            openNextVideoSegment()
            audioBuffer.clear()
            var audioSize = audioExtractor.readSampleData(audioBuffer, 0)
            var rawAudioTimeUs = if (audioSize >= 0) audioExtractor.sampleTime else Long.MAX_VALUE
            var audioGlobalTimeUs = if (audioSize >= 0) rawAudioTimeUs + audioOffsetUs else Long.MAX_VALUE
            var audioTimeUs = if (audioSize >= 0) audioGlobalTimeUs - timelineOriginUs else Long.MAX_VALUE

            while (videoSize >= 0 || audioSize >= 0) {
                val writeVideo = videoSize >= 0 &&
                    (audioSize < 0 || videoTimeUs <= audioTimeUs)
                if (writeVideo) {
                    val extractor = videoExtractor
                        ?: throw IllegalStateException("The video segment reader became unavailable.")
                    videoInfo.set(0, videoSize, videoTimeUs, extractor.sampleFlags)
                    videoBuffer.position(0)
                    videoBuffer.limit(videoSize)
                    activeMuxer.writeSampleData(muxVideoTrack, videoBuffer, videoInfo)
                    advanceVideoSample()
                } else {
                    if (audioSize > 0 && audioIsWithinRetainedVideo(audioGlobalTimeUs)) {
                        audioInfo.set(0, audioSize, audioTimeUs, audioExtractor.sampleFlags)
                        audioBuffer.position(0)
                        audioBuffer.limit(audioSize)
                        activeMuxer.writeSampleData(muxAudioTrack, audioBuffer, audioInfo)
                    }
                    audioBuffer.clear()
                    if (!audioExtractor.advance()) {
                        audioSize = -1
                        audioTimeUs = Long.MAX_VALUE
                    } else {
                        audioSize = audioExtractor.readSampleData(audioBuffer, 0)
                        rawAudioTimeUs = if (audioSize >= 0) audioExtractor.sampleTime else Long.MAX_VALUE
                        audioGlobalTimeUs = if (audioSize >= 0) rawAudioTimeUs + audioOffsetUs else Long.MAX_VALUE
                        audioTimeUs = if (audioSize >= 0) audioGlobalTimeUs - timelineOriginUs else Long.MAX_VALUE
                    }
                }
            }

            activeMuxer.stop()
            return ((videoSegments.maxOf { it.endUs } - timelineOriginUs) / 1000L)
                .coerceAtLeast(1L)
        } finally {
            try { videoExtractor?.release() } catch (_: Exception) {}
            try { audioExtractor.release() } catch (_: Exception) {}
            try { muxer?.release() } catch (_: Exception) {}
        }
    }

    fun mergeSilentVideoWithAudio(
        videoPath: String,
        audioPath: String,
        outputPath: String,
        audioOffsetUs: Long,
        result: MethodChannel.Result,
    ) {
        if (audioOffsetUs < 0L) {
            result.error("INVALID_AUDIO_OFFSET", "Audio must start at or after the video timeline origin.", null)
            return
        }
        val video = File(videoPath)
        val audio = File(audioPath)
        val output = File(outputPath)
        if (!video.isFile || video.length() <= 0L || !audio.isFile || audio.length() <= 0L) {
            result.error("SOURCE_NOT_FOUND", "The silent video or live audio source is missing.", null)
            return
        }
        if (video.absolutePath == output.absolutePath || audio.absolutePath == output.absolutePath) {
            result.error("INVALID_OUTPUT_PATH", "The muxed source must not overwrite an input file.", null)
            return
        }

        Thread({
            var temporary: File? = null
            try {
                val parent = output.parentFile ?: context.filesDir
                if (!parent.exists() && !parent.mkdirs()) {
                    throw IllegalStateException("Could not create the mux output directory.")
                }
                temporary = File(parent, output.name + ".partial")
                safeDelete(temporary, output)
                val durationMs = muxVideoAndAudioTracks(
                    videoSource = video,
                    audioSource = audio,
                    output = temporary,
                    audioOffsetUs = audioOffsetUs,
                )
                if (!temporary.isFile || temporary.length() <= 0L) {
                    throw IllegalStateException("The muxed source was empty.")
                }
                if (!temporary.renameTo(output)) {
                    throw IllegalStateException("Could not finalize the muxed source file.")
                }
                mainHandler.post {
                    result.success(mapOf(
                        "status" to "success",
                        "outputPath" to output.absolutePath,
                        "durationMs" to durationMs,
                        "sizeBytes" to output.length(),
                    ))
                }
            } catch (failure: Exception) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "MUX_FAILED",
                        (failure.message ?: "Could not synchronize the live audio and camera video.") +
                            " Both source files were preserved.",
                        null,
                    )
                }
            }
        }, "live-av-mux").start()
    }

    private fun muxVideoAndAudioTracks(
        videoSource: File,
        audioSource: File,
        output: File,
        audioOffsetUs: Long,
    ): Long {
        val videoExtractor = MediaExtractor()
        val audioExtractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        try {
            videoExtractor.setDataSource(videoSource.absolutePath)
            audioExtractor.setDataSource(audioSource.absolutePath)

            var videoSourceTrack = -1
            var audioSourceTrack = -1
            var videoFormat: MediaFormat? = null
            var audioFormat: MediaFormat? = null
            for (index in 0 until videoExtractor.trackCount) {
                val format = videoExtractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/")) {
                    videoSourceTrack = index
                    videoFormat = format
                    break
                }
            }
            for (index in 0 until audioExtractor.trackCount) {
                val format = audioExtractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    audioSourceTrack = index
                    audioFormat = format
                    break
                }
            }
            if (videoSourceTrack < 0 || videoFormat == null) {
                throw IllegalStateException("The camera source has no readable video track.")
            }
            if (audioSourceTrack < 0 || audioFormat == null) {
                throw IllegalStateException("The live microphone source has no readable audio track.")
            }

            videoExtractor.selectTrack(videoSourceTrack)
            audioExtractor.selectTrack(audioSourceTrack)
            val videoDurationUs = if (videoFormat.containsKey(MediaFormat.KEY_DURATION)) {
                videoFormat.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }
            val audioDurationUs = if (audioFormat.containsKey(MediaFormat.KEY_DURATION)) {
                audioFormat.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }

            val activeMuxer = MediaMuxer(output.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            muxer = activeMuxer
            val muxVideoTrack = activeMuxer.addTrack(videoFormat)
            val muxAudioTrack = activeMuxer.addTrack(audioFormat)
            val rotation = if (videoFormat.containsKey("rotation-degrees")) {
                videoFormat.getInteger("rotation-degrees")
            } else {
                0
            }
            if (rotation == 90 || rotation == 180 || rotation == 270) {
                activeMuxer.setOrientationHint(rotation)
            }
            activeMuxer.start()

            val videoBuffer = ByteBuffer.allocateDirect(sampleBufferCapacity(videoFormat))
            val audioBuffer = ByteBuffer.allocateDirect(sampleBufferCapacity(audioFormat))
            val videoInfo = MediaCodec.BufferInfo()
            val audioInfo = MediaCodec.BufferInfo()

            var videoSize = videoExtractor.readSampleData(videoBuffer, 0)
            var videoTimeUs = if (videoSize >= 0) videoExtractor.sampleTime else Long.MAX_VALUE
            var audioSize = audioExtractor.readSampleData(audioBuffer, 0)
            var audioRawTimeUs = if (audioSize >= 0) audioExtractor.sampleTime else Long.MAX_VALUE
            var audioTimeUs = if (audioSize >= 0) audioRawTimeUs + audioOffsetUs else Long.MAX_VALUE

            while (videoSize >= 0 || audioSize >= 0) {
                val writeVideo = videoSize >= 0 && (audioSize < 0 || videoTimeUs <= audioTimeUs)
                if (writeVideo) {
                    videoInfo.set(0, videoSize, videoTimeUs, videoExtractor.sampleFlags)
                    videoBuffer.position(0)
                    videoBuffer.limit(videoSize)
                    activeMuxer.writeSampleData(muxVideoTrack, videoBuffer, videoInfo)
                    videoExtractor.advance()
                    videoBuffer.clear()
                    videoSize = videoExtractor.readSampleData(videoBuffer, 0)
                    videoTimeUs = if (videoSize >= 0) videoExtractor.sampleTime else Long.MAX_VALUE
                } else {
                    audioInfo.set(0, audioSize, audioTimeUs, audioExtractor.sampleFlags)
                    audioBuffer.position(0)
                    audioBuffer.limit(audioSize)
                    activeMuxer.writeSampleData(muxAudioTrack, audioBuffer, audioInfo)
                    audioExtractor.advance()
                    audioBuffer.clear()
                    audioSize = audioExtractor.readSampleData(audioBuffer, 0)
                    audioRawTimeUs = if (audioSize >= 0) audioExtractor.sampleTime else Long.MAX_VALUE
                    audioTimeUs = if (audioSize >= 0) audioRawTimeUs + audioOffsetUs else Long.MAX_VALUE
                }
            }

            val durationUs = maxOf(
                videoDurationUs,
                if (audioDurationUs > 0L) audioDurationUs + audioOffsetUs else 0L,
            )
            activeMuxer.stop()
            return (durationUs / 1000L).coerceAtLeast(1L)
        } finally {
            try { muxer?.release() } catch (_: Exception) {}
            try { videoExtractor.release() } catch (_: Exception) {}
            try { audioExtractor.release() } catch (_: Exception) {}
        }
    }

    private fun sampleBufferCapacity(format: MediaFormat): Int {
        val reported = if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
            format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
        } else {
            2 * 1024 * 1024
        }
        return reported.coerceIn(256 * 1024, 16 * 1024 * 1024)
    }

    fun exportMatchedClips(
        inputPath: String,
        rawWindows: List<Map<String, Any>>,
        filterPreset: String,
        retainOriginal: Boolean,
        aspectRatio: Float?,
        cropMode: String,
        result: MethodChannel.Result,
    ) {
        val source = File(inputPath)
        if (!source.isFile || source.length() <= 0L) {
            result.error("SOURCE_NOT_FOUND", "The source recording is missing or empty.", null)
            return
        }
        if (aspectRatio != null && (!aspectRatio.isFinite() || aspectRatio < 0.25f || aspectRatio > 4f)) {
            result.error("INVALID_ASPECT_RATIO", "The requested matched-clip aspect ratio is invalid.", null)
            return
        }
        if (cropMode !in setOf("fit", "fill")) {
            result.error("INVALID_CROP_MODE", "Matched-clip crop mode must be fit or fill.", null)
            return
        }
        val windows = rawWindows.mapNotNull { raw ->
            val start = (raw["startMs"] as? Number)?.toLong() ?: return@mapNotNull null
            val end = (raw["endMs"] as? Number)?.toLong() ?: return@mapNotNull null
            if (start < 0L || end <= start) null else ClipWindow(start, end)
        }.sortedBy { it.startMs }
        if (windows.isEmpty()) {
            result.error("NO_ACCEPTED_WINDOWS", "No accepted-line clip windows were provided. The original was kept.", null)
            return
        }
        for (index in 1 until windows.size) {
            if (windows[index].startMs < windows[index - 1].endMs) {
                result.error("OVERLAPPING_WINDOWS", "Clip windows must be merged before export. The original was kept.", null)
                return
            }
        }

        val parent = source.parentFile ?: context.filesDir
        val processing = File(parent, ".processing")
        if (!processing.exists() && !processing.mkdirs()) {
            result.error("PROCESSING_DIRECTORY_FAILED", "Could not create the temporary export directory. The original was kept.", null)
            return
        }
        val stamp = System.currentTimeMillis()
        val videoTemp = File(processing, "matched_${stamp}.tmp.mp4")
        val audioTemp = File(processing, "clean_audio_${stamp}.tmp.m4a")
        val videoFinal = File(parent, "matched_${stamp}.mp4")
        val audioFinal = File(parent, "clean_audio_${stamp}.m4a")

        exportComposition(
            source = source,
            output = videoTemp,
            windows = windows,
            audioOnly = false,
            filterPreset = filterPreset,
            aspectRatio = aspectRatio,
            cropMode = cropMode,
            completion = videoExport@{ videoError ->
                if (videoError != null) {
                    safeDelete(videoTemp, audioTemp)
                    result.error(
                        "MATCHED_VIDEO_EXPORT_FAILED",
                        "Matched video export failed: ${videoError.message}. The original was preserved.",
                        null,
                    )
                    return@videoExport
                }
                exportComposition(
                    source = source,
                    output = audioTemp,
                    windows = windows,
                    audioOnly = true,
                    filterPreset = "none",
                    aspectRatio = null,
                    cropMode = "fit",
                    completion = audioExport@{ audioError ->
                        if (audioError != null) {
                            safeDelete(videoTemp, audioTemp)
                            result.error(
                                "CLEAN_AUDIO_EXPORT_FAILED",
                                "Clean-audio export failed: ${audioError.message}. The original was preserved.",
                                null,
                            )
                            return@audioExport
                        }
                        try {
                            if (!videoTemp.isFile || videoTemp.length() <= 0L ||
                                !audioTemp.isFile || audioTemp.length() <= 0L
                            ) {
                                throw IllegalStateException(
                                    "The media exporter completed without both usable outputs.",
                                )
                            }
                            if (!videoTemp.renameTo(videoFinal)) {
                                throw IllegalStateException("Could not finalize the matched video file.")
                            }
                            if (!audioTemp.renameTo(audioFinal)) {
                                safeDelete(videoFinal)
                                throw IllegalStateException("Could not finalize the clean-audio file.")
                            }
                            if (!retainOriginal) safeDelete(source)
                            result.success(
                                mapOf(
                                    "status" to "success",
                                    "videoPath" to videoFinal.absolutePath,
                                    "audioPath" to audioFinal.absolutePath,
                                    "originalRetained" to source.exists(),
                                ),
                            )
                        } catch (failure: Exception) {
                            safeDelete(videoTemp, audioTemp, videoFinal, audioFinal)
                            result.error(
                                "MATCHED_OUTPUT_FINALIZATION_FAILED",
                                "${failure.message ?: "Could not finalize the matched outputs."} The original was preserved.",
                                null,
                            )
                        }
                    },
                )
            },
        )
    }

    @OptIn(UnstableApi::class)
    private fun exportComposition(
        source: File,
        output: File,
        windows: List<ClipWindow>,
        audioOnly: Boolean,
        filterPreset: String,
        aspectRatio: Float?,
        cropMode: String,
        completion: (Exception?) -> Unit,
    ) {
        try {
            output.parentFile?.mkdirs()
            if (output.exists() && !output.delete()) {
                throw IllegalStateException("Could not prepare the temporary export file.")
            }
            val items = windows.map { window ->
                val clipping = MediaItem.ClippingConfiguration.Builder()
                    .setStartPositionMs(window.startMs)
                    .setEndPositionMs(window.endMs)
                    .build()
                val mediaItem = MediaItem.Builder()
                    .setUri(Uri.fromFile(source))
                    .setClippingConfiguration(clipping)
                    .build()
                val itemBuilder = EditedMediaItem.Builder(mediaItem).setRemoveVideo(audioOnly)
                if (!audioOnly) {
                    val videoEffects = mutableListOf<Effect>()
                    if (aspectRatio != null) {
                        val layout = if (cropMode == "fill") {
                            Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP
                        } else {
                            Presentation.LAYOUT_SCALE_TO_FIT
                        }
                        videoEffects.add(Presentation.createForAspectRatio(aspectRatio, layout))
                    }
                    if (filterPreset != "none") videoEffects.add(createEffect(filterPreset))
                    if (videoEffects.isNotEmpty()) {
                        itemBuilder.setEffects(Effects(emptyList(), videoEffects))
                    }
                }
                itemBuilder.build()
            }
            val sequence = EditedMediaItemSequence.Builder(items).build()
            val composition = Composition.Builder(sequence).build()
            val transformer = Transformer.Builder(context)
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                        activeTransformers.remove(output.absolutePath)
                        mainHandler.post {
                            if (output.isFile && output.length() > 0L) {
                                completion(null)
                            } else {
                                completion(IllegalStateException("Media3 finished without a usable file."))
                            }
                        }
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException,
                    ) {
                        activeTransformers.remove(output.absolutePath)
                        mainHandler.post { completion(exportException) }
                    }
                })
                .build()
            activeTransformers[output.absolutePath] = transformer
            transformer.start(composition, output.absolutePath)
        } catch (failure: Exception) {
            activeTransformers.remove(output.absolutePath)
            completion(failure)
        }
    }

    @OptIn(UnstableApi::class)
    private fun createEffect(preset: String): Effect = when (preset) {
        "mono" -> RgbFilter.createGrayscaleFilter()
        "vivid" -> diagonalRgbMatrix(1.12f, 1.12f, 1.12f)
        "warm" -> diagonalRgbMatrix(1.08f, 1.0f, 0.94f)
        "cool" -> diagonalRgbMatrix(0.96f, 1.0f, 1.08f)
        else -> throw IllegalArgumentException("Unsupported camera effect: $preset")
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

    private fun cleanupStaleProcessingFiles(directory: File) {
        val cutoff = System.currentTimeMillis() - 24L * 60L * 60L * 1000L
        directory.listFiles()?.forEach { file ->
            if (file.isFile && file.lastModified() < cutoff) safeDelete(file)
        }
    }

    private fun safeDelete(vararg files: File) {
        files.forEach { file ->
            try { if (file.exists()) file.delete() } catch (_: Exception) {}
        }
    }
}
