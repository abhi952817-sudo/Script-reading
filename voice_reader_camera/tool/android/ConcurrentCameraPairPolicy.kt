package com.voicereader.voice_reader_camera

/** Shared preflight policy used by both the capability bridge and recorder. */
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
