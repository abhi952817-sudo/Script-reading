# Android Speech Recognition Compatibility

Status: implementation in progress on `feature/universal-speech-recognition-compat`.

## Scope

The app must use the speech-recognition capabilities supplied by the current Android device and its installed RecognitionService. It must not bundle or automatically load a large speech model, assume that RAM size proves compatibility, silently change languages, or silently switch an offline-only session to network recognition.

Android's public APIs describe what the OS and active RecognitionService can report. They do not publish a complete device-by-device matrix for every phone model, manufacturer, speech provider, and language pack. The app therefore checks the current device at runtime.

## Official Android API levels

| API level | Android release | Relevant capability | What the app can safely conclude |
|---|---|---|---|
| 8+ | Android 2.2+ | `SpeechRecognizer`, `isRecognitionAvailable()` | A compatible recognition service may be available. This does not prove offline support. |
| 23+ | Android 6+ | `RecognizerIntent.EXTRA_PREFER_OFFLINE` | The request can express an offline preference. The provider may ignore it; it is not proof of local-only processing. |
| 31+ | Android 12+ | `isOnDeviceRecognitionAvailable()`, `createOnDeviceSpeechRecognizer()` | A dedicated on-device recognition service is present. The public API still cannot preflight a specific language on API 31-32. |
| 33+ | Android 13+ | `checkRecognitionSupport()`, `RecognitionSupport`, `EXTRA_SEGMENTED_SESSION`, `onSegmentResults()` | For a requested locale, the provider can report installed, downloadable, pending, and online language support. Segmented recognition can be requested, but the provider may ignore it. |
| 34+ | Android 14+ | `EXTRA_REQUEST_WORD_TIMING`, `EXTRA_REQUEST_WORD_CONFIDENCE`, `RecognitionPart` | Word timing/confidence can be requested. API existence does not guarantee that the provider returns the data. |

Important API details:

- `isOnDeviceRecognitionAvailable()` is service-level availability, not a per-language check.
- `RecognitionSupport.getInstalledOnDeviceLanguages()` means the returned language models are ready to use.
- `getSupportedOnDeviceLanguages()` means supported models still need to be downloaded.
- `getPendingOnDeviceLanguages()` means a download is pending.
- `getOnlineLanguages()` describes remote support; it must not satisfy an offline-only request.
- `triggerModelDownload()` can request a language-model download, but this app does not start downloads automatically. Any future download flow must require a clear user action.
- Android does not expose a general capability flag that guarantees a RecognitionService implements segmented callbacks or word timing. Those capabilities require runtime confirmation from the actual result callbacks.

## Existing app implementation audited

Branch base: `feature/unified-reading-recording-modes`  
Base commit: `93a4d46c4112143f7da975e44c483210ba1c2304`

### Normal Voice Reading

- Dependency: `speech_to_text: ^7.5.0`.
- `SpeechControllerService` owns a process-wide `SpeechToText` singleton, requests partial results, and uses dictation mode.
- Local-only is requested with `SpeechListenOptions.onDevice: true`; network use is only enabled by the user's setting.
- `SpeechLocaleResolver` prevents switching to an unrelated language.
- `ReaderSessionController` uses interim results for preview and advances the confirmed reading cursor only on final results.
- `VoiceReadingScreen` restarts a finished or recoverably timed-out recognition window. That is a recovery strategy, not proof of one uninterrupted recognition session.

The `speech_to_text` package documents that it targets short/intermittent speech use, not continuous dictation or always-on listening. It also documents that Android's pause timeout varies by device/OS and cannot be reliably extended through the plugin. This is why the app must keep its Reading Timer independent from the recognizer's callback cadence.

### Strict Live Matched Recording

- `LiveMatchedAudioEngine.kt` is a separate native Android path.
- It owns microphone capture through `AudioRecord`, encodes the original audio, and feeds a bounded PCM pipe to an on-device `SpeechRecognizer`.
- It currently requires API 34 because the strict workflow depends on word timing.
- It requests segmented results and fails closed if the provider does not return finalized segments with the required word timing.
- It does not use the normal Flutter `speech_to_text` stream.

This is an optional recording path, not a recognizer that should be started for ordinary Simple Reading or normal Voice Reading.

### Script language identification

- `ScriptLanguageDetectionService` uses on-device ML Kit Language ID on the loaded script text.
- This detects a likely script language; it does not establish that the installed speech recognizer has an offline acoustic model for that language.
- It does not listen to, transcribe, or upload microphone audio.

## Compatibility policy implemented in this branch

1. **No RAM-size guesswork.** Android does not publish the installed RecognitionService model's exact memory requirement, so a 4 GB, 8 GB, or 16 GB RAM label is not used as a permanent compatibility verdict. The app reads Android's low-RAM-device classification and current system memory-pressure signal. A low-RAM classification warns only; Android's active low-memory signal temporarily blocks startup and asks the user to close other apps and retry.
2. **Android API below 31:** offline-only recognition is not started because the app cannot verify a dedicated on-device recognizer. `EXTRA_PREFER_OFFLINE` alone is only a provider-dependent preference. Network recognition remains off unless the user explicitly enables it.
3. **Android API 31-32:** the app checks that an on-device service exists, then requests that service. Android does not provide the API 33 per-locale preflight here, so language support is confirmed by the provider at runtime. Errors do not trigger a network fallback.
4. **Android API 33+:** the app checks the requested locale with the on-device RecognitionService. Only a locale reported as installed enables offline-only recognition. Downloadable or pending models do not start recognition automatically.
5. **Network mode:** the existing default RecognitionService path may use local or network recognition according to the provider; the app permits this only when the user explicitly enables network recognition.
6. **Segmented recognition and word timing:** API-level availability is reported separately from provider support. A provider is not treated as segmented/word-timing capable merely because the Android API exists.
7. **Failure behavior:** missing native capability bridge, support-query errors, unavailable services, or missing local models fail closed for local-only mode. The app does not silently switch to another language or network processing. Android's current low-memory signal blocks normal recognition startup temporarily; the low-RAM device class alone does not block the feature.
8. **Strict Live resource guard:** before allocating AudioRecord, MediaCodec and the on-device SpeechRecognizer together, the native engine checks Android's current low-memory signal. If the system reports low memory, Strict Live does not start; Normal Video and ordinary Voice Matching remain separate options where their own capability checks pass.
9. **Resource transparency:** when Android reports a low-RAM device but not current low-memory pressure, the feature is allowed with a visible advisory. If memory information cannot be obtained, the app does not invent a low-memory verdict; runtime initialization errors remain visible and do not trigger network fallback.
10. **Language policy:** the script is assigned one dominant locale using on-device language identification. There is no automatic language switching by paragraph or sentence. Ambiguous/mixed scripts that do not reach the confidence threshold stop with a clear message instead of guessing another language.

## Files changed for this compatibility layer

- `lib/services/speech_recognition_capability_service.dart` — Dart capability model, platform channel reader, and fail-closed policy.
- `lib/services/speech_controller_service.dart` — checks Android offline capability before opening the normal Voice Reading recognizer.
- `tool/android/SpeechRecognitionCapabilityHandler.kt` — native Android service and per-locale support query.
- `tool/bootstrap_android.sh` — registers the capability channel in the generated `MainActivity` and copies the Kotlin bridge.
- `test/speech_recognition_capability_service_test.dart` — policy and conservative-parsing tests.

## Verification still required

Automated Dart tests can validate the policy model, but cannot prove that a handset's provider behaves as advertised. CI must pass before treating the source change as build-verified. Physical-device checks remain required.

Test on the Poco M6 5G (4 GB RAM) and, when available, representative Android 12, 13, 14, 15, and newer devices:

- On-device recognizer absent: local-only Voice Matching must remain unavailable and must not open the default/network recognizer.
- API 31-32 with on-device service: confirm that a supported language starts locally and unsupported language errors stop without network fallback.
- API 33+: installed Hindi/English locale is accepted; downloadable, pending, and unsupported locales are not treated as installed.
- Enable network recognition explicitly: default provider can be used; confirm the status does not claim local-only operation.
- Pause, resume, normal session end, no-match, speech timeout, provider disconnect, and app background/foreground behavior.
- Confirm the Reading Timer continues independently through recognition gaps and recognizer restarts.
- Confirm normal Voice Reading does not allocate the Strict Live `AudioRecord`/MediaCodec pipeline.
- For Strict Live: test language support, segmented callbacks, word timing, provider errors, microphone ownership, and bounded-memory behavior separately.

No physical handset verification is claimed by this source audit.
