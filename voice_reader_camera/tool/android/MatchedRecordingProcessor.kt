package com.voicereader.voice_reader_camera

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Effects
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.atomic.AtomicBoolean

private data class ClipWindow(val startMs: Long, val endMs: Long)

class MatchedRecordingProcessor(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val activeTransformers = java.util.concurrent.ConcurrentHashMap<String, Transformer>()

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
                if (tempOutput.exists() || output.exists()) {
                    throw IllegalStateException("The allocated camera-merge output path is already in use.")
                }
                temporary = tempOutput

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
                                        if (output.exists()) {
                                            throw IllegalStateException("The camera-merge destination appeared during export; the existing file was preserved.")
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
                                    } catch (failure: OutOfMemoryError) {
                                        safeDelete(tempOutput)
                                        result.error(
                                            "DEVICE_LOW_MEMORY",
                                            "Android ran out of memory while finalizing the camera merge. Original segments were preserved.",
                                            null,
                                        )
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
                    } catch (failure: OutOfMemoryError) {
                        activeTransformers.remove(output.absolutePath)
                        safeDelete(tempOutput)
                        result.error(
                            "DEVICE_LOW_MEMORY",
                            "Android ran out of memory while starting the CameraX segment merge. Original segments were preserved.",
                            null,
                        )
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
            } catch (failure: OutOfMemoryError) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while merging camera segments. Original segments were preserved.",
                        null,
                    )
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
        val segments = try {
            MediaExportMetadataPolicy.parseSegments(rawSegments).map {
                VideoSegmentSource(File(it.path), it.startUs, it.endUs)
            }
        } catch (failure: IllegalArgumentException) {
            result.error("INVALID_VIDEO_SEGMENTS", failure.message, null)
            return
        }
        for (index in segments.indices) {
            val segment = segments[index]
            if (!segment.file.isFile || segment.file.length() <= 0L) {
                result.error("SEGMENT_NOT_FOUND", "A pinned Camera2 video segment is missing or empty.", null)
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
                val candidateTemporary = File(parentDirectory, output.name + ".partial")
                if (candidateTemporary.exists() || output.exists()) {
                    throw IllegalStateException("The allocated synchronized-source output path is already in use.")
                }
                temporary = candidateTemporary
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
            } catch (failure: OutOfMemoryError) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while synchronizing camera segments and audio. Original segments and audio were preserved.",
                        null,
                    )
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
                if (temporary.exists()) {
                    throw IllegalStateException("A normalized segment output path is already in use.")
                }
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
                val abortRequested = AtomicBoolean(false)
                var exportFailure: Exception? = null
                var startFailure: Exception? = null
                var transformer: Transformer? = null

                fun requestCancellation() {
                    val cancellationPosted = CountDownLatch(1)
                    if (mainHandler.post {
                            try { transformer?.cancel() } catch (_: Exception) {}
                            finally { cancellationPosted.countDown() }
                        }
                    ) {
                        cancellationPosted.await(5, java.util.concurrent.TimeUnit.SECONDS)
                    }
                }

                mainHandler.post {
                    if (abortRequested.get()) {
                        started.countDown()
                        completed.countDown()
                        return@post
                    }
                    try {
                        val created = Transformer.Builder(context)
                            .addListener(object : Transformer.Listener {
                                override fun onCompleted(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                ) {
                                    activeTransformers.remove(temporary.absolutePath)
                                    if (abortRequested.get()) safeDelete(temporary)
                                    completed.countDown()
                                }

                                override fun onError(
                                    composition: Composition,
                                    exportResult: ExportResult,
                                    exportException: ExportException,
                                ) {
                                    activeTransformers.remove(temporary.absolutePath)
                                    exportFailure = exportException
                                    if (abortRequested.get()) safeDelete(temporary)
                                    completed.countDown()
                                }
                            })
                            .build()
                        transformer = created
                        activeTransformers[temporary.absolutePath] = created
                        if (abortRequested.get()) {
                            activeTransformers.remove(temporary.absolutePath)
                            created.cancel()
                            completed.countDown()
                        } else {
                            created.start(edited, temporary.absolutePath)
                        }
                    } catch (failure: OutOfMemoryError) {
                        activeTransformers.remove(temporary.absolutePath)
                        safeDelete(temporary)
                        try { transformer?.cancel() } catch (_: Exception) {}
                        startFailure = IllegalStateException(
                            "Android ran out of memory while preparing a normalized camera segment.",
                            failure,
                        )
                        completed.countDown()
                    } catch (failure: Exception) {
                        startFailure = failure
                        completed.countDown()
                    } finally {
                        started.countDown()
                    }
                }
                try {
                    if (!started.await(10, java.util.concurrent.TimeUnit.SECONDS)) {
                        abortRequested.set(true)
                        requestCancellation()
                        throw IllegalStateException("Media3 could not start segment normalization on the application thread.")
                    }
                    startFailure?.let { throw it }
                    if (!completed.await(120, java.util.concurrent.TimeUnit.SECONDS)) {
                        abortRequested.set(true)
                        requestCancellation()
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
                } catch (failure: Throwable) {
                    abortRequested.set(true)
                    if (completed.count == 0L) {
                        activeTransformers.remove(temporary.absolutePath)
                        safeDelete(temporary)
                    } else {
                        // A cancelled Transformer may still be writing. Its
                        // completion/error callback deletes the temp only after
                        // Media3 has stopped owning the output file.
                        requestCancellation()
                    }
                    throw failure
                }
            }
            return normalized
        } catch (failure: Throwable) {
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
                    } catch (failure: Throwable) {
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
                val candidateTemporary = File(parent, output.name + ".partial")
                if (candidateTemporary.exists() || output.exists()) {
                    throw IllegalStateException("The allocated mux output path is already in use.")
                }
                temporary = candidateTemporary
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
            } catch (failure: OutOfMemoryError) {
                temporary?.let { safeDelete(it) }
                mainHandler.post {
                    result.error(
                        "DEVICE_LOW_MEMORY",
                        "Android ran out of memory while synchronizing live audio and video. Both source files were preserved.",
                        null,
                    )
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
        val windows = try {
            MediaExportMetadataPolicy.parseWindows(rawWindows).map {
                ClipWindow(it.startMs, it.endMs)
            }
        } catch (failure: IllegalArgumentException) {
            result.error("INVALID_CLIP_WINDOWS", failure.message, null)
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
        val stamp = System.currentTimeMillis().toString() + "_" + System.nanoTime().toString()
        val videoTemp = File(processing, "matched_${stamp}.tmp.mp4")
        val audioTemp = File(processing, "clean_audio_${stamp}.tmp.m4a")
        val videoFinal = File(parent, "matched_${stamp}.mp4")
        val audioFinal = File(parent, "clean_audio_${stamp}.m4a")
        if (listOf(videoTemp, audioTemp, videoFinal, audioFinal).any { it.exists() }) {
            result.error("OUTPUT_PATH_IN_USE", "A matched-export output path is already in use. The original was preserved.", null)
            return
        }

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
                        } catch (failure: OutOfMemoryError) {
                            safeDelete(videoTemp, audioTemp, videoFinal, audioFinal)
                            result.error(
                                "DEVICE_LOW_MEMORY",
                                "Android ran out of memory while finalizing matched outputs. The original was preserved.",
                                null,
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
            val parent = output.parentFile
            if (parent != null && !parent.exists() && !parent.mkdirs()) {
                throw IllegalStateException("Could not create the temporary export directory.")
            }
            if (output.exists()) {
                throw IllegalStateException("The temporary export path is already in use.")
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
        } catch (failure: OutOfMemoryError) {
            activeTransformers.remove(output.absolutePath)
            safeDelete(output)
            completion(
                IllegalStateException(
                    "Android ran out of memory while preparing the matched media export. The original was preserved.",
                    failure,
                ),
            )
        } catch (failure: Exception) {
            activeTransformers.remove(output.absolutePath)
            completion(failure)
        }
    }

    @OptIn(UnstableApi::class)
    private fun createEffect(preset: String): Effect =
        CameraEffectFactory.create(preset)
            ?: throw IllegalArgumentException("Unsupported camera effect: $preset")

    private fun safeDelete(vararg files: File) {
        files.forEach { file ->
            try { if (file.exists()) file.delete() } catch (_: Exception) {}
        }
    }
}
