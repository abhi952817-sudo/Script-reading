# Developer Implementation Audit — Script Reading

Audit date: 2026-12-06
Repository: `abhi952817-sudo/Script-reading`
Audit branch: `integration/merge-readiness-fixes`
Audit HEAD before this document: `14fadbd1da71e65dcd7dec18a5f3cd7f08ed9a77`
Protected branch: `main` (no changes or merge authorized)

## 1. How to use this document

This is an implementation handoff, not a list of vague feature names. The next developer must read the named source methods, preserve current contracts, implement only a confirmed gap, add regression tests, run the exact workflow, and update this document. Do not replace a whole file from an older branch. Do not mark a feature complete from source inspection alone.

Status vocabulary:
- **CONFIRMED GAP**: source/test inspection proves required behavior is absent or untested.
- **RISK TO VERIFY**: plausible race/provider/device issue; reproduce or add a deterministic test before changing production code.
- **IMPLEMENTED — DEVICE PENDING**: source and automated checks exist, but handset behavior has not been verified.
- **DEFERRED**: explicitly not in the current Android baseline.

Evidence levels must remain separate: source-reviewed, unit/widget-tested, CI-verified, APK-audited, physical-device-verified.

## 2. User-approved product constraints

- Target handset: POCO M6 5G, 4 GB RAM, HyperOS 2 / Android 15 (device-reported version must be confirmed during testing).
- Keep the Android baseline lightweight and offline-first. Do not add a bundled speech model, cloud AI, background always-on recognition, or RAM-based feature switch.
- Speech recognition language is derived from the loaded script using on-device language identification. Do not present a manual language dropdown unless it actually changes the recognizer locale and the user explicitly chooses that behavior.
- Network recognition defaults OFF. It may be enabled only through the explicit setting. Never silently fall back from offline to network or silently change to another language.
- Normal Voice Reading and Strict Live Matched Clips are different pipelines. Do not merge them into one recognizer/recorder.
- Simple Reading is speed/timing driven and must not require a microphone or speech recognition. Its optional local voice recording is a separate feature.
- Strict Live Matched Clips uses native AudioRecord + on-device SpeechRecognizer segmented word timings and is capability-gated; it is not the ordinary Voice Reading path.
- Preserve the fixed-highlight/reading settings already exposed (including current 1/2/3-line choices) unless the user approves a product change.
- Do not alter `main`, delete source branches, force-push, or merge a PR into main without explicit user approval.

## 3. Branch inventory and implementation disposition

All comparisons below use `integration/merge-readiness-fixes` at the audit HEAD above as base. GitHub compare reports branches as diverged because their common ancestors are older; the ahead/behind count is not a safe instruction to merge the entire branch.

| Branch | Unique commits ahead | File-level scope in compare | Required disposition |
|---|---:|---|---|
| `feat/complete-app-icons-launcher` | 2 | `settings_filter_sheet.dart`, workflow | Review settings filter changes against current automatic-language and focus-mode visibility rules. Do not restore a non-functional manual locale selector. |
| `feat/professional-tabler-icons` | 28 | `main.dart`, saved recordings, camera screen, app icon, camera background, scrolling view, session bar, settings sheet, pubspec | Review one file at a time. Extract compatible Tabler icon/widget changes only; preserve newer screen logic, ad consent gate, recording lifecycle and accessibility. |
| `feature/poco-camera-settings` | 18 | camera screen, new script loader widget/test, SVG design, branch-specific master | Compare its Script Loader against current transparent collapsible loader. Its old picker scope is text-only; do not claim PDF/DOCX import. Extract only behavior not already present. |
| `feature/universal-speech-recognition-compat` | 16 | workflow, master/readme, compatibility doc, speech service/capability bridge/tests, Simple Reading | Core capability service, native handler and speech service were already imported into integration. Do not copy them again. Check any remaining docs/workflow/Simple Reading-only differences by blob and commit. |
| `fix/fixed-highlight-scroll-ux` | 14 | reader settings, timing profile, Simple Reading, scrolling view, settings sheet and tests | Review timing and render changes against current code and tests. Keep the current 1/2/3-line setting contract. Do not wholesale merge. |
| `fix/flutter-analyzer-camera-speech` | 96 | workflow, reader controller, camera recorder, storage/library, speech, matcher, screens/widgets, tests, bootstrap | Legacy broad implementation. Current integration is newer in several critical files. Extract only a uniquely proven fix with a focused regression test; never replace whole files. |
| `fix/logo-particle-animation-performance` | 6 | logo painter, workflow, master | Review allocation/draw optimization and test visual equivalence. Device frame pacing remains unverified. |
| `fix/poco-hyperos2-speech-controls` | 3 | settings sheet and Android bootstrap | Compare controls with current settings contracts; do not restore older bootstrap or weaker recording-path validation. |
| `feature/unified-reading-recording-modes` | 0 | no ahead files | Its implementation history is represented in integration; branch is behind. Do not re-merge. |
| `main` | 0 | no ahead files | Protected. |
| `feat/universal-reading-modes`, `feature/matched-audio-video-recording`, `fix/phase-2-script-rendering`, docs/test-base branches | 0 at earlier refreshed comparison | Already represented or behind; re-check fresh heads before final closure, but do not duplicate-merge. |

The inventory is a branch triage, not proof that every feature is complete. Remaining branch work must be audited at the method/test level before it is accepted or explicitly marked obsolete.

## 4. Speech Recognition — detailed implementation handoff

### 4.1 Architecture: keep these paths separate

**Normal Voice Reading / Camera Voice Matching**
1. UI: `VoiceReadingScreen._listen()` or `TeleprompterCameraScreen._startSpeechListening()`.
2. Script language: `ReaderSessionController.ensureSpeechLocaleResolved()`.
3. Language identification: `ScriptLanguageDetectionService.detectLocaleId()` using on-device ML Kit Language ID on bounded script samples.
4. Locale mapping/validation: `SpeechLocaleResolver`.
5. Recognizer: `SpeechControllerService.startListening()`, using `speech_to_text` and its process-wide singleton.
6. Transcript consumer: `ReaderSessionController.onSpeechTranscript(transcript, isFinal: ...)`.
7. Matching: `VoiceMatcherService.matchTranscriptIndices()`.
8. Interim transcript may preview the highlighted word; confirmed cursor/log advances only for final results.

**Strict Live Matched Clips**
1. UI starts `LiveMatchedRecordingService` and `LiveCamera2RecordingService`.
2. Native `LiveMatchedAudioEngine.kt` owns AudioRecord capture, bounded PCM handoff and the on-device SpeechRecognizer.
3. Only finalized segmented `RecognitionPart` callbacks with word timing are accepted.
4. Dart `LiveMatchedRecordingService._acceptFinalWordPart()` validates one word per timing part and strictly increasing timestamps.
5. `MatchedLineAlignmentService` aligns timestamped words to complete source lines.
6. `MatchedRecordingProcessorService.processLive()` joins synchronized source media and exports accepted windows.
7. This pipeline fails closed if segmented results/word timing are not provided. Do not route it through the normal Flutter speech service.

**Simple Reading**
- No speech recognizer is required. Timing/auto-scroll advances independently.
- Optional local voice recording is a separate microphone capture feature; it is not voice matching.

### 4.2 Current source findings

Files inspected on integration:
- `lib/services/speech_controller_service.dart` blob `80e33b24646bb35cd39719fca1ec26249f1e3430`
- `lib/services/speech_recognition_capability_service.dart` blob `1c1dd88a379a54cb9abab510478abb22c9ec21ca`
- `lib/controllers/reader_session_controller.dart` blob `91a8268382fea1c2342eb33c7f9df1c5e9a33aec`
- `lib/services/voice_matcher_service.dart` blob `a3be5a6524b5ba25db1a4148c617bec0f28fcc05`
- `lib/services/strict_line_matcher_service.dart` blob `1b772f71dd0b2cc79559a4ce0258669397e1cc0c`
- `lib/services/script_language_detection_service.dart` blob `c4a58bbdef37c6249fd1c26452f3a0f6b9e87e95`
- `tool/android/SpeechRecognitionCapabilityHandler.kt` blob `342bf9caa6d2f67fae121ff56f97175f22ac303c`
- `test/speech_controller_service_test.dart` blob `92f7b0aa2b999685fd2de760fe3193342633c861`
- `test/strict_line_matcher_service_test.dart` blob `28824dbaeb4911cdcfa67f52b3b03203e82e293b`

Implemented behavior confirmed in source:
- Android below API 31 does not start offline-only recognition because a dedicated on-device recognizer cannot be verified.
- API 31–32 checks on-device service availability but cannot preflight the language. Runtime provider failure does not trigger network fallback.
- API 33+ checks installed/downloadable/pending/unsupported on-device locale support; only installed support passes.
- No automatic language-model download.
- Normal speech requests partial results and marks `onDevice: !allowNetworkRecognition`.
- Locale resolution refuses unrelated-language fallback. Same-language regional variants are allowed.
- Reader controller treats interim results as preview and only advances confirmed cursor/logs on final result.
- Strict Live uses a separate native recognizer and rejects missing or ambiguous word timestamps.
- `speech_to_text` listening is a sequence of short recognition windows; app timer must not depend on a continuous recognizer session.

### 4.3 CONFIRMED GAP S-01 — speech service has no injectable recognizer boundary

Evidence:
- `SpeechControllerService` directly constructs a static `SpeechToText()` singleton.
- Current `speech_controller_service_test.dart` tests locale/error helper functions and invalid `auto` locale early-return only. It does not drive a real/fake recognizer through initialize → listen → partial → final → done/error → stop.
- Therefore current unit tests cannot prove the central asynchronous lifecycle, callback ownership, stale result suppression, actual listen options, or stop/start serialization.

Required implementation:
1. Introduce a narrow interface/adapter around the plugin operations used by this service: initialize, locales, systemLocale, isListening, listen, stop. Keep the production adapter backed by the existing `SpeechToText` singleton.
2. Inject the adapter into a testable session coordinator. Avoid static mutable test state where practical; preserve a single process-wide owner in production.
3. Use a fake recognizer to deterministically emit partial, final, done, error and delayed callbacks.
4. Test that `onDevice=true` is used when network recognition is OFF, and false only when explicit opt-in is ON.
5. Test that an old generation cannot deliver transcript/status callbacks after stop, restart, or a new session.
6. Test initialize failure, listen failure, stop during pending initialize, stop during pending listen, two rapid start calls, and start immediately after stop.
Acceptance: no duplicate native listening session; no stale callback changes cursor/UI; operation queue recovers after an exception; no network fallback.

### 4.4 CONFIRMED GAP S-02 — status callback ownership is process-global and untested

Evidence:
- `_statusListener`, `_activeAllowNetworkRecognition`, `_requestGeneration`, `_initialized`, and `_operationQueue` are static.
- The `onError` and `onStatus` handlers are installed during the first static `_speech.initialize()`. They read the latest static `_statusListener`, not the callback/session that owned the native event.
- The app has separate screen-level `SpeechControllerService` instances in Camera and Voice Reading. Both call the same static recognizer.
- Generation checks protect transcript callbacks captured by each `listen()`, but the global initialization error/status callback is not tagged to a screen/session.

Required implementation:
1. Define one explicit process-wide speech-session owner with a unique session token and owner lifecycle.
2. A new owner must either be rejected while another owner is active or explicitly stop/revoke the previous owner before becoming active.
3. Route status/error events only to the current owner token; ignore events from revoked sessions.
4. Ensure disposing/popping a screen releases its ownership and closes the recognizer.
5. Add tests simulating Camera → Voice Reading handoff and a late error from the previous owner.
Acceptance: no error/status from a previous screen can pause or restart the new screen; only one screen owns the microphone recognizer.

### 4.5 CONFIRMED GAP S-03 — retry policy is duplicated between screens

Evidence:
- `SpeechControllerService` defines `maxProviderFailureRetries`, `isProviderFailure()`, `shouldRetryProviderFailure()`, and recovery status helpers.
- Camera screen and Voice Reading screen each maintain their own failure streak, delay calculation, restart lock and callback branching.
- `shouldRetryProviderFailure()` is tested as a helper but the screen callbacks implement their own threshold logic rather than using it.
- This permits behavior to drift between the two normal Voice Matching entry points.

Required implementation:
1. Move bounded retry/restart policy into a shared coordinator, or a single shared policy object consumed identically by both screens.
2. Distinguish session-end warnings (`error_no_match`, `error_speech_timeout`), provider failures (`error_server`, `error_network_timeout`, `error_busy`), and fatal permission/language/unsupported errors.
3. Preserve a bounded retry count; reset it only after a meaningful successful recognition result/session, not merely an arbitrary status callback.
4. Use cancellable retry scheduling or generation tokens so pause, dispose, script replacement and settings changes cancel pending retries.
5. Add parity tests for Camera and Voice Reading policy.
Acceptance: same error sequence produces the same retry/stop decision in both screens; no delayed retry reopens a paused microphone.

### 4.6 RISK TO VERIFY S-04 — overlapping lifecycle operations across routes

Evidence:
- The plugin instance and operation queue are static, but service objects are created separately by Camera and Voice Reading screens.
- Screen-local booleans `_speechRestarting` / `_restarting` do not coordinate across screens.
- The current source has per-screen checks for mounted/listening state, but no explicit process-wide owner token or route handoff contract.

Required reproduction/tests:
- Start Camera Voice Matching, navigate/push Voice Reading if routing permits, start/stop there, then return to Camera.
- Pop/dispose while a locale detection or capability inspection is pending.
- Change network recognition or script while a restart delay is pending.
- Trigger `done` and a provider error close together.
Do not change code until a deterministic failing test or a proven ownership violation is established. S-02 is the prerequisite architectural fix.

### 4.7 CONFIRMED GAP S-05 — tests do not exercise real transcript-to-cursor integration

Evidence:
- Existing tests separately cover the pure voice matcher and pure strict line matcher.
- Current controller method `onSpeechTranscript()` has the intended interim/final split, but the inspected speech service test does not feed callbacks into the controller.
- Strict Live uses `LiveMatchedRecordingService` + `MatchedLineAlignmentService`, not `ReaderSessionController.onStrictLineTranscript()`; the latter must not be mistaken for the active Strict Live path.

Required tests:
1. Interim cumulative transcript previews a candidate word but never changes `confirmedIndex` or matched logs.
2. A corrected interim hypothesis can move the preview backward/forward without advancing confirmed cursor.
3. Final transcript advances only matched tokens and creates one log per accepted token.
4. Duplicate final callback is ignored or proven impossible by the plugin contract; if not, deduplicate by recognition result/session sequence.
5. Empty/whitespace result does not advance.
6. A final result after pause/stop/script replacement is ignored.
7. Strict Live accepts only finalized one-word parts with strictly increasing timestamps; missing/duplicate/decreasing timestamps fail closed.
Acceptance: no interim, stale, duplicate or invalid timestamp event can create a confirmed match or export a clip.

### 4.8 CONFIRMED GAP S-06 — mixed-language and short-script language detection policy needs explicit tests

Evidence:
- `ScriptLanguageDetectionService` samples up to 2,400 Unicode code points (beginning/middle/end windows), uses ML Kit Language ID with confidence threshold 0.65, and returns one dominant locale.
- If confidence is insufficient or the sample has fewer than four letters, detection returns null and Voice Matching stops rather than guessing.
- This does not support per-paragraph language switching; a mixed Hindi/English script may resolve to only one dominant language.
- `SpeechLocaleResolver` has regional defaults and same-language locale fallback, but this does not prove the handset recognizer has that language pack.

Required implementation:
1. Document current behavior: one recognizer locale per loaded script; no automatic mid-script language switching.
2. Add tests for Hindi, English, Romanized Hindi, mixed Hindi-English, short text, punctuation-only, numbers, URLs, quoted foreign words and long scripts with different languages in first/middle/last sections.
3. If mixed-language detection is unstable, fail closed with a clear user-facing message; do not guess from Unicode script alone.
4. Test detected locale against provider capability check separately.
5. Do not restore a manual selector unless it is wired end-to-end and the user approves it.
Acceptance: detection result and failure message are deterministic; unsupported language never falls through to a different language.

### 4.9 CONFIRMED GAP S-07 — native capability bridge has no Android instrumentation/device proof

Evidence:
- Kotlin handler calls `SpeechRecognizer.isOnDeviceRecognitionAvailable()` and API 33+ `checkRecognitionSupport()`.
- It has an 8-second timeout, destroys its temporary recognizer, and distinguishes installed/downloadable/pending/unsupported.
- Dart unit tests can test parsing/policy but cannot prove OEM/provider responses, permission/service behavior or channel registration in the generated Android host.
- The compatibility document explicitly leaves POCO and API-matrix checks open.

Required verification:
- Confirm generated `MainActivity` registers the channel exactly once after bootstrap, and repeated bootstrap does not duplicate class/registration.
- POCO M6 5G Android 15: test installed Hindi, installed English, downloadable/pending/unsupported locale, no on-device service, and bridge timeout/error.
- Test a second Android 12/13/14 device only if available; record actual API/provider and result rather than generalizing from Android version.
- Verify local-only mode never selects the default/network recognizer when the dedicated on-device recognizer is unavailable.
Acceptance: attach a device test table with handset/API/provider, locale, capability response, observed recognizer mode, status, and pass/fail. Until then label DEVICE PENDING.

### 4.10 Strict Live separate acceptance checks

Source paths:
- `tool/android/LiveMatchedAudioEngine.kt`
- `lib/services/live_matched_recording_service.dart`
- `lib/services/matched_line_alignment_service.dart`
- `lib/services/matched_recording_processor_service.dart`
- `lib/services/matched_clip_planner.dart`

Verify separately:
- API 34+ word timing and segmented callbacks are actually returned by the installed provider.
- Interim hypotheses never enter alignment.
- Every accepted word has exactly one lexical token and strictly increasing timestamp.
- Timestamp origin/AudioRecord start offset is calibrated before buffered early word parts are accepted.
- Missing timing, multi-word timing part, out-of-order timestamps, queue overflow, recognizer early end and camera/audio stop race all fail safely and preserve recoverable source media.
- Only accepted complete lines generate clips; rejected/incomplete lines are excluded.
- Pre-roll/post-roll windows are bounded and do not exceed source duration.
- Audio/video offsets and MP4 duration are checked on actual handset output.
Do not infer this pipeline works merely because normal Voice Reading tests pass.

### 4.11 Speech work priority and completion checklist

- [ ] S-01 injectable recognizer adapter and lifecycle tests.
- [ ] S-02 process-wide owner/session token and late callback tests.
- [ ] S-03 shared retry policy used by both Voice Reading and Camera.
- [ ] S-04 route/handoff and pending-operation race tests.
- [ ] S-05 end-to-end interim/final/cursor/log tests.
- [ ] S-06 language detection matrix and mixed-language policy tests.
- [ ] S-07 native channel/instrumentation and POCO device matrix.
- [ ] Strict Live timing/segmented callback/device verification.
- [ ] Flutter format/analyze/tests.
- [ ] ARM64 release APK and merged permission audit.
- [ ] Exact-head GitHub Actions run green.
- [ ] Physical POCO verification recorded by the user/device tester.

## 5. Other branch implementation dossiers — next audit queue

These are not yet approved for merge. For each dossier, the next developer must fetch current branch HEAD, compare its unique commits against the current integration HEAD, inspect full source and tests, and then add method-level findings here.

### UI icon / theme branch
Branch: `feat/professional-tabler-icons`
- Review `app_icon.dart` API, icon sizing, semantic labels, selected/disabled states, theme colors and consistency.
- Review `saved_recordings_screen.dart` for async load/playback/share/delete lifecycle and error states; current integration already has retry/error handling and must not regress.
- Review `teleprompter_camera_screen.dart` and `session_control_bar.dart` for functional regressions; preserve recording guards, timers, lens switching, script draft and lifecycle behavior.
- Review `scrolling_script_view.dart` against fixed-center highlight requirements and 1/2/3-line controls.
- Review `settings_filter_sheet.dart` against current settings model and visibility rules; do not expose controls with no effect.
- Review `pubspec.yaml` for unnecessary packages, duplicate icon fonts/assets and bundle-size increase.
- Required tests: icon semantics/theme states; settings callbacks update model; screen route/widget regression; no lost recording actions.

### Camera Settings / Script Loader branch
Branch: `feature/poco-camera-settings`
- Review `script_loader_toggle.dart` and its widget tests against current loader in `teleprompter_camera_screen.dart`.
- Confirm collapsed state occupies no content layout space except the toggle; expanded state supports Paste, text-file selection and Load on Screen; script changes are blocked while unsafe recording/matching states are active.
- Verify cancel/invalid file selection does not pause the reading timer or discard the draft.
- Current supported import types must be read from `ScriptLoaderService.supportedTextExtensions`; do not promise PDF/DOCX until parser implementation and tests exist.
- Review camera settings for hardware capability bounds; do not hard-code zoom values or claim photo capture if ImageCapture is absent.
- Required tests: collapsed/expanded layout, clipboard empty, picker cancel, unsupported extension, invalid/empty text, load success, draft preservation, recording guard.

### Fixed Highlight / timing branch
Branch: `fix/fixed-highlight-scroll-ux`
- Review `ReaderSettings`, `SpeechTimingProfileService`, `SimpleReadingScreen`, `ScrollingScriptView`, settings sheet and associated tests.
- Required behavior: current word remains fixed in the chosen highlight zone; surrounding text moves smoothly; highlight is on the word itself; previous text exits upward/fades; timing uses the selected speech profile and punctuation pauses; Simple Reading remains speed-driven and independent from Voice Matching preference.
- Verify line count 1/2/3, focus word count, top/middle/bottom position, font size/weight, long Hindi/English wrapping, explicit paragraph breaks and orientation changes.
- Do not apply a model-only one-line restriction while UI exposes 1/2/3 lines.
- Required tests: deterministic timing calculations, punctuation classes, line-wrap geometry, cursor preservation after script reflow, no advancement from interim speech.

### Logo particle performance branch
Branch: `fix/logo-particle-animation-performance`
- Review `script_reader_logo.dart` painter allocations, deterministic particle generation, repaint conditions, animation controller lifecycle and disposal.
- Ensure no per-frame large allocations, no unbounded particle count, no unnecessary rebuilds, and visual transition still matches the approved particle-to-logo behavior.
- Add painter/widget tests for stable particle count and route transition; compare APK size and profile frame pacing on POCO. CI alone is not a frame-time test.

### HyperOS speech controls branch
Branch: `fix/poco-hyperos2-speech-controls`
- Review settings widget changes against current automatic script language detection and network opt-in contract.
- Review bootstrap changes against current ad UMP consent gate, branded launcher resources, permission removals and speech capability channel registration.
- Do not replace the newer bootstrap with an older branch version.
- Verify Android 15/HyperOS permission prompts, settings return lifecycle and recognizer restart after returning from system settings.

### Legacy analyzer/camera/speech branch
Branch: `fix/flutter-analyzer-camera-speech`
- Treat as a source of candidate fixes only, not a merge candidate.
- Compare each unique change in reader controller, camera recorder, storage, recording library, speech controller, matcher, text normalizer and bootstrap against current integration.
- Reject older files when they remove newer lifecycle guards, async canonical path validation, current recording pipeline, locale detection, strict matching, or current tests.
- For every candidate fix, document: original defect, exact old/new method, why current code still has the defect, focused test, and CI result.
- No wholesale file replacement.

### Launcher settings branch
Branch: `feat/complete-app-icons-launcher`
- Review `settings_filter_sheet.dart` and workflow only.
- Confirm any speech language control is functional end-to-end; otherwise omit it and preserve Auto script detection.
- Confirm focus-line controls appear only when relevant and that settings persist and restore.
- Workflow edits must not weaken format/analyze/test/build/permission-audit steps.

## 6. Merge and verification rules

1. Refresh branch HEAD SHAs immediately before each branch review; another developer may have pushed changes.
2. Assign one file owner/task at a time. Do not edit a file while another developer has an active uncommitted/unfinished change there.
3. For a branch with useful work, port the smallest compatible patch to integration; do not merge its whole history unless the diff is clean and all tests pass.
4. Before editing, fetch the current integration file and blob SHA. After editing, review the complete diff and update this audit.
5. Run formatter, analyzer, relevant targeted tests, full test suite, ARM64 release build and merged-manifest audit.
6. Check GitHub Actions for the exact commit SHA. A green run for a parent commit does not verify a later commit.
7. Keep physical-device checks pending until actual device evidence is recorded.
8. Keep original branches as archives until all accepted work is consolidated and the user approves cleanup.
9. Never merge into `main` without explicit approval.

## 7. Audit log

- 2026-12-06: Refreshed compare against integration HEAD `14fadbd1da71e65dcd7dec18a5f3cd7f08ed9a77`. Confirmed eight branches have unique commits requiring review; four prior branches have no unique commits at the earlier refresh. Added the detailed Speech Recognition handoff S-01 through S-07. No source implementation changed in this audit document task.
- Speech compatibility branch's `speech_controller_service.dart` was fetched from both integration and branch and has identical blob SHA `80e33b24646bb35cd39719fca1ec26249f1e3430`; do not port it again.
- Device verification is still pending. Do not describe speech recognition or Strict Live as fully verified.
