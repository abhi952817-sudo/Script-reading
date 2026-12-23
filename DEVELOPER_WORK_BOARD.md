# Developer Work Board — Script Reading

Last updated: 2026-12-23
Active development branch: `integration/merge-readiness-fixes`
Latest known Integration HEAD before this board update: `1c0cb5ee8270e4cf96959c5b4bc672f793e8dc60`
Protected-by-process main baseline: `773cd175b8aa70dd055c72556808c5de3c894eb7`

## Permanent branch policy

Keep exactly two long-lived branches:
- `main`: stable/release branch. No direct development commits.
- `integration/merge-readiness-fixes`: the single consolidated development source of truth.

Use short-lived `task/<Task-ID>-<slug>` branches for independent tasks or parallel developers. They are temporary PR branches, not permanent branches. A task branch must be created from the latest Integration HEAD; if its base goes stale before work starts, refresh/recreate it before editing.

## Coordination rules

- Record a unique Task ID, owner, branch, exact file ownership, scope, dependencies, acceptance criteria and test plan before implementation.
- Do not edit another developer's owned files. Re-check target branch HEAD before every write; preserve all unrelated commits.
- Feature/task branch -> PR to Integration -> CI + review -> Integration merge.
- For main, create a narrowly scoped release PR based on main containing only a completed feature and its full dependency set. Never merge the entire accumulated Integration diff as one release.
- Merge to main only after exact-head CI, relevant device acceptance, review and explicit user approval.
- Small functional UI changes needed to complete an approved feature are allowed. Defer final visual redesign, global icon replacement, broad layout polish and final camera UI pass until feature behavior is stable.
- Do not delete historical branches until their useful work has a recorded disposition and the user authorizes cleanup.
- Test/build success, source review and physical-device acceptance are separate evidence categories.

## Task SR-2026-12-07-A — Exact-head CI verification

- **Owner:** Developer A — current ChatGPT session.
- **Status:** SOURCE CHECKPOINT VERIFIED; follow-up documentation-head CI must be checked after this board commit.
- **Writable paths:** `.github/workflows/dart.yml`, `voice_reader_camera/tool/bootstrap_android.sh`, and coordinator-only progress records.
- **Verified source HEAD:** `777f1cdc21f235ae896769d8816872bbd460c26a`.
- **Evidence:** push run [47731927529](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731927529) and PR run [47731932974](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731932974) completed SUCCESS. Both passed Android bootstrap, dependency install, Flutter Analyze, all Flutter tests, four named Strict Live JVM policy tests, ARM64 release APK build, merged APK permission audit and artifact upload.
- **Boundary:** the four Kotlin tests cover the deterministic error-policy helper only; they do not validate AudioRecord, SpeechRecognizer, Camera2, MediaCodec, Media3 or physical-device lifecycle.
- **Next:** verify the CI run triggered by the current documentation-only head. No application source change is included in the latest branch inventory record.

## Task SR-2026-12-07-B — Strict Live native lifecycle test plan

- **Owner:** Developer B — parallel ChatGPT developer.
- **Status:** READY FOR PICKUP; no pushed report commit is visible.
- **Branch:** `audit/strict-live-native-test-plan-2026-12-07`, currently based on `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd` and two commits behind current Integration.
- **Only writable report:** `voice_reader_camera/docs/audits/strict_live_native_test_plan.md`.
- **Read-only source:** `tool/android/ConcurrentDualCameraRecordingEngine.kt`, `LiveCamera2SegmentEngine.kt`, `LiveMatchedAudioEngine.kt`, `MatchedRecordingProcessor.kt`, Dart call sites and tests.
- **Required output:** lifecycle map; deterministic test seams; stop/timeout/disconnect/callback-after-stop/encoder-muxer failure/duplicate release/background-foreground/partial-output test matrix; confirmed defects separated from unproven risks.
- **Before work:** refresh/recreate from latest Integration and preserve the isolated report path.
- **Prohibited:** runtime engine, Gradle, UI and other task-owned file changes.

## Task SR-2026-12-07-C — Processing recovery test plan

- **Owner:** Developer C — parallel ChatGPT developer.
- **Status:** READY FOR PICKUP; no pushed report commit is visible.
- **Branch:** `audit/processing-recovery-test-plan-2026-12-07`, currently based on `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd` and two commits behind current Integration.
- **Only writable report:** `voice_reader_camera/docs/audits/processing_recovery_test_plan.md`.
- **Read-only source:** `lib/services/recording_library_service.dart`, `test/recording_library_service_test.dart`, processing-folder creation/finalization call sites.
- **Required output:** bounded traversal, symlink handling, counts/bytes, partial files, non-mutation, delete guard, untested boundaries and safe user-confirmed cleanup/retry proposal.
- **Before work:** refresh/recreate from latest Integration and preserve the isolated report path.
- **Prohibited:** user-media move/delete/rename, recovery service/tests/UI changes, automatic resume claims without durable session state.

## Task SR-2026-12-07-D — Coordinator review and release approval

- **Owner:** User — Coordinator / Auditor / Code Reviewer.
- **Status:** WAITING FOR B/C REPORTS AND FEATURE DEPENDENCY PLAN.
- **Scope:** review report PRs; approve implementation follow-ups; review feature-to-main release PRs; authorize main merges.

## Task SR-2026-12-07-E — Branch inventory and two-lane workflow

- **Owner:** Coordinator / Integrator.
- **Status:** DOCUMENTATION RECORDED.
- **Writable files:** `PROJECT_MASTER.md`, `DEVELOPER_WORK_BOARD.md`.
- **Outcome:** recorded 21-branch inventory, the two-long-lived-branch policy, temporary task branches, feature PR to Integration, narrow release PR to main, incremental functional UI allowance and final UI deferral. No app source, UI, PR state or main ref was changed.

## Live branch inventory (2026-12-07)

Current audit checkpoint: main `773cd175b8aa70dd055c72556808c5de3c894eb7`; Integration `777f1cdc21f235ae896769d8816872bbd460c26a` before documentation-only Task E updates. Integration was 779 commits ahead / 0 behind; live compare reported 119 changed paths.

### Unique-work branches — review/port only; no wholesale merge

| Branch | Commits ahead of Integration | Disposition |
|---|---:|---|
| `feat/complete-app-icons-launcher` | 2 | Launcher work already represented; stale settings/workflow changes only |
| `feat/professional-tabler-icons` | 28 | Defer visual icon/UI work to final UI pass; no current-head push CI run returned |
| `feature/poco-camera-settings` | 18 | Old camera screen superseded; loader widget is a partial reference; no current-head push CI run returned |
| `feature/universal-speech-recognition-compat` | 16 | Current Integration has newer equivalent speech/capability architecture; do not re-import wholesale |
| `fix/fixed-highlight-scroll-ux` | 14 | Select only compatible timing/scroll behavior after current contract tests |
| `fix/flutter-analyzer-camera-speech` | 96 | Legacy broad snapshot; no wholesale merge or file replacement |
| `fix/logo-particle-animation-performance` | 6 | Optimization already represented in Integration; candidate CI passed, POCO frame pacing still pending |
| `fix/poco-hyperos2-speech-controls` | 3 | Old settings/bootstrap superseded by current implementation |

Open Draft PRs to Integration: #3, #6, #7, #12, #13, #14, #15 and #16. None is approved for whole-branch merge to main.

### Already represented / historical — no second merge required

- `feat/universal-reading-modes`
- `feature/matched-audio-video-recording`
- `feature/unified-reading-recording-modes`
- `fix/flutter-ci-analysis`
- `fix/phase-1-voice-speech`
- `fix/phase-2-script-rendering`
- `test-base/particle-5b4eab9`
- `docs/audit-report-2026-11-30`
- `docs/icon-audit`

These nine branches have zero unique commits ahead / zero changed paths relative to Integration. This means no extra branch merge is needed; it does not mean every physical/device acceptance item in those features is complete.

### Audit-only branches

- `audit/strict-live-native-test-plan-2026-12-07`
- `audit/processing-recovery-test-plan-2026-12-07`

Both are two commits behind the current Integration and have no report commits visible yet.

### Integration-to-main PR

- PR #17 remains OPEN / DRAFT / NOT MERGED.
- It represents the accumulated 119-path Integration diff, not an isolated feature release.
- Keep it as an audit/tracking PR. Do not merge it as one batch.

## Release gates

1. Feature behavior and dependencies documented with one Task ID and file ownership.
2. Focused unit/widget/native tests plus Flutter Analyze and full Flutter tests.
3. ARM64 release APK build and merged manifest permission audit.
4. Relevant physical POCO M6 5G / Android 15 / HyperOS / 4GB acceptance recorded as PASS/FAIL/BLOCKED; CI is not a substitute.
5. Small functional UI only as required; final visual polish remains deferred.
6. Narrow PR to Integration, then narrow release PR to main with explicit approval.

## GitHub protection note

Current branch metadata reports `main.protected=false`; repository rulesets query returned an empty list. The classic branch-protection endpoint was inaccessible to this connector (403), so verify settings in GitHub UI and enable PR-only protection, required CI checks and review requirements before release merges.


## Task SR-2026-12-22-CAMERA-UI-AUDIT — Camera Reading reference and source audit

- **Owner:** Coordinator / current assistant session.
- **Status:** AUDIT RECORDED; implementation not started.
- **Audited source:** `integration/merge-readiness-fixes`, starting HEAD `27e3491001da36f8d2794dab9317767bd1d81d81`.
- **Reference inputs:** user's APK screenshot; 11-page V3 Glass PDF; all 9 Gallery images on `docs/ui-reference-gallery-2026-12-10`.
- **Observed issues:** CAM-01 bottom controls mix/overlap; CAM-02 idle Pause icon in APK screenshot; CAM-03 bottom action spacing/order; CAM-04 Photo/Video selector placement; CAM-05 Quick menu hierarchy; CAM-06 zoom placement/orientation; CAM-07 top toolbar mismatch; CAM-08 script preview presentation; CAM-09 Script Loader presentation; CAM-10 Android navigation-area clearance; CAM-11 filter/audio-meter/advanced-settings presentation; CAM-12 responsive layout validation.
- **Files to inspect next (no edits yet):** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`, `voice_reader_camera/lib/ui/widgets/camera_background_view.dart`, `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart`, plus camera service/state and focused widget tests.
- **Source evidence:** current `SessionControlBar` uses `Wrap` with labeled actions, unlike the Gallery's compact bottom camera panel. Pause visibility is gated by active Dual Camera or `_cameraService.isRecordingVideo`; source snapshot alone does not explain the idle Pause glyph seen in the APK screenshot. Resolve APK provenance and runtime state before altering pause logic.
- **Acceptance:** controls do not overlap or sit under system navigation; Photo/Video and Quick controls match approved placement; Pause hidden before active recording, Pause shown during active recording, Resume shown while paused, hidden after stop; script loader/preview and zoom placement match approved references; unsupported camera features remain hidden/disabled; verify on target handset as well as CI.
- **Guardrail:** no app source changes, branch merges, branch deletion or APK claims in this audit. Keep findings in existing Markdown files; next step is source/service/test inspection and an implementation plan.

- **Additional reported issues:** CAM-13 Script Paste/Load expand-collapse arrow is missing, misplaced or not visible; CAM-14 standalone red Settings icon should be moved into the top three-dot overflow menu and overflow placed in its correct top position (confirm exact action order against user intent before coding); CAM-15 remove the black bottom panel/background even if shown in a reference image (explicit user override); CAM-16 adaptive layout across phone sizes/aspect ratios/orientations/system insets, with no overlapping, clipped or hidden controls.
- **Additional acceptance:** loader arrow remains visible and correctly placed; Settings opens from top overflow; no black bottom panel; verify compact and large displays and relevant orientations with safe-area/navigation insets.

- **Additional issues:** CAM-17 small blue/dot-like center control changes filters on tap; this is an incorrect interaction mapping. Trace the exact widget and callback before changing it; filter selection should remain in the dedicated Effects/Settings area. CAM-18 left/right swipe should switch Word/Line reading display style; the inspected Camera screen and ScrollingScriptView have no horizontal drag handler. SettingsFilterSheet's 1/2/3-line focus count and filter ChoiceChips are separate controls; preserve existing focusLineMode/focusLineCount/progression/timing behavior.
- **Acceptance:** blue dot control no longer changes filter; filters change only through designated Effects control. Horizontal swipes switch Word/Line style with visible state, without conflicting with camera focus, vertical scroll, script position or recording. Confirm swipe direction mapping against the approved reference/user intent.
- **UI concept requested:** provide a colorful in-chat (not image) Camera Reading mockup for review; show overflow, visible loader arrow, Word/Line switch, dedicated filter access, compact controls, no black bottom panel and responsive layout. Concept only; no app source implementation until approval.


## 2026-12-22 — Camera Reading source audit and revised UX direction

- **Verified Integration HEAD before this documentation update:** `1c0cb5ee8270e4cf96959c5b4bc672f793e8dc60`. The earlier audit note's `27e3491...` is stale; this section supersedes it.
- **References inspected:** V3 Glass PDF pages 5–11; all 8 image references under `docs/ui-references/` on `docs/ui-reference-gallery-2026-12-10` (plus the app logo asset); current Camera Reading Dart source and related tests.
- **No application source changes made.** This update records verified findings and the design boundary only.

### Confirmed current implementation

- `teleprompter_camera_screen.dart` currently uses a standard AppBar titled **Voice Reader**, with conditional Dual Camera, rear torch, lens switch, Share and a standalone Settings icon. It does not have the Gallery's compact camera toolbar or a top overflow menu.
- The body is a full-screen camera preview under a vertical Column: recording status, expandable script editor, loader arrow, status/permission messages, horizontal Zoom and Exposure sliders, expanded `ScrollingScriptView`, then `SessionControlBar`.
- `session_control_bar.dart` renders a black 65%-opacity full-width Container and a labeled `Wrap` of 6–8 actions. This is the direct source of the bulky bottom panel and wrap/reflow behavior; replace its presentation, not the recording/session services.
- The loader arrow already exists and toggles `_isScriptLoaderExpanded`; loading a script already collapses it. The issue is its visual hierarchy/placement and the large expanded editor footprint, not missing toggle logic.
- Pause is conditionally passed through `canPause = _dualCameraService.isActive || _cameraService.isRecordingVideo`. The existing widget test tests only `canPause=true`; it does not assert the idle hidden state or the full camera-screen composition. The APK's idle Pause report therefore remains a runtime/build-provenance discrepancy, not a confirmed defect in this exact source path.
- `ScrollingScriptView` supports normal fading mode and fixed-highlight mode (`focusLineMode`), but neither it nor the Camera screen implements horizontal drag style switching. The 1/2/3-line focus count is a separate setting and must remain independent.
- Color filters are exactly None, Vivid, Warm, Cool and Mono, selected in `SettingsFilterSheet`. The camera tap-focus feedback is a temporary 46px amber ring for 1.1 seconds; it is not a filter selector. No central blue filter button exists in the inspected Integration source.
- Current camera controls/services support video recording, pause/resume, front/rear lens, rear torch, capability-based zoom/exposure, supported FPS/quality/stabilization, aspect ratio and optional Dual Camera. The Camera screen/service contains no still-photo capture path.
- The current branch's camera feature document explicitly excludes HDR/Ultra-HDR photo capture, audio-amplitude visualization, low-light boost and several advanced photo functions. Gallery/PDF visuals for Photo, HDR, Audio Meter and Background Blur are references only; do not present them as working controls unless separately implemented and tested.
- Quick Reader Controls already provide Voice Match vs Auto-scroll, text size, speed and highlight-word count. Camera settings separately provide color filters, capture and advanced settings.

### Revised UX proposal — pending user approval

1. Full-bleed camera preview with safe-area-aware floating controls; no full-width black bottom panel.
2. Compact top glass toolbar: conditional rear torch, Voice Match state, recording timer only while active, and one top-right three-dot menu containing Settings, Quick Reader Controls, Share Script and capability-gated Dual Camera.
3. Visible collapsible Script Loader pill with a clear arrow; expanded editor offers Paste, Import TXT, Format and Load to Screen. Preserve auto-collapse after successful load.
4. Centered readable script overlay with a compact Style selector: **Line/Fade** and **Word Highlight**. Swipe left selects Word Highlight; swipe right selects Line/Fade, following the PDF's left/right switch cue. Keep vertical scrolling and camera tap-to-focus independent.
5. Slim vertical Zoom rail only when the active camera supports zoom; move Exposure adjustment into the camera settings sheet to reduce vertical crowding.
6. Dedicated Effects entry opens the existing five color presets. No center-dot filter cycling. Tap-to-focus remains a short-lived focus indicator.
7. Floating, individually separated bottom actions: Saved Videos, Record, camera switch; Pause/Resume appears only during a successfully active recording. Do not show a Photo/Video selector until still-photo capture exists.
8. Use responsive constraints, SafeArea/system insets, compact touch targets and adaptive spacing for short/tall displays and orientation changes. Keep camera/recording services and persisted settings intact.

### Implementation gates / missing tests

- Add a camera-screen widget test for idle/starting/recording/paused/saving states; specifically assert Pause absent while idle and visible only after recording starts.
- Add tests for both swipe directions, selector state, and preservation of focusLineCount/progression settings; ensure vertical scroll and tap-to-focus remain unaffected.
- Add layout tests at narrow width, short height, large text scale and landscape, including system navigation insets.
- Verify Photo, Audio Meter, Background Blur, HDR and other Gallery-only controls remain absent/disabled until real implementations exist.
- Build and test the exact Integration HEAD on the target handset. CI/widget tests cannot confirm camera hardware, preview overlays or actual APK provenance.

- **Status:** source/reference audit complete; revised in-chat concept prepared; implementation remains NOT STARTED pending approval.


## Task SR-2026-12-22-CAMERA-UI-IMPLEMENT-01 — Approved Camera Reading UI

- **Owner:** Coordinator / current assistant session.
- **Branch:** `integration/merge-readiness-fixes`; base HEAD `4775f6f9067190d1ad19a85e9fe55a0b4ae17064`.
- **Scope:** implement the user's final 1028×1803 Camera Reading reference in the existing Camera screen, session toolbar, camera settings sheet and focused tests. No new report files or new feature branch.
- **Writable paths:** `teleprompter_camera_screen.dart`, `session_control_bar.dart`, `camera_background_view.dart`, `settings_filter_sheet.dart`, their existing focused tests, `PROJECT_MASTER.md`, and this board.
- **Acceptance:** full-bleed preview; no AppBar or opaque bottom panel; fixed top Flash/Mic/Timer/HD/Settings; loader arrow directly under timer; centered script; Word/Line dots with left/right swipe; Filter and Color Grading/Blur positions kept on the lower shared row; Photo/Video row replaced by D-pad when expanded; Three Dots opens camera Quick Settings; Gallery/Record/Pause/Resume/Front-Rear bottom controls; responsive safe-area layout; no duplicate front/rear control; unsupported actions clearly unavailable.
- **Capability boundary:** existing video recording, pause/resume, lens switch, filters, tap-focus, zoom/exposure, quality/FPS/stabilization and saved recordings are reused. Still-photo capture, segmentation-based Background Blur and real-time Auto/Manual Color Grading are not present in the Android source and must not be represented as working.
- **Status:** UI implementation committed and exact-head CI verified. Physical-device acceptance remains separate.
- **Exact-head CI:** Run [#2266](https://github.com/abhi952817-sudo/Script-reading/actions/runs/51093867576), commit `09ca2787ec5189df2d11f971256e097b309bcfca`: Flutter Analyze PASS; Flutter Unit Tests PASS; four Android JVM tests PASS; ARM64 release APK PASS; merged-manifest permission audit PASS; artifact upload PASS.
- **APK:** `voice-reader-camera-arm64-apk`, 14,791,764-byte artifact; extracted APK SHA-256 `6e7a3db639c727c28a9b38dfd4e7d23dcdf130663f90cd56be6adc723254c280`.

- **Final source checks:** Three Dots opens Camera Quick Settings; bottom-left `«` opens the existing filter selector; D-pad replaces the Photo/Video/Three-Dots row; Word/Line swipe, saved countdown and local persistence are wired. All changes are in existing files.
- **Capability limits:** Photo capture, segmentation Background Blur, Auto/Manual Color Grading and multi-script Script Book are not implemented in this branch. Their UI entry points must remain unavailable/informative until their backends exist.
- **Device QA:** not yet run on the target Android handset; CI verifies code/tests/build, not camera hardware or touch feel.


## Task SR-2026-12-23-CPU-FIRST-ANDROID-01 — Adaptive Android device capabilities
- **Reference device:** POCO M6 (reported 4GB RAM; exact variant, chipset, Android/API and firmware must be read from the handset during QA). The product target is one APK for supported Android devices worldwide, across POCO, Xiaomi/Redmi, Motorola, Samsung, realme, OnePlus, vivo, OPPO, Honor, Pixel and other brands. Do not infer hardware from brand. RAM values are test cohorts, never hard feature cutoffs; no app-defined maximum RAM tier.
- **Product target:** one APK across Android phones, from the 4GB reference device to 8GB, 16GB and higher-memory models. The app inspects each device and enables only the features that its actual hardware, OS, current resource state and tested app backend support.
- **No fixed RAM-only tiers:** 4/8/16/32GB labels are coarse hints, not feature guarantees. Use per-feature capability decisions. A fast 4GB phone may support a camera mode that a slower 8GB phone cannot; a 16GB phone still cannot use a missing camera lens or unsupported encoder profile.
- **RAM evidence:** native Android `ActivityManager.MemoryInfo.totalMem/availMem/lowMemory/threshold`, `ActivityManager.getMemoryClass()`, app heap limits and `ComponentCallbacks2.onTrimMemory`. Treat `totalMem` as kernel-accessible physical memory; do not count storage-backed virtual RAM/RAM Plus as equivalent physical RAM. Re-check available memory before expensive work and react to trim callbacks rather than frequent polling.
- **Platform performance:** query Jetpack Core Performance / Media Performance Class when available, Android API level and ABI. Performance class is a useful declared baseline, not a substitute for checking actual camera/codec combinations.
- **Camera capabilities:** enumerate front/back/ultra-wide/telephoto logical and physical cameras, zoom range and active lens metadata where supported; query CameraX-supported output sizes and use-case combinations. Bind Preview, ImageCapture, VideoCapture and any optional ImageAnalysis in one compatible camera session; do not create a competing CameraX owner.
- **Encoder capabilities:** query each relevant `MediaCodecInfo.VideoCapabilities` size/rate support and supported performance points; test the selected encoder profile. Never show 4K/60/codec claims solely because the phone advertises a camera resolution.
- **Runtime state:** monitor available RAM/low-memory callbacks and Android thermal status. If memory pressure or thermal throttling rises, reduce optional analysis frame rate/resolution, pause optional effects, and preserve core preview/recording/reading. Do not terminate a user's recording abruptly.
- **Feature policy:** baseline reading, scripts, audio and standard camera capture remain available wherever the underlying Android feature exists. Higher-cost effects, concurrent cameras, advanced capture modes and background blur are enabled independently only after capability + implementation + stability checks. Unsupported items are hidden/disabled with a short reason; never fake support.
- **CPU-first:** app-side inference and image processing must have a CPU-capable path. GPU/NPU/DSP acceleration may be an optional backend only. The ordinary Android camera/Flutter display pipeline may internally use system graphics; this policy does not claim zero GPU activity.
- **AI/blur:** no always-on AI. CPU segmentation/background blur remains optional and must pass sustained CPU, RAM, latency, battery and thermal tests on the 4GB POCO M6 reference before being enabled there. On stronger devices, enable only after their own feature checks.
- **Export:** high-quality / compressed / AI video export is the final phase, with CPU-aware scheduling, disk-space preflight, progress/cancel, original preservation and thermal/memory safeguards.
- **Audit sequence:** (1) capability inventory service + test matrix; (2) preview geometry/focus; (3) photo resolution/orientation/EXIF; (4) video encoder/resolution/FPS/bitrate; (5) zoom/physical lens; (6) filters/photo parity/CPU cost; (7) blur feasibility; (8) camera/audio lifecycle; (9) processing recovery/storage; (10) responsive UI; (11) multi-device performance; (12) export last.
- **Acceptance devices:** POCO M6 / reported 4GB reference first (exact model to be confirmed), then representative Android devices with 8GB and 16GB+ RAM, including different chipsets and Android versions. Record device model, OS/API, RAM, ABI, Media Performance Class, camera IDs/characteristics, encoder profiles, thermal behavior, test duration and PASS/FAIL/BLOCKED.
- **Official evidence:** Android memory APIs; Jetpack Media Performance Class; CameraX resolution/use-case negotiation; MediaCodec video size/rate/performance points; Android thermal status; Flutter platform channels. Sources are linked in the task research notes and this conversation.
- **Current repo gap:** existing code has a Camera2 frame-rate probe and concurrent-camera capability service, but no unified device capability profile for physical RAM/available RAM, performance class, thermal state, per-feature decisions and dynamic downgrade. Existing frame-rate probe only checks AE FPS ranges, not the full encoder size/FPS combination.
- **Status:** adaptive policy and audit sequence documented. No app source/dependency changed in this correction. Next implementation is a small native capability-report bridge plus Dart feature-decision tests; do not add feature backends before capability inventory is proven.


## 2026-12-23 — Universal Android + on-device AI research plan

**Product scope correction:** the previous Samsung reference was a speech error. POCO M6 is the user's test handset, not the product's device limit. Ship one Android APK for the broadest practical range of supported Android phones worldwide. Do not impose a maximum RAM tier. 4GB, 6GB, 8GB, 12GB, 16GB, 24GB and 32GB+ are QA cohorts only, not feature gates. Device API, current memory pressure, CPU/ABI, actual camera/codec support and thermal state determine each feature.

### Product order — do not change the sequence

1. **Phase 1 — fix existing mistakes first.** Close known UI, camera geometry, recording/audio, voice-follow, storage/recovery, permission/privacy, lifecycle and responsive-layout defects. Do not start new AI features until regression and POCO M6 device acceptance pass.
2. **Phase 2 — common features + lightweight smart features.** Finish reliable platform-native functions that work on the widest device range. Add low-cost intelligence only where it has broad support: capability-aware controls, stable speech-follow, text/script helpers, simple automatic camera behavior and deterministic effects. Prefer Android APIs and small CPU-capable models.
3. **Phase 3 — optional advanced smart/AI features.** Add local LLM assistance, face tracking, segmentation blur, advanced audio and other compute-heavy options only on devices that pass a per-feature benchmark. Download model packs on demand; do not bundle large weights in the base APK.
4. **Phase 4 — final export (last).** High-quality, compressed and AI-assisted video export follows capture, lifecycle, storage and device-profile stability. Preserve originals until output verification succeeds.

### AI architecture decision

There is no single lightweight model that is best for every task. A general LLM is not a substitute for streaming speech recognition, face landmarks, image segmentation or video codecs. Use one shared **AI Manager / Model Registry** that routes each task to a specialist backend:

- Text/script reasoning: optional local LLM.
- Live speech-follow: streaming ASR + voice activity detection + script alignment; do not use an LLM in the real-time loop.
- Face tracking/framing: face detector/landmarker.
- Background separation: image segmentation mask.
- TTS: Android TextToSpeech first; check locale and whether the chosen voice requires network.
- Basic exposure, focus, white balance, timer, zoom and color presets: platform camera controls / deterministic processing, not an LLM.

Every model record must include task, exact model/version, source URL, code license, separate weight license, model-card URL, attribution, file size, quantization, ABI/API requirements, input shape, CPU/GPU/NPU backends, measured peak RAM/latency/thermal cost, SHA-256 and update policy. Never assume the runtime's license also licenses model weights.

### Candidate stack and license review

| Area | Candidate / evidence | License and use decision |
|---|---|---|
| General on-device LLM | Google LiteRT-LM Kotlin API; Android/JVM API is marked stable and runtime supports Gemma, Llama, Phi and Qwen families. CPU/GPU paths are documented. | LiteRT-LM runtime Apache-2.0. Model license is separate. Evaluate an Apache-2.0 Qwen3-0.6B quantized artifact first; Qwen3-1.7B is a higher-capability comparison, not a default. Verify a distributable, tested .litertlm artifact and its model card before shipping. Download on demand; model files may be hundreds of MB or more. |
| LLM weight candidate | Official Qwen3 model cards list 0.6B and 1.7B models under Apache-2.0; Qwen3 family includes multilingual text models. | Open-weight model candidate, not a promise of good Hindi/Hinglish output or acceptable 4GB latency. Benchmark prompt quality, memory, cold start, battery and thermal behavior on POCO M6 and stronger phones. Use only short script tasks, never camera-frame processing. |
| Vendor on-device GenAI | ML Kit GenAI uses Gemini Nano through Android AICore. Its supported-device list is curated and does not include POCO M6. APIs have additional terms. | Useful optional integration when runtime support is reported by the device; not the universal baseline and not the chosen open-weight fallback. Always detect support and fall back. |
| Vision runtime | LiteRT CompiledModel; official segmentation sample documents CPU/GPU/NPU inference. LiteRT Android 2.5.0 lists API 24 as minimum. | LiteRT Apache-2.0 runtime. CPU path is mandatory; accelerator is optional and must be tested on each supported backend. Keep core app available below an AI runtime's minimum API, even if AI is disabled. |
| Face tracking | MediaPipe Face Landmarker Android task; 478 3D landmarks and optional 52 blendshape scores; live-stream mode is asynchronous and drops frames when busy. | MediaPipe repository code Apache-2.0. Verify the exact downloaded task/model bundle's license and model card separately. Phase 3 only; one face, reduced input size/rate, CPU benchmark and graceful disable. |
| Background blur | MediaPipe Image Segmenter Android task to create category/confidence masks; LiteRT CPU-capable segmentation path. | Code/runtime license does not automatically settle model-file rights. Audit model card and redistribution terms. Phase 3, opt-in, low-resolution mask and temporal smoothing; never block or corrupt recording if inference falls behind. |
| Live Hindi speech-follow | Prototype Android on-device SpeechRecognizer only after API 31's isOnDeviceRecognitionAvailable check. Offline fallback candidates: Vosk Hindi small model or a sherpa-onnx streaming model. | Android system recognizer is system/vendor supplied; ordinary SpeechRecognizer may stream audio remotely, so never treat it as offline. Vosk API is Apache-2.0; listed Hindi small model is 42MB / Apache-2.0. Vosk's published Hindi benchmark WER is 20.89 (IITM) / 24.72 (MUCS), so real-script accuracy must be tested before selection. sherpa-onnx code is Apache-2.0 and supports Android/offline streaming ASR, VAD, TTS and alignment; each downloaded model needs its own license check. |
| Recorded-file transcription | OpenAI Whisper multilingual speech-recognition model. | Code and model weights MIT per official repository. Better treated as optional post-recording transcription/translation; its default pipeline processes audio in sliding 30-second windows and is not the first choice for low-latency live-follow on a 4GB handset. |
| TTS | Android TextToSpeech API. Check isLanguageAvailable and Voice.isNetworkConnectionRequired for the selected voice. | No bundled model required for the baseline; actual voices and offline availability depend on installed TTS engine/data. Do not claim all languages work offline. |
| Alternative runtimes | ONNX Runtime Mobile; ExecuTorch. | ONNX Runtime MIT; ExecuTorch BSD 3-Clause. Keep as evaluated alternatives, not automatic extra dependencies. ExecuTorch Android Java/Kotlin task APIs are documented as experimental; stable C++ runtime requires more native integration. Avoid shipping multiple overlapping runtimes unless a measured model need justifies the APK/RAM cost. |

### Runtime capability architecture

Create a single native Android capability report and a Dart feature-decision registry. Each feature must pass four independent gates: (a) Android/API and hardware capability, (b) an implemented backend, (c) current runtime budget/stability, and (d) permission/user/privacy state. Return AVAILABLE, UNAVAILABLE or TEMPORARILY_PAUSED with a short reason; never infer support from brand or RAM alone.

Profile at startup and re-check before expensive work / after relevant system callbacks:
- RAM: ActivityManager.MemoryInfo totalMem, availMem, lowMemory and threshold; app memoryClass/heap; ComponentCallbacks2 trim-memory events. Treat totalMem as kernel-visible RAM. Do not count RAM Plus/storage-backed swap as physical RAM.
- Platform: SDK/API, supported ABIs, performance class (supplemental only; 0 means not declared), camera/codec framework availability.
- Camera: enumerate logical/physical camera IDs, lens facing, zoom range/active lens, output sizes and concurrent use-case combinations. Let CameraX negotiate supported resolution; bind all concurrent use cases in one camera lifecycle/session.
- Video: inspect MediaCodec codec profile, bitrate range and areSizeAndRateSupported(width,height,fps). AE FPS ranges alone do not prove the encoder can sustain a selected resolution/FPS pair.
- Runtime state: thermal status/listener, low-memory callbacks, available storage and app foreground state. Degrade optional analysis only; do not change quality abruptly or stop an active user recording.
- Execution: CPU backend always considered first. Test optional GPU/NPU delegate independently; fall back to CPU only when benchmark passes. If CPU cannot meet a feature's safety/performance budget, disable that optional feature instead of silently requiring an accelerator.

Avoid constant memory polling. Use callbacks plus bounded re-checks at startup, feature start, camera switch, model load and export preflight. For real-time vision, use asynchronous processing, reusable buffers and a latest-frame queue/drop-stale policy; never let inference backlog delay camera/recording callbacks. Keep one camera lifecycle owner.

### Phase 1 — known defect closure (no new AI dependencies)

| Task ID | Scope | Acceptance evidence |
|---|---|---|
| SR-2026-12-23-BUG-AUDIT-01 | Refresh current Integration source, APK provenance, open reports and all user-reported defects; map each issue to owner/file/test. | Every known defect marked confirmed, disproved or device-only; no duplicate report file. |
| SR-2026-12-23-CAMERA-GEOMETRY-FIX-01 | Preview FIT/FILL/aspect ratio, rotation, front mirroring, focus-coordinate mapping, landscape recording dimensions and orientation metadata. | Unit/widget tests for geometry plus POCO M6 physical portrait/landscape/rotation test; verify encoded MP4 metadata. |
| SR-2026-12-23-RECORDER-LIFECYCLE-FIX-01 | Camera/AudioRecord/SpeechRecognizer/MediaCodec/MediaMuxer stop, pause, lens-switch, background/foreground, permission loss, timeout and close races. | Deterministic native tests for success/failure/duplicate callbacks; no main-thread long waits/ANR; files remain playable. |
| SR-2026-12-23-PHOTO-PIPELINE-FIX-01 | Still-photo capture and photo/video resolution/orientation/EXIF/JPEG validation, only where the implementation exists or is explicitly added as a Phase-2 feature. | Capture/decode tests, EXIF and actual pixel dimensions, no recording conflict, private storage verification. |
| SR-2026-12-23-VOICE-FOLLOW-FIX-01 | Fix recognition pause/stop/drift, repeated partial results, locale fallback, script matching, mic lifecycle and offline/network behavior. | Hindi, English and code-mixed scripts; no silent network fallback; stable word pointer and permission recovery on POCO M6. |
| SR-2026-12-23-STORAGE-RECOVERY-FIX-01 | Validate media tracks/duration/decode before cleanup; disk-full/corrupt/truncated/interrupted processing and bounded recovery scan. | Originals retained until verified output; no symlink/path escape; restart and low-storage tests. |
| SR-2026-12-23-PRIVACY-ADS-FIX-01 | Consent order, ad initialization/request gates, permissions, SDK data disclosures, script/media isolation and network audit. | UMP gating tests, merged-manifest review and network test with dummy content; disclosure matches actual data flow. |
| SR-2026-12-23-RESPONSIVE-QA-01 | Camera/Home/Reader controls at narrow, short, large text, landscape, gesture navigation and different aspect ratios. | No clipping/overlap/touch conflicts; POCO M6 plus representative small/large Android devices; exact APK hash recorded. |
| SR-2026-12-23-BASELINE-CI-01 | Full regression after each defect batch. | Flutter format/analyze/tests, native JVM/instrumentation tests, release APK, manifest/dependency audit and exact-head CI all PASS; device QA recorded separately. |

### Phase 2 — broad-support features + lightweight intelligence

| Task ID | Scope / implementation boundary |
|---|---|
| SR-2026-12-23-DEVICE-PROFILE-02 | Native capability report + Dart model, feature registry, reasons, dynamic downgrade and policy unit tests. Build this before optional feature backends. |
| SR-2026-12-23-CAMERA-BASE-02 | Reliable single-camera still/video, flash, front/back, exposure/focus/white balance, zoom, timer, supported resolutions/FPS/bitrate/stabilization; never advertise unproven hardware support. |
| SR-2026-12-23-VOICE-MATCH-LITE-02 | System on-device recognizer when available; otherwise an explicitly downloaded/installed offline model. Add VAD, Unicode/script normalization, partial-result smoothing and monotonic fuzzy script alignment. Compare Vosk Hindi small vs sherpa-onnx before selecting one. |
| SR-2026-12-23-SCRIPT-TOOLS-LITE-02 | Rule-based script formatting, text cleanup, line/word counts, reusable scripts and local search without an LLM. |
| SR-2026-12-23-TTS-BASE-02 | TextToSpeech locale/voice checks, expose offline status, and keep unavailable languages clear. |
| SR-2026-12-23-EFFECTS-BASE-02 | Deterministic lightweight color presets and camera auto controls; ensure preview and saved media are consistent. No AI claim. |

### Phase 3 — opt-in advanced AI, device-gated

| Task ID | Scope / gate |
|---|---|
| SR-2026-12-23-LLM-LOCAL-03 | LiteRT-LM Android Kotlin prototype with quantized Qwen3-0.6B; compare 1.7B on stronger devices. Script rewrite/summary/outline only. Download on demand, show size, verify hash/license, allow delete, offline after download. POCO M6 test must pass memory/latency/thermal/battery gates or feature stays off there. |
| SR-2026-12-23-FACE-LANDMARK-03 | MediaPipe Face Landmarker for optional framing/face tracking; CPU path, lower input rate/resolution, single face, no blocking. Model license and sustained 4GB behavior required. |
| SR-2026-12-23-BACKGROUND-SEGMENT-03 | MediaPipe Image Segmenter for optional background mask/blur; test mask edges, hair/lighting, motion, dropped frames, CPU time, memory, battery and heat. Do not promise support until physical tests pass. |
| SR-2026-12-23-AUDIO-SMART-03 | Optional offline enhancement/VAD/alignment using a licensed sherpa-onnx model; keep live capture stable and allow disabling each effect. |
| SR-2026-12-23-MODEL-LEGAL-QA-03 | Third-party notice per runtime and per weight file, model cards, attribution, redistribution/commercial-use rights, version/hash, update and removal. No model ships until legal review is complete. |

### Phase 4 — export last

| Task ID | Scope / gate |
|---|---|
| SR-2026-12-23-EXPORT-PROFILE-04 | Shared export profiles based on verified encoder capabilities, bitrate, resolution, FPS, storage and thermal budgets. |
| SR-2026-12-23-EXPORT-RELIABILITY-04 | Background/cancellable processing, progress, disk preflight, crash recovery, original preservation and independent MP4 track/duration/dimension/decode validation. |
| SR-2026-12-23-EXPORT-AI-04 | Any AI upscale/denoise/compression only after ordinary export passes all supported-device tests. This remains the final feature group. |

### Device test matrix and release gates

- Reference: POCO M6, reported 4GB RAM. Record exact variant/build/API/ABI, RAM, free memory, camera characteristics, codec list and thermal state before interpreting results.
- Coverage cohorts: low-memory Android, 4GB, 6GB, 8GB, 12/16GB and 24/32GB+ devices; a mix of Qualcomm, MediaTek, Exynos, Tensor, Unisoc and other SoCs; multiple OEM skins and Android API levels. These are sampling strata, not minimum/maximum claims.
- Record per feature: available/disabled reason, startup and cold-load time, average/peak RAM, CPU %, latency/FPS, dropped frames, audio-follow drift, battery drain, thermal change, storage use and crash/ANR.
- Test long sessions, camera switching, background/foreground, low storage, low memory, thermal stress, missing model/network, revoked permission and model deletion.
- Core reading/script/audio/standard camera behavior must remain available when AI is unsupported. Optional features fail closed and explain why.
- CI PASS is not physical-device PASS. No Phase 2/3 implementation starts until Phase-1 defects and target-device acceptance are closed. No main merge without exact-head CI, review and user's explicit approval.

### Official source register (checked 2026-12-23)

- Android memory / MemoryInfo: https://developer.android.com/reference/android/app/ActivityManager.MemoryInfo
- Android memory management / trim callbacks: https://developer.android.com/topic/performance/memory
- Android performance class: https://developer.android.com/reference/android/os/Build.VERSION#MEDIA_PERFORMANCE_CLASS
- Android thermal status: https://developer.android.com/reference/android/os/PowerManager#getCurrentThermalStatus()
- CameraX resolution and concurrent use cases: https://developer.android.com/media/camera/camerax/configuration
- Camera2 logical/physical camera capability: https://developer.android.com/reference/android/hardware/camera2/CameraCharacteristics
- MediaCodec size/FPS support: https://developer.android.com/reference/android/media/MediaCodecInfo.VideoCapabilities#areSizeAndRateSupported(int,int,double)
- Android on-device speech support: https://developer.android.com/reference/android/speech/SpeechRecognizer#isOnDeviceRecognitionAvailable(android.content.Context)
- Android TTS voice/network support: https://developer.android.com/reference/android/speech/tts/Voice#isNetworkConnectionRequired()
- LiteRT Android API/version and CPU/GPU/NPU: https://developers.google.com/edge/litert/android
- LiteRT-LM source / Apache-2.0 / Kotlin API: https://github.com/google-ai-edge/LiteRT-LM and https://github.com/google-ai-edge/LiteRT-LM/blob/main/docs/api/kotlin/getting_started.md
- Qwen3 0.6B / 1.7B model cards: https://huggingface.co/Qwen/Qwen3-0.6B and https://huggingface.co/Qwen/Qwen3-1.7B
- ML Kit GenAI support and AICore terms: https://developers.google.com/ml-kit/genai
- MediaPipe Face Landmarker / Image Segmenter: https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker and https://developers.google.com/edge/mediapipe/solutions/vision/image_segmenter
- Vosk Hindi model size/accuracy/license: https://alphacephei.com/vosk/models
- sherpa-onnx Android/offline tasks and Apache-2.0: https://github.com/k2-fsa/sherpa-onnx
- Whisper MIT code+weights: https://github.com/openai/whisper
- ONNX Runtime Mobile / MIT: https://onnxruntime.ai/docs/get-started/with-mobile.html and https://github.com/microsoft/onnxruntime/blob/main/LICENSE
- ExecuTorch Android and BSD license: https://github.com/pytorch/executorch/blob/main/docs/source/using-executorch-android.md and https://github.com/pytorch/executorch/blob/main/LICENSE

**Status:** research and phased plan documented only. No app source, dependency, model weight, camera behavior, runtime or branch merge changed. Next action after plan review: execute Phase 1 defect tasks only.


### Repository integration points verified against current task branch

- Android host project is regenerated by voice_reader_camera/tool/bootstrap_android.sh. It sets minSdk 24 (Android 7) and compileSdk 36; the current LiteRT 2.5.0 Android package also lists minSdk 24. This is a compatibility match, not approval to add the dependency before a prototype.
- Do not hand-edit generated android/ files. Place native Kotlin source under voice_reader_camera/tool/android/ and add copy/Gradle/manifest changes to bootstrap_android.sh so CI regeneration retains them.
- Current pubspec already includes camera ^0.12.2, speech_to_text ^7.5.0, google_mlkit_language_id ^0.14.0, google_mobile_ads ^9.2.0 and existing media/file packages. No LiteRT, LiteRT-LM, MediaPipe, Vosk or sherpa-onnx runtime/model is currently declared. Do not add a second ML runtime without proving a need and measuring APK/RAM impact.
- Current CameraRecordingCapabilityService calls the native CameraRecordingCapabilityProbe. The probe reads Camera2 CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES and the Dart layer filters 24/30/60 FPS. This is not proof that MediaCodec can encode a specific resolution+FPS+bitrate combination; Phase 1/2 must query MediaCodec VideoCapabilities and validate a real recording.
- Current ConcurrentCameraCapabilityProbe checks Android 11/API 30+ concurrent front/rear camera IDs and lists MediaCodec output sizes. Its own comment says this is only a capability preflight; actual dual-stream size/FPS session compatibility still requires a bind/configure test. Keep dual camera optional.
- Current Dart DualCameraCapabilityService requires both advertised support and captureImplemented. This pattern is useful, but there is no unified report for RAM, app heap, ABI, Media Performance Class, thermal state, codecs and per-feature dynamic decisions.
- The ordinary speech_to_text package is already in the app, but the Android provider may not be offline on every handset. Offline behavior must be positively established with API/provider checks and tested without network before the app advertises offline Voice Match.
- Current native probes are bootstrapped through tool/android/ConcurrentCameraCapabilityProbe.kt and embedded platform-channel registration in bootstrap_android.sh. New capability classes must follow the same source-of-truth/bootstrap path and receive native JVM tests.
