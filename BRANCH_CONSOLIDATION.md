# 40-branch inventory — refreshed 2026-12-18

Compared all 40 branch refs against Integration HEAD `18cc95e707d3a8c0f7b08a1c367e889b059e0b17`. Graph-level disposition only; source ports still require file/dependency/test checks. No merges or branch deletions were made.

**Disposition (40 refs):**
- **ALREADY REPRESENTED (15):** `audit/processing-recovery-test-plan-2026-12-07`, `audit/strict-live-native-test-plan-2026-12-07`, `docs/audit-report-2026-11-30`, `docs/icon-audit`, `feat/universal-reading-modes`, `feature/SR-2026-12-11-shared-script-workspace`, `feature/matched-audio-video-recording`, `fix/flutter-ci-analysis`, `fix/phase-1-voice-speech`, `fix/phase-2-script-rendering`, `integration/merge-readiness-fixes`, `integration/pdf-home-ui-refresh-2026-12-14`, `integration/unified-final-apk-2026-12-12`, `task/SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2`, `test-base/particle-5b4eab9`.
- **REFERENCE / NO WHOLE MERGE (4):** `docs/ui-reference-gallery-2026-12-10` (visual comparison only), `feature/unified-reading-recording-modes` (documentation-only delta), `task/SR-2026-12-07-F-icon-branch-audit` (documentation-only delta), `task/SR-2026-12-14-PDF-HOME-UI-01` (PDF/new-UI reference; old screen files are not a replacement).
- **SELECTIVE SOURCE REVIEW (17):** `feat/complete-app-icons-launcher`, `feat/professional-tabler-icons`, `feature/SR-2026-12-11-recording-countdown`, `feature/poco-camera-settings`, `feature/universal-speech-recognition-compat`, `fix/SR-2026-12-12-camera-ui-guards`, `fix/android-phase-3-startup-core`, `fix/fixed-highlight-scroll-ux`, `fix/flutter-analyzer-camera-speech`, `fix/logo-particle-animation-performance`, `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`, `task/SR-2026-12-09-SIMPLE-READING-UI-01-dual-highlight-scroll`, `task/SR-2026-12-11-ANDROID-STARTUP-DIAG-01`, `task/SR-2026-12-11-LEGACY-APK-STARTUP-DIAG-01`, `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01`, `task/SR-2026-12-13-DUAL-HIGHLIGHT-VOICE-CAMERA`, `task/SR-2026-12-13-FH-01-active-line-anchor`.
- **DEVICE-ONLY (1):** `fix/poco-hyperos2-speech-controls`; validate on its intended handset before adapting.
- **PROTECTED / BASE / WORK (3):** `main` (protected), `integration/unified-app-2026-12-14` (Integration target), `task/SR-2026-12-16-new-ui-feature-completion` (active work).

**File-level decisions — updated 2026-12-18:**
- `fix/SR-2026-12-12-camera-ui-guards`: selectively ported the post-picker mutation guard + tests (`b079c3a`); no separate-controller screen merge. Descendant Run #1943 passed all four CI jobs.
- `fix/android-phase-3-startup-core`: non-blocking consent gate is already adapted after the splash; do not replace the current gate/splash order.
- `feature/universal-speech-recognition-compat` and `fix/flutter-analyzer-camera-speech`: shared recognizer owner, current capability checks, storage and recording services are newer in the active branch; no whole-file port.
- `feature/SR-2026-12-11-recording-countdown`: legacy screen-level countdown behavior was adapted into testable `RecordingCountdownController`; Photo/Video call the same controller. Visible Cancel action is added at `b08a4bf`; verify on Run #1965.
- `feat/professional-tabler-icons`: selected dependency + shared `AppIcon`/`AppIconButton` and icon map ported; only SessionControlBar glyphs changed. The branch's whole toolbar/preview drops existing actions/focus behavior and is rejected.
- `task/SR-2026-12-13-FH-01-active-line-anchor`: per-line focus anchor selectively ported to the shared renderer and covered by a test; no whole renderer/screen merge.
- `task/SR-2026-12-13-DUAL-HIGHLIGHT-VOICE-CAMERA`: one persisted `ReaderHighlightStyle` now drives Simple, Camera and Audio Only; legacy renderer remains only as a rendering adapter.
- `fix/fixed-highlight-scroll-ux`: current speech timing already includes manual-speed scaling for analysed and fallback cadence; do not port the older unscaled timing code or one-line-only renderer.
- `fix/logo-particle-animation-performance`: static particle/path reuse is already present in the active logo; active code retains necessary numeric conversions for Dart typing. No additional port.
- `feat/complete-app-icons-launcher`: old manifest/label and launcher bootstrap are superseded; active bootstrap builds adaptive/legacy launcher artwork from the selected Script Reader logo. No port.
- `feature/poco-camera-settings`: its loader widget is an older separate-controller screen; current shared-session loader and PDF placement are retained. No whole-screen port.
- `task/SR-2026-12-09-HOME-NAV-01-home-script-updates` and `task/SR-2026-12-14-PDF-HOME-UI-01`: comparison only; active Home retains four PDF cards and correct TXT wording (not legacy “Gallery Text”).
- `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01`: policy differs materially (removes App Open, adds ten-launch gate/four-hour interstitial cooldown). HOLD pending product approval; do not silently change monetization policy.
- Startup diagnostic branches are workflow/bootstrap diagnostics, not feature-screen replacements. `fix/poco-hyperos2-speech-controls` remains device-only.
- No whole branch was merged; main and Integration remain unchanged.

**Final SRC-02 dispositions — 2026-12-18:**
- `task/SR-2026-12-09-SIMPLE-READING-UI-01-dual-highlight-scroll`: reviewed (+38/−464 vs active). Its 613-line standalone renderer and separate screen are not ported; the active app uses the shared `ScrollingScriptView`, shared persisted `ReaderHighlightStyle`, and `ReaderSessionController`. Keep its useful style/scroll behavior covered by current shared-renderer tests; avoid a duplicate renderer.
- `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01`: four deterministic native policy helpers are consolidated into `MediaSafetyPolicies.kt` and covered by 20 `MediaSafetyPoliciesTest` cases; `bootstrap_android.sh` includes the policy source. Its older storage/session code is superseded by the active versions. Its App Open/interstitial frequency changes remain **HOLD** pending product approval; no ad policy was silently changed.
- `task/SR-2026-12-11-ANDROID-STARTUP-DIAG-01` and `task/SR-2026-12-11-LEGACY-APK-STARTUP-DIAG-01`: only workflow/bootstrap diagnostics; no app feature code to port. Preserve the active four-gate workflow.
- `fix/poco-hyperos2-speech-controls`: device-specific settings/bootstrap changes remain **DEVICE-ONLY** pending verification on the actual target handset; do not port by assuming the phone model.
- `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`: old Home/navigation screen changes rejected as a whole; active PDF Home, direct card routes and tests are authoritative.
- `feature/poco-camera-settings`: old camera screen owns a separate reader controller; loader widget is a partial reference only. No whole-screen or second-controller port.
- Remaining selective candidates retain the file-level decisions above: camera picker guard, countdown, Tabler icon foundation, startup gate, shared highlight/anchor, speech/capability, logo performance and launcher behavior are already adapted or superseded. No unreviewed runtime delta remains from the 17 listed candidates.

**SRC-02 result:** all 17 selective-source candidates have an explicit Already represented / Selective port / Reject or hold disposition. Four reference-only, one device-only and three protected/base/work refs remain outside implementation. No entire branch was merged; Integration and `main` are unchanged. This closes source review only—not physical-device acceptance or product-held ad policy.

**Historical file-level decisions (task-start checkpoint):**
- `fix/SR-2026-12-12-camera-ui-guards`: selectively ported the post-picker revalidation helper and shared-session guard (`b079c3a`) plus the three delayed-picker/idle/cancel tests. Do not port its screen/controller wholesale: it constructs a separate `ReaderSessionController()`, unlike the active shared session. Run #1943 passed all 4 jobs on descendant SHA `d41cf2c` (focused 21, full Flutter 367, JVM 4, ARM64 APK + manifest audit).
- The current renderer retains multi-line/style behavior; older fixed-highlight branches force a different one-line contract. Do not replace it wholesale.
- Current speech architecture already owns recognizer state centrally; reject the older speech branch as a whole.
- Countdown model/timer behavior, logo performance work and shared reading modes are already substantially represented; verify exact files/tests before any port.
- Tabler icons and Script Loader are UI candidates only; preserve current camera controls, actions, tap-to-focus and shared session. Do not import screen/controller replacements.
- ADS-PLACEMENT branch contains mixed storage/voice/camera changes; review file-by-file, never copy Home or ad policy wholesale.
- Startup non-blocking consent behavior was adapted selectively; keep failure-closed ad requests and device-check UMP timing.
- Google-camera/device-specific work stays isolated. `main` and Integration were not modified.

**Latest complete exact-SHA validation:** Run #1960 passed all 4 jobs on code SHA `54ce17433069d5034e6d11c2d3a14a39bf27e8fe`: analyzer/focused tests, full Flutter, 24 native JVM tests, ARM64 APK, merged-manifest audit and artifact upload. APK artifact ID `17180658836`; ZIP SHA-256 `ec705220474d1cda8af2025cc67a40bc08e4d8ecc460dce166ae730034c946c5`. Device acceptance remains open.
**Later candidate:** Run #1962 on `1e2531a` has focused/analyze, 391 Flutter tests and 24 native JVM tests passed; ARM64 build/manifest job was still running at the last check. Run #1965 is queued on `b08a4bf` after adding visible countdown cancellation and five native shutdown tests to the CI gate.

---

# Current branch status — 2026-12-16

**Working Integration:** `integration/unified-app-2026-12-14` @ `18cc95e707d3a8c0f7b08a1c367e889b059e0b17`.
**Current task:** `task/SR-2026-12-16-new-ui-feature-completion` (created from that exact Integration head).
**Main:** `f04fefc5658334fd9e8fed213a4895e1662b36e7`; protected and unchanged.

The active Integration branch contains the new Home / Script Book UI. `integration/pdf-home-ui-refresh-2026-12-14` is the preceding source checkpoint at `966dc5616bd323acf9272419a2e5b7c6e017d001`; use it only for comparison. Do not copy legacy UI back into the active branch.

## Current selective branch review

| Branch | Compare with current Integration | Decision |
|---|---:|---|
| `feature/SR-2026-12-11-shared-script-workspace` | 0 ahead / 17 behind | Already represented; no second merge |
| `feat/universal-reading-modes` | 0 ahead / behind | Already represented; no second merge |
| `feature/matched-audio-video-recording` | 0 ahead / behind | Already represented; no second merge |
| `task/SR-2026-12-14-PDF-HOME-UI-01` | 24 ahead / 7 behind | Do not merge wholesale; inspect only any remaining required behavior |
| `feature/SR-2026-12-11-recording-countdown` | 5 ahead | Review countdown model, persistence, UI and tests separately |
| `fix/SR-2026-12-12-camera-ui-guards` | 5 ahead | Picker mutation guard selectively ported (`b079c3a`); rapid filter queue selected separately; no whole-screen merge |
| `feature/poco-camera-settings` | 18 ahead | Review Script Loader behavior only; no full-screen replacement |
| `fix/fixed-highlight-scroll-ux` | 14 ahead | Compare timing/render behavior and tests against current contracts |
| `task/SR-2026-12-13-DUAL-HIGHLIGHT-VOICE-CAMERA` | 5 ahead | Review shared dual-highlight renderer and tests |
| `feat/professional-tabler-icons` | 28 ahead | Defer visual/icon extraction until functional behavior is stable |
| `task/SR-2026-12-13-FH-01-active-line-anchor` | 76 ahead / 11 behind | Broad mixed UI branch; no wholesale merge |
| `fix/android-phase-3-startup-core` | 50 ahead / 11 behind | Review startup/bootstrap/tests by file; do not merge entire branch |
| `feature/universal-speech-recognition-compat` | 16 ahead / 555 behind | Older controller/capability snapshot; current Integration has the shared recognizer coordinator, recovery handling and newer capability/resource policy. No whole-branch port |
| `fix/flutter-analyzer-camera-speech` | 96 ahead | Historical broad branch; no whole-file replacement |

All counts are branch-compare evidence at task start, not approval to merge. Keep the Google camera-specific branch isolated until its actual branch identity, source and license/dependency provenance are separately reviewed. No merge, branch deletion or `main` update is authorized by this inventory.

### Speech branch compatibility notes

- The old `feature/universal-speech-recognition-compat` controller is not the preferred source: current Integration's `speech_controller_service.dart` has the shared process-wide owner, serialized operations, and current screens use recovery behavior.
- Current Integration's capability service already has Android on-device/offline-locale checks plus runtime low-memory policy. The older feature branch is not an upgrade. Keep the current native/bootstrap implementation and test it on device.
- Recognizer timeout recovery is not the same as continuous speech capture; the Android provider may close short recognition windows. Physical pause/restart behavior remains open.

### Focus renderer compatibility notes

- `fix/fixed-highlight-scroll-ux` is not a safe whole-branch port: its renderer diff removes the active `ScrollingHighlightStyle` options and forces exactly one focus line, while the current Integration renderer retains the existing style and multi-line behavior. Review timing changes independently; do not replace the renderer wholesale.
- `task/SR-2026-12-13-DUAL-HIGHLIGHT-VOICE-CAMERA` has a smaller active-line anchor change in `scrolling_script_view.dart` and associated tests. It is a candidate for focused review because it changes reveal/scroll anchoring without replacing the broader renderer.
- `fix/SR-2026-12-12-camera-ui-guards` was reviewed by file. Port only the post-picker mutation guard; reject its separate-controller screen. Its serialized rapid-filter queue was missing from the active screen and is being adapted through a small tested FIFO queue on the active branch. Its earlier filter-sheet segmented-state behavior is already represented by the current quick sheet.
- `feature/poco-camera-settings` wires a collapsible ScriptLoader widget, but its camera screen also constructs a separate controller. Reuse the widget only after adapting it to the current shared session, TXT-only picker wording, storage contract and approved layout.
- `feat/professional-tabler-icons` adds `tabler_icons_plus` and reusable tooltip/48dp icon buttons. This is a visual/accessibility candidate, not a functional merge; port only after dependency/license and design review.
- The same icon branch rewrites `SessionControlBar` and `CameraBackgroundView`: the new bar drops Photo mode, pause/resume, camera switching and quick controls, while the preview rewrite drops tap-to-focus/focus indicator behavior. Do not replace these current widgets. Any icon adoption must preserve the current actions and preview interactions.



---

## Historical branch consolidation — 2026-12-06

**Date:** 2026-12-06  
**Repository:** `abhi952817-sudo/Script-reading`  
**Active integration branch:** `integration/merge-readiness-fixes`  
**Main baseline:** `773cd175b8aa70dd055c72556808c5de3c894eb7`  
**Consolidation source baseline:** `feature/unified-reading-recording-modes` at `bf293629adf74d5a1f29ccf6e2775d99a3767d51`

## Scope and safety boundary

This branch consolidates implementation work and removes verified duplicate or unreachable backend paths. It does **not** merge into or modify `main`. The current user instruction explicitly excludes UI work: no screen, widget, layout, navigation, icon or visual-control source files are changed in this pass.

The integration branch is based on the newer unified-reading/recording history rather than merging every old branch independently. Several feature branches are ancestors of this baseline; merging them again would repeat the same commits and create unnecessary conflicts.

## What has been consolidated

1. **Speech recognition ownership and offline capability**
   - Kept one process-wide `SpeechToText` owner with serialized operations, request-generation protection and explicit network opt-in.
   - Added Android offline-recognition capability inspection, a MethodChannel bridge, Flutter capability policy and unit tests.
   - Provider support for segmented recognition and word timestamps is reported as runtime-only; API existence is not falsely treated as provider capability.
   - Missing capability bridge or uncertain local language support never silently enables network recognition.

2. **Fixed Highlight timing**
   - Imported the backend punctuation-pause correction and regression tests.
   - Did not retain the UI branch's model-only one-line restriction because the current Settings UI still permits 1/2/3 lines. Model and displayed settings remain consistent until the later UI pass.

3. **Recording storage**
   - `RecordingLibraryService` now delegates recordings-root resolution to the canonical `RecordingFileStore`; the same private recordings root is used by save/export paths.

4. **Camera effect mapping**
   - Normal Video and Matched Clip export now use one `CameraEffectFactory` for the shared saved-video color-effect presets. Preview effects remain separate and are not claimed to be baked into exported media unless the export path applies them.

5. **Removed unreachable batch recognition**
   - Removed the unused `MatchedRecordingProcessorService.process()` post-recording batch-recognition path, the corresponding native `recognizeRecording` channel route, and its old Kotlin audio-decoder/recognizer implementation.
   - The app screen has no caller for that old path. Current screens call the live `processLive()` pipeline.
   - Preserved live Strict Matched Clips: native AudioRecord capture, on-device segmented recognition, timestamp alignment, strict line matching, rolling Camera2 video segments, accepted-window export, A/V synchronization, clean-audio export, and recovery source retention.
   - Preserved `mergeCameraXSegments()` for Normal Video camera-switch segments.

6. **Research data**
   - The timing-reference JSON remains in the repository as provenance. It is no longer bundled into the APK because runtime timing uses the service's compiled WPM constants.

## Active architecture — keep these distinct paths

| Responsibility | Current implementation | Why it is not a duplicate |
|---|---|---|
| Reading session state | `ReaderSessionController` | Owns script/session progress and voice-follow state |
| Token matching | `VoiceMatcherService` | Progressive token-level matching for ordinary Voice Matching |
| Strict line alignment | `StrictLineMatcherService` / `MatchedLineAlignmentService` | Exact line and accepted-window matching for matched recording |
| Normal Video | `CameraRecorderService` (CameraX) | Standard single-camera video capture with audio |
| Strict Live camera | `LiveCamera2RecordingService` | Silent Camera2 rolling video segments used by strict matching |
| Strict Live microphone | `LiveMatchedRecordingService` | One native AudioRecord owner; feeds the on-device recognizer and stores synchronized audio |
| Strict Live export | `MatchedRecordingProcessorService.processLive()` | Joins live video/audio, exports accepted matched clips and clean audio |
| Dual Camera | `DualCameraRecordingService` / `ConcurrentDualCameraRecordingEngine` | Simultaneous front/rear capture with a separate compositor and audio path |
| Audio-only recording | `SimpleVoiceRecordingService` | Independent audio-only narration flow |
| Recordings directory | `RecordingFileStore` | Single canonical private recordings location |

Do not collapse the CameraX, Strict Live Camera2 and Dual Camera services into one recorder merely because they all produce video. Their stream, microphone, timestamp and lifecycle contracts are different. A future refactor may share safe utilities, but must preserve these mode-specific contracts.

The table describes distinct implementations retained in the integration branch; it does not declare every mode enabled for the first release. The current product master still gates advanced Strict Matched Clips and Dual Camera release inclusion on scope approval and physical-device verification. Keep their code and tests intact, but do not advertise them as production-ready solely because they compile.

## Branch-by-branch disposition

| Branch | Consolidation disposition |
|---|---|
| `feat/universal-reading-modes` | Its source history is already in the unified baseline; no second merge |
| `feature/matched-audio-video-recording` | Already included in the unified history; live recording path retained |
| `fix/phase-1-voice-speech` | Included in the later Phase 2/unified history; no duplicate merge |
| `fix/phase-2-script-rendering` | Included in the unified baseline; do not merge again |
| `test-base/particle-5b4eab9` | Included in the unified history; no separate merge |
| `feature/universal-speech-recognition-compat` | Selected non-UI capability service, Android bridge, policy tests and compatibility doc imported; screen-only differences deferred |
| `fix/fixed-highlight-scroll-ux` | Backend punctuation timing and tests imported; widget/screen/settings changes deferred |
| `fix/flutter-analyzer-camera-speech` | Older controller/camera/speech/storage implementations are superseded by newer unified code; its old prefix matcher is less conservative than the current exact/preview matcher |
| `fix/flutter-ci-analysis` | No unique commits ahead of main; no source merge required |
| `fix/poco-hyperos2-speech-controls` | Its unique Settings/UI portion is deferred; its bootstrap is an older reduced script and would drop newer native registrations |
| `feat/complete-app-icons-launcher` | Settings/UI/CI-only differences deferred; no non-UI feature found that should replace current implementation |
| `feat/professional-tabler-icons` | Icon widgets and screen-level changes deferred to UI pass |
| `feature/poco-camera-settings` | Script-loader/camera screen UI and its design mockup deferred; no UI source imported |
| `fix/logo-particle-animation-performance` | Logo animation/widget changes deferred to UI pass |
| `docs/audit-report-2026-11-30` | Historical audit retained as a document, not current status |
| `docs/icon-audit` | Historical icon inventory retained as a document, not current implementation |
| `main` | `CHATGPT_MEMORY.md` and `REPOSITORY_AUDIT.md` content retained with current-branch/historical-snapshot corrections; main itself remains untouched |

## Duplicate/obsolete-code findings

- Same `speech_controller_service.dart` blob existed in Phase 1 and Phase 2; the later unified implementation is canonical.
- Same `camera_recorder_service.dart` blob existed in unified-reading and test-base; no duplicate implementation imported.
- Multiple branches modified the same screen/settings/session files; whole-file branch copies are unsafe and were not used.
- Recordings root creation was duplicated between the library and file store; the library now delegates to the file store.
- Saved-video filter preset mapping was duplicated between generated MainActivity and matched export; now centralized in `CameraEffectFactory`.
- The old post-recording batch recognizer had no application caller and was removed. Live Strict Matched Clips remains.

## Verification evidence

- Exact-head GitHub Actions run **47607725190**, commit `385d9c8186995e845fa664a38fa2a36edded6e1d`, passed bootstrap, dependency installation, `flutter analyze`, full `flutter test`, ARM64 release APK build, merged APK permission audit and artifact upload.
- Exact-head GitHub Actions run **47608616757**, commit `80255b8a7d22f6157a9d63dfb7d2bd22c1cfe917`, also passed all the same steps after the shared `CameraEffectFactory` refactor. Neither CI run proves physical-device behavior.
- Static branch/source inspection does not replace physical-device verification.

## Open gates before main

1. Re-run and pass CI on the final documentation + code head.
2. Test on POCO M6 5G / HyperOS: Normal Video with voice recognition active, Strict Live startup/stop/recovery, playback, sharing, lens switching and storage pressure.
3. Verify the installed on-device recognizer's Hindi/English capability. Strict Live requires Android 14+ and a provider that actually supports injected audio, segmented results and word timestamps; the app fails closed when unsupported.
4. Verify Dual Camera only on hardware advertising a concurrent front/rear camera pair; confirm memory use, audio/video sync and clean shutdown.
5. Check camera/microphone ownership in modes that request both Normal Video audio and speech recognition concurrently.
6. Keep all UI branch work separate until the user explicitly starts the UI pass.
7. Do not merge this branch into `main` until the user explicitly approves after all gates are satisfied.

## 2026-12-23 camera source disposition
- `task/SR-2026-12-23-CAMERA-UI-CORRECTIONS-01` @ `9ee31f19`: selective source only; Run #2314 passed and produced APK artifact `17619457479`.
- Ported to canonical target: crop/focus geometry, zoom dial/overlay and related tests; native bootstrap lazy/serialized cleanup.
- Already represented on target: photo capture/library persistence, countdown, aspect/crop settings. Do not duplicate.
- Rejected as whole-file ports: SessionControlBar (contract mismatch) and synchronous Camera2 close (target's deferred cleanup is safer).
- PR #39 is audit-only and dirty/unmergeable (101 commits / 23 files). Keep source branch until target exact-head CI and device QA pass; no deletion.

- Follow-up UI adaptation on canonical target: compact Photo/Video toolbar, expandable D-pad, timer/quality shortcuts and responsive touch targets are integrated with the target controller. Source component was adapted, not wholesale merged. Exact-head CI pending.

## Camera port code-review corrections
- D-pad Play no longer forces Line highlight; preserves current Word/Line setting.
- Dedicated timer icon opens Capture Countdown; elapsed recording duration remains visible.
- Removed unused photo callback.
- Guarded Camera2 start against deferred cleanup races; Dart retries the transient cleanup-pending response.
- Zoom dial has a read-only numeric display, not editable text entry.
- Await exact latest-head CI and device validation before treating this port as complete.

- Further corrections: device-range-aware zoom dial mapping (including low-maximum devices); quality shortcut now opens Camera Settings. Regression coverage added for 1x–4x hardware range.

- Shared Auto Scroll toggle also corrected to preserve the current Word/Line highlight mode.
