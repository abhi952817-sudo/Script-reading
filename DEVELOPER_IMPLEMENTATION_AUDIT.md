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


## 5.1 Fixed Highlight / Scroll UX — detailed developer implementation dossier

### Audit baseline and branch disposition

- Integration HEAD checked immediately before this documentation update: `2b75eae4d6adefcbb6e97ad7a45e1c6ba93634dd` (`2b75eae`).
- Candidate branch HEAD: `63325a763022fa757c44c05300288b8097fbe874` (`63325a7`).
- GitHub compare: **14 commits ahead, 94 commits behind**, status `diverged`, common ancestor `c2c3b621984c727275bd9aa23c8c8e0eadf17a2a`.
- The candidate changes ten files: workflow, settings model, timing service comments, Simple Reading screen, scrolling view, settings sheet and four related tests.
- Verdict: **do not merge this branch wholesale**. Its one-line assumptions and older Simple Reading implementation conflict with the current integration. Keep the source branch as an archive and port only individually accepted behavior after tests.

### 5.1.1 File-by-file evidence and decision

| File | Candidate branch blob | Integration blob | Decision |
|---|---|---|---|
| `lib/models/reader_settings.dart` | `552d6f7a1a61d6861c5e8ecf60116783fdf6bc40` | `d3b850d3f4d6ffb3b3500bc5416c41288a60aa55` | Keep integration. Candidate sanitizes Fixed Highlight to one line and makes YouTube Long / Video Podcast profile defaults one line. Integration preserves `focusLineCount.clamp(1, 3)` and two-line defaults for those longer formats. |
| `lib/services/speech_timing_profile_service.dart` | `f6ed3d3d8e47e29c04c6851d9c3203f05b065be4` | `78a728ded160de66a01847a94a3bec4d2755c7a9` | Runtime cadence calculation is the same; difference is documentation only. Do not port a duplicate service. |
| `lib/ui/screens/simple_reading_screen.dart` | `1929bba4ac8e0dc27031d07a0ce6f8ae43f4edc5` | `c1016e0ccee0feabf9df3511b9733b682e9983e4` | Integration is the base. Candidate has a frame-aligned `Ticker` improvement for continuous scrolling, but its full screen implementation is older and lacks current microphone permission recovery, draft preservation and background recording lifecycle behavior. Port only the isolated ticker improvement if separately verified. |
| `lib/ui/widgets/scrolling_script_view.dart` | `52c9dbb3b4baeed9d740f008bf3ff7183bbe4b78` | `02dcd2c83a146e5ed9c13d9c9be306b3c981cc5d` | Keep integration's 1/2/3-line grouping. Review its active-line anchoring, paragraph spacing and motion timing; adapt individual candidate ideas rather than copying its one-line grouping. |
| `lib/ui/widgets/settings_filter_sheet.dart` | `437e286a59ca97759a60193651fe2fbe46605a57` | `94dbf13e54fd93b60a59ee4a00dd4f0080fd599d` | Keep integration. It has working 1/2/3-line choices, Simple Reading speed visibility and fuller network-recognition disclosure. Candidate removes the line choices and restores a one-line-only description. |
| `test/reader_settings_test.dart` | `6acbe4ee1f019d996147c2c3e4d8dbd2d32d2ba5` | `33721a350582c658081f2614af9a1d4c8483ac14` | Keep integration. Candidate's one-line sanitization assertion conflicts with the product contract. |
| `test/scrolling_script_view_test.dart` | `6476ec5bf9cf9b62f7fd6beec14c0b4f0dbf47d0` | same | No unique test addition in the candidate. Extend tests for active-line anchoring in 2/3-line mode. |
| `test/settings_filter_sheet_test.dart` | `41f953c590c6c6f0d402f1f786257a78c273d2a1` | `1b3bac52866e39cb72265894c88aa203fa71f9dc` | Keep integration's tests for 1/2/3-line selection, manual pace and Simple Reading mode-specific controls. |
| `test/speech_timing_profile_service_test.dart` | `b3504f6a7055a01b5364cd2db86ea878b9381203` | same | Timing tests are already shared; add only uncovered tests. |
| `.github/workflows/dart.yml` | `1e9e5ce86e1f8168814dab9334c0611a6c18021e` | `3f9d3ee9c9f7bb803066bcdeba1a83bf7fd98e86` | Keep integration workflow triggers. Do not replace them with the candidate's older list. |

### 5.1.2 Runtime call flow and file responsibilities

**Simple Reading timing path**

1. `SimpleReadingScreen._start()` starts the reading session.
2. In Fixed Highlight mode, it calls `_scheduleFocusWord()`.
3. `_scheduleFocusWord()` asks `SpeechTimingProfileService.durationForWord()` for the active token's duration, starts a `Stopwatch`, and schedules the next token.
4. On expiry, Simple Reading advances with `ReaderSessionController.jumpToIndex(currentIndex + 1)` and schedules the next word.
5. `ScrollingScriptView` observes `currentIndex`, builds the measured focus layout, finds the active block and scrolls it to the configured focus lane.

With Fixed Highlight disabled, current integration uses a 40 ms periodic timer and `ScrollController.jumpTo()` to move at the configured px/s speed.

**Fixed Highlight rendering path**

1. `ScrollingScriptView._ensureFocusLines()` measures tokens against available width, font size, text scaling, line height, direction and font weight. It creates `_lineStarts`, `_lineEnds` and `_lineBlankRowsBefore`.
2. `_createFocusBlocks()` groups naturally wrapped lines according to `ReaderSettings.focusLineCount.clamp(1, 3)`. An explicit paragraph gap ends the current group.
3. `_findActiveFocusBlock()` maps the current token to its containing block.
4. `_buildFocusBlock()` renders the block's line(s) and individual word widgets.
5. `_revealFocusBlock()` measures the keyed block, gets the automatic/manual position from `FocusLaneLayout.resolve()`, clamps a scroll offset and animates the scroll.

Keep `SpeechTimingProfileService`, `FocusLaneLayout`, normal scrolling, Simple Reading, Voice Reading and Strict Live as separate responsibilities. Simple Reading must not invoke speech recognition to drive progress.

### 5.1.3 CONFIRMED GAP FH-01 — 2/3-line mode centers the group, not the active line

Evidence in current integration:
- `_createFocusBlocks()` groups up to three visual lines into one `_FocusBlock`.
- `_revealFocusBlock()` reads `_focusBlockKeys[blockIndex]` and aligns the **whole block center** to the configured focus lane.
- The reveal trigger tracks `_lastRevealedFocusBlock`, not the active line within the group. When the cursor moves from one visual line to another inside the same 2/3-line block, no re-anchor occurs.
- Therefore the active line can move above/below the focus lane. Existing tests that check the active word at center use `focusLineCount: 1`; the 2/3-line tests mainly check that no layout exception occurs, not that the active line stays anchored.

Required implementation:
1. Preserve `focusLineCount` as 1, 2 or 3. Never force it to 1 in `ReaderSettings.sanitized()` or `_createFocusBlocks()`.
2. Give each rendered `_FocusLine` a stable key. Rebuild those keys when token geometry/layout changes.
3. Add a resolver that maps the current token to both `(blockIndex, lineIndex)`.
4. Align the **active line's center**, not the containing multi-line block's center, to `FocusLaneLayout.resolve()`. Keep the other one/two lines visible as context above/below it.
5. Track the last revealed `(blockIndex, lineIndex)`. Re-anchor when the active line changes, even while the block index remains the same.
6. Keep automatic safe-area-aware position, manual lane settings, scroll-extent clamping and reduced-motion support.

Acceptance tests:
- For each 1/2/3-line setting, advance token-by-token and assert that the active line remains within the selected lane tolerance.
- Explicitly test movement from line 1 to line 2 and from line 2 to line 3 without leaving the same block.
- Verify context lines remain visible and are not accidentally used as the anchor.
- Repeat with Hindi and English, narrow width, large Android text scaling, safe-area insets and manual lane values.

### 5.1.4 CONFIRMED GAP FH-02 — paragraph spacing is stored but not rendered

Evidence:
- `_ensureFocusLines()` records explicit blank rows in `_lineBlankRowsBefore`.
- `_createFocusBlocks()` retains the gap on the first line of the next `_FocusBlock`; the model exposes it as `blankRowsBefore`.
- Current integration's `_buildFocusBlock()` uses symmetric 10 px vertical padding and does not read `block.blankRowsBefore`. The measured paragraph gap is therefore lost in Fixed Highlight mode.
- Candidate branch did render the blank-row height using scaled font size and line height; that portion can be adapted without adopting its one-line-only block grouping.

Required implementation:
1. Render paragraph spacing before the first line of the block using `blankRowsBefore * scaledFontSize * lineHeight`.
2. Do not add paragraph-sized gaps between ordinary wrapped lines of the same paragraph.
3. Preserve the paragraph boundary when grouping 1/2/3 lines; a new paragraph always starts a new group.
4. Re-anchor the active line after paragraph spacing is included.

Acceptance: widget tests assert ordinary wrapped lines remain close, explicit paragraph boundaries show the expected gap at multiple font/text scales, and the next paragraph's active line can still reach the configured focus lane.

### 5.1.5 CONFIRMED GAP FH-03 — active word emphasis and progressive read-word fade are absent

Evidence:
- `_wordWidget()` changes the current word's text color, but current and non-current words use the same font size.
- In focus style, every word currently gets opacity 1, so completed words do not progressively de-emphasize.
- The existing test named `fixed focus changes color on the current word only without changing line typography` asserts equal word font sizes/weights; it must be revised if active-word size emphasis is implemented.

Required implementation:
1. Keep the highlight text-only; do not add a yellow strip, chip, card or background rectangle.
2. Give the active word a modest animated size emphasis while preserving stable baseline and line geometry.
3. Define a bounded opacity/fade rule for words already read; keep nearby context readable and do not fade an entire active line at once.
4. Preserve non-current unread contrast, system text scaling and user-selected font weight.
5. Respect reduced-motion accessibility by removing or shortening size/opacity transitions.
6. Replace the equal-size test with assertions for active-word emphasis, unchanged neighboring typography, no background decoration and readable faded context.

### 5.1.6 CONFIRMED GAP FH-04 — dwell timing is profile-aware but scroll transition duration is fixed

Evidence:
- `SimpleReadingScreen._scheduleFocusWord()` uses `SpeechTimingProfileService.durationForWord()`, which already changes dwell time by selected cadence and punctuation pause.
- Current integration's `_revealFocusBlock()` uses fixed 260 ms for speed progression and 360 ms for Voice Matching.
- Candidate uses the active word's calculated dwell duration to derive a shorter speed-mode transition (25% of word duration, clamped 60–160 ms), and 150 ms for Voice Matching. This is a useful isolated candidate idea.
- Simple Reading is speed-driven regardless of a shared Camera/Voice preference saved as `ReaderProgressionMode.voiceMatching`. The view must not use that saved preference as its sole animation-mode signal.

Required implementation:
1. Obtain the active word dwell duration through the existing `SpeechTimingProfileService.durationForWord()`.
2. Derive a bounded transition duration from the dwell time (candidate starting point: 25%, clamp 60–160 ms); reduced motion remains zero.
3. Pass an explicit reading/animation mode to `ScrollingScriptView`, or an equivalent caller-owned strategy, so Simple Reading uses speed-driven motion while Voice Reading remains speech-confirmed.
4. Do not animate again for every token when its active visual line has not changed.

Acceptance: slower/faster profiles have corresponding bounded movement timing; retained VoiceMatching settings do not make Simple Reading behave as a Voice Reading screen; no animation itself advances the Voice Reading cursor; reduced-motion settings skip the animation.

### 5.1.7 CONFIRMED GAP FH-05 — normal speed scroll is timer-driven at 25 Hz

Evidence:
- Current integration's non-focus `SimpleReadingScreen._start()` uses `Timer.periodic(Duration(milliseconds: 40))` and adds `autoScrollSpeed / 25` pixels per tick.
- Candidate branch uses a frame-aligned `Ticker` and elapsed frame delta to calculate px/s movement.
- Candidate's entire `SimpleReadingScreen` is not safe to port: it lacks current microphone permission recovery, draft preservation and newer background recording protection; its shared progression guard and `advanceByAutoScroll()` coupling must also not be restored.

Required implementation:
1. Port only frame-elapsed normal scrolling into the current integration screen.
2. Keep `autoScrollSpeed` semantics as pixels per second: `deltaPx = speed * elapsedSeconds`.
3. Start/stop/dispose the ticker on start, pause, natural completion, app background/interruption and screen dispose.
4. Preserve current lifecycle observer, user draft restore, microphone permission recovery, optional local voice recording and finalization on background.
5. Keep Simple Reading progression independent. In Fixed Highlight mode continue advancing by `jumpToIndex(currentIndex + 1)`; never add a shared Voice Matching gate.

Acceptance: deterministic tests for px/s calculation, no jump after pause/resume, max extent clamp, natural finish, background stop and no ticker callback after dispose. Profile real frame pacing on POCO; widget/CI timing is not a physical-device frame benchmark.

### 5.1.8 CONFIRMED GAP FH-06 — focus-unit fields have no proven rendering effect in inspected path

Evidence:
- In the inspected `ScrollingScriptView`, `_cachedFocusWordCount` is used for cache invalidation but does not change block grouping or rendered focus content.
- `FocusContentMode` is not read in the active rendering methods inspected.
- The current `SettingsFilterSheet` exposes 1/2/3-line selection, focus anchor and timing profile; the inspected section does not expose a functional selector that changes `focusWordCount` or `focusContentMode`.
- Existing settings tests prove fields copy/sanitize and widget options do not crash; they do not prove a distinct rendering result for each focus unit.
- Scope limitation: audit of the inspected active files only. Search other Quick Controls and persistence consumers before concluding that no other control exists.

Required implementation:
1. Trace every read/write of `focusWordCount` and `focusContentMode` through all active UI, persistence and render call sites before touching the model.
2. Define exact visible behavior for `automatic`, `oneWord`, `twoWords`, `oneLine`, `threeLines` and `paragraph`.
3. Wire each visible control to settings copy/update/persistence and an explicit rendering strategy.
4. Hide or disable any selection that is not implemented end-to-end.
5. Keep focus-unit selection separate from the existing 1/2/3-line context setting; one must not silently override the other.

Acceptance: every exposed focus-unit option must visibly change a widget test's rendered active region, remain in the lane, and survive persisted restore.

### 5.1.9 Implementation ownership and regression suite

Do not have two developers edit the same file simultaneously. Suggested sequence:
1. Layout owner: `scrolling_script_view.dart` — line-level keys/anchoring and paragraph spacing.
2. Presentation owner: the same file only after the layout change is reviewed — active-word size emphasis and progressive fade.
3. Timing owner: `simple_reading_screen.dart` — frame-aligned ticker only, preserving all newer lifecycle/permission/draft code.
4. Settings owner: `reader_settings.dart` and `settings_filter_sheet.dart` — after the intended focus-unit controls and persistence have been traced.
5. Test owner: reader settings, scrolling view, settings sheet and timing tests; keep one file owner at a time.

Required regression coverage:
- Active-line anchoring for 1/2/3 lines, including within-block line transitions.
- Paragraph gap, hard line breaks, text reflow, first/last token reachability and cursor preservation after font/orientation changes.
- Text-only current-word emphasis and previous-word fade without background decoration.
- Hindi/English, long words, punctuation and closing quotes, 240/320/360 px widths, font size 16–42 and system text scaling up to 2.0.
- Auto/manual lane, safe-area insets and reduced motion.
- Simple Reading progression when the shared saved preference is Voice Matching; speed control visibility and no microphone requirement for reading.
- Frame-based px/s scroll, pause/resume, app background/foreground, natural completion and dispose.
- Presenter profiles preserve intended 1/2/3-line selection and timing fields.
- Run formatter, `flutter analyze --no-fatal-infos`, full `flutter test --reporter expanded`, ARM64 release APK build and merged-manifest permissions audit.

### 5.1.10 Verification status at audit time

- Candidate branch exact-head workflow run [47603172411](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47603172411) completed successfully for `63325a763022fa757c44c05300288b8097fbe874`. This proves that candidate snapshot passed its workflow, not that it is compatible with integration.
- Integration run [47647053622](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47647053622) for `de73e7d` was cancelled after a newer commit was pushed.
- Integration HEAD `5ce2e24` run [47647201571](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47647201571) was still in progress when last checked; newer commits have since landed.
- Latest integration HEAD immediately before this dossier update is `2b75eae4d6adefcbb6e97ad7a45e1c6ba93634dd`; its exact-head push run [47647532859](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47647532859) was in progress at last check. Recheck; do not infer success from the candidate branch.
- `main` was `773cd175b8aa70dd055c72556808c5de3c894eb7` at this audit checkpoint. No production source, candidate branch, PR state or `main` was changed.
- Physical POCO M6 5G / HyperOS 2 verification remains pending, especially active-line anchoring across 1/2/3 lines, timing motion, long Hindi/English text, text scaling, pause/resume and normal-scroll frame pacing.



## 5.2 POCO Camera Settings / Script Loader — detailed branch implementation dossier

### Audit baseline and verdict

- Integration HEAD at the start of this audit: `7528aac9b4a903a2bf196980d1cf840c373d954f` (`7528aac`).
- Candidate branch HEAD: `70398d6ddde893dfdb9788298b31ae41e35a52ed` (`70398d6`).
- GitHub compare: **18 commits ahead, 701 commits behind**, common ancestor `0dd564c05c4c4f35a706bcde12edc6577c1200ff`.
- The candidate changes only five paths relative to the common ancestor: adds a branch-local `PROJECT_MASTER.md`, a camera design SVG, modifies `teleprompter_camera_screen.dart`, and adds `ScriptLoaderToggle` plus its widget test.
- **Do not merge the candidate branch or replace the current camera screen.** The branch is an older snapshot and its camera, settings and recording services are far behind integration. Its reusable-loader idea and design notes can be mined selectively; most of that behavior is already represented by newer integration code.

### 5.2.1 Feature inventory — implemented code versus proposal

**Implemented on the candidate branch**
1. A collapsible transparent `ScriptLoaderToggle` widget with arrow, multiline text field, file-picker callback and Load on Screen callback.
2. A basic red recording dot and elapsed-time label, positioned above that widget.
3. Four widget tests covering collapsed default, expand/collapse, text callback and file-picker callback.
4. A camera UI design board and written product proposal.

**Not implemented by this branch**
- Device-aware camera/lens selection, selectable camera sensors, zoom/exposure ranges, encoder choice, anti-banding, aspect-ratio capture, frame-rate selection or stabilization capability handling.
- A color-grading/filter engine or proof that a filter is baked into saved media.
- A complete advanced camera UI or portrait/landscape verification.
- PDF/DOCX parsing. The candidate picker only accepts `.txt`.

The candidate's branch-local `PROJECT_MASTER.md` describes several of these camera settings as pending work and identifies its SVG as a design proposal. Do not treat mockup labels or product requirements as evidence that the settings are implemented.

### 5.2.2 File-level evidence and compatibility

| Path | Candidate branch evidence | Current integration evidence | Decision |
|---|---|---|---|
| `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` | Blob `7a366fbdab121dffa0906a149e8f2935e68bb2b8`, 381 lines | Blob `671d75fbf38d7aa1d8916934169ee6fb13499e82`, 2,789 lines | Do not copy or replace. Candidate has a basic camera/speech/recording screen; integration has the advanced recording, lifecycle, permissions, capability and processing pipelines. |
| `voice_reader_camera/lib/ui/widgets/script_loader_toggle.dart` | Added widget, blob `4867f7bdf729286e0ac3002f893a1bb2db03b6e3` | No same standalone widget in integration; loader is currently implemented within the camera screen | Keep as a component design reference only. Refactor the newer in-screen loader only after agreeing on the reusable component API and tests. |
| `voice_reader_camera/test/script_loader_toggle_test.dart` | Four widget tests, blob `8fb2535eb2f048afc403fd4c2adac36b1453ec74` | Integration has service, session bar and quick-reader widget tests, but no exact test of this candidate widget because the widget is not present | Reuse test intentions, but test the current flow and edge cases, not just callback invocation. |
| `design/camera-ui/full-camera-ui-design.svg` | New design board | Integration has `UI_UX_BLUEPRINT.md` and implemented camera controls/settings | Design reference only. Reconcile with the current UI blueprint and implemented capabilities before any redesign. |
| `PROJECT_MASTER.md` on candidate branch | A separate, branch-local 121-line planning file | Integration's current `PROJECT_MASTER.md` is the central project record | Do not replace the central master with the stale branch-local copy. Transfer only still-valid, newly verified decisions. |

Additional compatibility evidence:
- Candidate `CameraRecorderService` blob `d8da8f6e5b16c7485ac7ea72f236feb2fdd564f3` is 95 lines and exposes basic init/start/stop/dispose around `ResolutionPreset.high`.
- Current integration `CameraRecorderService` blob `32fd84ae567014b3ad0ce4b1c4c70a72b81caeee` is 684 lines and includes capability inspection, serialized camera operations, zoom/exposure/focus/torch, settings application, recording pause/resume/segments, orientation handling and canonical storage/export integration.
- Candidate `ReaderSettings` is 48 lines (`7506a86afc19193497f795d3073db705647f4365`) and its `SettingsFilterSheet` is 93 lines (`583394bc6b2454fd7e59e6ad233fe03ac0061cdf`). Integration versions are 320 lines (`d3b850d3f4d6ffb3b3500bc5416c41288a60aa55`) and 723 lines (`94dbf13e54fd93b60a59ee4a00dd4f0080fd599d`) respectively. The candidate did not modify these files; its inherited settings UI is an old baseline, not the current camera settings implementation.
- Candidate `CameraBackgroundView` is 82 lines (`531aaf1aedfd48f4d12605090eb65bde4545d6d1`) and uses `BoxFit.cover`; integration version is 137 lines (`46753415f3dea9a8739df771d6b7c1f4f5c827e7`) with explicit preview geometry handling. Do not copy the old preview widget into integration.

### 5.2.3 Script Loader call flow

**Candidate flow**
1. `ScriptLoaderToggle` owns its own `TextEditingController` and local `_isExpanded` state.
2. `_toggleExpanded()` switches the animated section between the arrow-only and expanded states.
3. `_loadScript()` trims the field and invokes `onLoadText(text)`.
4. The parent callback in the candidate camera screen calls `ReaderSessionController.loadScriptFromText(text)` without awaiting a result.
5. `_pickTxtFile()` launches a file picker restricted to `['txt']` and calls `loadScriptFromPath(path)`.

Limitations: widget state is isolated from restored script state; the picker and load callbacks do not report success/failure to the widget; it cannot collapse itself after a successful load; it has no clipboard, save, format, clear or share actions; and it does not own the active-recording/voice-matching guard.

**Current integration flow**
1. `TeleprompterCameraScreen._initializeApp()` restores `lastScriptText` into the screen-owned `_pasteController`.
2. `_pasteFromClipboard()` rejects script edits while voice matching or recording/start/finalization is active, reads plain text from the clipboard, validates non-empty content and updates status.
3. `_loadScriptOnScreen()` applies the same active-session guards, validates text, pauses timing only after validation, loads text, refreshes the editor, collapses the loader and removes keyboard focus.
4. `_pickTxtFile()` checks active voice matching/recording, uses `ScriptLoaderService.supportedTextExtensions`, returns without stopping timing if the picker is cancelled, and loads the selected path.
5. `ScriptLoaderService` normalizes text and preserves explicit line/paragraph breaks by default. Hard-wrapped single lines are reflowed only when the caller explicitly requests that mode.
6. `_formatCurrentScriptForSpeaking()` validates the draft, resolves the script locale, and then invokes `ScriptFormatDialog`.

**Current active UI**
- The camera screen implements `_isScriptLoaderExpanded` and an `AnimatedSize` section inline.
- Expanded primary actions are Paste, Open text file and Load on Screen; secondary actions include Save, Format and Clear.
- The collapsed branch uses `SizedBox.shrink()`, so the editor/actions do not occupy layout height.
- `SessionControlBar` still exposes a separate `फ़ाइल जोड़ें` action, while the loader also contains Open text file. This is a duplicate file-entry point against the current UI blueprint and should be resolved deliberately rather than adding another picker.

### 5.2.4 CONFIRMED GAP CAM-01 — file-picker guard misses recording-start state and loader remains open after file load

Evidence:
- Current integration `_pickTxtFile()` rejects `isListening`, `isRecording` and `_isFinalizingRecording`, but does not check `_isStartingRecording`.
- The editor is read-only while recording is starting, but the Open text file action still calls `_pickTxtFile()`. A file selection can therefore race with the asynchronous recording-start operation.
- On successful file load, `_pickTxtFile()` updates `_pasteController.text` but does not set `_isScriptLoaderExpanded = false` or unfocus the keyboard. `_loadScriptOnScreen()` does close the loader after successful text load.

Required implementation:
1. Create or reuse one shared `_canEditScript` / guard method that checks listening, recording, recording-starting, recording-finalizing and any active matched-clip processing state.
2. Apply it consistently to paste, file picker, load, clear, format, save and share actions.
3. Recheck the guard after the asynchronous file picker returns and before mutating the active script.
4. Preserve cancellation as a no-op: do not pause timing, change the editor, close the loader or alter the active cursor when the picker is cancelled.
5. On successful file load, update the editor, collapse the loader and unfocus the keyboard. On failure, keep the editor and panel available and show a useful status message.

Acceptance: tests for active listening, active recording, recording-start race, finalizing clips, picker cancellation, inaccessible path, successful file load and file-load failure; no script mutation during a locked session.

### 5.2.5 CONFIRMED GAP CAM-02 — file picker is duplicated and arrow hit target is below the design minimum

Evidence:
- Camera loader UI includes `Open text file`.
- Current `SessionControlBar` also renders `फ़ाइल जोड़ें` through `onPickFile: _pickTxtFile`.
- The UI blueprint says the file picker should be inside the Script Loader to avoid duplicate file actions.
- The current loader arrow uses `minimumSize: Size(40, 36)`; the candidate widget uses a 48×44 constraint. The recorded design requirement asks for a minimum 48 dp touch target.

Required implementation:
1. Make the Script Loader the canonical file-entry point and remove the duplicate bottom-bar action only after updating all `SessionControlBar` call sites/tests.
2. Keep the script-loader arrow visible and its collapsed state content-free.
3. Set the effective tap target to at least 48×48 dp; keep the visible chevron visually small.
4. Add semantic label/tooltip that communicates Open/Close Script Loader and verify keyboard and screen-reader access.
5. Test portrait/landscape and compact screen widths to ensure the arrow does not overlap reading text or recording controls.

Acceptance: exactly one file-pick action is presented in the Camera flow; hit-test size is at least 48×48 dp; no overflow in 240 px, 320 px and landscape layouts.

### 5.2.6 CONFIRMED GAP CAM-03 — candidate reusable widget is not a drop-in replacement

Evidence in `ScriptLoaderToggle`:
- Constructor accepts only `onPickFile` and `onLoadText`; it has no `initialText`, text-change callback, busy/read-only state or disabled reason.
- It owns an isolated controller and starts blank. Candidate parent does not copy restored `lastScriptText` into it.
- `onLoadText` returns `void`; it cannot await session load, know whether validation/persistence succeeded, or close only after success.
- `onPickFile` returns `void`; it cannot know whether the user cancelled, the path was invalid, or a file loaded.
- Empty text silently causes `_loadScript()` to return. It has no inline validation/error.
- It only offers a mislabeled `Gallery / Upload` action, but parent actually opens a TXT-only file picker. It does not invoke Android photo gallery upload.
- It omits clipboard paste, Save, Format for Speaking, Clear and Share; these actions are present in current camera flow or product design and must not be lost.
- It has four widget tests only: collapsed state, expand/collapse, pasted-text callback and file callback.

Required implementation before extracting a shared widget:
1. Use a controlled/draft-aware API: `initialText`, `onTextChanged`, `isBusy`, `readOnly`, `disabledReason`, `onPaste`, async `onPickFile`, and async `onLoad` that returns an explicit success/failure result.
2. Preserve screen-owned text state and saved-script restore; the widget must not silently discard a non-empty draft on rebuild or route resume.
3. Collapse and unfocus only after confirmed successful load. Keep the panel open on blank/invalid text, cancelled file selection or load failure.
4. Use accurate label `Open text file`, not `Gallery / Upload`, unless an actual gallery/image import pipeline is implemented.
5. Keep secondary actions (save/format/clear/share) available according to the agreed screen design; do not remove them as a side-effect of component extraction.
6. Keep the widget presentation-only. Screen/controller owns microphone/recording/session guards and status messages.

Acceptance: tests verify restored draft, edited draft, clipboard paste, file-picker cancel and success, async load failure, empty validation, locked/busy state, success-only close, accessibility semantics and state retention across rebuild.

### 5.2.7 CONFIRMED GAP CAM-04 — candidate recording timer is inferior to current integration timer

Evidence:
- Candidate timer uses `Timer.periodic(Duration(seconds: 1))` to increment an integer counter. This is a display tick count and can drift when the event loop is delayed.
- Current integration uses `Stopwatch` as the elapsed-time source and a periodic timer only to refresh the UI. It also supports configured maximum recording duration and pause/resume behavior through `_recordingDurationStopwatch`.
- Candidate timer resets and cancels on basic start/stop/background/dispose paths, but does not offer the current duration limit and pause accounting.

Decision: **do not port the candidate recording timer**. Keep the current monotonic Stopwatch implementation. Any future change should add tests around start, pause, resume, manual stop, background finalization, maximum-duration auto-stop and dispose.

### 5.2.8 CONFIRMED GAP CAM-05 — candidate camera/speech screen is obsolete

Evidence:
- Candidate `teleprompter_camera_screen.dart` is a 381-line basic screen and imports only the older `CameraRecorderService`, `SpeechControllerService`, `CameraBackgroundView`, `ScrollingScriptView`, `SessionControlBar` and new loader.
- Its `_pickTxtFile()` accepts only `.txt`, does not check active recording/voice matching and does not re-check `mounted` after file picker completion before loading.
- Its `_startSpeechListening()` passes the saved `localeId` directly into `SpeechControllerService.startListening()`; it does not use the current script-language detection, on-device capability check and strict offline/network opt-in path.
- Its camera service is the 95-line older implementation, compared with the 684-line current service.
- Candidate screen has no current strict matched clips, Live Camera2 segments, dual-camera capability/recording path, canonical recording-file processing, or current app-foreground and permission-recovery architecture.

Decision: keep the current integration screen and all its recording/speech sub-services. Treat the candidate screen as historical context only; do not use it as a base for camera changes.

### 5.2.9 CAMERA SETTINGS — current implementation versus branch proposal

The candidate branch's camera settings proposal is documentation/design only. It did not modify `ReaderSettings`, `SettingsFilterSheet`, `CameraRecorderService` or `CameraBackgroundView`.

Current integration already has:
- `ReaderSettings` enums/fields for frame rate, stabilization, encoded aspect ratio, crop mode, PiP layout/scale/position and recording-duration limit.
- `SettingsFilterSheet` choices for Normal Video quality target, supported frame rates, capability-filtered stabilization options, encoded aspect ratio, fit/fill crop and duration limit; it distinguishes Normal Video from Strict Matched Clips.
- `CameraRecorderService` capability inspection and serialized camera lifecycle plus zoom, exposure, metering/focus and torch methods.
- Separate preview geometry in `CameraBackgroundView`.

Remaining camera verification / implementation requirements:
1. Trace each visible setting to the actual CameraX/Camera2/platform implementation and prove that changing it affects the output or preview as labelled.
2. Keep preview aspect ratio separate from encoded output aspect ratio.
3. Only display frame-rate/stabilization choices advertised by the active camera; preserve Auto/off safe fallbacks.
4. Do not promise H.265, 60 Hz anti-banding, arbitrary rear-sensor choice or hardware beauty effects unless the native API and device capability check actually implement them.
5. Distinguish preview-only filter effects from filters baked into the exported media; inspect the export/recording path before claiming both Photo and Video receive the same grade.
6. Verify camera switch, zoom min/max, exposure compensation steps, focus/metering bounds, pause/resume, rotation, encoded dimensions and MP4 orientation on physical hardware.
7. The candidate SVG is a layout proposal, not evidence of any of these device behaviors. Reconcile it with `UI_UX_BLUEPRINT.md` and the current Quick Controls rather than adding duplicate trays/panels.

### 5.2.10 Test plan and file ownership

One owner per file at a time. Suggested order:
1. **Screen lifecycle owner:** `teleprompter_camera_screen.dart` — unify script-edit guards, fix recording-start race and collapse after successful file load.
2. **Loader component owner:** create/refactor one shared Script Loader from current integration behavior; do not copy the candidate widget API unchanged.
3. **Control-bar owner:** `session_control_bar.dart` — remove duplicate file action after checking every caller and updating tests.
4. **Settings/capability owner:** `reader_settings.dart`, `settings_filter_sheet.dart`, `camera_recorder_service.dart` — only for a proven unimplemented capability, not to recreate existing options.
5. **Test owner:** script loader screen/widget tests and camera capability/recording tests.

Required regression tests:
- Paste, open text file, load, save, format, clear and share use the same script-draft source of truth.
- Empty content does not replace a loaded script; file picker cancel does not pause timer or lose draft.
- Loading a new script is blocked during Voice Matching, recording, recording startup and finalization.
- Recording-start and picker async race cannot mutate the script after the lock becomes active.
- Supported text extensions use `ScriptLoaderService.supportedTextExtensions`; PDF/DOCX remain rejected until parsers exist.
- Successful file/text load closes the panel and keyboard; errors preserve input and show actionable status.
- Only one camera file-picker entry point; loader arrow is at least 48×48 dp and accessible.
- Recording Stopwatch elapsed time, pause/resume, max duration and background finalization remain correct.
- Settings choices are capability-filtered and persisted; portrait/landscape layout and encoded output behavior are verified.
- Run formatter, `flutter analyze --no-fatal-infos`, full `flutter test --reporter expanded`, ARM64 release APK build and merged-manifest permission audit.

### 5.2.11 CI / verification status at audit time

- Candidate exact-head `70398d6ddde893dfdb9788298b31ae41e35a52ed` returned **no GitHub Actions workflow run**. Its branch workflow triggers pushes only on `main`, PRs targeting `main`, and manual dispatch; feature-branch pushes do not run CI.
- Candidate's own `PROJECT_MASTER.md` says its widget tests were authored but not executed at the checkpoint. The four tests were inspected in source; no independent local execution was performed during this audit.
- The latest integration documentation commit at the start of this audit was `7528aac9b4a903a2bf196980d1cf840c373d954f`; run [47647698653](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47647698653) was still in progress at last check. Recheck the exact latest integration commit and its successor workflow after this dossier update.
- `main` remains `773cd175b8aa70dd055c72556808c5de3c894eb7`. No production source, candidate branch, PR state or `main` was changed in this audit.
- Physical validation remains pending on POCO M6 5G / HyperOS 2, including loader layout, keyboard/IME, recording timer, camera controls, portrait/landscape, recording and exported-media output.



## 2026-12-06 — Audit-only boundary and UI developer handoff

**STRICT CURRENT TASK BOUNDARY: DO NOT CHANGE UI.** During the ongoing branch audit/consolidation review, do not edit, replace, redesign, restyle, rearrange, add or remove any UI widget, screen, layout, typography, color, icon, control, copy or navigation. This includes camera screen, Script Loader, Simple Reading, Voice Reading, Home, Saved Library and settings UI. Do not cherry-pick or port UI changes from candidate branches during this audit. Documentation-only handoff updates are allowed.

### What the UI developer must use as the design specification

The repository already contains a screen-by-screen UI specification; the developer is not expected to invent the intended design from branch code:

1. **`UI_UX_BLUEPRINT.md` is the primary UI/UX implementation brief.** It includes navigation and screen inventory; responsibilities of existing files; P0/P1/P2/P3 feature priority; Camera screen top row, edge controls, preview/Script Loader, quick settings and bottom actions; shared Reading Workspace, Simple Reading and Voice Reading structure; Home and Saved Library; card/font/touch-target rules; expandable arrow behavior; proposed component tree; implementation phases; and acceptance checklist. Its checklist explicitly covers 3 reading destinations, common Script Loader behavior, removing duplicate file actions, recording controls/timer, hardware-backed camera values, 1/2/3 focus lines, Hindi/English and font scaling, accessibility, responsive layout, error/permission states and device verification.
2. **`PROJECT_MASTER.md` is the decision/status record.** Use it for decisions the user has already approved, current feature priorities, constraints, and pending verification. It must not be replaced by a branch-local/stale master file.
3. **`DEVELOPER_IMPLEMENTATION_AUDIT.md` is the engineering handoff.** It identifies actual source paths/classes/methods, current-versus-required behavior, confirmed gaps, conflict risks, implementation order and acceptance tests. Follow this when touching existing code after approval.
4. **`design/camera-ui/full-camera-ui-design.svg` is a visual proposal for the camera screen set only.** It is reference material, not proof of implemented functionality and not a replacement for the written blueprint.

### UI implementation rules after separate explicit approval

- Until the user explicitly authorizes a UI implementation task, remain in audit/documentation/review mode and leave all UI source files untouched.
- When UI implementation is later authorized, give the assigned developer the three documents above and exact relevant file/method sections. Require a screen-by-screen plan and file ownership before editing; avoid concurrent edits to the same file.
- Treat existing branch screenshots/mockups as proposals only. Do not restore older UI over newer integration behavior.
- Never invent missing visual requirements. If the blueprint, master decisions and requested task do not define an essential behavior, record the specific unanswered point in the handoff rather than guessing.
- Build and test one approved UI scope at a time. Run relevant widget tests, full CI and responsive checks; physical POCO checks remain separate from CI.
- This audit-only restriction overrides any earlier backlog item that appears to suggest immediate UI implementation. No UI work is authorized by the existence of a design document or an implementation backlog.



### Clarification: UI design information is partial, not a complete approved specification

The UI references are useful handoff material, but they are **not a complete, final, user-approved visual specification**. The earlier wording that described `UI_UX_BLUEPRINT.md` as a complete screen-by-screen specification must not be read as approval to implement every listed proposal.

- `UI_UX_BLUEPRINT.md` contains the current known navigation, layout intentions, component responsibilities and acceptance ideas. Some screen details, states, responsive behavior and final visual decisions remain incomplete or need compatibility review.
- `design/camera-ui/full-camera-ui-design.svg` is only a partial camera-screen concept. It is not a complete camera UI design, and its review is itself incomplete. Do not infer missing camera panels, controls, visual states or interactions from it.
- The UI developer must be given the existing blueprint, approved decisions in `PROJECT_MASTER.md`, this audit and the partial camera mockup together. Explicitly label what is confirmed, proposed, missing and device-dependent.
- During the current audit, **do not change any UI source or visual asset**. Do not implement a redesign, alter existing layouts or port candidate-branch UI.
- If the user later authorizes UI work, the developer may propose a compatibility-led UI solution for the missing parts, taking account of Android version/API, actual camera hardware capabilities, 4 GB RAM, screen dimensions/orientation, accessibility and existing app architecture. The developer must present the missing decisions and compatibility rationale for review before implementation; do not silently treat the proposal as approved.
- Preserve the current UI while conducting source audits and compatibility checks. Camera hardware capability review may inspect code/API behavior and report unsupported controls, but must not change their presentation in this audit phase.



## Camera UI compatibility handoff — 2026-12-06

### 1. Scope and safety boundary

This section reconciles the existing UI blueprint, the partial camera concept on `feature/poco-camera-settings`, the current integration UI and the camera services. It is a developer handoff, **not authorization to change the UI**.

- During this audit, do not change any screen, widget, layout, style, icon, navigation, user-facing copy or visual asset.
- Do not port the candidate `ScriptLoaderToggle` or replace the current `TeleprompterCameraScreen`.
- `UI_UX_BLUEPRINT.md` is the current UX baseline, but it is not a complete final design. The candidate SVG and its branch-local `PROJECT_MASTER.md` are additional references, not a replacement specification.
- Before a later UI pass, the assigned UI developer must create one coherent camera-screen specification from all these sources, label each item **confirmed / proposed / missing decision / hardware-dependent**, and present unresolved design decisions for review before writing UI code.

### 2. Branch and source snapshot

- Integration branch: `integration/merge-readiness-fixes`, reviewed HEAD `ab365b561134965102de6b6c6a9f1d05e92adc48`.
- Candidate branch: `feature/poco-camera-settings`, HEAD `70398d6ddde893dfdb9788298b31ae41e35a52ed`.
- Git comparison: candidate has 18 unique commits and integration has 707 commits not in the candidate. The branches are divergent; do not merge the candidate wholesale.
- Candidate-only changed paths in the compare result: `PROJECT_MASTER.md`, `design/camera-ui/full-camera-ui-design.svg`, `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, `voice_reader_camera/lib/ui/widgets/script_loader_toggle.dart`, and `voice_reader_camera/test/script_loader_toggle_test.dart`.
- Integration has since advanced with commit `ab365b5` for low-memory speech-recognition error handling. Preserve that source change; this UI audit must not overwrite it.
- Latest workflow observed during review: run [47648632935](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47648632935), for exact integration source HEAD `ab365b5`, was still in progress. Do not report it as passed. The candidate feature branch has no qualifying CI/device evidence in this audit. POCO M6 5G physical verification remains pending.

### 3. Four reference layers — what each contributes

1. `UI_UX_BLUEPRINT.md`: overall app navigation, P0/P1/P2/P3 priority, camera top row, reading/text overlays, current Script Loader requirements, action bar responsibilities, touch-target and responsive-layout expectations. It is the best current product-level baseline, but it still has unresolved camera panel topology and screen-state details.
2. Candidate `PROJECT_MASTER.md`: additional POCO-camera usability ideas: low icon count, one collapsible quick-settings affordance, grouped settings, portrait/landscape review, color-grading-led effects and capability-safe defaults. Its Photo/Video/Portrait, Grid, countdown Timer, H.265 and anti-banding references are not proof those features exist.
3. Candidate `design/camera-ui/full-camera-ui-design.svg`: seven illustrative states (main camera, quick tray, filter view, advanced settings, recording, gallery/playback and landscape). It is a partial concept board only. Its illustrated Photo/Portrait/More modes, Snapshot, Beauty, Grid, Timer and H.265/anti-banding controls must not be copied into the app without implementation and device/API proof.
4. Current integration code and `voice_reader_camera/docs/CAMERA_FEATURES.md`: the source of truth for what the app can actually do. UI must call these existing controllers/services and reflect their real capability results; do not invent controls to match a mockup.

### 4. Current implementation map — preserve these contracts

| File / owner | Current responsibility and relevant API | UI integration rule |
|---|---|---|
| `lib/ui/screens/teleprompter_camera_screen.dart` | Camera workspace; `_pasteFromClipboard()`, `_loadScriptOnScreen()`, `_pickTxtFile()`, `_formatCurrentScriptForSpeaking()`, `_toggleTorch()`, `_toggleCameraLens()`, `_toggleRecord()`, `_startRecordingSession()`, `_applyQuickReaderSettings()`, `_openQuickControls()`, `_openSettingsSheet()`, `build()` | Keep camera lifecycle, permission and recording ownership here; do not replace with the 381-line older candidate screen. |
| `lib/ui/widgets/session_control_bar.dart` | Record/stop, pause/resume, voice matching, timing, recordings, Quick Controls, file import and Settings actions | Keep action callbacks wired to the current screen; remove duplicate entry points only during a separately approved UI pass. |
| `lib/ui/widgets/settings_filter_sheet.dart` | Reading settings plus an expandable `Camera & Effects` group: camera selection, quality target, supported FPS, supported stabilization, encoded-video aspect ratio, Fit/Fill, duration, Dual Camera/PiP and five filter presets | It is functionally wired but visually dense. A later design may group it more clearly; do not change it in this audit. |
| `lib/models/reader_settings.dart` | `CameraVideoQuality`, `CameraFrameRate`, `CameraStabilizationMode`, `CameraAspectRatio`, `CameraCropMode`, `DualCameraLayoutPreference`, filter preset, PiP and duration preferences | Reuse these stored settings. Do not add UI options that have no settings/service contract. |
| `lib/services/camera_recorder_service.dart` | CameraX camera lifecycle; active-lens zoom limits; EV range/step; supported FPS and stabilization; capture/recording operations | Read live values; never hard-code zoom/FPS/resolution claims. |
| `lib/services/dual_camera_capability_service.dart`, `dual_camera_recording_service.dart` | Concurrent-camera capability and native Split/PiP composition | Show Dual Camera only when capability checks allow it; preserve Normal Video fallback. |
| `lib/ui/widgets/camera_background_view.dart` | CameraX preview, five lightweight ColorFilter presets, normalized tap-to-metering and focus indicator | Keep preview separate from exported-video aspect ratio; no per-frame CPU image-copy pipeline. |
| `lib/services/video_filter_export_service.dart` | Applies selected effect/output framing to saved video after capture | Label preview/export behavior accurately; preserve original output if processing fails. |
| `lib/services/script_loader_service.dart` | Supported text extensions and script parsing/normalization | Current supported picker flow is text formats, not PDF/DOCX. Do not label it as a general document importer. |

The current `TeleprompterCameraScreen` already has a red recording indicator and a `Stopwatch`-based elapsed timer, front/rear switch, rear-only torch, optional capability-gated Dual Camera, visible zoom/EV sliders, camera preview focus and a script overlay. The UI concept's timer must not be mistaken for a photo countdown timer.

### 5. Compatibility matrix — real capability versus concept-only item

| Capability | Integration evidence | UI rule for a future approved pass |
|---|---|---|
| Front/rear camera | CameraX `availableCameras()` and active lens selection | Show one switch action; disable/fail clearly if the alternate lens is absent. |
| Zoom | Active lens minimum/maximum from CameraX | Show the actual range and current value; never hard-code 20x. |
| Tap focus / metering | Normalized tap point and focus indicator | Keep tap-to-focus feedback within the preview bounds. |
| Exposure | Active lens EV minimum, maximum and step | Show only when the range is adjustable. |
| Rear torch | CameraX torch; current screen hides it for front lens | Rear camera only and capability-gated. |
| Video quality | CameraX resolution target (480p/720p/1080p/2160p/maximum) | Treat as a requested target, not a guaranteed encoded dimension. Provide Auto/fallback explanation. |
| Frame rate | Capability query returns supported 24/30/60 FPS; Auto remains available | Offer only rates reported by the active camera. |
| Stabilization | Active camera/plugin reported modes | Offer only returned modes. |
| Output ratio / Fit / Fill | Media3 post-processing supports Original, 16:9, 9:16, 1:1 and Fit/Fill | Explain that this changes saved-video framing after capture; it does not stretch the live camera sensor preview. |
| Dual Camera / PiP | Native concurrent-camera capability and EGL pipeline; 720p-class output is used to limit load | Show only when the device check passes; preserve Normal Video fallback. |
| Recording pause / duration | CameraX and native dual-camera pause paths; elapsed/max-duration stopwatch | Render controls only in modes that support them; paused time is excluded from the configured duration. |
| Filters | `none`, `vivid`, `warm`, `cool`, `mono`; preview and post-stop video export | These five presets are grounded. A filter intensity slider, LUT library, Before/After tool or photo effects are not present in the current model and must be deferred. |
| Photo / Portrait / Snapshot | No `ImageCapture` or `takePicture` path was found in the active integration camera source | Do not show a functional Photo/Portrait/Snapshot mode or photo gallery action. |
| H.265, anti-banding, HDR, 10-bit, low-light boost, screen flash, beauty/face retouch, gridlines and photo countdown | No corresponding working integration setting/capture contract was found; several are explicitly excluded in `CAMERA_FEATURES.md` | Concept-only/deferred. Hide them; never present mock controls as working features. |

The current POCO M6 5G hardware-specific values (maximum zoom, supported output size/FPS/stabilization, rear torch, concurrent-camera support and sustained memory/thermal stability) are **Device Pending** until measured on the actual handset. API enums alone do not prove the device exposes each value.

### 6. Reconcile the visual conflicts before any UI code

The current documents suggest different panel patterns:

- `UI_UX_BLUEPRINT.md` proposes left/right edge panels: Effects on one side and Teleprompter/Reading controls on the other; one edge panel should be open at a time.
- The candidate SVG uses a top chevron for Quick Settings and shows a separate filter screen.
- The candidate branch's later research note proposes a bottom Filter drawer with another chevron.
- The current app already has a top AppBar, an inline Script Loader chevron, visible zoom/EV sliders and a bottom `SessionControlBar`.

Do **not** combine all of these literally. That would create multiple competing arrows, overlapping drawers and reduced preview space. Recommended proposal for the UI developer to validate (not yet approved): use one clearly owned camera Quick Controls surface with a single expand/collapse affordance; group Camera controls and Teleprompter controls inside that surface (tabs or labelled sections); put filter presets in the same surface/section rather than adding a second bottom drawer; keep the record/pause/stop control area visible and unobstructed. The developer must compare this against portrait/landscape safe areas and present one selected interaction model before implementation.

Other required reconciliations:
- The blueprint places frequently used actions in P0/P1 and technical choices in P2. Keep record/stop, pause/resume (only where supported), camera switch, rear torch and current zoom immediately reachable; keep quality/FPS/stabilization, max duration and PiP geometry in grouped advanced settings. Decide whether output ratio/Fit/Fill belongs in Quick Controls or Advanced based on actual user frequency and the fact it changes exported video, not preview.
- The candidate mockup uses Photo/Video modes and a shutter-style layout; the active product is a teleprompter video recorder. Retain the existing Record / Stop / Pause workflow; do not redesign it into a photo camera.
- The current AppBar exposes Share Script and Settings, while the expanded Script Loader has Paste/Open text file/Load/Save/Format/Clear; the bottom `SessionControlBar` also exposes `फ़ाइल जोड़ें` and Settings. The future design should have one obvious place for each action. The blueprint's proposed destination is Share Script and Open text file inside Script Loader, with no duplicate file/settings buttons in the bottom bar.
- The current `SessionControlBar` Quick action opens `QuickReaderControlsSheet`, which is reader-focused. Do not describe it as a complete camera Quick Settings tray.
- Use a small, consistent icon vocabulary and keep text labels for important actions. The candidate's icon look is not an approved icon library; icon-font rendering and final icon family require their own audit and device check.
- Keep portrait and landscape layouts distinct enough to avoid collisions, with scrollable settings, safe areas, readable labels and 48dp minimum targets. Test a narrow 240dp layout and large system text as well as typical portrait and landscape sizes.

### 7. Script Loader — exact developer tasks (no visual edits now)

Current integration's inline Script Loader is functionally richer than the candidate widget. It already supports clipboard paste, supported text file open, Load on Screen, Save, Format for Speaking, Clear and collapsed/expanded state. The candidate `ScriptLoaderToggle` is a useful collapsed-arrow concept only; it has a local controller, a synchronous `ValueChanged<String>` load callback and only four basic widget tests. It does not represent the full app contract and must not be copied over current code.

Confirmed code-level gaps to fix in a later non-visual source pass:
1. In `TeleprompterCameraScreen._pickTxtFile()`, add the same start/finalization guard used by `_pasteFromClipboard()` and `_loadScriptOnScreen()`, including `_isStartingRecording`.
2. After awaiting `FilePicker.platform.pickFiles()`, re-check `mounted`, Voice Matching state, recording state, `_isStartingRecording` and `_isFinalizingRecording` before loading the selected path. A recording may start while the picker is open.
3. On successful `loadScriptFromPath()`, synchronize the editor draft with `lastScriptText`, then use the same successful-load close/unfocus behavior as `_loadScriptOnScreen()`. Do not close on cancel/failure.
4. Preserve the current text-extension allowlist; show a clear error for inaccessible paths. Do not claim PDF/DOCX support.
5. Keep the collapsed arrow easy to reach: current screen uses `minimumSize: Size(40, 36)`, while the candidate widget uses a 48×44 constraint. The later approved design should meet a 48×48dp touch target and a semantic label without adding visible bulk.
6. Add asynchronous widget/controller tests for picker cancellation, a picker returning after recording starts, active Voice Matching, successful file load, inaccessible path, draft synchronization, failed load and disposal while the picker is open.

Separately, the current bottom bar's `फ़ाइल जोड़ें` invokes the same `_pickTxtFile()` as the Script Loader's `Open text file`. The AppBar's Share Script and Settings actions also overlap with the blueprint's future preferred hierarchy. These are design-consolidation notes only; do not remove or move them until the user authorizes a UI pass.

### 8. UI test and device acceptance plan for a later approved pass

Existing test coverage includes `settings_filter_sheet_test.dart` (including compact viewport/large-text checks, but its compact test disables camera settings), `camera_recording_settings_test.dart`, `camera_exposure_range_test.dart`, `camera_lens_selection_test.dart`, `camera_metering_point_test.dart`, `dual_camera_capability_service_test.dart` and other camera-service tests. The candidate's `script_loader_toggle_test.dart` is branch-only and not evidence for integration. No dedicated `TeleprompterCameraScreen` widget-test file was found in the integration test tree at this checkpoint.

Before any visual implementation is called complete, add/verify:
- Camera Settings sheet tests with `showCameraSettings: true` at 240×420, 360×800, landscape and large text; assert no overflow and that unsupported controls are absent or disabled with reasons.
- Camera workspace widget tests for collapsed/expanded Script Loader, duplicate-action removal, status/timer visibility, button enabled states, and no overlap with teleprompter content or record controls.
- Portrait/landscape tests for quick surface open/close, keyboard-visible loader, Dual Camera available/unavailable, camera permission denied, microphone permission denied and recording finalization.
- Capability-driven tests for zoom bounds, exposure range, supported FPS/stabilization and output ratio labels/fallback.
- POCO M6 5G device checks: camera lens availability, actual zoom/EV range, torch, supported output quality/FPS/stabilization, camera-switch merge, 16:9/9:16/1:1 output metadata, Fit/Fill, Dual Camera if capability reports support, timer/pause/resume, low-memory behavior, orientation, touch targets, icon glyphs, memory/thermal stability.

Do not confuse automated test/CI success with physical-device verification.

### 9. Developer execution order

1. Preserve existing integration source and the partial SVG as reference; do not merge candidate branch wholesale.
2. Produce a single compatibility-reviewed Camera UI specification using Sections 3–8 above and `UI_UX_BLUEPRINT.md`; explicitly mark missing design choices.
3. Confirm the proposed single Quick Controls surface and filter/Teleprompter organization before UI implementation.
4. Fix the Script Loader async guard/state issue as a separate non-visual task, with tests.
5. Only after a distinct user approval, implement the approved visual changes in small file-owned batches; review the diff against this handoff.
6. Run formatting, Flutter analyze, all tests, exact-head CI and ARM64 APK/permission audit. Verify portrait/landscape and all hardware-dependent behavior on the POCO handset before marking the UI complete.

**Status:** source compatibility reviewed and developer handoff documented; UI design is still partial and not approved for implementation. No UI source or visual asset was changed in this audit.


## Icon-family and launcher branch compatibility audit — 2026-12-06

### 1. Branch comparison

- Integration HEAD reviewed: `374a0c15484b8231701b97db4b8dab12b6b8364b`. The latest integration commit changes speech-recognition memory re-check/OOM handling; preserve it. It does not authorize or imply UI changes.
- `feat/professional-tabler-icons`: 28 unique commits ahead, 710 behind integration; 9 changed files. Divergent and not safe for wholesale merge.
- `feat/complete-app-icons-launcher`: 2 unique commits ahead, 699 behind integration; only 2 changed files in the current compare (`.github/workflows/dart.yml` and `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart`). Divergent and not safe for wholesale merge.
- PR #3 and PR #6 remain open and unmerged; GitHub currently reports both as not mergeable. PR #3 has an older successful run `46335879965` for its candidate commit, but that does not validate current integration. No push workflow run was returned for the Tabler candidate HEAD `efa209d9603a6b86136dd99269ede9e6c76805da`.
- `main` remains `773cd175b8aa70dd055c72556808c5de3c894eb7`.

### 2. Current icon baseline

- Active integration `voice_reader_camera/pubspec.yaml` already has `material_ui: ^1.11.1` and `flutter: uses-material-design: true`. The older `ICON_AUDIT.md` statement that the Material font declaration is missing is stale and must not be repeated as a current defect.
- Current integration does not declare `tabler_icons_plus`; production UI currently uses Material `Icons.*`.
- The existing `ICON_AUDIT.md` proposed about 56 placements and roughly 45 distinct Material icon concepts. This is an older inventory, not a mandate to add every icon. The user's later direction is to keep the distinct icon vocabulary small, reuse recognizable icons and retain text labels for primary actions.
- The reported missing-glyph boxes are not proven fixed merely because the pubspec flag exists. Verify the actual current release APK on device. If glyphs still fail, inspect font bundling/build output and actual rendered glyphs before changing icon libraries.

### 3. Tabler branch — useful isolated idea, incompatible wholesale patch

Candidate files changed: `lib/main.dart`, `lib/ui/screens/saved_recordings_screen.dart`, `lib/ui/screens/teleprompter_camera_screen.dart`, `lib/ui/widgets/app_icon.dart`, `lib/ui/widgets/camera_background_view.dart`, `lib/ui/widgets/scrolling_script_view.dart`, `lib/ui/widgets/session_control_bar.dart`, `lib/ui/widgets/settings_filter_sheet.dart`, and `pubspec.yaml`.

Useful concept:
- `AppIcon` centralizes icon color/size and uses the active theme.
- `AppIconButton` supplies a tooltip and a 48×48 logical-pixel minimum target.
- `AppIcons` centralizes semantic icon constants. This is a useful wrapper/API idea to evaluate separately from choosing Tabler as the final glyph family.

Confirmed compatibility gaps:
- Candidate adds `tabler_icons_plus: ^3.53.0`. The current integration already declares `uses-material-design: true`; the candidate's Material font flag is not a new fix for integration.
- No icon-specific widget test or icon font visual verification was found in the candidate test tree.
- Candidate changes `main.dart` to a new purple-seeded theme and directly sets `TeleprompterCameraScreen` as the app home. Current integration instead uses `AppStartupGate`, `SplashScreen` and `appRouteObserver`. Do not copy that `main.dart`; it would bypass the current startup/navigation contract and would also change the approved visual theme.
- The candidate's `settings_filter_sheet.dart` still exposes a manual Hindi/English locale dropdown. Current integration uses automatic script-language resolution with `localeId: auto`; importing this settings widget would reintroduce a conflicting manual selector and discard newer settings/capability controls.
- The candidate branch changes complete screen/widget files, not just glyph constants. Its camera, scrolling, session-control and saved-recordings changes must not be treated as a safe icon-only patch.
- The changed-file set does not cover every current app flow (including the current splash/startup gate and all reading/home destinations). It is therefore not an app-wide, verified icon migration.
- `AppIconButton` has a required non-null callback and no explicit disabled-state API. If reused, its contract must support genuinely disabled actions while preserving tooltip/semantics and touch size.

### 4. Complete-app-icons-launcher branch — do not port its settings patch

- Its only current unique UI file is `settings_filter_sheet.dart`; the other unique file changes which branch triggers the CI workflow.
- The settings patch uses Material icons rather than Tabler, so adopting it alongside the Tabler branch would create two icon families.
- It reintroduces manual `Speech language` choices (`hi_IN`, `en_IN`, `en_US`). Do not import this behavior: the current locale is selected from the loaded script and validated against on-device recognizer capability; this dropdown would let saved settings conflict with automatic detection.
- Its settings patch predates current Presenter Profile, Focus Line, 1/2/3-line, camera video-quality/FPS/stabilization, output aspect-ratio, Fit/Fill, duration and Dual Camera/PiP contracts. Replacing the current sheet would regress these controls.
- Its workflow push filter names `main` and `feat/complete-app-icons-launcher`; it is not a useful replacement for the current integration workflow trigger configuration.
- The PR description mentions launcher branding, but the current compare shows no unique launcher asset/bootstrap path. Do not attribute new launcher deliverables to this branch without a distinct changed-file proof.

### 5. Compatibility recommendation for the developer

Do not choose a new icon library during this audit. The safe order is:

1. Keep the current Material icon baseline and check whether the actual integration release APK renders its glyphs correctly now that `uses-material-design: true` is present.
2. If glyph rendering is correct, keep Material and introduce a very small shared wrapper only if it reduces duplication. Do not add Tabler as a second package.
3. If glyph rendering is still broken, first reproduce and isolate the packaging/font failure. Then build a tiny standalone Tabler proof using the candidate `AppIcon` idea and compare APK size, font loading, theme contrast, TalkBack semantics and performance on the POCO device before any app-wide decision.
4. Choose one family only. Do not mix Material and Tabler on a single app screen or migrate only a subset of screens without an explicit exception.
5. Limit the visible set to essential functions: camera switch, torch where supported, record/stop, pause/resume, microphone state, file import/paste, settings, quick controls, saved recordings, share and delete. Prefer labels beside important actions; no decorative icon beside every setting row or filter.
6. Any adopted shared icon API must support tooltip/semantic label, enabled/disabled state, theme color, selected state where needed, and a minimum 48×48dp touch target. Icon font appearance must be visually checked in a release APK, not inferred from a passing widget test.

### 6. Tests required before an icon decision is marked verified

- Add focused tests for shared icon wrapper semantics, tooltip labels, 48×48 logical-pixel hit areas, disabled state, theme-aware colors and icon state mapping.
- Verify every referenced icon constant compiles with the exact dependency version resolved by CI.
- Review coverage across Splash/Startup, Home/Reading modes, Simple Reading, Voice Reading, Camera, Settings, Saved Recordings, Playback and permission/error states.
- Add a release-artifact check and physical-device visual check for missing-glyph boxes, contrast over camera preview, TalkBack labels and touch targets.
- Keep functional callbacks unchanged; an icon-only task must not alter speech locale, script state, camera state, recording, playback or storage behavior.

**Status:** branches compared and implementation risks documented. No icon package, launcher resource, theme, screen/widget or visual asset was changed. Neither PR was merged.


## Logo particle-animation performance branch audit — 2026-12-06

### Branch comparison

- Integration baseline: `809fb930c68f1caed4b66052ecb3f389040ee112`.
- Candidate: `fix/logo-particle-animation-performance` at `ce338812b35ef5132eb770cd40c7150849aea9ba`.
- Current comparison: 6 unique candidate commits ahead, 209 behind; 3 changed paths: `.github/workflows/dart.yml`, `PROJECT_MASTER.md`, and `voice_reader_camera/lib/ui/widgets/script_reader_logo.dart`.
- PR #7 remains open and unmerged; GitHub reports it as not mergeable. Candidate CI run `47307739489` completed successfully for the candidate branch.
- Integration's current workflow already includes `integration/merge-readiness-fixes` in its push branches. The candidate workflow's only relevant change adds the isolated candidate branch name; do not replace the integration workflow with it.

### Code comparison — optimization is already present

The integration and candidate versions of `lib/ui/widgets/script_reader_logo.dart` are 198 lines each and share 193 lines. Their only five differing lines are explicit `.toDouble()` conversions on the clamped opacity/curve values in integration; the candidate removes those conversions. Keep the integration version's explicit conversions for type clarity and do not copy the candidate file over it.

The important performance techniques described by the candidate are already present in integration:

- 36 deterministic particles are generated once in the static particle list.
- One shared unit-star `Path` is constructed once and reused with canvas translate/scale transforms.
- `Paint` objects are created once per particle and reused; colors/alpha are updated while painting.
- Per-particle blur filters are avoided; the code uses low-alpha circle halos instead.
- Particle motion uses seeded `Random` values and stable burst/target positions, so the transition is repeatable.
- `shouldRepaint` repaints only when progress changes.
- The original logo WebP is revealed after the particle gather; the current source's reveal/animation timing is retained.

This means the branch's meaningful runtime optimization is already represented in the current integration source. Re-merging it would add no performance benefit and risks replacing the safer typed integration version.

### Existing tests and remaining proof

- Integration already has `test/splash_screen_test.dart`. It checks the splash-to-home sequence, that the particle-flight layer appears, that Home/logo and the three destination cards appear, and that no widget exception is thrown.
- No dedicated particle painter unit test, allocation benchmark, frame-time test or performance regression test was found in the candidate's changed-file set.
- CI success on the candidate proves its pipeline passed for that candidate commit; it does not prove frame pacing on the POCO M6 5G.
- No physical-device frame-time, jank, memory or thermal evidence was supplied in this audit.

### Developer direction

1. Keep the current integration `script_reader_logo.dart`; do not port or re-merge the candidate source.
2. Preserve the user-approved visual transition: particle burst, travel/gather and original logo reveal. Do not change colors, density, timing, size, route, splash duration or Home layout as part of a performance-only pass.
3. Only consider further optimization after profiling shows an actual bottleneck. Any proposed optimization must demonstrate equivalent rendered appearance and improve measured frame pacing/allocation behavior.
4. Build the current integration ARM64 APK and test the complete splash-to-home transition on the POCO M6 5G / 4 GB RAM device. Record device/API/build SHA, observed jank, memory/thermal behavior and visual alignment.
5. Keep the candidate branch and PR as historical evidence until its disposition is explicitly reviewed; do not merge it wholesale.

**Status:** performance source comparison complete; core optimization already exists in integration. No logo source, visual asset, animation, workflow, PR or branch was changed in this audit.


## POCO HyperOS 2 speech-controls branch compatibility audit — 2026-12-06

### Branch comparison

- Integration baseline: `1d6d653030635e1ed10e43cd7be02745d91d8048`.
- Candidate: `fix/poco-hyperos2-speech-controls` at `7aa161ba0e70860c78a8be5b4dac6bcb51b31682`.
- Current comparison: 3 unique candidate commits ahead, 708 behind integration. The only changed paths are `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart` and `voice_reader_camera/tool/bootstrap_android.sh`.
- No push workflow run was returned for the candidate HEAD, and no test file is added in its compare.
- The branch name suggests device-specific speech behavior, but its unique changes do not add a HyperOS speech API, SpeechRecognizer service, Android compatibility probe or device-specific speech implementation. Do not treat the branch name as proof of HyperOS support.

### SettingsFilterSheet — candidate would regress current UI and settings behavior

- Current integration `settings_filter_sheet.dart` is about 34.7 KB and includes Presenter Profile, font/weight/line-height settings, Simple Reading / Voice Matching progression, Fixed Highlight settings (position, 1/2/3 lines and timing profile), speed-based scroll controls, network-recognition opt-in, and the full capability-aware Camera & Effects group (quality, FPS, stabilization, ratio, Fit/Fill, duration, Dual Camera/PiP and filters).
- Candidate version is about 4.5 KB and represents an older, much smaller settings sheet. Replacing the current widget would remove those newer reader, camera, timing and device-capability controls.
- Candidate restores a manual locale dropdown with `hi_IN`, `en_IN` and `en_US`. Current `ReaderSettings.localeId` defaults to `auto` and sanitization also falls back to `auto`. The candidate dropdown items do not include `auto`; passing the current default as `initialValue` does not match any item and can trigger a DropdownButton assertion. More importantly, manual selection conflicts with the current script-language detector and on-device capability resolver.
- Do not port the candidate SettingsFilterSheet. Keep the current screen and auto-language flow. Any future manual override needs explicit user approval and a complete end-to-end design, not a dropdown added to an old widget.

### bootstrap_android.sh — candidate is an obsolete partial bootstrap

- Current integration bootstrap is approximately 936 lines / 43.8 KB; candidate version is approximately 116 lines / 4.7 KB. They are not interchangeable.
- Candidate's latest commit fixes newline escaping in an old launcher-resource generator. Integration already writes real newline characters in its launcher color XML block and uses an XML parser/serializer for splash resource generation. The specific newline correction is already represented in the current bootstrap.
- Current integration bootstrap also builds/patches the generated Android project for permissions and app metadata, launcher/splash resources, ads-provider removal before the consent gate, Media3 matched-recording support, Camera2 and concurrent Dual Camera engines/capability channels, and fail-closed SpeechRecognitionCapabilityHandler registration. Replacing the current script with the candidate would remove substantial native wiring and permission behavior.
- Do not copy or replace the bootstrap file. If a future reproducible regression appears, isolate and test a minimal patch against the current script rather than using the older branch file.

### Developer direction

1. Retain current integration SettingsFilterSheet, ReaderSettings model and script-language detection behavior.
2. Retain current integration `bootstrap_android.sh`; the branch's newline-escaping change is already covered by current resource generation.
3. Do not describe the candidate as a HyperOS compatibility feature. Any device claim requires an actual Android/HyperOS test record, exact OS/API/provider version and reproduced behavior.
4. If settings compatibility needs further work, add tests for `localeId: auto`, Hindi, English, low-confidence and unsupported on-device locale states. Do not add a manual selector as a substitute for capability resolution.
5. If bootstrap maintenance is needed, add an idempotence test that runs the script twice and validates generated XML, registered MethodChannels, permissions and launcher resources; do not test only the old launcher snippet.

**Status:** branch reviewed; both candidate file replacements are rejected as incompatible with current integration. No Settings UI, bootstrap, native channel, locale behavior or device configuration was changed. Candidate branch remains unmerged; `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## Legacy Flutter analyzer / camera / speech branch audit — 2026-12-06

### 1. Branch and PR status

- Integration baseline reviewed: `3d03d061544244c3d254c2eee169249f125e6eae`.
- Candidate `fix/flutter-analyzer-camera-speech`: `7f3b0192de0454d90d05b366bad3987bbc4dc5e1`.
- Current compare: **96 unique commits ahead, 719 behind**; 23 changed paths. The branches are heavily divergent.
- PR #1 is closed and merged to `main`, but its merged head was the older `e2f6a341850815c65b933cac66549680aa92e270` and its merge commit was `0dd564c05c4c4f35a706bcde12edc6577c1200ff`. That historical PR merge does not mean the current candidate head `7f3b019` or its 96 unique commits are merged.
- No push CI run was returned for the current candidate head. PR #1's historical CI success (10 tests and an ARM64 APK at that earlier snapshot) is not evidence for the current branch head.
- Latest integration source commit reviewed during this audit: `3d03d061`, which adds cleanup for partially failed speech starts and corrects cancellation/retry tests. Preserve it; it is not part of the legacy branch and must not be overwritten.

### 2. High-level disposition

This branch is an early-generation app snapshot. Its screen, controller, storage, speech and Android bootstrap files are substantially smaller/older than integration. Most candidate-added files and tests already exist in integration with more complete behavior and broader regression coverage. **Do not merge this branch wholesale and do not copy its full files over integration.**

### 3. File-by-file disposition

| Candidate path | Current integration evidence | Decision |
|---|---|---|
| `.github/workflows/dart.yml` | Current workflow runs pushes on the active integration branch, includes analyze/tests/ARM64 build and additional manifest/security checks. Candidate only triggers push on `main`. | Keep current workflow; do not replace it. |
| `voice_reader_camera/README.md` | Current README is about 350 lines / 43 KB and documents three reading modes, Strict Live A/V and offline recognition, local storage, permissions and current test coverage. Candidate is 57 lines / 3.7 KB, refers to a Redmi target, assumes Android 12/API 31 for offline speech and says filters are preview-only. | Keep current README. Candidate device/architecture claims are stale; target handset is POCO M6 5G. |
| `voice_reader_camera/android/app/src/main/AndroidManifest.xml` | Current manifest preserves `android:allowBackup="false"`, app label `Voice Reader`, and optional camera/microphone hardware declarations. Candidate removes the backup restriction and optional hardware declarations, and changes label to `Voice Reader Camera`. | Do not port. Removing backup restriction changes private-data backup behavior; removing optional camera/mic declarations can unnecessarily exclude devices where Simple Reading should remain installable. Keep current generated-manifest contract. |
| `voice_reader_camera/lib/controllers/reader_session_controller.dart` | Current is 462 lines and owns automatic script-locale detection, locale generation protection, editor persistence, auto-scroll, display-vs-confirmed cursor, interim preview and final-only confirmed progress. Candidate is 168 lines and lacks these newer contracts. | Keep integration controller. Do not port candidate controller. |
| `voice_reader_camera/lib/main.dart` | Current starts through `AppStartupGate(child: SplashScreen())` and registers the current route observer. Candidate routes directly to `TeleprompterCameraScreen`. | Do not port; it bypasses current startup/splash/navigation lifecycle. |
| `voice_reader_camera/lib/services/camera_recorder_service.dart` | Current is 684 lines and contains the newer CameraX lifecycle, lens/zoom/EV capability handling, orientation and recording state integration. Candidate is 95 lines. | Keep current camera service. No unique candidate implementation was shown to be compatible with current CameraX/Camera2/Dual Camera separation. |
| `voice_reader_camera/lib/services/local_app_storage.dart` | Current is 188 lines and includes the expanded local preferences/settings/script storage contract; candidate is 45 lines. Current storage also coexists with the canonical file store and privacy/atomic-save rules. | Keep current storage abstraction; no file replacement. |
| `voice_reader_camera/lib/services/recording_library_service.dart` | Current is 139 lines; candidate is 56. Current handles video and clean audio exports separately, separate Simple Reading voice recordings, export-swap recovery and private-directory/path-traversal/symlink checks. | Keep current implementation. Candidate tests do not cover the current security/recovery contract. |
| `voice_reader_camera/lib/services/speech_controller_service.dart` | Current is 782 lines with injectable recognizer adapter, process-wide session owner, operation serialization, request generations, locale/capability checks, low-RAM and memory-error handling, retry classification and session health tracking. Candidate is 57 lines and directly calls the plugin. | Do not port candidate speech service. It would remove the current lifecycle and offline-only safety boundaries. |
| `voice_reader_camera/lib/services/voice_matcher_service.dart` | Current is 67 lines; exposes exact matched token indices and preview-only one-way prefix matching. Candidate is 46 lines and allows symmetric prefix matching. | Keep current matcher. Candidate can match a longer spoken word to a shorter script token; current tests explicitly block this false-positive path. |
| `voice_reader_camera/lib/ui/screens/saved_recordings_screen.dart` | Current is 564 lines and includes video/audio listing, player screens, lifecycle handling, clean audio export and sharing. Candidate is 296 lines. | Keep current saved library/player; do not replace it with the early screen. |
| `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` | Current is 2,789 lines and contains current CameraX/Camera2/Strict Live lifecycle, permissions, Script Loader, lens/zoom/EV, dual camera and finalization guards. Candidate is 346 lines. | Do not port. Candidate is an older Normal Video-only camera screen. |
| `voice_reader_camera/lib/ui/widgets/camera_background_view.dart` | Current preview participates in capability-aware focus/metering and the separate filter/export pipeline. Candidate is from the older preview-only filter generation. | Keep current preview and filter/export separation. |
| `voice_reader_camera/lib/ui/widgets/scrolling_script_view.dart` | Current integrates Focus Line, 1/2/3 line setting and current script rendering behavior. Candidate only changes a small part of the older rendering widget. | Do not replace; preserve current fixed-highlight/scroll contract. |
| `voice_reader_camera/lib/ui/widgets/session_control_bar.dart` | Current is 132 lines and exposes the current recording, pause/resume, voice matching, timing, library and quick-reader actions. Candidate is 65 lines. | Keep current callbacks and action ownership. |
| `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart` | Current is 723 lines and includes Presenter Profile, reading modes, focus-line controls, timing profiles, locale/network policy and full camera capability settings. Candidate is 94 lines. | Keep current settings. Candidate would remove current settings and earlier manual language assumptions must not return. |
| `voice_reader_camera/lib/utils/text_normalizer.dart` | Current preserves Unicode letters/matras/nukta and removes optional Arabic tashkeel/tatweel before matching. Candidate lacks optional Arabic mark handling. | Keep current normalizer. |
| `voice_reader_camera/pubspec.yaml` | Current includes ML Kit language ID, ads/consent dependencies, recording support, bundled Material Icons and logo asset declaration. Candidate lacks several of these current dependencies/assets and Material font declaration. | Keep current dependency contract; do not replace pubspec. |
| `voice_reader_camera/tool/bootstrap_android.sh` | Current is the 936-line native project generator/bootstrap with current permissions, launcher/splash, consent gate, Media3, Camera2/Dual Camera and speech-capability MethodChannel setup. Candidate adds only an early 115-line bootstrap snapshot. | Keep current bootstrap; do not replace it. |

### 4. Test comparison — legacy tests are already superseded

The four candidate-added test paths exist in integration, with substantially broader coverage:

| Test file | Legacy candidate | Current integration | Additional current coverage |
|---|---:|---:|---|
| `reader_session_controller_test.dart` | 68 lines / 3 tests | 439 lines / 19+ tests | Auto language detection after restore/import/paste, stale locale generation protection, interim vs final cursor, duplicate/empty final results, strict line boundaries, speed mode and editor flush/dispose. |
| `recording_library_service_test.dart` | 60 lines / 3 tests | 174 lines / 11 tests | Clean audio separation, Simple Reading recordings, interrupted export recovery, stale backup cleanup, path traversal and symlink protection. |
| `text_normalizer_test.dart` | 32 lines / 5 tests | 40 lines / 7 tests | Arabic pronunciation marks and Hindi matra/nukta preservation. |
| `voice_matcher_service_test.dart` | 93 lines / 7 tests | 145 lines / 12 tests | Longer spoken word vs shorter script token, one-character preview guard, exact-by-default behavior, matched token positions and final-result partial-match rejection. |

Do not port duplicate/older test files over the current tests. The newer current tests encode behavior that the legacy branch does not know about.

### 5. Confirmed semantic differences that matter

- **Speech cursor:** integration distinguishes live preview index from confirmed index; legacy moves a single cursor directly from a transcript. Do not restore single-cursor behavior.
- **Language selection:** integration detects the loaded script language and resolves an on-device-supported locale. Legacy documentation assumes a manual Hindi offline pack; it is not the current selection model.
- **Matching:** current final results are exact-only; partial prefix is an explicitly allowed preview behavior. Legacy uses symmetric prefix matching and can advance on a false positive.
- **Storage:** integration stores scripts/settings locally and manages recordings through verified private-file copy/rename and a canonical recording store. Legacy is not proof that current files can be handled with a simple list/delete service.
- **Filters:** current filters also have a separate saved-video processing/export path. Legacy README's preview-only statement is obsolete.
- **Permissions/backup:** current manifest deliberately disables backup and marks camera/mic hardware optional. Do not regress privacy or installability.

### 6. Developer conclusion

1. Treat this as a historical foundation branch, not a current implementation source.
2. Keep the current integration versions of all 23 files. Do not cherry-pick full UI, controller, service, manifest, pubspec, workflow or bootstrap files from this branch.
3. The legacy tests provide historical evidence only; integration already contains the same test paths with stronger assertions.
4. If a new defect appears, reproduce it against current integration, identify the single responsible method, add a focused regression test and patch only the current owner file.
5. Do not use the candidate README's Redmi reference, Android 12/API 31 assumption or preview-only filter description in new documentation.
6. Retain the legacy branch/merged PR history until branch cleanup is explicitly approved. No branch deletion or main merge is authorized.

**Status:** all 23 changed paths classified; current integration is materially more complete and safer. No runtime source, manifest, dependency, workflow, test or UI was changed during this audit. Candidate branch was not merged; `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## Universal Android speech-recognition compatibility branch audit — 2026-12-06

### Branch comparison

- Integration baseline: `88717a5f9c4576c4be41bfd4b0f2adc38d7e191c`.
- Candidate: `feature/universal-speech-recognition-compat` at `42e24120518a24cb5f45720aed063ebbddd1b665`.
- Current compare: 16 unique candidate commits ahead, 163 behind; 10 changed paths.
- No open PR was returned for this branch. Candidate CI run `47330578111` completed successfully for its candidate head. That does not validate the newer current integration source, especially the later memory-pressure and session-start cleanup changes.
- The unique branch paths are workflow, branch-local master/README, a standalone compatibility note, Dart speech/capability services, Simple Reading screen, capability test, native Kotlin handler and Android bootstrap.

### Source parity and current integration improvements

| Candidate path | Current integration evidence | Decision |
|---|---|---|
| `lib/services/speech_controller_service.dart` | Current 29.6 KB service has an injected `SpeechRecognizerAdapter`, shared `SpeechRecognitionSessionCoordinator`, session owner/generation checks, serialized operations, duplicate/cancelled start coalescing, status ownership, retry/error classification, low-memory checks and failed-start microphone cleanup. Candidate is 11.4 KB and predates these lifecycle guarantees. | Keep current; do not port candidate service. |
| `lib/services/speech_recognition_capability_service.dart` | Current 9.0 KB service adds `lowRamDevice`, `isLowMemory`, memory-data availability and stricter locale confirmation to the candidate's fail-closed platform policy. | Keep current; no duplicate service import. |
| `tool/android/SpeechRecognitionCapabilityHandler.kt` | Current 10.2 KB native bridge includes the per-locale RecognitionSupport query plus memory state fields. Candidate is 9.3 KB and lacks those later memory details. | Keep current native bridge. |
| `lib/ui/screens/simple_reading_screen.dart` | Current is 23.5 KB and has a distinct local voice-recording path, permission/lifecycle state, start/stop/finalization guards and settings updates. Candidate is 11.3 KB and predates these additions. | Keep current Simple Reading; do not replace it with the older screen. |
| `test/speech_recognition_capability_service_test.dart` | Current tests include API 30 fail-closed, API 31–32 runtime locale validation, API 33 installed-only locale, missing locale confirmation, low-memory pressure, low-RAM advisory-only behavior, unknown memory data, pending/unsupported states, API-vs-provider capability and conservative parsing. | Keep the larger current test suite. |
| `tool/bootstrap_android.sh` | Current bootstrap copies and registers the capability bridge in the current generated MainActivity while preserving all newer Media3, Camera2, Dual Camera, consent and permission wiring. | Do not replace the current 936-line bootstrap with the older branch version. |
| `.github/workflows/dart.yml` | Current workflow includes integration pushes and current manifest/permission/build checks; the candidate workflow is older. | Keep current workflow. |

### Standalone compatibility note — retain the policy, not the stale file

Candidate `voice_reader_camera/docs/SPEECH_RECOGNITION_COMPATIBILITY.md` is a useful historical research note. Its API matrix and fail-closed rules are already represented in this audit, current README and live code; it is not a reason to import old Dart/Kotlin implementation files. The note's older description of the process-wide plugin service is superseded by the current injectable adapter/coordinator architecture.

Current policy and exact developer expectations:

| Android API | Safe conclusion and app behavior |
|---|---|
| Below API 31 | The app cannot verify a dedicated on-device recognizer. Offline-only recognition fails closed; `EXTRA_PREFER_OFFLINE` alone is not proof of local processing. Network use remains off unless explicitly enabled. |
| API 31–32 | Check on-device RecognitionService availability. Public APIs cannot preflight each language on these versions; the actual provider must confirm locale behavior at runtime. Any failure ends the local-only attempt without network fallback. |
| API 33+ | Query the requested locale with `checkRecognitionSupport()`. Only a matching installed on-device language is accepted. Downloadable, pending, unsupported or unconfirmed languages do not start; the app does not download packs automatically. |
| API 34+ Strict Live | Segmented recognition and word timing can be requested, but API availability is not provider support. Strict Live proceeds only when the installed provider returns the required finalized segments and word timing; otherwise it fails closed. |

Memory policy is separate from API compatibility:
- `lowRamDevice` is advisory; a device is not rejected merely because it has 4 GB RAM.
- Current `isLowMemory` pressure can block a new recognition start or trigger a safe failure path. Unknown memory information is not treated as proof that the phone is under pressure.
- Android APIs do not reveal the exact RAM requirement of the active speech model. Do not select models or API paths from a 4/8/16 GB label.

Flow separation remains mandatory:
- Simple Reading remains camera-free and needs no microphone for normal text/timing scroll. Its optional local voice recording is a distinct feature and must not start speech matching implicitly.
- Normal Voice Reading / Camera Voice Matching uses the Flutter speech adapter, short recognition windows, partial-result preview and final-only confirmed progress. The reading timer must not depend on continuous speech callbacks.
- Strict Live Matched Clips is a separate native `AudioRecord` + Camera2 + on-device segmented recognizer path. It must not be started by Simple Reading or normal Voice Reading.
- Network recognition is an explicit opt-in for normal Voice Reading; Strict Live remains local-only and never falls back to network.

### Documentation mismatch found and action

Current `voice_reader_camera/README.md` contains a stale bullet saying Hindi/English locale choices are exposed in Settings. The active `SettingsFilterSheet` contains the network-recognition opt-in but no language selector; `ReaderSettings.localeId` defaults to `auto`, and the README later correctly says the loaded script language is detected without a language picker. Replace the stale bullet with an accurate description of script-language auto-detection and network opt-in. This is a documentation-only correction; do not add a UI language selector.

### Verification required

- Preserve current tests that prove API 31–32 runtime validation, API 33 installed-only locale, low-RAM advisory behavior and actual memory-pressure handling.
- On POCO M6 5G / exact Android API and speech provider, record whether Hindi/English packs are installed, whether the provider reports segmented/word-timing capabilities, and whether the app stayed on-device. Do not infer installed packs from the OS version or language setting alone.
- Test normal Voice Reading and Strict Live separately; verify no unintended AudioRecord/Camera2 ownership in Simple Reading and no network fallback in local-only mode.
- CI success for candidate run `47330578111` is historical. Physical-device verification is still pending.

**Status:** current integration contains a more complete version of the candidate compatibility layer. Do not merge or port these candidate source files. The only immediate follow-up is correcting the stale README sentence; no UI change is authorized. Candidate branch remains unmerged; `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## Fixed Highlight Scroll UX branch — detailed compatibility and developer handoff (2026-12-06)

### 1. Refs and branch state

- Integration baseline audited: `bdc1697b280b202f5455f3d95d3bf0a8ee7ee2f9`.
- Candidate branch: `fix/fixed-highlight-scroll-ux` at `63325a763022fa757c44c05300288b8097fbe874`.
- Compare: 14 unique candidate commits ahead, 122 behind; 9 source/test paths plus workflow changed (10 paths total).
- No PR was returned for the candidate branch.
- Candidate branch push CI run `47603172411` passed at its own head. It does not validate the current integration head or a future compatible implementation.
- Current integration CI run `47651643830` was still in progress when this audit section was prepared. Recheck the exact latest HEAD before claiming green.
- `main` remains `773cd175b8aa70dd055c72556808c5de3c894eb7`; no merge to main.

### 2. Non-negotiable UI ownership and compatibility contract

**Do not change the current UI layout, labels, controls, control order, styling, or navigation as part of this task.** The existing Settings UI is partly implemented. The UI developer owns its visual design; this audit supplies the behavior contract and integration constraints so the implementation can be completed without replacing or duplicating the existing controls.

Current Settings controls to preserve:
1. Fixed Highlight Scroll toggle.
2. Automatic focus-lane placement and manual anchor slider/reset.
3. Highlight line count: 1, 2 or 3 lines.
4. Analyzed timing profile selector.
5. Manual speed control when the selected mode/profile calls for it.
6. Existing independent font size, line height, font weight and focus-word count controls.

The model deliberately keeps these as separate concepts:
- `focusLineMode`: enables fixed-focus presentation.
- `focusAnchorAuto` / `focusAnchorPosition`: selects automatic or manual vertical lane.
- `focusLineCount`: 1–3 visual lines grouped in the focus block.
- `focusWordCount`: 1–10 words in the focus content/chunk; it is not the line count.
- `focusContentMode`: semantic content grouping (automatic/one word/two words/one line/three lines/paragraph); do not conflate it with `focusLineCount`.
- `timingProfileId` / `autoScrollSpeed`: word cadence and fallback pace.
- `progressionMode`: Voice Matching or speed-based progression in screens that use that mode.

The user-facing reading behavior remains: the active focus lane stays visually anchored (center by default); only the current word receives the active highlight; surrounding text remains visible and moves smoothly as reading advances. Do not introduce a moving highlight strip, a rotating indicator, or a full-line yellow band. Preserve the selected 1/2/3 line preference. When the user says “fixed center word”, interpret it as the active word's stable reading lane, not as permission to remove the other visible context lines.

### 3. Current integration implementation map

| File / owner | Current responsibilities | Required developer approach |
|---|---|---|
| `lib/models/reader_settings.dart` — `ReaderSettings`, `sanitized()`, `copyWith()`, `applyPresenterProfile()` | Persists the separate focus, line-count, word-count, anchor, progression, pace and presenter-profile settings. Current sanitizer clamps `focusLineCount` to 1–3 independently. | Preserve the independent fields and backward-compatible persisted values. Do not force line count to 1 when `focusLineMode` is true. Check presenter-profile defaults do not silently overwrite a user's explicit later selection except when the user deliberately selects a profile. |
| `lib/ui/widgets/settings_filter_sheet.dart` — fixed-highlight settings section | Owns the current toggle, anchor controls, 1/2/3 chips, timing-profile selector, speed control and conditional Voice Matching controls. | Keep the current UI intact. Wire any missing behavior to the existing `ReaderSettings.copyWith` fields. Do not replace chips with a static “one line at a time” label. Do not weaken the explanation of the network-recognition opt-in. |
| `lib/ui/widgets/scrolling_script_view.dart` — `_ensureFocusLines()`, `_createFocusBlocks()`, `_findActiveFocusBlock()`, `_revealFocusBlock()`, `_buildFocusBlock()` | Measures natural wrapped lines at the current width/text scale; groups lines according to `focusLineCount`; identifies the active block; anchors that block at the configured lane; styles the active word separately. | Keep the geometry and cache invalidation consistent with font size, system text scaling, width, line height, focus-word count, font weight, line count and anchor changes. Keep only the current word highlighted. Keep 1/2/3 line grouping functional. |
| `lib/ui/screens/simple_reading_screen.dart` — `_start()`, `_scheduleFocusWord()`, `_pause()`, `_jumpToWord()`, `_finishReadingNaturally()` | Owns camera-free reading, script editing/loading, timing-driven focus progression, normal continuous scroll, and a separate optional local voice recorder. | Simple Reading must remain speed/timing-driven and must not require speech recognition or camera. Do not let a Voice Matching preference belonging to another screen prevent Simple Reading progression. Preserve script drafts and recorder permission/lifecycle cleanup. |
| `lib/services/speech_timing_profile_service.dart` — `durationForWord()`, `patternFor()` | Supplies the timing-profile duration used by the focus-word timer and fallback pace. | Reuse the service; do not duplicate WPM/punctuation math in widgets. The candidate changed only a comment here; its executable timing logic is not a new implementation. |

### 4. Candidate changes reviewed — disposition

| Path | Candidate change | Finding / decision |
|---|---|---|
| `reader_settings.dart` | Changes YouTube/video-podcast profile line defaults from 2 to 1 and sanitizes all Focus Line settings to one line. | Reject. It overrides the existing 1/2/3 preference and changes profile behavior without user approval. |
| `settings_filter_sheet.dart` | Removes the 1/2/3 ChoiceChips and replaces them with a static one-line label; changes pace labels/visibility and shortens the network-recognition explanation. | Reject as a UI change. Preserve the current UI and controls. Keep network opt-in wording explicit about possible remote processing. |
| `scrolling_script_view.dart` | Replaces grouped 1–3-line focus blocks with one visual line per block; changes scroll animation to 150 ms for Voice Matching or 25% of the current word duration (bounded 60–160 ms) for speed mode; adjusts paragraph gap placement and text scaling. | Split disposition. Reject forced one-line grouping. The duration-aware transition is a candidate for a narrowly scoped behavior experiment, subject to tests and POCO frame-pacing validation. Review paragraph-gap and text-scaling changes independently; do not copy the entire widget. |
| `simple_reading_screen.dart` | Adds a frame-aligned `Ticker` for normal continuous scroll using elapsed frame time and px/s; gates start on `progressionMode == speedAutoScroll`; calls `advanceByAutoScroll()` for focus-word progression; removes explicit microphone permission request and background recorder stop; overwrites editor text during restore. | Mixed. Ticker is a possible smoothness improvement, not approved yet. Reject progression gate and `advanceByAutoScroll()` use in Simple Reading; reject removal of permission/lifecycle cleanup and draft-preservation behavior. |
| `speech_timing_profile_service.dart` | Removes a provenance comment only. | No executable behavior to port. |
| `reader_settings_test.dart` | Adds test expecting forced one-line sanitization. | Reject; it codifies the incompatible one-line override. |
| `settings_filter_sheet_test.dart` | Replaces line-chip interaction test with static one-line-label expectations. | Reject; preserve tests that verify the 1/2/3 controls update settings. |
| `scrolling_script_view_test.dart` | Identical blob to integration; no candidate test additions for the new animation timing. | No new coverage for the animation change. Existing integration tests already cover 1/2/3 line settings, scaling, anchor, reduced motion and active-word styling. |
| `speech_timing_profile_service_test.dart` | Identical blob to integration. | No new timing-service test coverage. |
| `.github/workflows/dart.yml` | Candidate workflow triggers push on selected feature branches but not `integration/merge-readiness-fixes`; PR trigger is only for main. | Keep current integration workflow, which is wired to the integration branch. Do not replace it with the candidate workflow. |

### 5. Confirmed Simple Reading regression in candidate

Current `ReaderSessionController.advanceByAutoScroll()` explicitly returns false unless `progressionMode == speedAutoScroll`. The candidate calls this method from `SimpleReadingScreen._scheduleFocusWord()`. Therefore, when the persisted/shared setting is `voiceMatching`, the candidate finishes Simple Reading instead of advancing to the next word. Current Simple Reading correctly uses `jumpToIndex(currentIndex + 1)` because this screen is always timing-driven and is separate from Voice Matching.

Additional candidate regressions:
- Removes `Permission.microphone.request()` from `_startVoiceRecording()`, so the explicit permission request and denied/permanently-denied handling disappear.
- Removes automatic stop of an active local voice recording when the app becomes inactive/paused/hidden.
- Replaces the guarded restore (`only restore session text when editor draft is empty`) with unconditional assignment, which can overwrite a draft already present in the editor.
- Removes the candidate's own guard only? No: the current integration is the source of truth; keep the existing draft-preservation and recorder safety behavior.

### 6. Safe implementation plan for the next developer

Do not start by replacing any of the five production files. Work in this order:

1. **Settings contract first:** add/keep tests proving `focusLineMode` does not change `focusLineCount`; verify all 1/2/3 choices persist after save/reload; verify focusWordCount remains independent. No visual/UI edits.
2. **Focus layout:** preserve current natural line measurement and `focusLineCount` grouping. Verify the active focus block is anchored to `focusAnchorPosition`, including font/system-scale/width/line-height changes. Ensure the active word alone receives the active color/style and line typography does not jump.
3. **Scroll transition:** prototype the candidate duration-aware transition in the smallest method possible. Keep `MediaQuery.disableAnimationsOf(context)`. Test no overlap/stale animation when cursor advances rapidly, script changes, anchor changes, pause/resume, or widget disposes. Confirm transition duration is shorter than the word interval and never delays word progression.
4. **Simple Reading timer:** preserve the current focus-mode word timer and `jumpToIndex` progression. For normal non-focus scrolling, only consider the candidate Ticker as an isolated optimization: use elapsed frame delta (px/s), stop/reset on pause/end/dispose/background, clamp at max extent, and avoid a progression-mode gate. Add fake-time/widget tests for 25/30/60 Hz, dropped frames, pause/resume, end-of-script and no duplicate ticker.
5. **Recorder safety:** keep explicit microphone permission request, permanently-denied recovery, recorder stop on background/inactive, idempotent stop and save-failure recovery. Keep editor draft preservation on restore.
6. **Device verification:** run on POCO M6 5G / 4 GB RAM. Verify fixed anchor visually while reading advances; 1/2/3 line choices; Hindi matras and mixed Hindi/English wrapping; font/system scaling; long paragraph transitions; pause/resume; background/foreground; normal scroll speed consistency and recorder permission lifecycle. Record exact Android/API/build SHA and result.

### 7. Required regression tests / acceptance

- Model: focusLineCount remains 1, 2, 3 after sanitization when Focus Line is enabled; focusWordCount 1–10 remains independent.
- Settings: 1/2/3 chips remain present and update the corresponding setting; timing-profile selection does not reset line count, focus word count, anchor or font settings.
- Scrolling: 1/2/3 line grouping changes the visible focus block; only current word changes active color; active block stays at selected lane; reduced-motion preference is respected; paragraph gaps and first/last word remain reachable.
- Timing: same token/profile yields deterministic duration; punctuation pauses preserved; duration-aware transition never outlasts the word slot.
- Simple Reading: advances in timing mode regardless of Voice Matching setting used elsewhere; no microphone needed to scroll; local recording requests permission; pause/background stops the recorder safely; unsaved editor draft survives restore; no ticker/timer continues after pause/dispose.
- CI: analyze, full Flutter test suite, Android ARM64 release APK, merged manifest permission audit. Candidate branch CI success is not a substitute for integration CI.
- Physical device: UI screenshot/video review is verification only; do not redesign UI based on the test unless user separately authorizes it.

### 8. Overall disposition

**Do not merge the candidate branch.** Keep its frame-aligned ticker and word-duration-aware animation only as isolated experiments for later implementation and tests. Reject the forced one-line model, Settings UI replacement, progression-mode gate, changed Simple Reading progression, permission/lifecycle removals and draft overwrite. The current integration implementation is the baseline. This audit changed documentation only; no production source, tests, workflow, settings, or UI were modified.


## POCO camera settings and partial camera UI branch — detailed integration audit (2026-12-06)

### 1. Branch state

- Integration baseline: 534612ceb6661de40025aaccd947de1c0d5ef78d.
- Candidate: feature/poco-camera-settings at 70398d6ddde893dfdb9788298b31ae41e35a52ed.
- Compare: 18 unique candidate commits ahead, 730 behind; five changed paths: PROJECT_MASTER.md, design/camera-ui/full-camera-ui-design.svg, lib/ui/screens/teleprompter_camera_screen.dart, new lib/ui/widgets/script_loader_toggle.dart, and new test/script_loader_toggle_test.dart.
- No PR was returned for this candidate branch. Current integration CI run 47652142851 was in progress after the preceding documentation commit; recheck exact HEAD before claiming success.
- Main remains unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.

### 2. Critical instruction: no camera UI redesign or source replacement

The candidate branch has a partial camera UI mockup and a small Script Loader widget. It is not a complete current camera implementation. Do not redesign the camera screen, replace the current camera screen, or alter existing UI layout/control order in this audit. The implementing developer must understand both UI sources, preserve current working controls, and implement only behavior compatible with current architecture when separately authorized.

The SVG is a design proposal, not a specification that every illustrated feature must be implemented. It depicts Photo/Video/Portrait/More modes, HDR, flash, ratio, grid, timer, filter tabs and thumbnails, color adjustment, advanced camera settings, recording controls, gallery/playback and landscape layout. Current integration does not establish support for every item. Do not add photo capture, portrait mode, HDR, snapshot, anti-banding, hardware encoder selection or any other control merely because it appears in the mockup. Every camera capability must be exposed only if the active device/API/recording path reports support.

### 3. Current integration camera screen — authoritative UI and behavior map

The current TeleprompterCameraScreen is 2,789 lines and owns a much newer camera/reader workflow than the candidate's 381-line screen.

| Current UI area | Source owner / callbacks | Existing behavior and compatibility notes |
|---|---|---|
| Camera preview/background | CameraBackgroundView, CameraRecorderService, filter preset and preview controller | Current CameraX preview and filter state; preserve capability checks and separate export behavior. |
| Script Loader (expand/collapse) | _isScriptLoaderExpanded, _pasteController, _pasteFromClipboard(), _pickTxtFile(), _loadScriptOnScreen() | Existing transparent chevron expands/collapses an inline script editor. Expanded content includes Paste, Open text file, Load on Screen, Save script, Format for speaking and Clear script. Keep all actions and guards. |
| Status and permission recovery | _sessionController.statusMessage, camera/microphone permission flags and _openPermissionSettings() | Shows status and contextual Grant/Open Settings actions after permission denial. Do not hide or bypass permission recovery. |
| Live camera controls | _zoomLevel, _applyZoomLevel(), _exposureOffset, _applyExposureOffset(), torch/focus callbacks | Zoom/exposure controls are conditional on actual camera capability ranges; focus/metering and torch are hardware-aware. |
| Script/focus display | ScrollingScriptView | Uses current ReaderSettings contract and fixed-highlight/1–3-line behavior. |
| Recording/listening/timing controls | SessionControlBar | Owns add file, timing start/pause, Voice Matching, record/stop, saved recordings, Quick controls and Settings actions. Do not duplicate a second control bar. |
| Recording lifecycle | _toggleRecord(), _startRecordingSession(), _stopAndFinalizeRecording(), _handleAppBackgrounded() | Serializes start/stop/finalization, normal video and Strict Live flows, background stop and recovery. |
| Settings sheet | SettingsFilterSheet, _openSettingsSheet() | CameraX quality target, supported frame rates, reported stabilization modes, output aspect/crop, duration limit, Dual Camera layout/PiP and current camera effects. Unsupported options are not promised. |
| Saved media | SavedRecordingsScreen | Existing video/audio library and playback/export/share lifecycle. |
| Advanced recording paths | LiveMatchedRecordingService, LiveCamera2RecordingService, DualCameraRecordingService, MatchedRecordingProcessorService | Strict Live Matched Clips and Dual Camera are distinct from Normal Video. Never remove them when updating the screen. |

Current script-loading restrictions:
- Do not replace script text while Voice Matching is listening, recording is active, recording is starting/finalizing, or timing scroll is running.
- _loadScriptOnScreen() pauses timing, loads text through ReaderSessionController.loadScriptFromText, synchronizes the editor with the saved script, closes the loader and removes keyboard focus.
- _pasteFromClipboard() rejects empty clipboard content and rejects edits while listening/recording/finalizing.
- Current ScriptLoaderService.supportedTextExtensions is an allowlist of plain-text formats (TXT, Markdown, HTML, CSV, JSON, XML, YAML, subtitles and source/text formats). PDF and DOCX are explicitly excluded until a local parser is added.
- The current camera screen includes Save, Format and Clear operations. The candidate widget does not expose these operations.

### 4. Candidate ScriptLoaderToggle — what is reusable and what is missing

New candidate file: lib/ui/widgets/script_loader_toggle.dart (160 lines). It provides a transparent compact chevron with expanded/collapsed rotation; the collapsed state removes the text editor and actions from layout; the expanded state uses AnimatedSize and exposes a multiline paste field, Gallery / Upload and Load on Screen. Widget tests verify initial collapsed state, open/close removal, paste callback and file-picker callback.

However, this widget is not present in current integration, and it is not a drop-in replacement for the current loader:
- It owns a separate TextEditingController and does not initialize it from the current persisted script/editor draft.
- Its onLoadText callback has no return/error result, and the candidate screen directly calls loadScriptFromText without current guards for listening, timing, recording, starting or finalization.
- It does not pause timing scroll, synchronize the screen's paste controller after load, close the expanded loader after success, or explicitly unfocus the keyboard.
- It exposes only Gallery / Upload and Load; it omits Paste from Clipboard, Save, Format for speaking and Clear.
- Candidate picker is TXT-only (allowedExtensions: ['txt']); current service supports a broader plain-text allowlist.
- Its four tests test isolated widget callbacks only. They do not test integration lifecycle, script replacement guards, recording safety, persistence, keyboard behavior, or file-type policy.

Disposition: keep the current inline loader and all its behavior. The candidate's collapsed chevron/AnimatedSize is a partial design reference only; do not copy or mount this widget in current integration without an approved UI task and an adapter to the current controller methods. If a future developer is authorized to refactor it, all current actions and guards must be preserved and widget/screen integration tests added. This audit does not authorize that refactor.

### 5. Candidate camera screen is an obsolete snapshot

Candidate teleprompter_camera_screen.dart is 381 lines compared with current integration's 2,789-line screen. It only has the older CameraX + basic speech + normal video path. It does not carry the current screen's foreground/permission state coordinator and post-Settings permission recheck; serialized camera lifecycle and start/stop/finalization guards; Strict Live native AudioRecord + Camera2 + segmented word-timing pipeline; Dual Camera capability inspection, preview and recording; camera-switch segment recovery and retained source segments; hardware-bounded zoom/exposure/focus/torch behavior; timing scroll pause/resume and foreground restoration; current Script Loader guards and full actions; recording duration policy, file-store and export/recovery integration.

Do not copy the candidate screen over current integration. The candidate screen's visible recording timer and ScriptLoaderToggle do not compensate for the omitted lifecycle and recording architecture. Current integration already has recording-duration timing and a current timer/control flow; compare exact current UI before assuming a candidate UI element is missing.

### 6. SVG mockup — design review for the developer, not an implementation checklist

File: design/camera-ui/full-camera-ui-design.svg (1600×1200, seven illustrated panels). It provides a visual direction and rough screen inventory: main camera preview with top quick controls and capture-mode strip; quick settings for flash/ratio/grid/timer; color filter selection and intensity; advanced camera settings; recording state and controls; gallery/playback; landscape responsive layout.

Compatibility review:
- Current camera screen is a teleprompter-first video workflow, not a generic photo camera. The script and active reading lane must remain readable and must not be covered by drawers/sheets or camera controls.
- Existing filter presets are none/vivid/warm/cool/mono; the saved video path uses a separate post-recording export. Do not claim a filter is baked into output unless export succeeds; preserve the original on export failure.
- Current camera settings already include capability-aware video quality targets, FPS, stabilization, aspect ratio/crop, duration, dual-camera composition/PiP and effect selection. Preserve those controls and explanatory capability warnings.
- Flash/torch, zoom, exposure and focus are device-dependent. The UI must use current service reported ranges/support and must not hardcode POCO-specific values as universal.
- Photo capture, portrait/beauty, HDR, snapshot, timer and anti-banding are not established by current camera implementation in this audit. Treat them as unsupported/not in scope until a separate capability and architecture audit proves otherwise.
- Landscape layout must preserve safe areas, script legibility, camera preview and reachable controls. The SVG alone does not establish responsive breakpoints or test coverage.

### 7. Safe implementation guidance

1. Map each existing UI element in TeleprompterCameraScreen.build() to its callback and state owner. Keep the current screen as source of truth.
2. Map candidate SVG panels to current controls. Mark each as existing, partial, unsupported, or future-only; do not add duplicate controls.
3. If only Script Loader behavior is under discussion, compare the existing inline loader to ScriptLoaderToggle. Keep clipboard, save, format, clear, supported text extensions, active-session guards and timing pause/resume. Do not alter UI in this task.
4. For camera settings, keep current SettingsFilterSheet and capability inputs. Only show frame-rate/stabilization/zoom/exposure/torch values reported by the active camera. Quality is a target, not a guarantee of encoded dimensions.
5. Keep Normal Video, Strict Live Matched Clips and Dual Camera paths separate. Do not route all recording through the old CameraX-only candidate screen.
6. Add tests at both widget and screen/controller level for permission denial/recovery, loader guards, script replacement during active sessions, camera lifecycle, recording timer, export failure retaining original, and unsupported hardware.
7. Run Flutter analyze, full tests, Android ARM64 build and merged-manifest audit; then inspect portrait/landscape on POCO M6 5G. Source review and SVG review are not device verification.

### 8. Branch disposition

- Keep candidate SVG as design reference only; it is not an approved mandate to add all pictured camera modes.
- Keep candidate ScriptLoaderToggle as a partial UI reference; do not import it into current integration now.
- Do not merge or cherry-pick candidate camera screen.
- Candidate branch retained; no source, test, workflow or UI changes made during this audit.
- Current integration remains the implementation baseline; main is unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.


## Professional Tabler Icons branch — detailed UI-safe audit (2026-12-06)

### 1. Branch / PR status

- Integration baseline: 58575a213561d5a721588d6ad5dc390959daa6cc.
- Candidate feat/professional-tabler-icons: efa209d9603a6b86136dd99269ede9e6c76805da.
- Compare: 28 unique candidate commits ahead / 733 behind; 9 changed paths.
- PR #6 is open and draft, from feat/professional-tabler-icons to integration/merge-readiness-fixes. Do not merge or close it as part of this audit. The candidate branch is substantially behind the current integration and its PR head is the older snapshot listed above.
- No push CI run was returned for the candidate head. Do not claim this candidate passed CI.
- Main remains unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.

### 2. User constraint: no visual/UI changes

This branch is primarily a visual icon and control-bar redesign. The user has not authorized a UI redesign. Do not replace Material glyphs, labels, control layout, action order, spacing, colors or screen structure in this task. The developer should understand the icon component and accessibility intent, but preserve the existing UI until an explicit UI task is approved.

### 3. Candidate icon system — reusable engineering idea, not a UI mandate

New file lib/ui/widgets/app_icon.dart defines:
- AppIcon: shared glyph wrapper, default 22 logical-pixel size, color inherited from IconTheme/ColorScheme.
- AppIconButton: tooltip label, 22px glyph and minimum 48×48 logical-pixel hit target.
- AppIcons: centralized Tabler aliases for navigation, mic, record/stop/pause/play, video, settings, share/delete, camera, edit/import, book, info/error, text size, visibility, language, filters and status.
- Candidate adds tabler_icons_plus ^3.53.0 to pubspec.yaml.

The consistent hit target and semantic tooltip are useful accessibility principles. However, adopting Tabler glyphs changes the visible UI, and the candidate wrappers currently require IconData from the added package. Do not add the dependency or replace existing icons without approval. If later approved, add a focused icon component test for inherited theme color, explicit color override, tooltip/semantics, 48×48 hit target, and icon rendering in release builds; do not import old screens with it.

### 4. Path-by-path disposition

| Candidate path | Current integration | Finding / decision |
|---|---|---|
| lib/main.dart | Current app starts through AppStartupGate(child: SplashScreen()) and registers appRouteObserver. Candidate directly opens TeleprompterCameraScreen and adds a custom purple icon theme. | Reject full replacement. It bypasses startup/consent/splash and route observation. No theme/UI change. |
| lib/ui/widgets/app_icon.dart | File does not exist in current integration. | Keep as a design/reference artifact only for now. Shared 22px glyph, theme color and 48px action target can inform a future approved accessibility task. |
| lib/ui/screens/teleprompter_camera_screen.dart | Current 2,789 lines; candidate 426 lines. | Reject. Candidate is a legacy screen and lacks current Strict Live, Dual Camera, current permissions, camera lifecycle queue, finalization/recovery, script-loader guards, timing, and hardware-aware controls. |
| lib/ui/screens/saved_recordings_screen.dart | Current 564 lines; candidate 388 lines. Current owns video recordings plus clean audio and Simple Reading voice recordings, separate audio/video players, lifecycle listeners and share/export paths. Candidate only has the older single recordings list and video playback. | Reject. It would remove audio-library visibility and current player/lifecycle behavior. |
| lib/ui/widgets/camera_background_view.dart | Current 137 lines; candidate 108 lines. Current preview is integrated with current camera capability/focus/filter pipeline. | Do not replace. Review only individual icon glyph references if a UI change is later authorized. |
| lib/ui/widgets/scrolling_script_view.dart | Current 645 lines; candidate 140 lines. Current has fixed-focus blocks, 1/2/3 line grouping, word-level active styling, text-scale/layout cache and anchor re-positioning. | Reject. Candidate widget would discard current reading behavior. |
| lib/ui/widgets/session_control_bar.dart | Current 132 lines; candidate 114 lines. Current exposes file add, timing start/pause, Voice Matching, pause/resume, record/stop, recordings, Quick and Settings. Candidate replaces this with a five-action row (Import, Voice, Record, Videos, Settings). | Reject control-bar replacement; it removes timing and pause/quick actions and changes layout. |
| lib/ui/widgets/settings_filter_sheet.dart | Current 723 lines; candidate 160 lines. Current includes reader, focus/timing, speech policy and capability-aware camera settings. | Reject. Candidate settings screen is an older subset and removes current controls and explanations. |
| pubspec.yaml | Current includes ML Kit language detection, Ads/consent, local recording, shared-preferences test interface and logo asset. Candidate adds Tabler but omits several current dependencies and asset declarations. | Do not replace. If Tabler is approved later, add the package as a minimal dependency-only change on top of current pubspec and run pub get/analyze/tests/ARM64 build. |

### 5. Existing UI contract to communicate to the icon/UI developer

- Camera screen: preserve current teleprompter preview, expandable script editor, status/permission recovery, conditional zoom/exposure/focus/torch, ScrollingScriptView, and SessionControlBar actions.
- SessionControlBar current actions are not interchangeable with the candidate's five icons. Timing control is separate from Voice Matching; pause is shown only when the current recording mode supports it; Quick controls are conditional. Keep all callbacks and visibility rules.
- Saved Recordings is not video-only. Preserve video, clean audio export and Simple Reading voice recordings, their distinct playback screens, lifecycle handling, sharing and deletion behavior.
- SettingsFilterSheet is not a simple camera settings page. It combines reader presentation, fixed highlight, timing, speech/network policy and camera capability settings. Do not replace the full settings screen with the candidate's 160-line subset.
- Use semantic tooltips for icon-only controls and at least 48×48 logical-pixel tap targets if the user later approves icon-only controls. A glyph must not be the only discoverable label for assistive technology.
- Do not change Hindi/English visible labels or action meaning as a side effect of icon replacement.

### 6. Safe future adoption sequence (only after UI approval)

1. Create a mapping from each existing current Material Icon to a semantically equivalent Tabler glyph; do not change action, label, order or state color.
2. Introduce AppIcon/AppIconButton as a small isolated widget while keeping current screen and control layouts intact.
3. Add Tabler dependency to the current pubspec without dropping ML Kit, Ads/consent, record, logo asset or test dependencies.
4. Migrate one small widget at a time (for example, a static non-critical action), preserving callbacks and adding semantics/hit-target tests.
5. Verify contrast and icon meaning in light/dark themes if both are supported; verify Hindi labels remain visible and touch targets do not overlap on narrow screens.
6. Only after the icon layer is stable, consider other visual work as a separate user-approved task. Never copy candidate screen files wholesale.

### 7. Branch disposition

- Candidate icon component: useful reference, not imported.
- Candidate main, camera screen, saved recordings, scrolling widget, session bar, settings sheet and pubspec: do not port/replace.
- PR #6 remains draft/open; no merge or retarget action taken.
- No source, test, dependency or UI changes made during this audit. Main remains unchanged.


## Complete app icons / launcher branch — current integration comparison (2026-12-06)

### Branch and PR state

- Integration baseline: 3bb9038ffd474a2f51b754310303f67031fcdfce.
- Candidate feat/complete-app-icons-launcher: 9dba364ad1b51d25223e30e971f8d50ba624b03e.
- Compare: 2 unique commits ahead / 724 behind. Changed paths are only .github/workflows/dart.yml and lib/ui/widgets/settings_filter_sheet.dart.
- PR #3 is open (not draft), targeting integration/merge-readiness-fixes. Leave it open; no merge/close action was taken.
- Candidate CI run 46335879965 passed for the candidate snapshot. It does not validate the current integration branch.
- Main remains unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.

### What is already present in integration

The PR description claims adaptive launcher icon generation, legacy launcher fallback, app label, camera switch, script save/share/clear, recordings actions and current voice/network behavior. Current integration bootstrap already generates adaptive launcher resources and legacy fallback from the app logo, normalizes the app label to Voice Reader, removes stale launcher PNGs and updates the manifest icon references. Therefore these launcher-artwork claims are not unique changes in the candidate's current 2-commit diff. Do not duplicate the bootstrap changes.

### Actual unique diff and disposition

1. .github/workflows/dart.yml: candidate adds feat/complete-app-icons-launcher to push triggers but does not include integration/merge-readiness-fixes. Current integration workflow already runs for the integration branch and includes its build/manifest checks. Keep current workflow; do not port the branch-specific trigger.
2. lib/ui/widgets/settings_filter_sheet.dart: candidate is a 160-line older settings subset; current integration is 723 lines. Candidate contains font/fade/line spacing, look-ahead, locale/network and basic filter controls, but omits current Presenter Profile, progression mode, fixed focus anchor and 1/2/3 line controls, analyzed timing profile, detailed camera capture capability settings, aspect/crop, duration, Dual Camera/PiP, Normal vs Strict Matched Clips, pre/post-roll and current explanatory safety text. Reject replacement.

### Developer guidance

- Do not assume PR title/body means the branch still contains unique launcher work. Use the actual current compare: only workflow and SettingsFilterSheet remain unique.
- Preserve current launcher icon generation in tool/bootstrap_android.sh and current manifest app label/icon references.
- Preserve current SettingsFilterSheet as source of truth. Do not bring back manual locale controls or drop current fixed-highlight, camera capability and Strict Live settings.
- If the user later authorizes icon work, treat glyph replacement as a separate visual change and preserve current callbacks, labels, action order, startup gate and screen behavior.
- No source, workflow, settings or UI changes were made during this audit. Candidate PR #3 remains open; no merge. Main unchanged.


## Logo particle-animation performance branch — current integration disposition (2026-12-06)

### 1. Branch / PR / CI state

- Integration advanced during this audit to 48d528025c3177699afc603718cfbc61f7a0f807. That commit changes workflow concurrency to cancel-in-progress false so active verification runs survive later documentation commits; preserve this concurrent change.
- Candidate fix/logo-particle-animation-performance: ce338812b35ef5132eb770cd40c7150849aea9ba. Current compare: 6 unique commits ahead / 235 behind; changed paths are workflow, PROJECT_MASTER.md and script_reader_logo.dart.
- PR #7 is open/draft with head ce338812 and base integration/merge-readiness-fixes. Its body still describes an isolated base at test-base/particle-5b4eab9, but the live PR base now points to integration (base SHA f514d400...). Do not treat the stale PR body as current base metadata and do not merge automatically.
- Candidate push CI run 47307739489 completed successfully for exact candidate head ce338812. Integration run 47653098554 was pending for the concurrent workflow commit at the time of audit; recheck exact latest integration SHA.
- Main remains unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.

### 2. Particle optimization is already present in integration

Current and candidate script_reader_logo.dart both use the same core performance design:
- 36 deterministic particles rather than the original 54-particle implementation;
- one static unit-star Path shared by all particles, drawn with Canvas translate/scale;
- static/reused Paint instances stored with each particle;
- no per-particle blur ImageFilter; a lightweight translucent circle is used as halo;
- deterministic random seed and evenly distributed target angles;
- particle burst/gather and final logo reveal remain in the same Hero flight;
- CustomPainter.shouldRepaint compares progress.

Current source blob 69d4ffd2de092625bb2cc4f28a8ef372de1dee7b already contains these optimizations. The only source-level differences from candidate are explicit .toDouble() conversions after clamp() before Curve.transform/alpha calculations. Those conversions are present in current integration and should be preserved for clear double-typed curve inputs. Candidate has no new particle-count, Path/Paint reuse or blur-removal improvement left to port.

### 3. Workflow disposition

Candidate workflow swaps the integration push trigger out and replaces it with fix/logo-particle-animation-performance, and retains cancel-in-progress true. Current integration workflow includes integration/merge-readiness-fixes and the latest 48d528 change sets cancel-in-progress false. Do not port candidate workflow; it would stop CI on the active integration branch and could cancel an in-flight verification run.

### 4. Developer verification requirements

- Keep particle geometry and Paint objects allocated once, outside paint(); never recreate a Path or Paint per particle per frame.
- Keep particle count bounded and deterministic; do not increase count or add blur filters without profiling on POCO M6 5G / 4GB RAM.
- Verify no allocations are introduced in the per-particle loop beyond unavoidable frame geometry; preserve the early return for empty size/completed progress.
- Measure frame pacing during splash and Hero flight on physical POCO device; record average and worst frame time/jank, not just subjective smoothness.
- Test splash route transition and reduced-motion/accessibility expectations; ensure Hero flight ends and Home logo renders with no duplicate layers or missing asset.
- Candidate CI success is automated build/test evidence only; it is not physical GPU performance evidence.

### 5. Disposition

- No source optimization needs to be cherry-picked; current integration already contains the 36-particle/Path/Paint/no-blur implementation.
- Keep current .toDouble() conversions and current integration workflow/concurrency policy.
- PR #7 remains open/draft; no merge/close action. Candidate branch retained.
- This audit changed documentation only; no logo source, splash UI, workflow or tests were modified. Main remains unchanged.


## POCO HyperOS 2 speech-controls branch — legacy bootstrap risk audit (2026-12-06)

### Branch and PR state

- Integration baseline: 65fae4dbd1c6c30b31c24c7cf266708d87bb6368.
- Candidate fix/poco-hyperos2-speech-controls: 7aa161ba0e70860c78a8be5b4dac6bcb51b31682.
- Compare: 3 unique commits ahead / 733 behind; only settings_filter_sheet.dart and tool/bootstrap_android.sh differ.
- PR #2 is closed and unmerged; it was explicitly superseded by PR #3. Its PR head was the older 3b46d681... snapshot, not the current branch head 7aa161b. Do not reopen/merge PR #2 automatically.
- No push CI run was returned for current candidate head 7aa161b. Main remains 773cd175b8aa70dd055c72556808c5de3c894eb7.

### 1. SettingsFilterSheet — reject the old subset

Current integration settings_filter_sheet.dart is 723 lines and includes Presenter Profile, font weight/size/line height, progression mode, auto-scroll default, fixed-highlight toggle, auto/manual anchor, 1/2/3 line chips, analyzed timing profile, speed controls, Voice Matching look-ahead and explicit network opt-in, camera/video capability controls, Dual Camera/PiP, camera effects, Normal vs Strict Matched Clips and pre/post-roll settings.

Candidate is 107 lines. It retains only basic font size, read fade, line spacing, look-ahead, language/network-related legacy fields and filter presets. It removes current presenter profile, fixed focus anchor/line grouping/timing model, progression mode, camera quality/FPS/stabilization/aspect/crop/duration controls, dual camera settings, strict recording controls and the current explanatory text. It is not a compatible settings implementation. Keep current SettingsFilterSheet and do not cherry-pick or replace it.

### 2. bootstrap_android.sh — critical destructive regression

Current bootstrap is 936 lines and generates the current Android project, manifest policy, startup/consent integration, launcher art, Media3 filter export, speech-capability bridge, Strict Live matched recording and Camera2/Dual Camera native sources. Candidate bootstrap is only 116 lines and is an older generation. Its diff removes or omits:
- manifest removal of broad READ/WRITE_EXTERNAL_STORAGE permissions contributed by transitive plugins;
- removal of the automatic Google Mobile Ads startup ContentProvider required so UMP consent can gate SDK initialization;
- android:allowBackup=false and optional camera/microphone hardware declarations;
- the selected transparent Script Reader WebP launcher artwork and its adaptive/legacy resource handling, replacing it with a generic vector icon;
- cleanup of generated density launcher PNGs and roundIcon/manifest normalization;
- Media3 Transformer/Effect generation and CameraEffectFactory wiring used by saved-video filter/aspect export;
- copying the current native MatchedRecordingProcessor, CameraEffectFactory, LiveMatchedAudioEngine, LiveCamera2SegmentEngine, ConcurrentCameraCapabilityProbe and ConcurrentDualCameraRecordingEngine sources;
- the current MainActivity native MethodChannel registrations and generated integration glue, including speech capability and other current native handlers.

Candidate also removes the current manifest meta-data and bootstrap work required for the configured ads/consent flow; it must not be used as a replacement. This is not a small HyperOS compatibility patch. Replacing current bootstrap with it would remove current platform functionality and weaken privacy/permission policy.

### 3. Launcher design mismatch

Candidate creates a generic vector glyph (document/microphone) rather than using the selected script_reader_logo.webp artwork. Current integration bootstrap already installs the selected transparent logo into adaptive and legacy launcher resources, sets Voice Reader label, cleans stale generated PNGs and sets icon/roundIcon references. Keep current branded asset pipeline; do not switch artwork without explicit approval.

### 4. POCO speech compatibility already lives in the newer integration layer

Use the current SpeechRecognitionCapabilityService and generated Android SpeechRecognitionCapabilityHandler as the capability source. Current integration has API-level policy, installed-locale checks, local-only fail-closed behavior, low-RAM advisory vs actual memory pressure, and the native recognition-support bridge. Do not copy older bootstrap code that predates those handlers. The POCO M6 5G physical device/provider test remains pending; no branch can prove the handset's installed language packs or actual local routing without device evidence.

### 5. Developer disposition

1. Do not merge PR #2; it is closed/unmerged and superseded by PR #3.
2. Do not port candidate SettingsFilterSheet or bootstrap_android.sh.
3. Preserve current privacy and platform invariants: no broad shared-storage permissions, allowBackup=false, camera/mic hardware optional, consent-gated ads initialization, current launcher asset, Media3 filter export and all current native bridge/source registrations.
4. If a POCO-specific issue is reproduced, patch the smallest current owner (SpeechRecognitionCapabilityService, SpeechRecognitionCapabilityHandler.kt, or current SettingsFilterSheet only when the issue is truly a UI setting) and add a device/API/provider-specific regression record. Never replace the bootstrap wholesale.
5. Run bootstrap from a clean checkout, inspect generated MainActivity/manifest/Gradle, run Flutter analyze/tests and ARM64 APK build, then test POCO M6 5G on device.

### 6. Final disposition

Candidate branch retained for historical reference. Current integration settings and bootstrap are authoritative. No source, UI, manifest, dependency or workflow changes were made during this audit. Main remains unchanged at 773cd175b8aa70dd055c72556808c5de3c894eb7.


## Refreshed branch inventory — 2026-12-06 at integration 5d3abbe

All comparisons below use integration/merge-readiness-fixes at 5d3abbe0f824ade933dd336a9182fd94b136dfd7 as base. These are branch-graph counts, not approval to merge.

| Branch | Unique commits ahead | Behind integration | Changed paths in compare | Audit disposition |
|---|---:|---:|---:|---|
| feat/complete-app-icons-launcher | 2 | 731 | 2 | Audited; only stale SettingsFilterSheet/workflow remain unique. PR #3 open; no merge. |
| feat/professional-tabler-icons | 28 | 742 | 9 | Audited; AppIcon is reference only; old screen/settings files rejected. PR #6 draft/open. |
| feature/poco-camera-settings | 18 | 742 | 5 | Audited; SVG and ScriptLoaderToggle are partial references; old camera screen rejected. |
| fix/fixed-highlight-scroll-ux | 14 | 137 | 10 | Audited; forced one-line behavior/UI replacement rejected; ticker/animation ideas only isolated experiments. |
| fix/logo-particle-animation-performance | 6 | 239 | 3 | Audited; 36-particle Path/Paint/no-blur optimization already present. PR #7 draft/open. |
| fix/poco-hyperos2-speech-controls | 3 | 735 | 2 | Audited; obsolete SettingsFilterSheet/bootstrap replacement rejected; PR #2 closed/unmerged. |
| feature/universal-speech-recognition-compat | 16 | 185 | 10 | Audited; current integration speech/capability layer supersedes candidate source; no source port. |
| fix/flutter-analyzer-camera-speech | 96 | 743 | 23 | Audited; legacy snapshot superseded; no wholesale merge. PR #1 historical merge was an older head only. |
| feature/matched-audio-video-recording | 0 | 543 | 0 | No unique work relative to integration. |
| feature/unified-reading-recording-modes | 0 | 120 | 0 | No unique work relative to integration. |
| fix/flutter-ci-analysis | 0 | 743 | 0 | No unique work relative to integration. |
| fix/phase-1-voice-speech | 0 | 562 | 0 | No unique work relative to integration. |
| fix/phase-2-script-rendering | 0 | 556 | 0 | No unique work relative to integration. |
| feat/universal-reading-modes | 0 | 598 | 0 | No unique work relative to integration; superseded. |
| docs/audit-report-2026-11-30 | 0 | 727 | 0 | No unique work relative to integration. |
| docs/icon-audit | 0 | 737 | 0 | No unique work relative to integration. |
| test-base/particle-5b4eab9 | 0 | 239 | 0 | No unique work relative to integration; retained as original particle baseline. |

Integration HEAD at inventory refresh: 5d3abbe0f824ade933dd336a9182fd94b136dfd7. Main remains 773cd175b8aa70dd055c72556808c5de3c894eb7. Exact-head CI run 47653495591 was pending; no green result is claimed. This inventory refresh changed documentation only.


## 2026-12-06 — Branch inventory and legacy-source revalidation at integration HEAD 3419ad5

This section supersedes the earlier branch-inventory counts for current branch position. All 19 repository branches were enumerated from GitHub and compared with `integration/merge-readiness-fixes` at `3419ad53748690b2f6fab5478b752de899e08b78`.

| Branch | Unique commits ahead | Behind integration | Changed paths | Current disposition |
|---|---:|---:|---:|---|
| `docs/audit-report-2026-11-30` | 0 | 730 | 0 | Historical documentation only; no unique code to port. |
| `docs/icon-audit` | 0 | 740 | 0 | Historical documentation only; no unique code to port. |
| `feat/complete-app-icons-launcher` | 2 | 734 | 2 | Audited; launcher is already generated by integration. Do not port stale settings/workflow. PR #3 remains open. |
| `feat/professional-tabler-icons` | 28 | 745 | 9 | Audited; icon/accessibility patterns are reference only because glyph replacement changes UI. Do not replace current screens/settings. PR #6 remains draft/open. |
| `feat/universal-reading-modes` | 0 | 601 | 0 | No unique commits relative to integration. Retain as history. |
| `feature/matched-audio-video-recording` | 0 | 546 | 0 | No unique commits relative to integration. Retain as history. |
| `feature/poco-camera-settings` | 18 | 745 | 5 | Audited; SVG and ScriptLoaderToggle are partial references, not drop-in code. Do not replace current camera screen. |
| `feature/unified-reading-recording-modes` | 0 | 123 | 0 | No unique commits relative to integration. Retain as history. |
| `feature/universal-speech-recognition-compat` | 16 | 188 | 10 | Audited; current integration speech/capability layer supersedes candidate source. No duplicate source port. |
| `fix/fixed-highlight-scroll-ux` | 14 | 140 | 10 | Audited; forced one-line behavior and timer-mode coupling violate the current reading contract. Do not wholesale port. |
| `fix/flutter-analyzer-camera-speech` | 96 | 746 | 23 | Legacy snapshot; fresh method/file-level revalidation below confirms it is superseded. Do not merge wholesale. |
| `fix/flutter-ci-analysis` | 0 | 746 | 0 | No unique commits relative to integration. Retain as history. |
| `fix/logo-particle-animation-performance` | 6 | 242 | 3 | Audited; performance optimization is already present in integration. POCO frame pacing remains device-pending. PR #7 remains draft/open. |
| `fix/phase-1-voice-speech` | 0 | 565 | 0 | No unique commits relative to integration. Retain as history. |
| `fix/phase-2-script-rendering` | 0 | 559 | 0 | No unique commits relative to integration. Retain as history. |
| `fix/poco-hyperos2-speech-controls` | 3 | 738 | 2 | Audited; its older settings/bootstrap must not replace current integration files. PR #2 is closed/unmerged. |
| `integration/merge-readiness-fixes` | 0 | 0 | 0 | Current integration branch; no change made during this audit. |
| `main` | 0 | 725 | 0 | Protected; unchanged and not a merge target without explicit approval. |
| `test-base/particle-5b4eab9` | 0 | 242 | 0 | Original particle baseline; retain as history. |

### Legacy branch fresh source check

- Candidate head remains `7f3b0192de0454d90d05b366bad3987bbc4dc5e1`; current integration HEAD is `3419ad53748690b2f6fab5478b752de899e08b78`. Compare reports 96 unique commits ahead, 746 behind and 23 changed paths.
- Freshly fetched file blobs confirm the candidate is not a safe source donor: `camera_recorder_service.dart` is 2,722 bytes on the candidate versus 24,357 bytes in integration; `speech_controller_service.dart` 1,687 versus 31,000; `reader_session_controller.dart` 5,305 versus 16,371; `saved_recordings_screen.dart` 10,230 versus 20,201; `recording_library_service.dart` 1,769 versus 5,161; `local_app_storage.dart` 2,134 versus 11,279; and `tool/bootstrap_android.sh` 4,659 versus 43,802. Size is corroborating evidence only; the method/contract review in Section **Legacy Flutter analyzer / camera / speech branch audit** remains the basis for disposition.
- Current recording paths use the canonical `RecordingFileStore` and validated private paths; the legacy library service is a smaller list/delete implementation. Current speech and reader services have injectable/session-aware recognition and preview-versus-confirmed cursor contracts; legacy versions do not contain those current safeguards.
- The legacy candidate also carries an earlier manifest, dependency set and workflow. It must not replace integration's `allowBackup=false`, optional camera/microphone declarations, local-language identification dependency, current recording dependencies, integration push trigger or `cancel-in-progress: false`.
- No legacy-only feature was found that justified copying a whole file or cherry-picking a commit during this revalidation. Keep all candidate branches intact; do not delete or merge them.

### CI and pull-request status at revalidation

- Exact integration-head workflow run: `47653701156` on `3419ad53748690b2f6fab5478b752de899e08b78`.
- Flutter Analyze and the full unit-test step completed successfully. ARM64 release APK build was still `in_progress`; merged-APK permission audit and APK artifact upload were pending. No APK/device pass is claimed.
- PRs #3, #6 and #7 remain open (PR #6 and #7 are drafts). PR #2 is closed/unmerged. No PR was merged during this revalidation.
- No source, test, manifest, dependency, UI or workflow file was changed. This entry is documentation-only. Main remains `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Speech recognition S-01..S-07 revalidation at integration HEAD c76e82f

This status review supersedes the earlier open/confirmed labels for S-01 through S-07 in Section 4. It uses the source and test blobs fetched from `integration/merge-readiness-fixes` at `c76e82f57060a563d6eb9659cc31d78e75e3b567`. It does not imply physical-device verification.

| Finding | Revalidated status | Current evidence | Remaining work |
|---|---|---|---|
| S-01 — injectable recognizer boundary | **RESOLVED — source + unit tests** | `SpeechRecognizerAdapter`, `SpeechToTextRecognizerAdapter`, and injectable `SpeechRecognitionSessionCoordinator` exist. `FakeSpeechRecognizerAdapter` tests initialization/listening, offline vs explicit network mode, startup failures, duplicate starts, pending-start cancellation and stale callbacks. | Keep adapter seam; add cases only when a concrete uncovered lifecycle regression appears. |
| S-02 — process-wide owner/status callback ownership | **RESOLVED — source + unit tests** | Coordinator keeps one active owner ID, owner status callback and generation; `_claimOwner`, `_owns` and serialized stop/start protect handoff. Test explicitly covers new screen taking ownership and stale results not reaching the old screen. | Physical route handoff on POCO remains part of S-04 verification. |
| S-03 — duplicated retry decisions | **RESOLVED — shared recovery policy** | Both `VoiceReadingScreen` and `TeleprompterCameraScreen` instantiate `SpeechSessionRecoveryTracker` and use its `recordResult`, `handleStatus`, `pauseMessage` and `retryDelay`. Unit tests cover empty-window caps, provider-failure caps, deduplication and final-result reset. | Screen-local restart locks/timers remain separate lifecycle wrappers; keep policy decisions in the shared tracker. Add a parity test if either wrapper's behavior changes. |
| S-04 — overlapping route/lifecycle operations | **MITIGATED — route/device proof pending** | Shared owner coordinator serializes handoff. Voice Reading stops recognition on inactive/paused/hidden and on dispose. Camera serializes lifecycle actions, stops recognition on background and finalizes active recording; dispose also stops speech/camera services. | No navigation-level test proves Camera → Voice Reading → Camera under delayed callbacks, and no POCO run has validated route/background transitions. Test route handoff, app pause/resume, permission dialog and dispose during pending capability/start. |
| S-05 — transcript-to-cursor and Strict Live invariants | **PARTIALLY RESOLVED — core unit coverage present** | Reader controller tests cover interim preview, corrected interim hypotheses, final confirmation, duplicate/empty finals, final partial-word rejection and speed-mode isolation. Strict Live tests cover timestamp monotonicity, repeated/out-of-order/negative timestamps, complete-line alignment, invalid words, media bounds and pending caps. | Missing one composition-level test that drives the fake recognizer callback through the real session/controller callback wiring and proves the confirmed cursor/log outcome. Preserve separate Normal Voice Reading and Strict Live paths. |
| S-06 — mixed/short script language policy | **PARTIALLY RESOLVED — core edge cases tested** | Current service samples at most 2,400 code points in beginning/middle/end windows, requires at least four letters and defaults to confidence threshold 0.65. Tests cover Romanized Hindi, another language, undetermined, ambiguous mixed-language fail-closed, empty/numeric/short text, long-script sampling and stale request suppression. | Add explicit punctuation-only, URL-heavy, quoted foreign-word and different-language-position test cases. One locale is selected for the whole script; per-paragraph switching is not implemented. Do not guess a locale or restore an unwired manual selector. |
| S-07 — native capability bridge/device proof | **IMPLEMENTED — DEVICE PENDING** | Kotlin bridge checks on-device recognizer availability, API 33+ offline language support, memory pressure, segmented API and API 34 word timing. Bootstrap copies the handler and inserts registration into generated MainActivity only when missing. Dart tests parse capability responses conservatively and cover API/locale/memory policy. | No Android instrumentation/device result is stored. Verify actual method-channel registration and Hindi/English installed, pending/downloadable and unsupported responses on POCO M6 5G (Android/API version/provider must be recorded). Confirm no network fallback. |

### Concrete next tasks — no UI changes

1. **SPEECH-E2E-2026-12-06-01:** add a composition-level test using the fake recognizer adapter and real reader controller callback wiring. Assert interim callbacks only preview, final callbacks alone advance confirmed cursor/logs, and stopped/replaced sessions cannot advance.
2. **LANG-DETECT-EDGE-2026-12-06-01:** add punctuation-only, URL-heavy and quoted foreign-word test cases; retain the current fail-closed behavior for ambiguous mixed-language scripts.
3. **POCO-SPEECH-DEVICE-2026-12-06-01:** execute the documented on-device API/provider matrix on POCO M6 5G and record actual OS/API, recognizer provider, locale state and result. This cannot be marked done from Dart unit tests or CI.
4. **ROUTE-HANDOFF-2026-12-06-01:** validate Camera → Voice Reading → Camera ownership transfer and background/foreground cleanup. A deterministic widget/navigation test is preferred before relying on device-only observations.

No runtime code or UI was modified during this revalidation. Keep the earlier S-01..S-07 findings as audit history; this status table is the current disposition.


## 2026-12-06 — Speech integration and language-sampling test follow-through

Revalidated after concurrent commits from the other integration developer. Current source branch at time of this entry: `integration/merge-readiness-fixes` HEAD `590f6b1eb5883cca57bacf72502ba7538f42f8a6`. No UI file was changed.

### S-05 — recognizer-to-cursor composition test now present

- Existing `test/speech_to_cursor_integration_test.dart` (blob `0686a06051fd8fc778f3ff49d4061e9c8fdfe0d2`) composes the fake `SpeechRecognizerAdapter`, real `SpeechControllerService`/session coordinator and real `ReaderSessionController` callback path.
- Coverage includes cumulative interim preview, corrected interim hypothesis retreat, final-only confirmation, duplicate final suppression, stopped-generation callback rejection after script replacement, and stale callback rejection after a new listen session starts.
- This closes the earlier S-05 composition-test gap at the test-source level. The exact-source CI run `47655027651` on `42700ac` has completed Flutter Analyze and Unit Tests successfully; its ARM64 build was still in progress at last poll. A later language-sampling test commit at `590f6b1` has its exact-head run `47655206533` pending.
- A parallel additional test file `speech_reader_integration_test.dart` was briefly added by this audit role but removed at commit `42700ac99dec5f1e9e400e0648e9bb96f531bae4` after reviewing the stronger existing `speech_to_cursor_integration_test.dart`; do not reintroduce duplicate test coverage.

### S-06 — URL and sample-window edge handling

- Other integration developer's implementation commit: `1b83847207ddd64c6a844e2139da36abed0f46b1`; `ScriptLanguageDetectionService.createIdentificationSample` now removes explicit HTTP/HTTPS, www and bare-domain URL strings before counting letters and extracting windows. Current service blob: `236743a1ca9b37195a245e4f62042f19c188b8c1`.
- Test additions at `502fadecc03a0631a5a949a3fcd041fda3d91d62` cover punctuation-only/URL-only input, URL exclusion from natural-language sample and fail-closed ambiguous quoted foreign phrase. Additional distinct beginning/middle/end script sections were added at `5e8d73421afe58bbfb5509b006ed97df5796e75c`.
- The first version of the sample-window assertion split on a literal backslash-n; commit `590f6b1eb5883cca57bacf72502ba7538f42f8a6` fixes it to split on the actual newline delimiter. The corrected test checks English, Hindi and French marker text in the three sample windows and their 800-rune lengths.
- These cases are present in source, but exact-head CI run `47655206533` is pending; do not label the new cases CI-verified until that run completes.

### S-07 — native bridge bootstrap guard

- Concurrent developer commit `ad251e7b6fed094c1feba2dceca90e289162596d` adds a post-generation assertion to `tool/bootstrap_android.sh`: the generated MainActivity must contain exactly one `SpeechRecognitionCapabilityHandler.register(` call.
- Current bootstrap blob: `8e3c4f756ce81c880270f118bd715170b4b8cb25`. This is a static/idempotency guard, not proof of actual device channel execution.
- Physical POCO M6 5G OS/API/provider and Hindi/English installed/pending/unsupported model matrix remains pending. Preserve offline-only default and no automatic network fallback.

### Remaining speech work

- S-04 remains source-mitigated but physical Camera → Voice Reading → Camera, background/foreground and permission-dialog transitions are not yet proven on POCO.
- S-06 still uses one dominant script-level locale; no per-paragraph language switching. Do not infer a language from mixed/low-confidence text.
- S-07 still needs device verification of the registered Android method channel and recognizer provider behavior. CI can validate compilation and bootstrap logic but cannot replace handset testing.
- Exact integration head at entry: `590f6b1eb5883cca57bacf72502ba7538f42f8a6`; main remains `773cd175b8aa70dd055c72556808c5de3c894eb7`. No PR merge or branch deletion was performed.


## 2026-12-06 — Final route-race, CI and branch inventory revalidation at integration HEAD 99615e0

This section supersedes earlier pending CI and route-race status notes. The reviewed branch head is `99615e0a1a2ff134de93be48deb78c7786a665b8`; main remains `773cd175b8aa70dd055c72556808c5de3c894eb7`.

### S-04 — speech session lifecycle race tests

The other integration developer added `voice_reader_camera/test/speech_session_lifecycle_race_test.dart` at blob `2b828225c6b626f29de502aa7f36deaad28d5d0b` (implementation/test commit `d717d587e1f2ec92d201048c8bb21557ef6e32ec`). It composes the real shared `SpeechRecognitionSessionCoordinator` with a fake recognizer and controlled pending futures.

- Test 1 stops a screen while native `listen()` is still pending. The owner token is revoked immediately; the start future resolves false; native stop is serialized after the pending listen completes; late transcript callbacks are ignored.
- Test 2 starts a second screen while the first screen's Android capability query is pending. The old start resolves false; only the new owner opens the mic; the late capability response and late old-screen stop cannot stop or affect the new owner's session.
- These close the deterministic coordinator race-test gap. They do **not** emulate full Navigator route/widget transitions or HyperOS process/background behavior. Real Camera → Voice Reading → Camera navigation, permission-dialog, background/foreground and provider behavior remain POCO-device verification items.

Existing `app_foreground_state_test.dart` tests unknown/resumed/inactive/hidden/paused/detached foreground classification. Current Voice Reading lifecycle callback stops speech when the app becomes inactive/paused/hidden; Camera serializes lifecycle work and finalizes active capture. Treat S-04 as **source + deterministic race tests covered; real-device route/lifecycle validation pending**.

### S-05 / S-06 / S-07 status

- **S-05 resolved at test-source level:** `speech_to_cursor_integration_test.dart` composes fake recognizer → real speech coordinator/service → real reader controller and proves interim preview, correction/retreat, final-only confirmation, duplicate-final suppression and stale callback rejection after script replacement/new session.
- **S-06 resolved for audited deterministic cases:** URL removal from language samples, punctuation-only and URL-only rejection, URL exclusion from natural-language content, ambiguous quoted foreign phrase fail-closed behavior, and distinct beginning/middle/end sample windows (English/Hindi/French markers) are covered. This remains one dominant locale per script; paragraph-level switching is not implemented.
- **S-07 source/build verified, provider/device behavior pending:** native capability handler is installed by bootstrap and exact-one-registration guard is present. CI generated the Android project and built the release APK. This proves build/bootstrap path, not on-handset method-channel responses or offline model state. Verify actual POCO Android API/provider, Hindi/English installed/pending/downloadable/unsupported states and no network fallback.

### Exact-head CI verification

GitHub Actions run **47656521056** targets exact integration HEAD `99615e0a1a2ff134de93be48deb78c7786a665b8` and concluded **success** on 2026-12-06. All steps passed:

1. Set up Flutter
2. Generate clean Android platform project
3. Install dependencies
4. Analyze project source
5. Run unit tests
6. Build lightweight ARM64 release APK
7. Audit merged APK permissions
8. Upload APK artifact

Uploaded artifact:
- Name: `voice-reader-camera-arm64-apk`
- Artifact ID: `15990618605`
- Size: 14,785,536 bytes
- SHA-256: `0a24ec12ad2fe5f5ec382b074812e5c8d63916a63edf03f9631255fb3dd2e8ea`
- Expires: 2026-12-20T13:50:31Z

CI success does not equal POCO physical-device validation. See [workflow run](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47656521056).

### Refreshed branch graph at 99615e0

All 19 repository branches were compared with `integration/merge-readiness-fixes` at `99615e0`. Branch counts remain graph counts, not merge approval:

| Branch | Unique commits ahead | Behind integration | Changed paths | Disposition |
|---|---:|---:|---:|---|
| `docs/audit-report-2026-11-30` | 0 | 748 | 0 | Historical only; retain. |
| `docs/icon-audit` | 0 | 758 | 0 | Historical only; retain. |
| `feat/complete-app-icons-launcher` | 2 | 752 | 2 | Audited; stale settings/workflow only. PR #3 open; no merge. |
| `feat/professional-tabler-icons` | 28 | 763 | 9 | Audited; UI glyph replacement not authorized. PR #6 draft/open; no merge. |
| `feat/universal-reading-modes` | 0 | 619 | 0 | No unique commits; retain history. |
| `feature/matched-audio-video-recording` | 0 | 564 | 0 | No unique commits; retain history. |
| `feature/poco-camera-settings` | 18 | 763 | 5 | Audited; partial SVG/loader only, obsolete camera screen. |
| `feature/unified-reading-recording-modes` | 0 | 141 | 0 | No unique commits; retain history. |
| `feature/universal-speech-recognition-compat` | 16 | 206 | 10 | Audited; current integration speech layer supersedes candidate. |
| `fix/fixed-highlight-scroll-ux` | 14 | 158 | 10 | Audited; one-line/scroll coupling conflicts with current settings contract. |
| `fix/flutter-analyzer-camera-speech` | 96 | 764 | 23 | Audited legacy snapshot; do not merge wholesale. |
| `fix/flutter-ci-analysis` | 0 | 764 | 0 | No unique commits; retain history. |
| `fix/logo-particle-animation-performance` | 6 | 260 | 3 | Optimization already present; POCO frame pacing pending. PR #7 draft/open. |
| `fix/phase-1-voice-speech` | 0 | 583 | 0 | No unique commits; retain history. |
| `fix/phase-2-script-rendering` | 0 | 577 | 0 | No unique commits; retain history. |
| `fix/poco-hyperos2-speech-controls` | 3 | 756 | 2 | Audited obsolete settings/bootstrap; PR #2 closed/unmerged. |
| `integration/merge-readiness-fixes` | 0 | 0 | 0 | Current integration branch. |
| `main` | 0 | 743 | 0 | Protected baseline; no merge without explicit approval. |
| `test-base/particle-5b4eab9` | 0 | 260 | 0 | Historical baseline; retain. |

Exactly 8 non-integration feature branches retain unique commits; the other 9 historical branches have no unique commits relative to integration. No feature branch merge, historical branch deletion, UI change or main merge was made during this revalidation.

### Remaining work

1. POCO M6 5G: verify actual OS/API and speech provider; Hindi/English installed and unsupported offline locale responses; confirm no network fallback.
2. POCO M6 5G: verify Camera → Voice Reading → Camera, background/foreground, microphone permission dialog and session recovery in real app navigation.
3. POCO M6 5G: measure logo/scroll smoothness and recording behavior on the 4GB-RAM device; CI is not a substitute.
4. Keep PRs #3, #6 and #7 open for separate review; PR state is not approval to merge. No merge to main is authorized.

No UI/source behavior was changed by this audit-document refresh. The integration branch remains the working branch; main remains unchanged.


## POCO M6 5G — physical acceptance matrix (not yet executed)

**Device under test:** POCO M6 5G, 4GB RAM. HyperOS 2 has been reported; exact Android version/API and build number must be read from the handset at test time. Do not infer API level from the HyperOS version string.

**Build under test:** artifact `voice-reader-camera-arm64-apk` from CI run `47656521056` (exact source HEAD `99615e0`). This matrix is a manual acceptance plan, not a claim that handset tests were run.

Before testing, record:
- Android version and API level from Settings → About phone / Android version.
- HyperOS version and full build number.
- Free/available memory indication and whether Android identifies the device as low-RAM.
- Default speech recognition provider and version.
- Whether Hindi (hi-IN/hi_IN) and English (en-IN/en_IN) on-device language models are installed.
- APK version/build and artifact SHA-256 from the CI artifact record.

| Test ID | Action | Expected result | Result |
|---|---|---|---|
| DEV-SPEECH-01 | Load a sufficiently long Hindi script; keep network recognition disabled; start Voice Matching with the Hindi offline model installed. | Locale resolves to Hindi; recognizer request stays on-device; interim words preview only; final matched words advance confirmed cursor once. | NOT RUN |
| DEV-SPEECH-02 | Repeat with an English script and installed English offline model. | Locale resolves to English; on-device request; same interim/final cursor contract. | NOT RUN |
| DEV-SPEECH-03 | On API 33+, select a test language whose model is downloadable/pending but not installed. | Capability check does not treat pending/downloadable as installed; Voice Matching does not start and does not silently switch language or network mode. | NOT RUN |
| DEV-SPEECH-04 | On API 33+, select a locale reported unsupported/not present by the provider. | Recognition fails closed with an actionable status; no microphone session and no network fallback. | NOT RUN |
| DEV-SPEECH-05 | Repeat an offline Hindi/English start while the device has no network connectivity. | Installed offline model still works; unsupported/missing model fails closed. No automatic online fallback. | NOT RUN |
| DEV-SPEECH-06 | If API 31–32 is the actual OS, test the documented limitation separately. | App verifies on-device recognizer availability but cannot preflight installed language support; a provider runtime rejection must stop safely without online fallback. | NOT RUN / N-A BY API |
| DEV-SPEECH-07 | Observe memory handling during ordinary use; do not create artificial memory pressure. | A low-RAM device classification alone is advisory; only current Android low-memory/resource pressure blocks start. Simple Reading remains usable without speech recognition. | NOT RUN |
| DEV-ROUTE-01 | Start Voice Matching in Camera, stop/leave through normal navigation, open Voice Reading and start it, then return to Camera and start again. | Only one screen owns the microphone; old-screen callbacks cannot move the new screen cursor; late stop from old owner cannot stop the new session. | NOT RUN |
| DEV-ROUTE-02 | While Voice Matching is active, send app to background and return. | Speech stops on inactive/paused/hidden; no phantom listening state; foreground does not auto-open microphone without a user start action. | NOT RUN |
| DEV-ROUTE-03 | While camera capture is active, background the app using the supported app flow. | Camera lifecycle queue finalizes/stops the active capture safely; no dangling recording/session ownership on return. | NOT RUN |
| DEV-ROUTE-04 | Deny microphone permission, then revisit Android permission settings and return to the app. | Recognition stays stopped while permission is denied; retry only after explicit user action; no stale callback advances the cursor. | NOT RUN |
| DEV-STRICT-01 | Run Strict Live only where the device/provider exposes supported word timing and segmented recognition. | Unsupported capability fails closed; only complete accepted lines produce matched clips; timestamps are chronological and within source duration. | NOT RUN |
| DEV-DEVICE-01 | Run a normal reading and camera recording session on the 4GB device; observe jank, heat, memory warnings and saved file playback. | No crash or stuck session; record actual observations rather than assuming CI performance predicts handset frame pacing. | NOT RUN |

**Acceptance record format:** for each Test ID write PASS / FAIL / BLOCKED / NOT APPLICABLE, date/time, Android API, provider, locale/model state, observed status text and relevant non-sensitive log excerpt. Do not attach scripts, transcripts, account data or other private content to logs/issues.

**Stop conditions:** any network fallback when offline mode is selected; stale callbacks changing a replaced script; one screen stopping another screen's active recognizer; recording not finalized after a supported background transition; Strict Live producing clips without complete validated lines. Record the exact reproduction and do not merge toward main until resolved/retested.

**Current physical status:** all DEV-* tests above are **NOT RUN**. The green GitHub CI run validates build, source analysis, unit tests, APK permission scan and artifact upload only; it does not validate this handset matrix.


## 2026-12-07 — Native Android recording test-coverage review

Task ID: `NATIVE-ANDROID-TEST-COVERAGE-2026-12-07-01`  
Role: Coordinator / Auditor / Code Reviewer  
Reviewed ref: `8f26895caf17c99892a8907affe96ce5379e3ad6`

### Confirmed coverage gap — Kotlin native engines lack dedicated automated tests

The recursive Git tree for the reviewed integration ref contains seven Kotlin sources under `voice_reader_camera/tool/android/`:
- `SpeechRecognitionCapabilityHandler.kt`
- `CameraEffectFactory.kt`
- `ConcurrentCameraCapabilityProbe.kt`
- `ConcurrentDualCameraRecordingEngine.kt`
- `LiveCamera2SegmentEngine.kt`
- `LiveMatchedAudioEngine.kt`
- `MatchedRecordingProcessor.kt`

No `androidTest`, Kotlin `src/test`, or native test source was present in the reviewed tree. Flutter/Dart unit tests do not directly exercise Android framework behavior, Camera2, AudioRecord, MediaCodec, SpeechRecognizer callback timing, or Media3 export lifecycle. The successful ARM64 APK CI proves the generated native sources compile and package; it does not prove those runtime contracts.

**Risk:** High for Strict Live / native camera and audio recording; medium for capability and export bridges.

**Required follow-up before release acceptance:**
1. Add focused Android-side tests where practical for pure Kotlin logic: locale matching/status mapping, camera capability selection, timestamp/window validation, storage threshold decisions, segment retention/pruning, and effect mapping.
2. Add instrumentation/device tests for AudioRecord start/stop and OOM/error cleanup; SpeechRecognizer injected-audio callbacks and word-timing availability; Camera2 start/stop/lens switch/recovery; MediaCodec segment finalization; Media3 export success/failure and preservation of original sources.
3. Keep provider-specific behavior explicitly marked DEVICE PENDING until exercised on a real supported handset/provider.
4. Preserve the current no-UI-change boundary. These test additions must not require a screen, widget, navigation, icon, layout or visible-control change.

### Scope of this review

The reviewed source sections show bounded recognition queueing with explicit overflow failure, disk-backed AAC capture, a 512 MB Strict Live storage reserve, fail-closed on-device recognition, and explicit export error handling. No additional reproducible production defect is declared from this limited static review. This is not a statement that the native engines are runtime-correct.

CI runs #785 and #786 passed on source head `8f26895`; documentation head `1360397` is a separate later commit and its CI must be checked independently. POCO M6 5G physical acceptance remains NOT RUN.


---

## 2026-12-13 — Active PR #28 revalidation and fixes

Scope: rechecked the live source on `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01` (PR #28), rather than copying conclusions from the older candidate-branch audit. The entries below are source changes only until exact-head CI and device checks pass.

### Confirmed and corrected: camera Script Loader import race
- `ReaderSessionController.loadScriptFromPath` now reports success/failure, rejects empty files, and preserves the currently loaded script when a selected file is missing, unreadable, empty, or rejected by the commit guard.
- Added a post-file-read `canCommit` check so a recording/Voice Matching session that starts while the Android picker is open or the file is being read prevents the script from being replaced.
- `TeleprompterCameraScreen` now uses one script-mutation lock across Voice Matching, recording start/finalization, CameraX recording, Live Camera2, and Dual Camera; it rechecks after the picker returns, handles picker exceptions, restores timing scroll after a failed import, and only synchronizes/closes the editor after a successful import.
- Script Loader open control hit target raised to 48×48 dp while retaining the compact icon.
- Regression tests added for successful import, missing file, empty file, and a lock that becomes active before commit.
- Source changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.

### Confirmed and corrected: late speech callbacks after background/stop
- The Camera screen previously accepted transcript callbacks while the app was already inactive but the queued lifecycle handler had not yet stopped the recognizer.
- A shared `SpeechSessionRecoveryTracker.shouldAcceptCallback` gate now requires the screen to be mounted, the app to be foreground-active, and the shared reader session to still be listening.
- Applied to Camera speech start-after-locale-resolution, transcript, sound-level, and status callbacks; applied to Voice Reading transcript and status callbacks as well.
- Added unit coverage for disposed, backgrounded, and stopped callback rejection.
- Source changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.

### Confirmed and corrected: unverified media left in visible library after rename
- `RecordingFileStore.persistRecordingToDirectory` could rename a partial copy to its final name, fail the post-rename size check, and leave that unverified final file visible.
- It now tracks the renamed destination and removes it if post-rename verification fails, while preserving the original source file for recovery.
- Added an injectable file-length reader and a regression test that simulates a failed final-size verification and checks that neither the partial nor unverified final file remains.
- Source changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.

### Revalidation status
- Speech adapter/coordinator, shared bounded recovery tracker, transcript-to-cursor integration tests, and language-detection tests are present in the active branch; they are not considered CI-verified until the latest-head workflow passes.
- Native speech capability bridge and Strict Live timing/segmented-media pipeline remain **DEVICE PENDING**; source inspection is not a substitute for POCO M6 validation.
- Startup/Home, Script Book, Reading, Camera, Final Library, and Settings remain in the six-stage audit order. Findings already fixed in the current branch must be rechecked rather than re-applied from historical audit text.
- Exact-head Android CI for the current PR #28 head is pending. Flutter tests, Android JVM tests, ARM64 APK, merged-manifest/WorkManager checks, and APK artifact are not yet verified.
- PR #28 remains Draft/open/unmerged. No APK is being released pending CI and physical-device acceptance.


### Confirmed and corrected: Final Library deletion completing after route disposal
- The delete flow could finish after the Final Library route was disposed and then call `_loadRecordings()`, whose initial `setState` would target a disposed State.
- Added mounted checks after confirmation, after the awaited delete, and at the start of refresh.
- Added a delayed-delete widget regression test that disposes the screen while deletion is in flight.
- Source changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.
- Test execution remains pending on exact-head CI.


### 2026-12-13 — revalidation of historical Fixed Highlight and Script Loader findings
The older dossier above is not fully current. Rechecked the active PR #28 source before assigning status:

- **FH-01 remains open:** current `_createFocusBlocks()` groups 1/2/3 lines and reveal still anchors the whole block; the active line is not independently keyed/revealed when the cursor crosses lines within the same block.
- **FH-02 is already implemented in the active branch:** `_buildFocusBlock()` includes `blankRowsBefore * scaledFontSize * lineHeight`; the current widget test `paragraph gap keeps the next paragraph line in the fixed focus lane` exercises the behavior. Do not reapply the historical candidate patch. Exact-head test validation is still pending.
- **FH-03 remains open:** current active word is color-highlighted, but focus-style words all use opacity 1 and active word size is unchanged. Preserve text-only styling; no background strip/chip.
- **FH-04 remains open:** `_revealFocusBlock()` still uses fixed 260/360 ms transition durations rather than the active word's `SpeechTimingProfileService` dwell.
- **FH-05 remains open:** normal non-focus Simple Reading still uses a 40 ms `Timer.periodic` tick rather than frame-elapsed px/s motion. Port only the ticker behavior, not the older candidate screen/lifecycle code.
- **FH-06 remains open, with corrected evidence:** `QuickReaderControlsSheet` (not the inspected `SettingsFilterSheet` section) exposes `FocusContentMode` and `focusWordCount`. The active `ScrollingScriptView` does not use either to determine rendered focus content; `focusWordCount` is only included in layout-cache invalidation. Trace and define each option before implementing; keep it separate from the 1/2/3-line context setting.
- **CAM-02 revalidated:** only the Script Loader arrow is visibly rendered as a file-pick action in the current camera UI; `SessionControlBar.onPickFile` remains an unused callback contract, not a second visible picker. The Script Loader arrow hit target is now 48×48 dp. Remove the dead callback contract only after confirming every constructor/test call site.

These findings belong to the Reading/Camera stages of the sequential audit. Do not advance those stages until Startup/Home and Script Book gates pass.


### 2026-12-13 — Script Book import and metadata consistency revalidation
- **TXT picker failure:** Home Script Book's `_importTxtScript()` awaited FilePicker outside a try/catch. It now reports picker errors without crashing; it also checks that the Home route is still mounted after asynchronous file reading and before saving. An injectable picker seam supports deterministic success/failure widget tests.
- **Existing-script edit transaction:** a body-file rename could succeed while the following `library.json` update failed, leaving new body text paired with stale metadata. Existing-script edits now restore the previous body if the metadata commit fails. New-script body files remain recoverable through the existing orphan scan.
- **Stale index cleanup:** `listScripts()` now rewrites metadata when it finds malformed rows or entries whose body files are missing. This repairs the index after a delete succeeds but its index write fails.
- **Delete feedback:** Home Script Book now distinguishes a script that was actually deleted from one already missing; after a delete error it refreshes so recoverable stale index state can be repaired.
- Regression tests added for TXT picker error/success, failed metadata commit rollback, delete-index repair and a selected script whose body file is already missing.
- These changes are source/test additions only; exact-head CI remains the required execution evidence.


### 2026-12-13 — Script Book recovery edge cases
- Confirmed that a body file with invalid UTF-8 could throw `FormatException` during orphan/corrupt-index recovery and abort the entire Script Book listing, hiding other valid scripts. Both recovery scans now skip but preserve invalid body files and continue recovering readable scripts.
- Confirmed that duplicate metadata rows for one script ID could appear twice in the Script Book. Valid-index loading now deduplicates by ID and rewrites the index.
- Existing-script edits now roll back the body when the metadata index cannot be committed; missing-body metadata rows are removed on the next successful listing.
- Regression tests cover invalid UTF-8 orphan recovery, duplicate metadata repair, existing-body rollback after index-write failure, and stale-index repair after delete failure.
- Source and regression-test changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.


### 2026-12-13 — Final Library empty-video filtering
- Revalidated video listing: unlike photo/audio listing, it previously accepted zero-byte `.mp4/.mov/.m4v` files. An interrupted/failed export could therefore appear as a playable item and fail only after opening.
- Video listing now requires a positive file size; the existing listing test includes an empty MP4 and confirms it is excluded.
- Source and regression-test changes are recorded in the PR #28 commit history; use the linked pull request for exact commit IDs.


### CI finding — earlier PR #28 head (2026-12-12)
- Run `49040708156` reached Flutter tests after source analysis succeeded, but the test job failed.
- Confirmed assertion defects: the short-script test expected `Auto Play` after starting a timed-focus session (the actual state is `Pause` during the current word dwell); the Home route test searched for `Simple Reading` text, which appears twice. Both test expectations were corrected on the current task branch.
- The same older run reported 10-minute timeouts in Home Script Book and Final Library widget tests. The logs did not identify the awaited operation, so these are still **OPEN** pending a current-head rerun with the workflow's 2-minute test timeout and targeted diagnosis.
- Do not interpret the older run as validation of the later source fixes. Exact-head CI remains pending.


### 2026-12-13 — CI regression follow-up (prior failed run 49042720664)
- The failed run's two assertion failures were stale test expectations, not evidence of a runtime crash:
  - Simple Reading's old short-script test expected the label `Auto Play` after starting playback, but the timed-focus UI correctly changes it to `Pause`. The test now checks the timed-focus dwell state separately.
  - Home route test expected exactly one visible `Simple Reading` title, but the Home card and destination AppBar both display it. The test now asserts the destination widget type and resolves the pushed route.
- Added a deterministic `initialHighlightStyle` seam to test the actual standard non-focus scroll path. A short script fitting the viewport must stop without displaying a false natural-completion state or completion ad.
- The older run also timed out in Script Book and Final Library widget tests. Current test source uses finite frame pumping rather than waiting for unrelated decorative animations to settle. Do not mark those tests resolved until the new exact-head CI completes; if they recur, isolate each test and capture the last reached operation before changing production code.
- Current fixes are test/source updates only. CI run for the latest head is pending; no pass is claimed.

## 2026-12-13 — Stage 1 Home navigation regression coverage
- Revalidated current Home source: all four feature cards are wired to distinct destination widgets; Home contains the title but no persistent brand-logo widget. The splash widget test verifies the animated splash logo is gone after the Home route replaces Splash.
- Added Audio Only and Final Library direct-route/back-navigation widget tests in `voice_reader_camera/test/home_screen_test.dart`. Simple Reading direct-route coverage already exists. Home PDF copy, four-card presence, Home/Script Book-only banner placement, Info navigation and Settings gear are also covered by the existing test file.
- Current camera source now contains an actual still-photo capture path, a photo/video mode selector, a self-timer and a 3×3 grid overlay. Historical ledger statements that photo capture is absent are stale for this branch and must not be reused without fresh source verification. Home's current User Guide and What's New entries align with those current camera controls at source level.
- The new Audio Only / Final Library route tests are authored but not yet executed. The Camera card route still needs a deterministic camera/platform initialization seam before adding a reliable widget-level route test.
- Stage 1 is **IN PROGRESS**. Exact-head CI and POCO M6 physical acceptance remain required; source review and test authoring do not count as test/device passes.

### 2026-12-13 — Stage 1 Camera card navigation coverage
- Added optional `HomeScreen.cameraScreenBuilder` as a test-only destination seam. The default production destination remains `TeleprompterCameraScreen`.
- Added a widget regression test for Camera card tap → pushed destination → back to Home. This isolates Home routing from Android camera permission/plugin initialization.
- The test does not assert that the actual camera screen initializes; camera lifecycle, permission and preview validation remain in Stage 4.
- This is test/source authoring, not an executed test result. Stage 1 is still IN PROGRESS pending exact-head CI and POCO M6 physical acceptance.

### 2026-12-13 — Cross-check of earlier fixes: additional defects corrected
- Ad launch counter race: the successful-launch count is now snapshotted once per process launch and shared by startup and Splash-to-Home persistence. Concurrent duplicate Splash hand-offs share one write; storage-read failures can retry. Added focused unit tests for delayed reads, immutable pre-launch count and duplicate hand-off calls.
- Orphan duplicate removed: deleted voice_reader_app/lib/services/script_library_service.dart. That directory had no pubspec.yaml, app entrypoint or tests; the active package is voice_reader_camera. The actual Script Book service remains under the active package.
- Recording path safety: RecordingFileStore.persistRecordingToDirectory now validates filePrefix before creating the output directory or moving source data. Added a path-traversal regression test that verifies the source is preserved and no escaped output is created.
- APK branding mismatch: bootstrap_android.sh previously generated the APK with the stale launcher label Voice Reader while the checked-in manifest says AK TELEPROMP RECORDER. Both generated-manifest label substitutions now use the approved app name; CI also checks the final APK's aapt application label. The first-run privacy notice uses the same app name.
- CI evidence: run #1546 failed Analyze because the intermediate commit still had an unused _preferences field. That redundant field was removed in the next commit. The other Analyze message was an informational lint in speech_controller_service.dart, permitted by --no-fatal-infos. This intermediate failure is not evidence that the latest head passed.
- Validation status: launch-counter and path-prefix regression tests are authored but not yet confirmed executed. APK label check is added but not yet executed. Stage 1 remains IN PROGRESS; no device acceptance, APK handoff or merge is claimed.

### Additional regression found during recheck — Audio Only picker failure
- Voice Reading's Open text action previously awaited FilePicker without a try/catch. A platform picker exception could escape the async UI callback.
- Added an injectable picker callback for tests and a safe error status; added a widget regression test to prove picker failure does not crash Audio Only.
- Test authored; exact-head CI execution remains pending.

### CI exact-source integrity correction
- The workflow previously ran dart fix --apply before Analyze/tests, so a successful run could validate an auto-modified working tree rather than the committed source.
- Replaced that mutating step and its patch artifact with dart fix --dry-run. Analyze, widget/unit tests and release build now operate on the checked-out commit without Dart auto-fixes being silently applied.
- Exact-head run after this workflow change is pending; prior runs that used the mutating step are not treated as definitive exact-source validation.

### Lifecycle race correction — speech start may finish after backgrounding
- Recheck found a start/stop race in all three reading modes: the app could background while the native speech start future was pending, then the start could complete after the lifecycle stop had already been requested.
- Simple Reading, Audio Only and Camera Reading now re-check foreground/listening ownership after native start resolves and stop the recognizer if the request became stale. Permission/settings waits and delayed restart paths also re-check foreground state. Result/status callbacks remain gated by mounted + foreground + listening ownership.
- Existing SpeechSessionRecoveryTracker tests cover rejection while backgrounded. The new post-start cleanup paths are source changes; exact-head CI and device interruption checks remain pending.

### CI queue correction
- Stale push verification runs remained active in the Flutter test step and prevented newer task-head runs from starting promptly. Since only the newest source head is relevant after a code correction, workflow concurrency now cancels stale same-branch runs and prioritizes the latest commit.
- This changes scheduling only; no test result is inferred. Exact latest-head run remains pending.

### Microphone permission continuation guard
- Extended the same foreground guard to Simple Reading's separate voice-recording action: it now refuses to continue after a permission prompt if the app became inactive while Android was showing the prompt.
- This complements the speech-recognition post-start guards; physical background/foreground verification is still pending.

### Exact-source Analyze result and correction
- Exact-source workflow on commit a697ff5 failed Analyze because Camera Reading still imported AppAdsService after all camera interstitial calls had been removed to honor the no-camera-ads rule.
- Removed the unused import in commit 492f422. The remaining 124 informational lints are non-fatal under the current --no-fatal-infos setting; the only warning causing failure was the unused import.
- New exact-head CI after 492f422 is required; no pass claimed.


## 2026-12-13 — User-requested full ledger reconciliation / recheck checkpoint

**Active source:** `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01`  
**PR:** [#28](https://github.com/abhi952817-sudo/Script-reading/pull/28) — Draft / open / unmerged.  
**Current exact source head:** `73da91cbe3e4b52c668c8c7dd3415cf2df7ae7c4`.  
**Current exact-head CI:** [run #1624](https://github.com/abhi952817-sudo/Script-reading/actions/runs/49061645436), run ID `49061645436`. At this checkpoint, Android project generation, dependency install, non-mutating Dart fix check and Analyze have completed successfully; Flutter unit/widget tests are still running. Native JVM tests, ARM64 release APK, WorkManager DEX check, merged manifest audit and artifact upload have not yet run / are not verified.

### Ledger authority and stale-document handling

- `DEVELOPER_IMPLEMENTATION_AUDIT.md` is the active implementation defect ledger.
- `DEVELOPER_WORK_BOARD.md` is the active task/sequence board.
- `PROJECT_MASTER.md` is the product decision and release-gate record.
- `REPOSITORY_AUDIT.md`, `AUDIT_REPORT.md`, `ICON_AUDIT.md` and `BRANCH_CONSOLIDATION.md` contain historical snapshots or specialist inventories. Their findings must be checked against the active branch before being reopened; old branch counts, file line numbers, feature absence statements and CI outcomes are not current evidence.
- The recursive active tree contains these Markdown audit files; no file with a literal `.docmd` extension was found. The project tracking documents are `.md` files.

### Current defect / gate status after active-source recheck

| Area | Current status | Evidence boundary / next action |
|---|---|---|
| Startup gate / Privacy Notice / UMP non-blocking startup | Source fix + tests present | Exact-head Flutter tests and POCO M6 startup test still required. |
| WorkManager startup crash mitigation | WorkManager 2.12.0 override and APK metadata/DEX assertions present | Must pass on exact-head release APK; physical startup still required. |
| Home layout / PDF copy / splash-only logo | Source and widget assertions present | Home screenshot/tap acceptance on POCO M6 still required. |
| Home four-card routes | Source routes and widget tests present | Latest test edits are pending exact-head execution. Camera route test uses an injected destination and does not validate camera initialization. |
| Script Book import and data integrity | Atomic write, orphan recovery, corrupt/missing index recovery, invalid UTF-8 preservation, duplicate-row repair, rollback and picker/delete error handling implemented in source with regression tests | Exact-head test success remains pending; do not call data-safety gate complete. |
| Ads policy | Source implements Home + Script Book banners only; no App Open; interstitial only after natural Simple Reading / Audio Only completion; first 10 successful launches skipped; 4-hour cooldown | Exact-head tests and final APK manifest/config checks pending. Test ad IDs remain; production IDs must only be supplied by owner. |
| Final Library file handling | Route-disposal guards and zero-byte video exclusion implemented | Exact-head regression tests and actual media/device checks pending. |
| Camera recording finalization | Native-state finalization race guard implemented | Exact-head tests and physical camera/recording interruption checks pending. |
| Camera Script Loader | Import lock recheck, empty/missing-file handling, picker exception handling and 48dp target implemented | Exact-head tests and device picker/keyboard/recording-race checks pending. |
| Speech lifecycle | Foreground/listening ownership gates and delayed native-start cleanup implemented across reading modes | Exact-head tests and physical interruption/provider checks pending. |
| Fixed Highlight FH-01 | OPEN | Active-line anchoring within 1/2/3-line block not independently implemented. |
| Fixed Highlight FH-02 | SOURCE IMPLEMENTED | Paragraph gap contributes to fixed-lane layout; exact-head widget test still needs to pass. Do not reapply old patch. |
| Fixed Highlight FH-03 | OPEN | Active-word emphasis/progressive read-word fade remains incomplete; preserve text-only style. |
| Fixed Highlight FH-04 | OPEN | Reveal animation duration still fixed rather than profile/dwell-aware. |
| Fixed Highlight FH-05 | OPEN | Standard scroll still uses periodic timer rather than frame-elapsed motion. |
| Fixed Highlight FH-06 | OPEN | FocusContentMode/focusWordCount controls do not yet drive rendered focus content; trace semantics before implementation. |
| Camera CAM-02 | REVALIDATED / PARTIAL | Visible Script Loader arrow has 48dp hit target; unused `SessionControlBar.onPickFile` callback contract remains to be traced across all call sites before removal. |
| Broad Android compatibility | NOT CERTIFIED | POCO M6 is one low/mid-range reference only. Later Stage 6 must define and test supported Android/API, RAM, screen and camera-capability matrix; do not claim every Android device. |
| Physical POCO M6 acceptance | NOT RUN / BLOCKING | No verified handset result for startup/Home or later camera/speech/media flows. |

### Latest CI regression and recheck actions

- Earlier exact-head runs #1618 and #1619 for commit `092f6d427792e96c5c554bdc5b631a006ddd148d` failed in Flutter tests after Analyze succeeded. They do not validate later fixes.
- Follow-up source/test changes were made on the active branch:
  - Home route tests now scroll off-screen cards into view before tapping.
  - The duplicate Home-title assertion was removed; route identity is checked by destination widget type.
  - Home and Saved Recordings route tests now pop the pushed Navigator route directly so asynchronous route futures can settle deterministically.
  - Simple Reading short-script test expectations were corrected for timed-focus dwell state; a separate standard-scroll regression seam remains.
- These changes are **not yet verified**. Run #1624 on the exact current head is presently at Flutter tests. If it fails, inspect the failing test's exact log and last awaited operation before changing production code.
- Recheck every previously completed scope after each fix: startup/consent, Home routes and PDF copy, Script Book CRUD/recovery, ad-frequency rules, speech lifecycle, recording file safety and Final Library disposal.
- Do not start Stage 2 until Stage 1 gates pass. Do not build/distribute a final APK until all six sequential stages, exact-head CI, APK audits and required physical-device acceptance are complete. No merge is authorized by this checkpoint.


## 2026-12-13 — Follow-up reconciliation after widget-test recheck

**Code/test head reviewed:** `8a9ea79bdadd71ef73f54a19bc44f24e478dbbfc` (the documentation-only commit that follows this note does not change app/test source).  
**PR #28:** still Draft / open / unmerged. No merge authorized.  
**CI:** run #1655 on the preceding source revision failed in Flutter tests; its failures identified route-disposal and preview assertions. Run #1658 was still running when this ledger update began. A fresh exact-head CI is required after this documentation commit.

### Verified source/test changes since the prior checkpoint

- Home Script Book widget tests now use an in-memory `ScriptLibraryService` test double. Real file persistence and recovery remain covered separately by `script_library_service_test.dart`; this keeps widget tests focused on UI behavior.
- Final Library widget tests now use an in-memory listing test double and explicitly create/delete media files through `tester.runAsync`, avoiding filesystem futures being stranded in Flutter's fake-async zone.
- Final Library photo preview no longer refreshes the entire recording index after returning. Viewing a photo does not mutate the media library; this removes unnecessary filesystem work.
- Preview title assertions are scoped for the two expected copies (gallery tile and preview AppBar).
- Home destination tests verify that each card opens its intended destination, then dispose the test app tree to clean up the pushed route. These tests do **not** claim to validate physical Android Back behavior.
- The test-fixture constructor mismatch found by Analyze was corrected. Analyze succeeded on the subsequent exact-source run before unit tests began.
- Each changed test/source file was fetched again after its write to confirm the intended content was present. The latest CI outcome is still required; source review is not test evidence.

### Current completion gates

- The previous Flutter suite completed in about 40 seconds, so the former 10-minute hangs were replaced by concrete assertions. The latest route-cleanup/test-fixture changes still require a successful complete suite.
- If tests pass, continue with Native Android JVM tests, ARM64 release APK build, WorkManager metadata/DEX verification, merged manifest audit and artifact upload. Do not skip a failed stage.
- Stage 1 remains IN PROGRESS until exact-head CI passes and the owner verifies first-launch Privacy Notice/UMP/Splash/Home on POCO M6. No APK is to be distributed before that physical check.
- Stage 2 (Home + Script Book) remains gated behind Stage 1. Continue the six-stage order.
- Outstanding fixed-highlight items remain FH-01 OPEN, FH-03 OPEN, FH-04 OPEN, FH-05 OPEN and FH-06 OPEN. FH-02 is implemented in source but still needs its test to pass.
- CAM-02 remains partial: visible Script Loader action is implemented; unused `SessionControlBar.onPickFile` callback contract still needs a call-site trace before removal.
- Broad Android compatibility remains uncertified. POCO M6 is one reference device; Stage 6 must define the supported API/device matrix and verify graceful feature fallback.


## 2026-12-13 — Latest route-test cleanup recheck

**Code/test revision:** `0bbcdfef310c39cbd7e6b60aafce2215513a118f`.  
**Current PR:** #28 remains Draft / open / unmerged.  
**CI run #1662:** Analyze succeeded; Flutter unit/widget tests were still running when this note was written. A new exact-head run will be triggered by this documentation-only commit.

### Latest test cleanup change

- Replaced the unsuccessful simulated Back/pop helpers in Home and Final Library widget tests. Flutter's test navigator retained the route when only the `MaterialApp` home was replaced; the test now disposes the whole app root with `SizedBox.shrink()` after asserting the destination. This is test teardown, not a claim that Android Back behavior has been validated.
- Final Library preview test now disposes the app root after confirming the viewer, rather than relying on a platform navigation-bar back button.
- This revision must still pass the complete Flutter test suite. Previous exact-head runs exposed concrete failures; no test result is being carried forward as a pass.

### Release gates remain unchanged

- Stage 1 is IN PROGRESS. Do not start Stage 2 until exact-head CI and POCO M6 first-launch Privacy Notice/UMP/Splash/Home acceptance pass.
- Native Android JVM tests, ARM64 release APK build, WorkManager DEX verification, merged manifest audit and artifact upload remain unverified on the current source revision.
- No APK build/distribution and no PR merge until all required sequential stages, CI checks and physical-device acceptance are complete.
- Outstanding: FH-01, FH-03, FH-04, FH-05, FH-06 OPEN; FH-02 source-implemented but test verification pending; CAM-02 partial; broad Android compatibility uncertified pending Stage 6 matrix and fallback checks.
