package com.voicereader.voice_reader_camera

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Reports only capabilities that Android can actually verify.
 *
 * It does not download language models, start microphone capture, or choose a
 * network recognizer. API 31-32 can report whether an on-device service exists,
 * but cannot preflight a particular offline language. API 33+ can do that with
 * RecognitionSupport.
 */
internal class SpeechRecognitionCapabilityHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "inspect") {
            result.notImplemented()
            return
        }

        val localeId = call.argument<String>("localeId")?.trim().orEmpty()
        if (localeId.isBlank()) {
            result.error("INVALID_LOCALE", "A speech locale is required for capability inspection.", null)
            return
        }

        val response = baseCapabilities(localeId)
        if (call.argument<Boolean>("checkOfflineLanguage") == false) {
            response["offlineLanguageStatus"] = "not_checked"
            result.success(response)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            response["offlineLanguageStatus"] = "not_verifiable"
            result.success(response)
            return
        }

        val onDeviceAvailable = response["onDeviceRecognizerAvailable"] as Boolean
        if (!onDeviceAvailable) {
            response["offlineLanguageStatus"] = "unavailable"
            result.success(response)
            return
        }

        if (Build.VERSION.SDK_INT < 33) {
            // Android 12/12L has an on-device service API, but no public
            // per-locale RecognitionSupport query.
            response["offlineLanguageStatus"] = "language_check_unavailable"
            result.success(response)
            return
        }

        inspectOfflineLocale(localeId, response, result)
    }

    private fun baseCapabilities(localeId: String): MutableMap<String, Any?> {
        val defaultAvailable = runCatching {
            SpeechRecognizer.isRecognitionAvailable(context)
        }.getOrDefault(false)

        val onDeviceAvailable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            runCatching {
                SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
            }.getOrDefault(false)

        val activityManager =
            context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memoryInfo = ActivityManager.MemoryInfo()
        val memoryInfoAvailable = activityManager != null &&
            runCatching { activityManager.getMemoryInfo(memoryInfo) }.isSuccess
        val lowRamDevice = runCatching {
            activityManager?.isLowRamDevice == true
        }.getOrDefault(false)

        return mutableMapOf(
            "apiLevel" to Build.VERSION.SDK_INT,
            "requestedLocale" to localeId,
            "defaultRecognizerAvailable" to defaultAvailable,
            "onDeviceRecognizerAvailable" to onDeviceAvailable,
            "offlineLanguageStatus" to "unknown",
            "installedOnDeviceLanguages" to emptyList<String>(),
            "supportedOnDeviceLanguages" to emptyList<String>(),
            "pendingOnDeviceLanguages" to emptyList<String>(),
            "onlineLanguages" to emptyList<String>(),
            "lowRamDevice" to lowRamDevice,
            "isLowMemory" to (memoryInfoAvailable && memoryInfo.lowMemory),
            "memoryInfoAvailable" to memoryInfoAvailable,
            "availableMemoryBytes" to if (memoryInfoAvailable) memoryInfo.availMem else 0L,
            "memoryThresholdBytes" to if (memoryInfoAvailable) memoryInfo.threshold else 0L,
            "segmentedApiAvailable" to (Build.VERSION.SDK_INT >= 33),
            "wordTimingApiAvailable" to (Build.VERSION.SDK_INT >= 34),
            "segmentedProviderSupport" to "runtime_only",
            "wordTimingProviderSupport" to "runtime_only",
        )
    }

    private fun inspectOfflineLocale(
        localeId: String,
        response: MutableMap<String, Any?>,
        result: MethodChannel.Result,
    ) {
        val completed = AtomicBoolean(false)
        var recognizer: SpeechRecognizer? = null

        var timeout: Runnable? = null

        fun finish(values: Map<String, Any?>) {
            if (!completed.compareAndSet(false, true)) return
            timeout?.let { pending -> mainHandler.removeCallbacks(pending) }
            try {
                recognizer?.destroy()
            } catch (_: Exception) {
                // Cleanup must not hide the capability result.
            }
            result.success(values)
        }

        timeout = Runnable {
            val failed = response.toMutableMap()
            failed["offlineLanguageStatus"] = "check_failed"
            failed["supportCheckError"] = "Recognition support query timed out."
            finish(failed)
        }

        mainHandler.post {
            try {
                recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
                val request = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE,
                        localeId.replace('_', '-'),
                    )
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                }

                timeout?.let { mainHandler.postDelayed(it, SUPPORT_CHECK_TIMEOUT_MS) }
                recognizer?.checkRecognitionSupport(
                    request,
                    Executor { command -> mainHandler.post(command) },
                    object : RecognitionSupportCallback {
                        override fun onSupportResult(support: RecognitionSupport) {
                            val installed = support.installedOnDeviceLanguages
                            val supported = support.supportedOnDeviceLanguages
                            val pending = support.pendingOnDeviceLanguages
                            val online = support.onlineLanguages

                            val installedMatch = matchingLocale(localeId, installed)
                            val supportedMatch = matchingLocale(localeId, supported)
                            val pendingMatch = matchingLocale(localeId, pending)

                            val status = when {
                                installedMatch != null -> "installed"
                                pendingMatch != null -> "pending"
                                supportedMatch != null -> "downloadable"
                                else -> "unsupported"
                            }

                            val values = response.toMutableMap().apply {
                                put("offlineLanguageStatus", status)
                                put("matchedOfflineLocale", installedMatch ?: "")
                                put("installedOnDeviceLanguages", installed.toList())
                                put("supportedOnDeviceLanguages", supported.toList())
                                put("pendingOnDeviceLanguages", pending.toList())
                                put("onlineLanguages", online.toList())
                            }
                            finish(values)
                        }

                        override fun onError(error: Int) {
                            val failed = response.toMutableMap().apply {
                                put("offlineLanguageStatus", "check_failed")
                                put("supportCheckErrorCode", error)
                            }
                            finish(failed)
                        }
                    },
                )
            } catch (error: Exception) {
                val failed = response.toMutableMap().apply {
                    put("offlineLanguageStatus", "check_failed")
                    put("supportCheckError", error.message ?: "Recognition support query failed.")
                }
                finish(failed)
            }
        }
    }

    private fun matchingLocale(
        requestedLocale: String,
        availableLocales: List<String>,
    ): String? {
        val requested = normalizeLocale(requestedLocale)
        if (requested.isEmpty()) return null

        val exact = availableLocales.firstOrNull {
            normalizeLocale(it) == requested
        }
        if (exact != null) return exact

        // A regional variant of the same language is acceptable; never
        // substitute a different language.
        val language = requested.substringBefore('-')
        return availableLocales.firstOrNull {
            normalizeLocale(it).substringBefore('-') == language
        }
    }

    private fun normalizeLocale(value: String): String =
        Locale.forLanguageTag(value.replace('_', '-'))
            .toLanguageTag()
            .lowercase(Locale.ROOT)

    companion object {
        private const val CHANNEL = "com.voicereader/speech_capabilities"
        private const val SUPPORT_CHECK_TIMEOUT_MS = 8_000L

        fun register(context: Context, messenger: BinaryMessenger) {
            MethodChannel(messenger, CHANNEL).setMethodCallHandler(
                SpeechRecognitionCapabilityHandler(context.applicationContext),
            )
        }
    }
}
