## SR-2026-12-30 Normal Video pipeline audit
- **Source finding:** Countdown completes in `_toggleRecord`, then `_startRecordingSession` requests Camera + Microphone, reinitializes CameraX with audio, and calls `startVideoRecording()`. UI recording state + duration stopwatch start only when `CameraRecorderService.isRecordingVideo` becomes true.
- **Confirmed silent-failure path:** `CameraRecorderService.startVideoRecording()` returns without error when controller is null/uninitialized. The screen has no `else` status/error for this false postcondition. Therefore this path produces exactly “countdown ends; no recording indicator/timer/error”. It is a proven code defect, but whether this condition occurs on the user's phone is not yet proven.
- **Lifecycle race to instrument:** app background handling can dispose CameraX while recording startup is in flight; lifecycle and capture have separate queues, while the service serializes native camera operations. Check controller identity/initialized state immediately before and after start, plus lifecycle transitions.
- **Stop/save flow:** Normal Video Stop calls CameraX `stopVideoRecording()`, then persists its returned cache file into app-private `recordings/`; storage currently checks existence/non-zero length, not MP4 playability/duration. Library indexing is a later stage. No device evidence yet reaches this stage.
- **Coverage gap:** current service tests fake a permanently initialized controller and a successful start; no test covers null/uninitialized controller or screen-level Countdown→start→recording-state transition. No code changed in this audit.
- **Branch review:** current canonical branch `task/SR-2026-12-16-new-ui-feature-completion` HEAD `f3a489e`; compared Camera correction, photo-recovery, matched-recording and countdown branches. They are divergent/behind; no safe whole-file port. Run #2452 passed all four CI jobs on code SHA `c0996c6`; Run #2458 for current docs HEAD is pending. Device test remains required.
- **Next:** add a failing service regression test for null/uninitialized controller; make the service fail loudly rather than silently return; add screen postcondition/status coverage and lifecycle-race diagnostics; then run focused/full tests, Analyze, Android JVM, exact-HEAD ARM64 APK/manifest, and verify front/rear preview + video on phone. Keep preview rendering as a separate issue.

## SR-2026-12-30 camera report correction
- User clarified Camera permission is present and allowed; earlier absence report was mistaken. Current device symptoms: photo is saved and visible in Gallery, but live preview remains black; Video button/recording does not work. Treat preview initialization/rendering and Normal Video start/finalization as separate defects. Relevant source paths: `_initCamera` / `CameraRecorderService.initCamera` / `CameraBackgroundView`; `_startRecordingSession` / `CameraRecorderService.startVideoRecording` / `_stopAndFinalizeRecording`. No root cause or code fix verified; request exact on-screen status/error when Video is tapped. Do not make a permission-only fix.

## SR-2026-12-26-CAMERA-RESPONSIVE-UI-01 — Blueprint-exact Camera Reading + Android responsive audit
- **2026-12-30 device regression reported — BLOCKED pending runtime evidence:** User reports Run #2452 APK shows black preview on both front/rear and camera settings controls appear ineffective. Source audit: `CameraBackgroundView` intentionally renders black while controller is null/uninitialized/no preview size; `_initCamera` stores initialization errors only in session status. `CameraFeatureControls` adds the unwanted Word/Line dots + unavailable Blur/Color Grading row; bottom double-arrow currently opens a bottom filter sheet, not the requested side panel. Camera settings callback persists changes and reinitializes for lens/video quality/FPS/stabilization, but no device evidence identifies why the preview failed. Next: obtain camera permission state and exact runtime status/log before changing initialization; then fix preview first, remove duplicate middle row, relocate existing filter sheet to side panel, and test every real settings action. No code change in this audit.
- **Latest implementation checkpoint (2026-12-26):** code HEAD `8f19f07`. Applied the supplied screenshot's transparent top HUD with centered timer and visibly unavailable HDR label; moved the two-dot Line/Word + Background Blur/Color Grading row below the script viewport; restored the D-pad arrow below Photo/Video; added SafeArea handling for HUD content and display cutouts. Existing CameraX, Camera2 Texture and dual-camera previews share `CameraPreviewFrame`; still photos use the selected frame exporter with original-photo fallback, and video export already forwards the same aspect/crop settings. Blur, Color Grading and HDR remain unavailable, not simulated.
- **Tests added/updated:** `session_control_bar_test.dart` covers height metrics, two-dot/effect control semantics, and D-pad position; `camera_recorder_service_test.dart` covers photo-frame export/fallback; `video_filter_export_service_test.dart` covers native export arguments; `scrolling_script_view_test.dart` verifies Camera can hide the empty-script prompt while other readers retain it; `compact_camera_settings_sheet_test.dart` verifies the photo-frame capability note. **Exact-HEAD CI is not verified:** latest run `#51946103474` is pending behind the branch's serialized Actions queue. An older run on `5300b1b` has Analyze/focused UI, full Flutter tests and native JVM tests passed; its ARM64 APK build is still running and does not verify current commits. Physical-device and final APK checks remain open.
- **Status:** PARTIAL — screenshot-aligned HUD, script/feature row, D-pad position, safe-inset handling, Camera-only empty-placeholder suppression and still-photo capability text are implemented. Exact-HEAD CI remains queued; complete-screen size/orientation acceptance, ARM64 APK from the latest code, and physical-device verification are still open.
- **Branch / baseline:** default branch `task/SR-2026-12-16-new-ui-feature-completion`; UI commit `557f652488788dbfddb3ee8983df9bfbe1398af3`; docs HEAD at task start `ce79db4cc838fa090dac3b66d4081ad1c4e8d37d`.
- **User-approved scope:** match the supplied full-screen Camera Reading blueprint; remove only the unwanted top black toolbar capsule; retain its icons/actions; keep the expandable Script Loader dark/transparent; preserve separate aspect-ratio letterbox bars; align center script/highlight/filter/adjustment and lower Photo/Video, overflow, gallery, record and lens controls. Preserve all existing camera, recording and settings behavior.
- **Responsive acceptance:** test compact/regular/large widths and short/tall heights; portrait/landscape; system insets, cutouts, navigation areas, font scaling; expanded/collapsed loader and D-pad; Photo/Video and recording states; 9:16, 16:9, 1:1 and Original. No clipped, overlapping, unreachable or obscured controls; reserve safe edge space where needed; never stretch preview or desync capture ratio.
- **Initial source findings:** `teleprompter_camera_screen.dart` uses a fixed 76dp spacer before the loader, a top toolbar at top=10/left=14/right=14 with 54dp height and width-only 340dp compact threshold; body is a Stack with a Column plus Positioned toolbar. Existing tests exercise `SessionControlBar` at 240x420 with 2x text, but do not pump the complete camera screen across a size/orientation matrix. `CameraBackgroundView` uses BoxFit.cover and black backing; preserve crop/letterbox behavior until capture/preview matching is verified.
- **Branch review:** `task/SR-2026-12-23-CAMERA-UI-CORRECTIONS-01`, `feature/poco-camera-settings`, `fix/SR-2026-12-12-camera-ui-guards`, `fix/restore-camera-photo-capture-2026-12-23` and Integration were compared against default. These are substantially divergent/behind; inspect individual useful changes and tests, never wholesale-port a screen.
- **Plan:** (1) map every visible icon to handler and reference position; (2) trace layout constraints and preview/capture aspect logic; (3) add failing responsive regression tests first; (4) smallest adaptive changes in existing screen/widgets; (5) recheck every handler and camera state; (6) focused/full Flutter, Analyze, Android JVM, ARM64 APK/manifest CI; (7) physical-device checks; (8) code review and update this task with exact evidence.
- **Rules:** no new branch/worktree, duplicate screen/service, or new Markdown report; update this board and `PROJECT_MASTER.md` only. `DEVELOPER.md` is absent from the current default-branch tree; existing project rules in the master/board remain the available source of truth.
- **Latest baseline CI:** Run [#2398](https://github.com/abhi952817-sudo/Script-reading/actions/runs/51933480368) on `557f652`: all four jobs succeeded (Analyze/focused UI, full Flutter suite, Android JVM, ARM64 APK + manifest audit). This verifies only that commit, not this new task or physical devices.
- **Responsive branch finding:** `task/SR-2026-12-23-CAMERA-UI-CORRECTIONS-01` contains a useful older pattern: SafeArea + height-aware LayoutBuilder, a compact-height mode below 620dp, and a scrollable loader capped at 30% of available height. Its camera screen is 101 commits ahead / 625 behind the current default and changes the control arrangement substantially; use as a source of ideas only, not a whole-screen port. Its existing tests do not prove full-screen responsive acceptance.
- **Control map — first pass:** top Flash→`_toggleTorch`; Voice Match→`_toggleListen`; timer→`_openRecordingTimerSettings`; HD/quality→camera settings; Gear→teleprompter settings; loader arrow→expanded state. Middle highlight selector→`_selectCameraHighlightStyle`; filter→`_openFilterQuickSheet`; zoom→`_openZoomDial`; exposure→`_applyExposureOffset`. Bottom Photo/Video→capture-mode state; overflow→camera quick settings; Gallery→`_openRecordings`; shutter/record→`_takePhoto`/`_toggleRecord`; lens→`_toggleCameraLens`; D-pad→scroll/cursor/speed handlers. Complete each callback/state/permission/device trace before declaring the map verified.
- **Control ownership correction:** prior user-approved camera instructions specify Gear→Teleprompter/scrolling settings, Three Dots→Camera Quick Settings, and the bottom double-chevron→camera-controls expand/collapse. Current source confirms Gear→`_openQuickControls()` and Three Dots→`CompactCameraSettingsSheet`, but currently wires the bottom double-chevron to `_openFilterQuickSheet()` and has no separate camera-controls-expanded state. Treat this as a confirmed UI/handler mismatch to resolve test-first; do not silently keep the filter mapping. The screenshot's aperture icon is the visible filter entry point. The right-side sliders/Background Blur placeholder must be mapped to a real supported action or visibly unavailable; live Background Blur is not supported and must not be faked.
- **Output-frame distinction:** `ReaderSettings.cameraAspectRatio` is documented as the final encoded-video ratio; `CameraBackgroundView` uses the camera preview's own oriented ratio and `BoxFit.cover`. The user's separately requested empty adjustment bars therefore need a distinct preview-frame specification/test; do not conflate output cropping with preview letterboxing or remove the black backing until this is proven.
- **Coverage gap:** no dedicated `TeleprompterCameraScreen` widget acceptance test exists in the default branch. Current `SessionControlBar` tests use a 240×420 logical test view with 2× text, but wrap it in a scroll view; they do not prove the complete camera overlay avoids clipping on short landscape or notched screens. Existing camera geometry tests cover aspect ratio/crop math, not full screen composition.

## SR-2026-12-23-AUDIT-01 — User-requested feature audit and CI fixes
- **Branch / code HEAD audited:** `task/SR-2026-12-16-new-ui-feature-completion` / `c665923857ee70eed7cf3fcf228b0b36c101e387`.
- **CI fixes:** `17b6599` removes the duplicate forwarded selector key; `c665923` keeps the Line/Word selector visible and tappable outside the editor scroll view. Both changes are limited to existing files; no new service/widget/file.
- **Exact-HEAD CI:** Run [#2383](https://github.com/abhi952817-sudo/Script-reading/actions/runs/51319697926): Analyze + focused UI (35 tests) **PASS**; full Flutter suite **431 PASS**; Android JVM policy tests **30 PASS**. ARM64 APK build + merged-manifest audit were still running at this checkpoint. Do not claim APK/manifest PASS until the run completes.
- **Source-audit result — present with code/test coverage:** Home four-card routes + three tabs/ad gate; Script Book local Paste/Type/TXT + CRUD/counts; Audio Only VoiceReading route; Final Library photo/video/voice/clean-audio paths; Settings local profile/remote/data-delete actions; Simple Reading editor/TXT/load/Line-Word/Auto Play/Voice Match/local voice-recording; Camera photo/video/countdown/zoom/exposure/torch/grid/lens/filters/loader/Voice Match/audio meter and capability-gated advanced modes.
- **Confirmed gaps against the user's requested behavior:** Simple Reading still lacks the compact circular D-pad, visible timer and top-position Voice Match control; default speed is internal `32` with no selected 140-WPM profile (not a 140-WPM default); `AG Format` is Automatic/Natural speech/Read code symbols, not the requested YouTube/Blog/Podcast preset cycle. Line/Word are present; a separate Phrase selector is not exposed.
- **Other partial/unavailable paths:** Audio Only is camera-free Voice Reading, not a dedicated standalone audio-file recorder; Info privacy is an in-app summary, not a full Terms & Conditions/legal destination; Feedback copies text to clipboard rather than sending it; HID pairing is performed in Android system Settings and needs real-remote verification. Camera manual white balance, RAW/DNG, night vision, manual mic-source selection and live background blur are unavailable; still photos save original JPEG, while video filter export has source/native bridge and mocked-channel tests but still needs device export verification.
- **Device gate:** camera orientation/lifecycle, real video/photo/audio output, Voice Match quality/recognizer timeouts, real Bluetooth HID and Media3 exports remain unverified on the physical phone. CI is not device verification.
- **Explicit deferrals retained:** Analytics, TTS models, AI face tracking, Background Blur and automatic color grading remain deferred; no implementation started.
- **Next order:** finish Run #2383 APK + manifest gate → verify/download artifact → implement only the confirmed Simple Reading gaps and other agreed missing controls → test exact head → physical-device pass. No Analytics until existing gaps are closed.

## SR-2026-12-18-07 — Simple Reading PDF controls alignment
- **User-approved scope:** Simple Reading uses Camera Reading's expandable Script Loader pattern; add Paste, AG Format, Import TXT, Load and retain Cleanup. Match PDF p.5 lower READING-CONTROL BAR exactly: left Speed 30 with up/down arrows; center red Recording control; Voice Match microphone; right Auto Play control. These are not the Home/Script Book/Info app-navigation tabs. Reuse existing reader/recording services.
- **Acceptance:** PDF layout comparison; functional callbacks/state for every control; shared highlight/Auto Scroll/speed-analysis behavior; visible Start/Pause/Stop states; 320/360/393dp, text-scale and portrait/landscape widget coverage; analyze/full tests/Android JVM/ARM64 APK + manifest audit. Physical-device check remains separate.
- **Status:** PARTIAL — Simple Reading core controls exist and exact-HEAD tests pass, but the user's compact circular D-pad, visible timer, top Voice Match placement and 140-WPM default are still absent. Run #2383 source/full/native gates pass; ARM64 APK + manifest result pending.

## SR-CLEANUP-2026-12-18-03 — PDF/Gallery screen-by-screen preservation map
- Reference PDF inspected: 11 pages; Gallery camera references also inspected. User clarified: keep reference-matching features even if their icon/entry point is missing; connect existing feature code to the correct UI later. Remove only genuinely old/duplicate UI, not feature engines.
- P1 Home — four cards, Settings, sponsored slot, Home/Script Book/Info: present in current Home.
- P2 Script Book — Paste/Type/TXT, Play/Edit/Delete, counts: present; action/persistence tests exist.
- P3 Settings — remote controls, scrolling/camera sections, data deletion: screen exists; action-by-action verification pending; no-login logout must be informational only.
- P4 Info — version, What's New, Guide, FAQ, feedback, Privacy/Terms: embedded in Home; real destinations/actions need verification.
- P5–6 Simple Reading — editor/import/format/load, Line/Word styles, speed, Auto Play, Voice Match, recording: source modules exist; behavior acceptance remains open.
- P7–11 Camera — expandable loader, photo/video, recorder, exposure, audio meter, filters, timer/focus/aspect/flash/WB/grid/stabilization/quality/mic: screen/widgets/services exist; some capabilities are conditional/partial and require per-control checks.
- Existing shared camera helpers (audio meter, camera background, filter/settings sheets, quick controls, countdown), shared reader/highlight/session, consent banner and Script Book service are protected until dependency audit proves otherwise.
- **Deletion result:** zero source files removed. No safe old-UI-only deletion candidate has yet been proven. Do not label a feature “unused” based only on its icon not appearing in Home.
- **Remaining work:** (1) compare each visible control with its exact handler; (2) classify PDF/Gallery controls as working/partial/missing/device-limited; (3) identify obsolete UI widgets and duplicate routes with reference + import/test proof; (4) only then delete obsolete UI files/widgets on this branch; (5) add/reconnect missing icons/actions for existing feature code; (6) run tests/analyze/ARM64 APK and device checks.

## SR-CLEANUP-2026-12-18-02 — UI reference preservation gate
- **User decision:** keep every feature/UI that matches the uploaded AK Teleprompter V3 Glass Concept PDF or GitHub Gallery images. A deletion candidate must fail the reference comparison AND be proven unused/not a shared dependency. Uncertain candidates stay.
- Preserve PDF Home four cards, Settings, consent-gated ad slot and Home / Script Book / Info tabs; Script Book, Settings, Info, Simple Reading, Camera Reading, recording and Final Library paths; all referenced camera controls and both reader styles.
- Current active branch source equals APK source (only Markdown docs differ). No APK source merge required; no source deletion performed.
- **Audit-only next steps:** screen-by-screen PDF/Gallery → current widget/route/action map; classify each feature as implemented, partial, missing, device-pending or genuinely unused; trace dependencies/tests; report exact cleanup candidates before deletion.
- Keep `main` and Integration read-only. Continue only on `task/SR-2026-12-16-new-ui-feature-completion`.

# Developer Work Board — Script Reading

Last updated: 2026-12-23
Active development branch: `task/SR-2026-12-16-new-ui-feature-completion`
Integration target: `integration/unified-app-2026-12-14`
Current task branch: `task/SR-2026-12-16-new-ui-feature-completion`

## SR-CRASH-2026-12-18-01 — Android startup crash
- **Status:** CODE + CI + APK VERIFIED; POCO device verification pending.
- **Evidence:** 2026-12-18 POCO bugreport shows repeated app startup crashes: `InitializationProvider → WorkManagerInitializer → WorkDatabase`. Run #2016 APK manifest confirms WorkManager 2.7.0 auto-init metadata was still merged.
- **Fix:** bootstrap removes only the WorkManager initializer metadata (keeps AndroidX Startup); MainActivity attempts WorkManager initialization inside a guarded try/catch so a database failure cannot block Flutter startup.
- **Guard:** release CI fails if `androidx.work.WorkManagerInitializer` remains in the merged APK manifest. App version advanced to `1.0.1+2`.
- **Recheck:** Baseline `7467499b` and Integration bootstrap had no WorkManager fix. Current generator contains one initializer-metadata removal and one guarded `WorkManager.initialize()` call; no duplicate source block found. Run #2017 artifact retained AndroidX Startup and had **0** `WorkManagerInitializer` entries in the merged manifest (fix path verified; that APK predates version `1.0.1+2`).
- **CI failure:** Run #2018 stopped at Gradle dependency resolution because Maven Central returned HTTP `429 Too Many Requests` for Kotlin Gradle plugin BOM `2.2.20`. Source analysis, focused/full Flutter tests and Android JVM tests passed; APK audit/upload were skipped because the build could not download dependencies. Run #2019 is the version `1.0.1+2` build; final artifact is still pending.
- **Build result:** Run #2019 on source SHA `d834b421` **SUCCESS** — focused UI, full Flutter suite, Android JVM tests, ARM64 release APK build and merged-manifest audit all passed. Artifact `voice-reader-camera-arm64-apk` (27,708,541-byte APK) downloaded and inspected. Manifest confirms package `com.voicereader.voice_reader_camera`, version `1.0.1` / versionCode `2`, AndroidX `InitializationProvider` retained, **zero** `WorkManagerInitializer` entries, and no broad shared-storage permissions. APK ZIP integrity check passed. Physical POCO install/cold-launch test remains pending; do not mark device acceptance DONE yet.
- **Acceptance:** analyze + focused/full Flutter tests + Android JVM tests + ARM64 APK + merged-manifest audit + artifact; then install/update on POCO and verify cold launch, notice checkbox, Home and launcher icon. Do not mark DONE from CI alone.

## Consolidation-first milestone — confirmed 2026-12-18

- **Goal:** consolidate every required, compatible existing feature into this one active branch: `task/SR-2026-12-16-new-ui-feature-completion`. Do not create more feature/task branches for this pass.
- **UI authority:** the 11-page `AK Teleprompter V3 Glass Concept` PDF is the only visual baseline; Gallery images are comparison only. Remove superseded Home/navigation/screen UI after checking references and moving required behavior; retain shared services, controllers and recording engines.
- **Port rule:** review each source branch by file, dependency and test. Classify it in `BRANCH_CONSOLIDATION.md` as Already present / Selective port / Reject or hold. Never merge an entire divergent branch just to collect a feature.
- **Safety:** keep `main` and `integration/unified-app-2026-12-14` read-only. Do not delete unreviewed refs. Reduce branch count only after useful commits are accounted for and the consolidated code is verified.
- **Order:** SB-02 recovery is complete → SRC-02 feature-source review and selective ports (including storage/recording/camera/reading work) → align all screens to the PDF and remove legacy presentation → full exact-SHA acceptance/CI and consolidated ARM64 APK → device gap audit → confirmed small fixes → larger new features later.
- **Test rule:** each individual port/fix still gets targeted regression coverage; the full app acceptance pass happens after feature consolidation, not before it.

## Resume checkpoint — 2026-12-18

- **Live branch HEAD at checkpoint:** `808d85896f7922c4bdb1e05f29d2050acaf6e7c3`; Integration `18cc95e707d3a8c0f7b08a1c367e889b059e0b17` — **185 ahead / 0 behind**; 40 branches. `main` and Integration remain unchanged.
- **Run #2010 / `f78ab720`:** Analyze/focused UI, full Flutter suite and Android JVM **PASS**; ARM64 APK build is still running, then manifest audit and artifact upload remain.
- **Run #2011 / `bcd6480`:** cancelled before jobs started; no test result.
- **Queue evidence:** #2012 (`a2bc1e0`, docs checkpoint), #2013 (`bd7b678`, consent-gated banner test), and #2014 (`808d858`, compact-layout test) are queued behind #2010. This demonstrates multiple pending runs are retained; execution order/results are not yet verified.
- **New acceptance tests:** `consented_banner_ad_test.dart` checks the banner remains absent until consent + SDK initialization; `home_screen_test.dart` checks four card bounds and bottom navigation at 320/360/393dp. Both await their exact-head CI runs.
- **T02 OPEN:** PDF Home routes, bottom navigation, Script Book CRUD, selected-script chooser, back/reopen and same-script mode flow have automated acceptance. A fresh ScriptLibrary service instance reopens the local library in tests. Remaining: physical app force-stop/relaunch, real UMP consent/banner rendering and withdrawal, final touch/layout checks on device, and legacy/reference audit.
- **Ad placement:** Home-only sponsored panel; no placeholder copy. UMP gates actual ad requests separately from the notice checkbox. Google demo/test IDs remain; production IDs are not configured.
- Every new chat: read this file, `PROJECT_MASTER.md` and `BRANCH_CONSOLIDATION.md`; independently verify live branch HEAD, Integration comparison and exact-SHA CI before edits. Continue the first unchecked T02 item.
- Keep `main`/Integration read-only; no final-APK claim without exact-head build/permission checks and physical-device evidence.

## Historical APK baseline checkpoint — 2026-12-17

**Historical result:** this baseline APK predates full feature-branch consolidation and is not the final consolidated release candidate. Keep its CI evidence as a comparison point; do not treat APK-01 as proof that the newly requested consolidation is complete.

### Atomic tasks — current milestone
- [x] **CI-01 — Saved Library photo-preview test**: duplicate Share tooltip finder corrected; focused acceptance passed on SHA `75f0bf1` (Run #1925).
- [x] **CI-02 — Splash/privacy/startup gate**: Splash → notice → Home and stalled-consent regression passed on SHA `75f0bf1`; native UMP/ad timing still needs device validation.
- [x] **CI-03 — Focused UI acceptance**: 21 focused tests passed on SHA `75f0bf1`, Run #1925; the same focused set also passed on CAM-01 SHA `b079c3a`, Run #1926.
- [x] **CI-04 — Full test gates**: 358 Flutter tests and 4 Android JVM tests passed on baseline SHA `75f0bf1`, Run #1925. CAM-01 SHA `b079c3a` has 361 Flutter tests passed; retrying its transient Maven 429 JVM failure.
- [x] **SRC-01 — Branch graph inventory** (T01): all 40 branches compared and initially classified; file-level port decisions remain tracked separately under SRC-02.
- [x] **SRC-02 — Existing-code consolidation**: all 17 selective candidates have explicit file/dependency/test dispositions in `BRANCH_CONSOLIDATION.md`; ADS and POCO holds are documented. No whole screen/controller merges.
- [x] **APK-01 — Baseline APK and audit**: Run #1925 fully passed on code SHA `75f0bf1`; analyzer/focused (21), full Flutter (358), Android JVM (4), ARM64 build, manifest audit and artifact upload all succeeded. Artifact `17133382573`; APK 27,515,420 bytes; SHA-256 `f40b108dfee00aee2d5fcb1141a32034ac28ebf2a6038ee6ba38ba41e0bf8a18`.
- [ ] **GAP-01 — Missing-feature backlog** (AFTER feature consolidation + consolidated APK/device pass): create tasks only for confirmed gaps; separate small corrections from larger future features.

### Selective-port tasks identified from branch review
- [x] **SB-01 — Script Book index recovery**: `listScripts()` recovers orphan bodies and rebuilds missing/corrupt index; preserves corrupt JSON. Three regression tests passed in Run #1925 / SHA `75f0bf1`.
- [x] **SB-02 — Script Book index integrity (DONE)**: TDD RED on Run #1931, fix `af2446f`, Run #1935 GREEN (367 Flutter tests + 4 Android JVM; focused 21; ARM64 APK + manifest audit). Preserves valid backup and custom metadata after partial index promotion.
- [x] **RL-01 — Recording File Store integrity**: safe `filePrefix`, zero-byte video filtering, verified copy length and rollback after a bad rename; regression tests passed in exact-head Run #1960.
- [x] **CAM-01 — Camera script-mutation guards**: shared-session post-picker guard + delayed-picker/idle/cancel tests; Run #1943 and descendant exact-head CI passed.
- [x] **CAM-02 — Camera finalization/filter serialization**: FIFO preset queue, failure recovery and preserved audio mode between same-controller segments; queue/service tests passed on Run #1960. Device recording continuity remains open.
- [x] **AUD-01 — Audio Only lifecycle**: stale-start generation guards, background stop/no auto-resume and route-exit owner release; Run #1960 passed automated gates.
- [x] **CAM-03 — Camera countdown**: shared Photo/Video controller, background/dispose cancellation and visible Cancel button; exact-head Run #1966 passed focused/full Flutter, 29 JVM, ARM64 APK and manifest audit.
- [x] **UI-01 — Shared icon foundation**: Tabler wrapper/map and 48dp accessible button added; SessionControlBar glyphs migrated without changing actions. Full-screen/global visual pass remains under T02/T04.
- [x] **FH-01 — Active-line anchor**: active wrapped line re-anchors within a multi-line focus block; regression test passed in #1956 and descendant runs.
- [x] **HL-01 — Shared Line/Word preference**: persisted `ReaderHighlightStyle` is shared by Simple, Camera and Audio Only; round-trip/invalid-value tests included in #1960.
- [x] **NATIVE-01 — Camera2 encoder shutdown safety**: LiveCamera2 worker join guard defers MediaCodec/surface/muxer release; all five guard tests and full exact-head Run #1966 passed.
- [x] **APPINFO-01 — Dynamic app version/build**: `PackageInfo.fromPlatform()` + Version/Build display; exact build/runtime widget verification passed Run #1967 (4/4).
- [ ] **NATIVE-02 — Concurrent Dual Camera shutdown safety (IMPLEMENTED / JVM PASS)**: bounded joins + deferred resource cleanup; blocked-worker regression covered. Run #1991 native JVM passed (30 policy/shutdown cases); exact latest-head APK/manifest gate still pending in #1996; physical-device close/restart remains open.

### SRC-01 — branch graph checkpoint
- 40 branches compared against Integration HEAD `18cc95e`; graph-level classification is complete: 15 already represented, 4 reference/doc-only, 17 selective-source candidates, 1 device-only, and 3 protected/base/work refs. Exact dispositions are in `BRANCH_CONSOLIDATION.md`.
- Already represented in Integration (do not re-merge): universal-reading-modes, shared-script-workspace, matched-audio-video-recording, phase-1/2 voice and rendering, Flutter CI analysis, merge-readiness fixes, PDF Home refresh, unified-final-APK, and older style/audit branches.
- Reference-only: `docs/ui-reference-gallery-2026-12-10` and the PDF Home task branch. Keep the approved PDF/new UI; do not restore old layouts.
- Selective sources: `fix/android-phase-3-startup-core` (non-blocking consent startup, already adapted); `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01` (Script Book/storage/voice/camera hardening; do not port its Home or ads-policy changes wholesale); `fix/SR-2026-12-12-camera-ui-guards`; recording-countdown; professional-icons; logo-particle-performance. Review each touched file, dependency and test before porting.
- No branch was wholesale merged; main and Google Camera branches remain isolated.

## Repository-wide feature task tracker — SR-2026-12-16-NEW-UI-01

**One board for every feature.** Parent tasks T01–T09 contain the feature-level checks. Keep completed items checked; do not create a second tracker. A parent task is DONE only when every child item and its evidence are complete.

### T01 — Baseline, inventory and safety
- [x] Confirm active task branch, PDF as primary UI reference, main protection and Google Camera branch isolation.
- [x] Inventory known integration and feature branches; record selective-port policy.
- [x] Define evidence labels and resume rules.
- [x] Compare all 40 branch refs and record an initial disposition; detailed file/dependency compatibility remains under SRC-02.

### T02 — Home, navigation and Script Book
- [x] Home: match PDF page 1; four cards route directly to Simple Reading, Camera Reading, Audio Only and Final Library.
- [x] Remove superseded Home/card/navigation UI and duplicate route widgets after all required actions are covered by the PDF UI and regression tests.
- [x] Bottom navigation: each tab/action works; no overlap or dead tap target.
- [ ] Sponsored panel: consent-gated test ad behavior, correct placement and no placeholder text.
- [x] Script Book: paste, type, TXT import, validation and empty/error states.
- [x] Script Book: save, edit, delete, list ordering and local persistence.
- [x] Script Book Play: selected text opens Simple Reading directly and retains the shared script.
- [x] Camera Reading remains a separate direct Home-card destination; obsolete Reading Modes chooser removed.
- [ ] Back navigation, repeated opens and app restart preserve expected state.

### T03 — Simple Reading, Voice Reading and speech
- [ ] Simple Reading: load/edit/clear script and empty-state behavior.
- [ ] Highlight styles: line/word selection, focus line count and scroll anchor.
- [ ] Auto-scroll: start, pause, resume, speed, manual scroll and end-of-script.
- [ ] Local voice recording implementation and permission/start/stop/private-save/retry tests added; Run #1991 focused/full tests passed on its SHA. Exact latest-head #1996 pending; device microphone quality/lifecycle remains open.
- [ ] Voice Reading: Voice Match start/stop, recognized text and script-follow behavior.
- [ ] Microphone ownership: no competing audio streams; permission denial and interruption recovery.
- [ ] Speech languages/offline capability, unsupported locale and network opt-in behavior.
- [ ] Lifecycle: background/foreground, screen dispose, recognizer restart and low-memory recovery.

### T04 — Camera Reading and capture
- [ ] Camera permission, initialization, preview, front/rear switch and disposal.
- [ ] Script loader: paste/type/TXT import, formatting, load and collapse/expand.
- [ ] Camera overlay: line/word highlight, position, font and scrolling controls.
- [ ] Photo capture: save path, gallery/library visibility and orientation metadata.
- [ ] Normal video: start/stop, audio presence, save, playback and failure recovery.
- [ ] Voice Match / matched clip flow: mic ownership, synchronization and accepted clip output.
- [ ] Camera switching during recording and segment continuity.
- [ ] Filters: preview selection and exported-video effect consistency.
- [ ] Audio level meter uses the existing microphone stream; no duplicate listener.
- [ ] All visible buttons/icons have real actions; no decorative controls or dead taps.

### T05 — Camera quick and advanced settings
- [ ] Self timer and countdown.
- [ ] Focus/exposure controls and reset behavior.
- [ ] Aspect ratio and actual output dimensions.
- [ ] Flash and grid.
- [ ] Stabilization and quality/FPS choices.
- [ ] Unsupported HDR, RAW/JPEG, Night Vision, Background Blur, manual white balance and manual mic source are hidden/disabled with clear capability handling; never fake support.
- [ ] Portrait/landscape and 0°/90°/180°/270° orientation behavior, including photos and exported video.

### T06 — Saved Library and media management
- [ ] Videos, photos, voice recordings and clean audio categories plus load-error retry/empty-state tests added; Run #1991 focused/full tests passed on its SHA. Exact latest-head #1996 pending.
- [ ] Empty/loading/error states and refresh after new capture.
- [ ] Image/video/audio preview and playback.
- [ ] Share/export opens the correct system target and handles cancellation/errors.
- [ ] Delete confirmation removes only the selected item and refreshes the list.
- [ ] Private storage paths, migration, missing files and permission boundaries.
- [ ] Library survives app restart and handles corrupt/unsupported media safely.

### T07 — Settings, remote, Info, privacy and ads
- [ ] Settings controls persist and affect the intended feature.
- [ ] Bluetooth HID remote: system pairing guidance, key mapping, connect/disconnect and supported key actions.
- [ ] App Info: dynamic installed version/build number; What's New, guide and FAQ destinations.
- [ ] Support/feedback: accurate action and honest copy/clipboard behavior.
- [ ] Privacy/Terms: accurate permission/data summary and real policy destinations if claimed.
- [ ] Logout/account wording matches the app's actual no-login architecture.
- [ ] Consent flow, test ad IDs and production monetization disclosure; no release claim using demo IDs.

### T08 — Whole-app regression, compatibility and release CI
- [ ] All navigation and shared-session paths pass together.
- [ ] Narrow screens, large text, touch targets, overlays and scrolling.
- [ ] Hindi/English long scripts, punctuation, Unicode and empty/large files.
- [ ] Android lifecycle, low-memory, permission denial and interruption recovery.
- [ ] Flutter analyze and all focused acceptance tests pass on one exact SHA.
- [ ] Full Flutter unit/widget test suite passes on that SHA.
- [ ] Android native JVM tests pass on that SHA.
- [ ] ARM64 release APK builds on that SHA.
- [ ] Merged manifest/permissions and packaged dependency audit passes.
- [ ] APK and audit artifacts are uploaded and linked to that exact SHA.

### T09 — Physical-device acceptance and release handoff
- [ ] Install exact candidate APK on the target handset; record model/Android build.
- [ ] Verify all four Home cards and Script Book flow on device.
- [ ] Verify reading, voice match, mic ownership and recovery on device.
- [ ] Verify camera photo/video, orientation, front/rear switching and playback on device.
- [ ] Verify library preview/share/delete and remote controls on device.
- [ ] Record each device result as PASS / FAIL / BLOCKED with evidence; no CI-only device claims.
- [ ] Close all defects, update existing project Markdown records and prepare focused PR to Integration.
- [ ] Obtain explicit release approval before any merge; keep main untouched until approved.

**Status rule:** T01 branch graph inventory/classification is complete; detailed file/dependency review is tracked under SRC-02. T02–T09 remain open. A child checkbox is checked only after its behavior is source-reviewed and the relevant automated test/device evidence passes. Parent tasks are derived from their children, not checked early.

**Parallel-work rule:** review and test independent feature areas in parallel; serialize edits when they touch shared controllers, session state, camera ownership, storage or navigation. Before editing, search for the existing implementation and its owning service. Reuse it rather than adding a duplicate.

**Resume rule:** every commit updates this board's checkpoint and touched-file evidence. In every new chat, re-fetch the live active branch HEAD/Integration compare/latest exact-SHA CI and read `PROJECT_MASTER.md`, this board and `BRANCH_CONSOLIDATION.md`; resume the first unchecked child only. GitHub Actions can retry a failed job, not resume inside a terminated step. Separate CI jobs preserve successful earlier stages.


Integration HEAD at task start: `18cc95e707d3a8c0f7b08a1c367e889b059e0b17`
Protected `main` HEAD at task start: `f04fefc5658334fd9e8fed213a4895e1662b36e7`

## Current execution — SR-2026-12-16-NEW-UI-01

- **Goal:** finish the approved new UI by restoring verified legacy capabilities into the new screens; do not restore the legacy UI/layout.
- **Status:** IN PROGRESS — Run 1901 failed in focused UI tests. Logs exposed a deferred Simple Reading start after dispose, an off-screen Audio-card tap in the widget test, and real filesystem I/O inside the Script Book fake-async test. Fixes are committed (`323d6518`, `68f31a69`); exact-head CI verification is pending.
- **Working branch:** `task/SR-2026-12-16-new-ui-feature-completion`; target integration: `integration/unified-app-2026-12-14`.
- **Boundary:** no direct `main` changes, no blind branch merges, no branch deletion. Review and port only necessary files/methods/tests.
- **Feature-card completion gate:** design/layout matches the new reference; every visible control has a real action; navigation and shared script/session state work; persistence, permissions, loading/empty/error states are handled; no fake/unsupported controls; targeted unit/widget/integration tests pass; `flutter analyze` and full tests pass; exact-head Android APK builds and is artifact-audited. Physical-device checks remain a separate final gate.
- **Evidence labels:** `SOURCE REVIEWED`, `TEST ADDED`, `TEST PASSED`, `CI PASSED`, `APK BUILT`, `DEVICE VERIFIED`. Never promote one label to another without evidence.
- **Execution order:** (1) baseline + feature map; (2) Home/Script Book/shared script flow; (3) Simple Reading and Voice Reading; (4) Camera/Teleprompter and capture modes; (5) Saved Library/media actions; (6) Settings, remote, app info, consent/ads; (7) cross-screen regression, compatibility and release APK.
- **First acceptance gate:** Script Book Play loads the saved text into the shared reader session and opens Simple Reading directly; Camera Reading remains its separate Home-card destination.
- **Home / Script Book route correction:** Home's Simple Reading card and Script Book Play both open Simple Reading directly. Camera Reading remains a separate Home card; the old two-mode chooser is deleted. Direct-play/back/reopen tests replace the old chooser tests.
- **PDF-to-card gap map (source review only):**
  - Pages 1–4 (Home, Script Book, Settings, Info): primary navigation/screens exist; verify all actions, dynamic version and real support/privacy destinations.
  - Pages 5–6: shared line/word renderer now serves Simple and Camera Reading. Camera has a Line/Word selector (Word default); selector widget test added, CI pending.
  - TXT import: Simple and Camera Reading buttons now say `Import TXT`, matching the `.txt` picker; no image OCR is claimed.
  - Pages 7–10: camera editor, capture controls, filters and audio-level meter exist; verify every action and ensure no second microphone owner.
  - Page 11: Self Timer, focus/exposure, aspect ratio, flash, grid, stabilization and quality/FPS have source support. HDR, RAW/JPEG, Night Vision, Background Blur, manual white balance and manual mic-source controls are unsupported in current source; hide/disable them or implement with real device capability checks—never show fake controls.
- **Initial source inventory (not completion):**
  - Home: four new-design cards are present; routes exist for Simple Reading, Camera Reading, Audio Only and Final Library.
  - Script Book: local save/edit/delete and TXT import exist; Play loads a saved script into the shared reader session and opens Simple Reading directly. Direct route/back/reopen tests are added.
  - Simple Reading / Camera Reading: separate screens use the shared reader session; camera screen reuses the existing capture and recording services.
  - Audio Only: the Home card opens `VoiceReadingScreen` for the intended Voice Match + scrolling flow. Local voice-file recording is a separate Simple Reading action; do not treat the lack of a standalone audio-file recorder as a gap unless the approved UI reference explicitly requires one. Verify route, mic ownership, pause/resume and lifecycle behavior.
  - Final Library: source lists camera video, photos, voice recordings and clean audio, with preview/share/delete paths; each path still needs action-level regression coverage.
  - Settings: Bluetooth instructions correctly require system-level HID pairing; the app itself does not scan/pair. Logout is informational because this build has no account login.
  - Settings / Info: Remote Connect toggles supported HID-key handling after system pairing; Logout clearly explains there is no account. Privacy text is an in-app summary, not a separately published legal policy.
  - Sponsored Ad: consent-gated adaptive banner integration exists, but the current Android banner/interstitial/app-open IDs are Google's demo/test IDs. Do not mark production monetization complete or replace IDs without owner-provided production configuration.
  - Home ad panel: removed the literal `Ad text goes here` placeholder; the consent-gated ad slot remains. Google demo IDs are still test-only.
  - App Info version: Home Info currently hardcodes `1.0.0`; reference PDF's `2.4.0` is not the installed app version. Read package/build metadata dynamically before release.
  - Voice Match: current Integration uses one shared speech recognizer coordinator with serialized ownership, recoverable session handling and a native on-device capability policy. The older universal-speech branch is superseded; do not merge it. Actual pause/restart accuracy remains a device test.
- **Selective branch risks:** camera-guards and poco-settings branches create independent reader controllers in their camera screens; current Integration correctly uses `ReaderSessionController.shared`. Do not replace the current camera screen with either branch. ScriptLoader UI and Tabler icon components may be evaluated separately.
- **Test work added:** Home tests verify all four card destinations and Script Book Play opening the selected script directly in Simple Reading with back/reopen coverage. Obsolete mode-chooser tests were removed. Camera selector, compact-width, Simple Reading style, Saved Library and Splash tests remain in the suite; exact-head CI is pending.
- **CI configuration:** Integration and `task/**` pushes use separate jobs: Dart audit/analyzer/focused tests; full Flutter tests and Android JVM tests; then ARM64 APK, merged-manifest audit and artifact. Concurrency uses `cancel-in-progress: false`; later-stage failures can be retried separately. GitHub cannot resume within a killed step.
- **Latest completed CI (run 1901, SHA `6b9f4501`):** Dart audit and `flutter analyze` passed; focused tests failed. The log identified a disposal guard gap in `SimpleReadingScreen._start`, a test tapping the Audio card while it was below the viewport, and file-backed Script Book widget-test I/O that stalled under fakeAsync. Full suite, Android JVM tests and APK build were skipped. Do not treat run 1901 as a pass.
- **Latest fixes after run 1901:** `_start()` now checks `mounted` before `setState`; Home widget tests use an in-memory ScriptLibraryService fake for save/edit/delete/migration flows and scroll cards into view before tapping. Commits: `323d6518dd93ac1d4fc0288a27ebf86c259a0692`, `68f31a690a56827b7f775337987e836533dbcce5`. Await exact-head CI; do not mark tests passed until it finishes.
- **Camera device gate:** validate photo orientation at 0°/90°/180°/270° on the target handset; source review alone is not enough.
- **CI update (2026-12-17):** push run #1902 (`49979509832`) for `323d6518` failed in focused Home acceptance tests; Dart audit and `flutter analyze` passed, later test/JVM/APK stages were skipped. The log shows the Audio card tap landed outside the test viewport and the route assertion still observed `TeleprompterCameraScreen` instead of `VoiceReadingScreen`; the focused-test step then timed out. Run #1903 (`49979545888`) for `68f31a69` was cancelled and returned no jobs. Neither run is a pass.
- **Source review of the failing path:** `home_screen.dart` maps the Audio card callback to `VoiceReadingScreen`; the failing test's `openCard` helper uses `ensureVisible` but does not verify that the card is inside the test viewport before tapping, and reads the observer's last pushed route. Treat this as a test-harness issue to isolate first; do not change the app route unless a corrected test reproduces a product defect.
- **Test fix committed (2026-12-17):** `home_screen_test.dart` now scrolls the Home `SingleChildScrollView` until each target card is visible, asserts the card is hit-testable, and clears the route observer before each tap so a missed tap cannot reuse the prior route. Commit: `177ca192`.
- **Verification:** exact-head CI run #1913 (`49985582388`) was queued for `177ca192` when checked. The patch is not yet verified; keep T02 open until CI completes and the focused tests pass.
- **Next action:** inspect run #1913; if green, continue the remaining T02 acceptance checks. If it fails, diagnose from the new logs before changing app code.
- **Build rule:** APK builds are candidate artifacts until tests and manifest/permission checks pass. Do not claim physical-device compatibility from CI.

> The branch inventory and tasks dated 2026-12-07 below are historical checkpoints. This 2026-12-16 section is the current execution record.

## Permanent branch policy — consolidation mode

- **Only writable development branch:** `task/SR-2026-12-16-new-ui-feature-completion`. Bring all reviewed feature work here; do not create additional task/feature branches during this consolidation.
- **Protected/read-only:** `main` and `integration/unified-app-2026-12-14`. No merge, reset or deletion without a later explicit release decision.
- Source branches remain read-only inputs. Keep their names, head SHAs, file dispositions and port evidence in `BRANCH_CONSOLIDATION.md`.
- After every unique feature is either ported or explicitly rejected/held, and consolidated CI/device gates are recorded, prune only redundant source refs. Never delete an unreviewed or device-only source branch.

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


## Task SR-2026-12-09-TELEPROMPTER-UI-01 — Teleprompter Recorder Style 1 / Style 2

- **Owner:** Developer A — current ChatGPT session.
- **Status:** REGISTERED / 0% implementation; UI references and Integration source reviewed.
- **Branch:** \`task/SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2\`.
- **Base:** Integration \`27e3491001da36f8d2794dab9317767bd1d81d81\`.
- **Writable source/tests:** \`voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart\`, new \`voice_reader_camera/lib/ui/widgets/teleprompter_reader_workspace.dart\`, new \`voice_reader_camera/test/teleprompter_reader_workspace_test.dart\`; task tracking files only otherwise.
- **Ownership boundary:** do not edit Home screen/cards, saved-library screen or Home/Splash tests owned by Home PR #18. Do not edit shared ReaderSettings/controller, ScrollingScriptView, camera/speech/recording services, common session controls or settings widgets. If unavoidable, stop and create an explicit follow-up Task ID/ownership update first.
- **Reference interpretation:** overview image lists Teleprompter Recorder Style 1 and Style 2 as screens 04 and 05; detailed \`31145(1).webp\` is Style 1 (Fade), detailed \`31146(1).webp\` is Style 2 (centered focus/highlight). Build these as two view styles within the same camera teleprompter route; don't duplicate recorder routes/services.
- **Dependencies:** existing ReaderSessionController/ReaderSettings, ScriptLoaderService, CameraBackgroundView, ScrollingScriptView, CameraRecorderService, SpeechControllerService, QuickReaderControlsSheet and SettingsFilterSheet; no added dependency.
- **Acceptance:** safe Android camera screen, timer, expandable/collapsible script editor, local text-file paste/load/format actions, explicit Style 1/2 toggle/swipe, large unobstructed reading viewport, word-highlight/fade behavior mapped to existing settings, thumb-reachable Record/Voice Match/Auto Play/speed actions, all advanced camera controls retained contextually; no false Gallery OCR/VAD/AI functionality.
- **Tests:** both styles render; changing style preserves reader cursor/voice/recording/progression state; collapsed loader removes panel and reserved height; buttons route through callbacks; 48dp hit targets; 320/360/393 dp + 1×/2× text scale + orientation layout checks; existing camera/scroll/speech/recording tests; full CI through ARM64 APK, merged permission audit and artifact upload; physical POCO M6 checks separate.
- **Progress:** 0% code, task registered. Next: implement UI-only widget, integrate existing screen shell, write isolated tests. No merge/PR yet.
- **Risks:** source file is large (2,789 lines); avoid broad rewrite. Existing PR #12 and #6 contain old/conflicting visual candidates; do not merge or port wholesale. Keep camera hardware capability checks and Normal Video fallback.
- **Approval:** Draft PR to Integration only after tests. No Integration or main merge without review and explicit user approval.


- **Scope correction:** task `SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2` marked SUPERSEDED/CANCELLED BEFORE IMPLEMENTATION. User's intended scope is Simple Reading with two scrolling/highlight styles. No app source/test change was made on this branch; do not open a PR. Replaced by `SR-2026-12-09-SIMPLE-READING-UI-01` on its own task branch.


## Phase 4 — Camera Reading UI (PDF pages 7–8)

- **Task ID:** `SR-2026-12-11-PHASE-04-CAMERA-UI-01`.
- **Status:** STARTED — source audit complete; implementation not yet committed.
- **Owner:** Current Implementation Developer & Tester.
- **Branch:** `task/SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2` (reusing the existing, previously empty camera-UI task branch; the earlier Style 1/Style 2 task remains recorded as cancelled and is not being revived).
- **Base Integration HEAD:** `27e3491001da36f8d2794dab9317767bd1d81d81`.
- **PDF authority:** the supplied 8-page PDF, pages 7 and 8 only for this phase: Camera Reading with Script Loader expanded and collapsed.
- **Files under initial review:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, `voice_reader_camera/lib/ui/widgets/camera_background_view.dart`, `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`, `voice_reader_camera/lib/ui/widgets/quick_reader_controls_sheet.dart`, and existing camera/settings/recording tests.
- **Initial source findings:** camera preview, camera permission lifecycle, torch, lens switch, zoom/exposure, script paste/TXT import/load, voice matching, timing scroll, recording, pause/resume, quick controls and advanced settings already exist. Current UI is a standard AppBar + vertical column + large wrapping button bar and does not match the PDF's compact camera-first layout. Camera service has no existing photo-capture method or photo-library path; no HDR or countdown timer implementation was found. Do not display nonfunctional HDR/timer/photo controls as if they work.
- **UI target:** dark full-screen camera preview; compact top controls; centered recording status/time; expandable translucent Script Loader with paste/editor/TXT import/format/load actions; collapsed state with no empty editor gap; compact left-side hardware-bounded adjustments; bottom PHOTO/VIDEO, gallery/library, pause, record, quick controls and camera switch positions; large script overlay in collapsed state. Preserve portrait/landscape responsiveness and the existing quick-controls sheet (do not create a duplicate).
- **Feature/capability rule:** torch is the existing flash control. Microphone state must reflect actual permission/recording audio state. HDR must remain absent unless a real supported API and capability check are implemented. Countdown and photo capture require real behavior, safe local persistence and tests before their controls are exposed. Never ship decorative/fake controls.
- **Protected dependencies:** do not rewrite camera, speech, recording, dual-camera or lifecycle services as part of a visual refactor. Reuse current callbacks and services; any necessary photo/timer service change requires explicit file-scope and test review before editing.
- **Acceptance:** pages 7/8 states render; opening/closing loader preserves text and does not leave a blank gap; recording/voice/timing states remain correct; camera preview stays visible; no overflow at 320/360/393 dp, large text, portrait/landscape; all touch targets at least 48dp; unavailable hardware features are hidden or clearly disabled with explanation; no regression to recording, camera switching, torch, permissions, or existing quick controls.
- **Validation:** add isolated widget tests for loader state, responsive layout, control visibility/callbacks and state preservation; run relevant existing camera/quick-control tests, Flutter Analyze/full Flutter tests, native JVM tests, ARM64 release APK, merged manifest audit and artifact upload. POCO M6 physical checks remain a separate acceptance gate.
- **Phase closeout:** when implementation and validation are complete, append a dated Phase 4 Completion Record to both `PROJECT_MASTER.md` and `DEVELOPER_WORK_BOARD.md`, listing every changed file, exact commit(s), tests/CI run IDs and results, APK artifact, known limitations and POCO device status. Do not mark the phase complete while required automated or device checks remain unverified.
- **Merge boundary:** no direct Integration or main changes. Keep changes on this task branch and open a focused Draft PR to Integration after exact-head validation. No merge without explicit user approval.

## Phase 4 progress checkpoint — 2026-12-11

- **Task:** `SR-2026-12-11-PHASE-04-CAMERA-UI-01`.
- **Status:** IN PROGRESS; this is not a phase completion record.
- **Scope clarification from user:** implement the camera UI around features already present and functional in the codebase. Do not create decorative controls or expand the feature scope to unfinished capabilities. The four PDF color-grading looks are not confirmed as a complete grading feature; defer their full development to a later task/phase. Any capability not present in the current code must remain hidden or clearly unavailable rather than being represented as working.
- **Source changes so far:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` — compact branded header (`AK Teleprompter Recorder`, 52dp toolbar, ellipsized title, dark transparent app bar) and translucent rounded Script Loader surface. Commits: `f7482573be050ff98bbdf0397e4b11136d0c467c`, `6077d3e7d899d96fa8be68575f6586eca2ade105`.
- **Preserved behavior:** no camera/recording/speech/dual-camera services changed; existing script paste, TXT import, format, load, voice matching, recording and quick controls remain wired to their existing handlers.
- **Explicit deferrals:** no new color-grading engine/presets, HDR, countdown timer, photo capture, gallery photo storage, cloud AI or other not-yet-implemented capability was added.
- **Validation:** not yet run. GitHub Actions lookup for push runs on `6077d3e7d899d96fa8be68575f6586eca2ade105` returned no workflow runs. Flutter Analyze, widget/unit tests, native JVM tests, ARM64 APK and physical POCO M6 checks remain pending.
- **Next:** finish the compact camera-first layout using only existing controls; add focused tests; verify the exact branch head with CI before opening a focused Draft PR. Do not mark Phase 4 complete until all required checks are verified.


## Phase 4 implementation checkpoint — 2026-12-11 (camera-first UI pass)

- **Task:** `SR-2026-12-11-PHASE-04-CAMERA-UI-01`; branch remains `task/SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2`.
- **Status:** IN PROGRESS — first camera-first UI source pass committed; validation pending. Do not close Phase 4.
- **User-approved behavior:** the actual PDF contains 11 pages; camera references are pages 7–11. Preserve the PDF's icon placement. The vertical left line is camera exposure compensation, centered at neutral EV zero; drag up to increase and down to decrease. The double-chevron opposite the bottom Quick control is reserved for filters. The microphone beside flash starts/stops Voice Matching. The gallery shortcut opens saved videos.
- **Verified source commits:** `5c02da57f9af2c7cc7f38e25f21d145ab2c635b5` (camera-first top capsule and vertical exposure slider); `b6857353c99e93fccd270734e0e9de2e109eff97` (Script Loader heading and action labels); `51403c2270b0ba5d4362457a9961763af341ba8e` (translucent rounded bottom control panel).
- **Changed files:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`; `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`.
- **Reused existing handlers:** torch, Voice Matching, camera switch/settings, script paste/TXT import/format/load, video record, pause/resume, Quick Controls, and saved-video library.
- **Deferred/unavailable:** photo capture, HDR, countdown, audio-level meter, background blur and new color-grading engine are not represented as working controls. Exposure slider appears only when the active camera reports an adjustable range. Dedicated filter-chevron action is still pending.
- **Validation:** current branch head `51403c2270b0ba5d4362457a9961763af341ba8e` had no push-triggered GitHub Actions runs returned. Analyze, widget/unit tests, native JVM tests, ARM64 APK and POCO M6 acceptance are pending; no success is claimed.
- **Next:** connect the filter chevron to existing filter controls, refine bottom controls against PDF geometry, add widget tests and obtain exact-head CI.
- **Record correction:** earlier checkpoint short SHAs `f748257` and `6077d3e` were not verified source commits on this branch; the full SHAs above are the verified source commits.


## Phase 4 CI checkpoint — 2026-12-11

- **Draft PR:** #22 — https://github.com/abhi952817-sudo/Script-reading/pull/22 (base: `integration/merge-readiness-fixes`; no merge performed).
- **Exact PR head:** `920c55ac1218cbd2a7fd48eb4b57812be539208d`.
- **GitHub Actions run:** `48701069836` / run #966 — https://github.com/abhi952817-sudo/Script-reading/actions/runs/48701069836.
- **Observed state:** build job started; Flutter setup was still in progress at last check. Analyze, tests, native JVM tests, ARM64 APK, manifest audit and artifact upload have not yet reported results.
- **Phase status:** IN PROGRESS. Keep PR draft; no merge until CI passes, code review is complete, and POCO M6 visual/device acceptance is checked.


## Phase 4 whole-screen layout checkpoint — 2026-12-11

- **User direction:** compare directly with the supplied PDF pages before changing layout; finish the complete screen composition first, then audit and implement individual icon actions. Ask the user if a reference detail is ambiguous.
- **Reference checked:** actual PDF pages 7–11 were visually inspected. Page 7 is the expanded Script Loader; page 8 is the collapsed Loader and active reading state. Page 9 is the filter/effects state, page 10 Audio Level/photo state, and page 11 advanced settings. Keep these states distinct.
- **New verified source commits:** `e65e126dcc49ec9fa44ec8d26ee355372eb1c185` — moved Script Loader chevron above the expanded panel, matching page 7/8; `671f5fa35286a9914e5d0e7ffc82496e68d19879` — rebuilt bottom camera panel into the PDF's two-row composition; `667a026d0c20e57e6278c21ed245a3645308078b` — moved camera-switch control from the top capsule to the bottom-right location.
- **Files changed in this pass:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`; `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`.
- **Current screen composition:** top translucent camera capsule; Loader chevron above its expandable editor; centered reading viewport; vertical left EV exposure control where supported; bottom two-row capsule with mode selector/filters shortcut/Quick and saved recordings/pause/record/camera switch positions.
- **Capability caveat:** PHOTO is currently shown as a visually inactive mode label only; no photo-capture handler or photo persistence path has been verified. HDR remains absent as a working control. The filter-chevron currently routes to the existing settings/filter sheet; its dedicated filter-only behavior is part of the next icon-function pass and must be checked against PDF page 9.
- **Validation:** exact PR head `667a026d0c20e57e6278c21ed245a3645308078b`; no pull_request workflow run was returned by the GitHub Actions lookup. Flutter Analyze, widget tests, JVM tests, ARM64 build and POCO M6 visual verification remain pending. Phase 4 remains IN PROGRESS; PR #22 remains draft and unmerged.


## Phase 4 filter shortcut + CI repair checkpoint — 2026-12-11

- **Task:** `SR-2026-12-11-PHASE-04-CAMERA-UI-01`; status remains IN PROGRESS.
- **Current PR #22 head:** `873cde39599c9bf313858c5c547370fff67a81ca`; PR remains Draft/open and unmerged.
- **CI finding at prior head:** run #976 (`48707412833`) failed only in `session_control_bar_test.dart` after Analyze succeeded. The narrow-screen test expected the wrong pause tooltip (`Pause reading` while the test configured recording pause), and the wrapped top row retained `Spacer` flex children inside a `Wrap`, which is invalid parent-data usage.
- **Repair commits:** `a8f3472abdddc4c2ddb888edfd8194e6461e52a8` replaces invalid Spacer children with fixed gaps; `1209f784da8b13bf2a23ec15e9b9448d6789833a` corrects the expected tooltip to `Pause recording`.
- **Filter shortcut implementation:** `9bb6845557fe4149a0c1f4678d118f628be59dff` adds `camera_filter_quick_sheet.dart`; `7847c9225057df7cc037dea4010420ba00dd5e0b` connects the bottom double-chevron to this dedicated filter-only sheet while the top gear retains full Camera Settings; `873cde39599c9bf313858c5c547370fff67a81ca` adds widget tests for preset selection and recording-time lockout.
- **Filter behavior:** five existing presets (Original/none, Vivid, Warm, Cool, Mono) are exposed; changes are blocked while recording. This reuses existing preview/export filter behavior; it does not claim a new grading engine or background blur.
- **Validation status:** no Actions run was returned for current PR head `873cde39599c9bf313858c5c547370fff67a81ca` by the latest pull_request or push run lookup. Therefore the repairs and new tests are committed but NOT yet CI-verified. JVM tests, ARM64 APK, manifest audit, artifact upload and POCO M6 acceptance remain unverified.
- **Next:** obtain a fresh exact-head Actions run; resolve any failures before continuing to advanced camera feature capability audits. No merge without explicit user approval.


## Phase 4 live filter switching checkpoint — 2026-12-11

- **User correction:** camera filters must remain selectable during video recording. The earlier recording-time lockout was removed.
- **Current behavior — standard CameraX video:** selecting a different preset closes the current short recording segment, stores the preset associated with that segment, and immediately starts the next segment. The live Flutter preview updates to the newly selected preset. On Stop, each segment is exported with its own captured preset before Media3 joins the segments, preserving the filter changes over the recording timeline.
- **Code commits:** `287ec2f4cfaad3b94ac88c24898cdd8b620b72a2` enables filter selection while recording; `3de841a5067a2b12fc56ea5003a0c933ec17bdb3` adds CameraX filter-change segment handling; `e6ab42b6bcc9e7d63225483a7b60a6e8531501fb` processes each segment with its own preset before merge; `46d0d9379d9e94caf76b85418e6f7b0f834fc1e2` updates widget tests; `305138a632b3cccc694d344dc78eb1105c408241`, `84e747f00a6cbcc09be9b11d18b42b1581900ed4`, and `8f21150d1e44449bbab3bafdc77f85314cba769d` complete recovery metadata alignment and preview documentation.
- **Important limitation:** segment switching can create a short recording boundary while CameraX closes and reopens the recording stream. Smoothness/audio continuity must be verified on device. Strict Live/dual-camera matched capture paths still use their existing final-export preset path and do not yet preserve a separate filter timeline; do not claim identical behavior for those modes.
- **Safety:** source segments are retained until the merged output is verified; per-segment filter export failures must preserve source files. No new filter engine or cloud dependency was introduced.
- **CI:** exact current head `8f21150d1e44449bbab3bafdc77f85314cba769d`; GitHub Actions run #988 (`48708776675`) was pending at last check, with no jobs returned yet. No CI pass or device acceptance is claimed.
- **Next:** verify exact-head CI, add service-level coverage for preset-to-segment mapping if test infrastructure permits, then test filter changes during video on Poco M6 for frame/audio gaps and recovery. Continue remaining PDF camera features only after this path is stable.

## Phase 4 Auto Scroll D-pad implementation checkpoint — 2026-12-11

- **Task:** `SR-2026-12-11-PHASE-04-CAMERA-UI-01`; status remains IN PROGRESS.
- **User-approved UI:** remove the PHOTO/VIDEO selector from the upper center of the bottom camera capsule and replace it with a very compact four-direction keypad control directly above the record action. Reduce the record control from 82dp to 70dp; reduce adjacent round controls to 54dp.
- **D-pad mapping:** Up/Down adjust reading speed by 2 units per tap (bounded 5–100); center toggles Auto Scroll; Left/Right adjust script font size by 1sp per tap (bounded 16–42). No visible text label is added. Active Auto Scroll center is gold and changes from Play to Pause.
- **Behavior:** Auto Scroll now starts with any loaded script; it no longer requires Focus Line mode. It still switches from Voice Matching to speed progression using the existing controller and refuses to start in Strict Matched Clips recording. Bottom Pause remains reserved for recording pause/resume and is disabled when recording cannot be paused. Speed changes while scrolling preserve the fraction of the current word's remaining time. Manual speed now scales analyzed timing profiles as well as the fallback cadence.
- **Changed files:** `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`, `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, `voice_reader_camera/lib/services/speech_timing_profile_service.dart`, `voice_reader_camera/test/session_control_bar_test.dart`, `voice_reader_camera/test/speech_timing_profile_service_test.dart`.
- **Commits:** D-pad widget `e46d57a9af14de726583f1dd72246abcee5f2fd3`; screen wiring `dcbe3d184b9bdee56a982d299cb36d349dfbc016`; recording pause separation `6cde8d9e22e005d3ab67464be7e36cb9ffc7a7ab`; timing profile speed scaling `96803510ee2f35bbd65dd8214dc25cae4d983edf`; timing profile test `cab816062a3f6127eaa98e0fc9dd7a3ae955a752`; control-bar tests `24a7dd15e43b3b88264a850961d87749d9ee0104`.
- **Validation:** source files and test edits are committed. No GitHub Actions run was returned for the latest head by the initial push-event lookup. Flutter format/analyze/widget tests, native JVM tests, ARM64 APK, manifest audit, artifact upload and physical POCO M6 interaction testing remain NOT VERIFIED. Do not claim success until exact-head checks complete.
- **Merge boundary:** PR #22 remains Draft/open/unmerged. No merge to Integration or main.


- **Implementation clarification (2026-12-11):** tapping Auto Scroll automatically enables the existing Focus Line reading lane as well as speed-based progression. This is required because the normal reading view only reveals a 40-word chunk, whereas the focus lane continuously keeps the active word in the viewport. The choice is automatic on the first Auto Scroll start; users can turn Focus Line mode off later in Quick Controls.
- **Latest source follow-up:** `f7094746fa2d1991826788665d1c92b280da993a`.


- **Alignment refinement (2026-12-11):** at normal phone widths the bottom control row now uses a centered Stack layout so the 70dp record button is horizontally aligned with the D-pad above it. At narrow widths it falls back to Wrap to avoid overflow. Added a widget test asserting the D-pad and record-button centers align within 1dp.
- **Latest UI/test commits:** `645a74b8e4052a7ba76f5b6025974a0acb036583` (centered record row), `d8ffc12beee86762e169d65ccc3f507be6ff878f` (alignment test).


## CI verification update — 2026-12-11

- Exact PR head `a0eb741b145b85c83852663062a9c07197c43260` passed GitHub Actions run **#1004** (`48721194579`).
- All 11 workflow steps succeeded: checkout, Flutter setup, clean Android project generation, dependency installation, Flutter analyze, unit tests, native Android JVM tests, lightweight ARM64 release APK build, merged APK permissions audit, artifact upload, and job completion.
- Artifact: `voice-reader-camera-arm64-apk`; artifact ID `16490699936`; SHA-256 digest of uploaded artifact ZIP: `a3bd36126daa20ccd8cefb5b741aba129fbaad4b802e105bb94e051448de731c`; expires 2026-12-25.
- **Still pending:** install and physical interaction test on POCO M6. CI success does not verify touch accuracy, real camera layout, recording start/stop, speed adjustment feel, font resizing, or Auto Scroll behavior on device.
- PR #22 remains Draft/open/unmerged. No merge performed.


## SR-CLEANUP-2026-12-18-04 — APK/UI feature coverage inventory
- Verified APK baseline Run #2019 source: `d834b421`. Before this cleanup the active branch had only Markdown changes after that source commit; no new backend feature was confirmed as absent from that APK's compiled source.
- Inventory recorded in `PROJECT_MASTER.md`: Presenter Profiles, speech-timing profiles, auto language detection, Camera audio meter, Dual Camera Split/PiP, Strict Matched Clips, video export profiles/filters, and supported capture helpers. Their code paths and working method are documented; all match an existing settings/quick-control path or operate automatically. Preserve them.
- AudioLevelMeter is already wired to the speech-recognizer level callback in Camera Reading and matches PDF P10; it is not a missing feature.
- RAW/DNG, manual white balance, Night Vision, background blur and manual mic-source choice are placeholder capability notes only; no implementation was found. Do not claim these as ready features.

## SR-CLEANUP-2026-12-18-05 — Remove obsolete Reading Modes chooser
- **Done in source:** Script Book Play now opens `SimpleReadingScreen` directly. Camera Reading remains available from its own Home card.
- Deleted the non-reference `ReadingModesScreen` and its dedicated widget test after replacing the Home workflow tests with direct-open/back/reopen checks.
- Services, controllers, reader state, camera screen, and recording code remain untouched.
- Remaining verification: run Flutter analyze + all widget/unit tests; inspect CI; then build a fresh APK and verify Script Book Play, all four Home cards, Camera Reading and return navigation on the target phone.

## SR-CLEANUP-2026-12-18-06 — Reference-only UI audit pass
- **Source review complete for this pass:** screens and shared widgets were checked against the 11-page PDF/Gallery workflows.
- Removed only the chooser route and extra Simple Reading/Final Library banner placements; Home Sponsored Ad Panel remains.
- Shared widgets and feature engines remain referenced by required reading, camera, library, privacy/settings and ad flows. No further safe UI-only deletion was proven.
- **Pending verification:** exact-head analyzer/full tests/Android APK CI, then physical-device UI comparison. Reopen cleanup only when test/route/dependency evidence proves another obsolete UI path.

- Follow-up cleanup: removed extra bottom banner placements from Simple Reading and Final Library; Home remains the sole approved sponsored-banner placement. Updated both widget-test files and removed now-unused per-screen `showBannerAd` options; interstitial completion handling in Simple Reading remains unchanged.
- Remaining widget usage check: shared format/privacy/camera/reader/settings widgets are referenced by required flows. No further safe old-UI-only deletion found; keep generic unreferenced helpers pending broader dependency proof.


## SR-2026-12-18-07 — shared Line/Word swipe selector
- **Contract:** swipe right = Style 1 · Line; swipe left = Style 2 · Word. Keep tap selection and visible active state; preserve script and reading position.
- **07A source implemented:** shared `ReadingHighlightStyleSelector` now handles both swipe directions and taps. Existing camera and Voice Reading integrations reuse it.
- **07B source implemented:** Simple Reading now uses the shared selector; removed its duplicated buttons and local swipe handler. Existing pause/update/resume path is retained.
- **07C source:** Camera Reading already used the shared selector; the new shared gesture behavior applies without changing its camera/session callback.
- **Code/test commits:** `4ef4aa3` shared swipe; `8d1b0db` swipe tests; `33f474c` deterministic swipe gestures; `f36f85e` Simple Reading integration; `670e4c2` Simple Reading position test; `04a7f69` shared-session cursor preservation test.
- **Not yet verified:** tests have been added but not executed. No CI, APK build or device check is being run in this feature phase, per user direction.

### Execution breakdown for SR-2026-12-18-07
- [ ] **07A — Test execution:** run existing shared-selector tests locally when an approved local test environment is available; confirm both swipe directions, taps and active state.
- [ ] **07B — Simple Reading:** confirm screen test passes and script/current index remain unchanged after style switching.
- [ ] **07C — Camera Reading:** add/confirm focused screen-level coverage for style switching while camera preview/session remain intact.
- [ ] **07D — Review:** inspect Voice Reading side-effect from shared selector reuse; retain only if behavior is consistent.
- [ ] **07E — Deferred validation:** CI/APK/device verification is paused until user explicitly resumes that phase.
- **Sequence:** finish feature implementation and focused source/test review before moving to the next Home-card task. Do not start unrelated features or duplicate selector widgets.

## SR-2026-12-23-CAMERA-PORT-01 — Selective camera changes from successful APK
- **Target:** `task/SR-2026-12-16-new-ui-feature-completion`; also verified as repository default branch. `main` remains intact.
- **Source evidence:** camera branch HEAD `9ee31f19acb54edb591b2b1334a593c9e18499e8`; Run #2314 SUCCESS; APK artifact `17619457479`.
- **Ported on target:** crop-aware preview geometry/focus mapping; semicircular zoom dial with read-only numeric value; outside-tap/Back dismissal with other controls concealed; focus/zoom regression tests; native bootstrap lazy audio-engine initialization and serialized off-UI-thread cleanup.
- **Already present; not duplicated:** still-photo capture/private Final Library persistence, photo listing, recording countdown, encoded aspect/crop settings and shared reader session.
- **Not copied:** source `SessionControlBar` replacement (incompatible constructor/interaction contract); source synchronous Camera2 close rewrite (target already has deferred async drain cleanup).
- **Merge guard:** PR #39 is Draft/Audit Only; GitHub reports dirty/unmergeable (101 commits, 23 files). Never merge it wholesale.
- **Validation:** initial analyzer runs failed on pre-existing write-only `_hasStartedCurrentScript` and redundant imports. Removed the unused flag and redundant imports. Exact target-head CI is pending; do not mark PASS until all jobs finish. Device QA remains pending.
- **No branches were created, renamed, deleted or merged.**

- **Follow-up UI port:** adapted the compact Photo/Video camera control bar and expandable D-pad to the target's shared session callbacks; added previous/next word, play/pause and speed controls. Top toolbar now has responsive Flash/Voice Match/recording-timer/quality/Settings actions; quality shortcut hides on narrow widths to prevent overflow.
- **Additional tests:** compact toolbar + D-pad interactions, responsive action sizing, recording-countdown settings. Latest code checkpoint: `36582d2668089e16027ae41cdd2c22fcef93dccb`; exact-head CI is queued/pending.

### SR-2026-12-23-CAMERA-PORT-01 — Code review follow-up
- **Found and corrected:** D-pad Play was forcing Line highlight; it now preserves the user's current Word/Line selection while enabling speed scrolling.
- **Found and corrected:** elapsed recording text was the countdown-settings tap target; a dedicated timer icon now opens Capture Countdown, while elapsed time remains visible.
- **Found and removed:** unused `onPhotoUnavailable` callback from the camera control widget and its call sites/tests.
- **Found and guarded:** native abort closes Camera2 asynchronously; a new start could race deferred cleanup. Native start now returns `CAMERA2_CLEANUP_PENDING`, and Dart retries safely for up to 10 seconds.
- **Documentation correction:** Zoom dial shows a read-only numeric zoom value; it does not provide editable zoom-value text entry.
- **Validation status:** Run #2320 failed on the now-removed unused Simple Reading flag; current exact-head CI must be checked again. No PASS/APK claim until latest HEAD finishes all jobs.

- **Further review fixes:** zoom dial now maps the entire semicircle to the device's actual min/max zoom (not a fixed 1x–10x range); added a 1x–4x midpoint regression test. HD/FHD/4K shortcut now opens Camera Settings, not the general teleprompter sheet. Consolidated duplicate toolbar metric tests.

- **Final logic review:** Auto Scroll's shared toggle also forced Line highlight; corrected the underlying toggle so both D-pad and other Play actions preserve the selected Word/Line style. This closes the earlier partial fix.


## SR-2026-12-24-CAMERA-PHOTO-23-FILE-REFERENCE
- **Purpose:** baseline for checking equivalent Camera UI and Photo Capture responsibilities inside the repository default branch. Compare by behavior/responsibility, not filename alone. Do not delete, merge, or replace files during this audit.
- **Reference:** PRs #35, #36, #38 and #39; 23 unique paths, with roles:
  1. `DEVELOPER_WORK_BOARD.md` — task/problem/status/evidence tracking.
  2. `PROJECT_MASTER.md` — project architecture and core facts.
  3. `voice_reader_camera/lib/services/camera_recorder_service.dart` — camera/photo/video capture and recording control.
  4. `voice_reader_camera/lib/services/recording_file_store.dart` — local media file persistence.
  5. `voice_reader_camera/lib/services/recording_library_service.dart` — saved-media indexing/library operations.
  6. `voice_reader_camera/lib/services/local_app_storage.dart` — local app settings/data persistence.
  7. `voice_reader_camera/lib/models/reader_settings.dart` — reader settings data model.
  8. `voice_reader_camera/tool/android/LiveCamera2SegmentEngine.kt` — Android Camera2 segmented recording/lifecycle.
  9. `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` — main Camera Reading screen and controls.
  10. `voice_reader_camera/lib/ui/screens/saved_recordings_screen.dart` — saved photo/video library UI.
  11. `voice_reader_camera/lib/ui/widgets/camera_background_view.dart` — camera preview display/geometry.
  12. `voice_reader_camera/lib/ui/widgets/camera_zoom_dial.dart` — camera zoom dial/control.
  13. `voice_reader_camera/lib/ui/widgets/session_control_bar.dart` — recording/session controls.
  14. `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart` — camera settings/filter panel.
  15. `voice_reader_camera/test/recording_file_store_test.dart` — media file persistence tests.
  16. `voice_reader_camera/test/recording_library_service_test.dart` — saved-media library tests.
  17. `voice_reader_camera/test/session_control_bar_test.dart` — session control tests.
  18. `voice_reader_camera/test/camera_zoom_dial_test.dart` — zoom control interaction tests.
  19. `voice_reader_camera/test/settings_filter_sheet_test.dart` — camera settings/filter tests.
  20. `voice_reader_camera/test/camera_metering_point_test.dart` — focus/metering point tests.
  21. `voice_reader_camera/test/local_app_storage_focus_anchor_test.dart` — focus-anchor storage tests.
  22. `voice_reader_camera/test/reader_settings_test.dart` — reader settings model tests.
  23. `voice_reader_camera/tool/bootstrap_android.sh` — Android native build/bootstrap tooling.
- **Audit rule:** in the default branch, classify each reference responsibility as SAME WORK, RELATED WORK, or UNIQUE WORK; list any differently named implementation files and their evidence. Presence of the same filename alone is not proof of equivalent behavior. Record findings here before proposing code changes.


## SR-2026-12-24-DEFAULT-BRANCH-FUNCTION-MATCH
- **Checked branch:** repository metadata confirms `task/SR-2026-12-16-new-ui-feature-completion` is both the default branch and active development branch. This audit checks work/responsibility, not branch-to-branch merge status.
- **Tree result:** all 23 reference paths from SR-2026-12-24-CAMERA-PHOTO-23-FILE-REFERENCE exist in the default branch with the same paths. No missing reference path was found.
- **Same-work matches:** all 23 roles are represented by their exact same-named files: both Markdown records; the 6 camera/storage/settings/native service/model files; the 6 camera screen/widget files; all 8 named regression-test files; and `tool/bootstrap_android.sh`. No differently named replacement is needed for these 23 baseline responsibilities.
- **Additional related files found in the default branch (not duplicates by filename or responsibility):**
  - Camera capture/recording specializations: `lib/services/live_camera2_recording_service.dart`, `dual_camera_recording_service.dart`, `live_matched_recording_service.dart`; these cover Camera2 rolling segments, dual-camera capture and matched recording respectively, alongside the standard `camera_recorder_service.dart`.
  - Media sharing: `lib/services/recording_share_service.dart` shares an already-saved file; it does not replace file persistence or library indexing.
  - Camera settings UI: `lib/ui/widgets/camera_filter_quick_sheet.dart` is the quick preset panel and `compact_camera_settings_sheet.dart` is compact camera configuration; `settings_filter_sheet.dart` remains the broader settings/filter sheet. Related UI, distinct scopes.
  - Additional supporting services include `camera_filter_preset_queue.dart`, `camera_lens_selection.dart`, `recording_countdown_controller.dart`, and `video_filter_export_service.dart`; they handle specific camera pipeline concerns, not duplicate the reference services.
  - Additional tests include `camera_recorder_service_test.dart`, `live_camera2_recording_service_test.dart`, `dual_camera_recording_service_test.dart`, `live_matched_recording_service_test.dart`, `camera_filter_quick_sheet_test.dart`, and `compact_camera_settings_sheet_test.dart`; these extend coverage for specialized flows.
  - Native helpers such as `NativeThreadShutdownGuard.kt` and `CameraEffectFactory.kt` support safe shutdown/effects; they do not replace `LiveCamera2SegmentEngine.kt`.
- **PR #39 guard:** PR #39 is Draft/open and GitHub marks it dirty/unmergeable (101 commits, 23 changed files). Its own audit says the target already had still-photo capture/private Final Library persistence, photo listing, countdown execution, aspect/crop settings and shared session architecture; selected source fixes were adapted directly to the target. Do not merge PR #39 wholesale.
- **Conclusion:** 23/23 reference responsibilities have same-path files in the default branch. Related supporting files also exist, but the inspected tree and file roles do not establish any confirmed duplicate that should be deleted. No code files were changed or removed in this audit; only this work-board record was updated.


## SR-2026-12-26-CAMERA-QUICK-SETTINGS-01 — Three-dots routing
- **Scope:** fix only the Camera Reading overflow / Three Dots action; Gear and D-pad/filter controls are unchanged.
- **Root cause:** `SessionControlBar` labelled the overflow action `Camera Quick Settings`, but its callback opened `QuickReaderControlsSheet` (reader settings). The existing `CompactCameraSettingsSheet` is the correct camera configuration UI.
- **Fix:** renamed the callback contract to `onOpenCameraQuickSettings` and wired it to `_openSettingsSheet(cameraSettings: true)`; reused the existing camera settings sheet and settings persistence path. No new UI/service/file.
- **Files:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`, `voice_reader_camera/test/session_control_bar_test.dart`.
- **Commits:** test contract `9efb7db85c102952b3c70cc70efde81e6f515430`; callback naming `1059db97451dff69f58bed5c10f235a9315c1c27`; screen wiring `597e858073b3dc4fb92b46fdd979a1d1d0650028`.
- **Verification:** regression test added for overflow callback dispatch; Flutter test/analyze, exact-head CI, APK and physical-device check not yet verified. **Status: PARTIAL — do not call DONE until verification passes.**

- **Follow-up verification:** Run #2392 exposed a test-harness compile error (out-of-scope callback in the existing Photo shutter test), not a production-screen error. Corrected that test callback in commit `b16ebc95d0bfeeda1ed7ac0891ccae3230af1ccd`. The failed run's focused tests and remaining jobs were skipped; latest-head CI has not yet been observed. Do not mark DONE until a run against the corrected head passes.
- **Settings behavior inspected:** `_openSettingsSheet(cameraSettings: true)` builds the existing `CompactCameraSettingsSheet`; its `onChanged` handler calls `_sessionController.updateSettings` (persisted settings path), blocks camera/recording-sensitive changes during recording, and reinitializes/switches the camera for supported configuration changes. Existing sheet tests cover controls/scrolling/self-timer; physical device interaction remains unverified.


## SR-2026-12-26-CAMERA-23FILE-RECHECK-01 — Camera behavior comparison
- **Compared:** default branch `task/SR-2026-12-16-new-ui-feature-completion` against PR #39 source `task/SR-2026-12-23-CAMERA-UI-CORRECTIONS-01` @ `9ee31f19acb54edb591b2b1334a593c9e18499e8`; all 23 PR paths exist on target and have target-specific content. PR #39 remains Draft/unmergeable; do not merge or copy its files wholesale.
- **Already adapted on target:** crop-aware preview geometry/focus mapping and regression tests; semicircular hardware-bounded zoom dial/dismissal; existing Photo/Video, local photo library, countdown and encoded-video aspect/crop pipeline. No duplicate files/UI required.
- **Three Dots:** callback now opens existing `CompactCameraSettingsSheet`. It contains quality, supported FPS/stabilization, encoded aspect ratio, Grid, Self Timer, Fit/Fill, recording limit and capability-gated Dual Camera settings.
- **Important limits found:** aspect ratio + Fit/Fill affect encoded video output after recording, not live preview or still photos. Still photos are saved as original CameraX JPEG. Zoom changes lens magnification, not the preview window size. Camera preview fills the screen content area, but no separate user-controlled preview-resize/fullscreen toggle was found.
- **During recording:** the settings callback blocks lens and recording-configuration changes; live zoom/exposure/focus and the separate queued filter control remain distinct paths. Therefore Three Dots cannot currently apply all output settings mid-recording.
- **Distortion report:** preview uses orientation-aware aspect ratio with `BoxFit.cover`, preserving proportions but center-cropping edges. Source code alone cannot prove the reported flattened/stretched saved photo/video; verify a real photo and MP4 dimensions/orientation on device before changing capture geometry.
- **Verification:** source and widget-test review only. Exact-head Actions run for checkpoint `a44a431f69e8636f7203703ccf6606db2c1e36e3` is pending with no jobs reported yet; no APK/device proof. **Status: PARTIAL.** Next: finish exact-head CI, then reproduce photo/video geometry on device and fix only a confirmed defect.


## CAM-UI-2026-12-26-01 — Approved camera glass toolbar
- **Scope:** match the user-supplied full-screen camera blueprint; remove only the opaque top-toolbar capsule/background. Preserve toolbar icons, order, dimensions, callbacks, Script Loader surface, bottom controls and aspect-ratio letterboxing.
- **Changed:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` — top toolbar decoration is transparent; no controls or layout dimensions changed.
- **Branch / code commit:** `task/SR-2026-12-16-new-ui-feature-completion` / `557f652488788dbfddb3ee8983df9bfbe1398af3`.
- **Status:** PARTIAL — source edit committed; focused tests, full suite, APK/manifest and device visual check not yet verified. Script Loader dark surface intentionally retained.

## CAM-2026-12-30-VIDEO-START-01 — Normal Video silent-start failure
- **Root defect:** service silently returned for null/uninitialized controller; screen then had no failure postcondition, so countdown could finish without Recording UI/timer.
- **Fix:** throw explicit `StateError` for unavailable/already-recording controller; screen now rejects a false recording postcondition and uses existing error + preview-restore path.
- **Files:** `voice_reader_camera/lib/services/camera_recorder_service.dart`; `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`; `voice_reader_camera/test/camera_recorder_service_test.dart`.
- **Test:** added regression for uninitialized controller. Test execution not available locally; exact-HEAD CI still required.
- **References:** Flutter Camera recipe; Android CameraX architecture / VideoCapture lifecycle docs. Google Camera app source is not public; no claim of inspecting its private code.
- **Remaining:** investigate black live preview separately; run focused + full Flutter tests, Analyze, Android JVM, ARM64 APK/manifest; user must verify front/rear preview and real video start/stop/save/playback on device.
- **Status: PARTIAL** — no APK/device proof yet.


## SR-2026-12-30 Camera follow-up — source recheck
- **Current HEAD at review:** `1db86886d72394e3ae75b0227af898f96ff6da0c` (docs-only commit after code parent `3866c51f`). `DEVELOPER.md` is absent; this branch remains the authorized work branch.
- **Normal Video guard is already implemented:** `CameraRecorderService.startVideoRecording()` throws if controller is null/uninitialized, and the screen checks the recording-state postcondition. Existing `camera_recorder_service_test.dart` includes the uninitialized-controller regression test. Do not duplicate this fix. Exact-head CI Run #2465 is pending; no jobs or APK artifact are available yet.
- **Preview black path:** `CameraBackgroundView` deliberately renders black when controller is null, uninitialized, or has no `previewSize`. `_initCamera` catches initialization errors into session status; the screen renders status text inline. Photo saving confirms the still-capture path but does not prove the Flutter preview texture is rendering. No source evidence yet identifies which black-preview condition occurs on-device.
- **Frame size vs capture resolution:** the Advanced Camera Settings Aspect Ratio changes the preview output-frame geometry and the saved photo/video frame; it does not change the physical sensor or the CameraController resolution preset. Video Quality changes the controller preset and reinitializes it. The current settings callback persists aspect/crop changes and notifies the screen; quality/FPS/stabilization changes reinitialize the controller. Device confirmation of visible frame resizing is still missing.
- **Official reference:** Android CameraX recommends a lifecycle-bound Preview use case connected to PreviewView; Flutter camera requires a completed controller initialization and CameraPreview for display. Google Camera's proprietary app source is not publicly available, so its internal code cannot be compared directly. Current custom preview compositor, controller lifecycle and actual preview texture require device-level validation.
- **Branch comparison:** Camera correction branch is highly divergent (101 ahead / 690 behind at this comparison); no wholesale port is safe. Keep canonical implementation and port only individually verified fixes.
- **Status: PARTIAL/BLOCKED for final camera acceptance.** No code change in this follow-up because black-preview root cause and nonresponsive size/buttons are not reproducible from source alone. Next: exact-head CI/APK; inspect on-device controller initialized/previewSize/status and CameraX preview surface; verify each control (lens, zoom, exposure, aspect frame, quality/FPS/stabilization, photo, video start/stop/save/playback) on the target phone. Do not mark DONE without that evidence.


## CAM-E2E-2026-12-30-01 — Camera end-to-end micro-task verification
- **Goal:** verify Camera Reading as one complete user journey, from opening Camera to capture, saving, finding, playing, sharing/exporting and deleting media. Each checkbox is a separate small task; do not mark a parent complete until every child has evidence.
- **Reference rule:** compare expected behavior to Android CameraX/Camera2 and Flutter camera lifecycle/use-case guidance. Google Camera is proprietary; compare observable behavior, not unavailable private source. Reuse existing implementation.
- **A. Open + readiness**
  - [ ] A01 Tap Camera Reading card; verify correct screen and no startup crash.
  - [ ] A02 Verify camera permission; request only if not granted; test denial/retry/settings-return.
  - [ ] A03 Enumerate cameras; verify front and rear lens IDs.
  - [ ] A04 Initialize selected camera; verify controller exists, initialized=true, previewSize non-null.
  - [ ] A05 Bind/render live Preview; verify first frame arrives, not merely a black widget.
  - [ ] A06 Repeat camera selection, initialization and first-frame check after front/rear switch.
  - [ ] A07 Background/resume, lock/unlock and return from Settings; verify lifecycle releases/rebinds preview safely.
  - [ ] A08 Verify initialization errors/timeouts are visible and Retry recovers.
- **B. Preview frame + screen geometry**
  - [ ] B01 Verify preview aspect/orientation and portrait/landscape rotation.
  - [ ] B02 Verify Fit/Fill/crop without stretching; compare preview and saved output framing.
  - [ ] B03 Change Original, 9:16, 16:9 and 1:1; verify visible frame changes immediately and stays centered.
  - [ ] B04 Distinguish preview-frame ratio from capture resolution/quality; record both.
  - [ ] B05 Test compact/tall/wide screens, insets, cutouts and landscape; no clipped/overlapping/unreachable controls.
  - [ ] B06 Verify loader expand/collapse and all camera controls remain tappable.
- **C. Visible button → action → result map**
  - [ ] C01 Flash/Torch: cycle supported states; verify physical torch and displayed state; explain front-camera limitation.
  - [ ] C02 Lens: switch front/rear; verify preview, selected icon and capture use same lens.
  - [ ] C03 Zoom: open dial, change levels, verify live magnification and hardware min/max; dismiss by outside tap/Back.
  - [ ] C04 Focus/Exposure: tap preview point; verify focus/metering; change exposure and verify brightness.
  - [ ] C05 Grid: toggle; verify appears/disappears and is not saved into media.
  - [ ] C06 Timer: select delay; verify countdown/cancel and distinguish it from video-start countdown.
  - [ ] C07 Photo/Video: switch both ways; verify selected state and correct shutter action.
  - [ ] C08 Quality/FPS/Stabilization: change separately; verify reconfiguration, selected state and output metadata.
  - [ ] C09 Filter/effect: test each existing preset; determine preview-only vs baked into saved output.
  - [ ] C10 Three-dot Camera Settings: each setting opens correct sheet, persists after close/reopen and applies supported changes.
  - [ ] C11 Gear: opens only Teleprompter/scroll settings, not camera settings.
  - [ ] C12 Double-arrow: verify documented expand/collapse action; must not unexpectedly open filter bottom sheet.
  - [ ] C13 Gallery button: opens saved media and returns to camera safely.
  - [ ] C14 D-pad/scroll: verify play/pause, direction/speed and script cursor separately.
  - [ ] C15 Every visible icon: map to one handler, enabled/disabled state and visible feedback; mark unsupported controls unavailable, never silently inert.
- **D. Photo end-to-end**
  - [ ] D01 Tap Photo shutter; verify one capture request and shutter feedback.
  - [ ] D02 Verify returned image exists, is non-empty and decodes.
  - [ ] D03 Verify orientation, dimensions, aspect/crop and selected lens in saved photo.
  - [ ] D04 Verify persistence in app recording storage and exactly one Final Library entry.
  - [ ] D05 Open photo in-app; verify full image renders.
  - [ ] D06 Share/export photo; verify receiving target gets a readable file.
  - [ ] D07 Delete photo; verify file and library entry removed and list refreshed.
- **E. Video end-to-end**
  - [ ] E01 Switch to Video; verify video shutter and settings state.
  - [ ] E02 Check/request microphone permission; denial must be explained, not silently treated as audio capture.
  - [ ] E03 Run countdown; verify cancel/back and no premature recording state.
  - [ ] E04 Initialize audio-enabled camera; verify initialized controller immediately before start.
  - [ ] E05 Start native VideoCapture; verify service postcondition isRecordingVideo=true.
  - [ ] E06 Verify recording indicator and elapsed timer start only after native recording starts.
  - [ ] E07 Verify actual audio/video capture; check microphone signal and advancing duration.
  - [ ] E08 Verify Pause/Resume if supported; check segment/timestamp continuity.
  - [ ] E09 Tap Stop; verify native stop completes and returns a real output file.
  - [ ] E10 Verify finalization/merge/export completes; prevent duplicate stop/finalize races.
  - [ ] E11 Verify MP4 exists, decodes/plays, has duration, video stream, expected resolution/orientation and audio when permitted.
  - [ ] E12 Persist MP4 in app-private recordings; verify unique filename and no temp/partial file shown as final.
  - [ ] E13 Index exactly once in Recording Library; verify metadata, thumbnail/duration and ordering.
  - [ ] E14 Open/play video in-app; verify playback, seek, pause/resume and return to library.
  - [ ] E15 Share/export/download to user-accessible destination; verify file appears and opens. Internal app save is not public Download.
  - [ ] E16 Delete video; verify file, thumbnail, index and temporary segments are cleaned up.
  - [ ] E17 Force-stop/background/interruption during recording; verify recovery or clear incomplete-file handling.
- **F. Automated verification + comparison**
  - [ ] F01 Map every visible control to existing callback/service/native method and matching test; record missing links.
  - [ ] F02 Add focused widget/service regression tests for untested state transitions before fixes.
  - [ ] F03 Add full Camera screen responsive tests across portrait/landscape and compact/large constraints.
  - [ ] F04 Run focused Flutter camera tests, full Flutter suite and Flutter Analyze.
  - [ ] F05 Run Android native JVM tests, ARM64 release APK build and merged-manifest audit on exact final SHA.
  - [ ] F06 Review CI logs/artifact; install exact APK on target phone and execute A–E.
  - [ ] F07 Compare observed behavior with CameraX lifecycle/use-case guidance; record PASS/PARTIAL/FAIL and evidence per child.
  - [ ] F08 Record exact commit, tests, CI run, APK SHA and device evidence; only then close parent.
- **Existing implementation to reuse:** teleprompter_camera_screen.dart, camera_recorder_service.dart, camera_background_view.dart, recording_file_store.dart, recording_library_service.dart, saved_recordings_screen.dart, recording_share_service.dart, compact_camera_settings_sheet.dart, session_control_bar.dart. Existing camera, zoom, settings, session, file-store, library and saved-recordings tests must be extended before creating duplicates.
- **Known comparison gaps:** preview may be black when controller/initialization/previewSize is unavailable; device root cause is unknown. Normal video uninitialized-controller guard + regression test already exist. Aspect/crop and saved-media export require separate proof. Internal app save is not the same as user-visible Download.
- **Parent status: NOT STARTED (task decomposition only). No code changed by this task.**



## CAM-3G-2026-12-30-02 — Camera function-by-function three-gate execution map

**Purpose:** Replace broad checklist completion with atomic behavior tasks. Each leaf task is one observable function/action. Every leaf has exactly three mandatory gates. A leaf is NOT complete until all three gates PASS; the next dependent leaf must not start before then. No blanket PASS from source inspection or CI.

**Three gates required for EVERY leaf**
- **G1 — Official contract + source trace:** cite the relevant official Android/Flutter API documentation; identify the exact existing UI event, callback, service method, state transition, permission, and output. Compare official expected behavior with current source. If official docs do not define the UX, record that as an app-level acceptance rule, not an official claim.
- **G2 — Isolated implementation + automated proof:** reproduce the behavior in an existing focused test (write failing regression first when a defect exists); make the smallest fix in canonical files; run the focused test and relevant Analyze/lint. PASS requires actual command output. If code already works, add/retain a test that proves it; do not rewrite it.
- **G3 — Integrated runtime proof:** test the exact built APK on the target Android device and verify the user-visible result and saved artifact where relevant. For non-device behavior, use an explicit integration test. Record device/OS, APK SHA, steps, expected vs actual, and evidence. CI alone cannot pass G3. If no device evidence is available, mark BLOCKED/PARTIAL and stop dependent work.

**Execution lock:** Work strictly in ID order within dependencies. A failed gate returns to that same leaf; do not advance. A leaf can be marked PASS only when G1+G2+G3 pass. A whole feature is PASS only when all its leaves pass. Final integration begins only after all component leaves pass. Do not claim DONE while any leaf is open, blocked, partial, or failed.

**Leaf task record format:** `ID | action | existing source/test | G1 official contract | G2 test + code | G3 runtime proof | status`. Add exact function names after re-reading the current HEAD; never infer them from old audit text. Reuse current tests and services. No duplicate screens/services/tests or new report files.

### Execution checkpoint — CAM-A01 (2026-12-30)
- **G1 PASS:** Flutter's official navigation contract defines a screen as a Route; `Navigator.push(MaterialPageRoute)` adds it to the stack and `pop` returns. Reference: https://docs.flutter.dev/cookbook/navigation/navigation-basics
- **Source trace:** Home Camera card key `home-card-camera` → `HomeScreen.build` callback `onCamera` → `_openScreen(const TeleprompterCameraScreen())` → `_openScreen(Widget)` uses `Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen))`. App root is `MaterialApp(home: SplashScreen())`; Home is reached through the existing startup flow.
- **Existing G2 evidence candidate:** `voice_reader_camera/test/home_screen_test.dart`, test `Home Camera, Audio and Library cards open their named screens`; it taps the Camera card, observes a pushed MaterialPageRoute and checks the builder returns exactly one `TeleprompterCameraScreen`. The test has not yet been executed in this checkpoint; exact-HEAD Actions run #2472 is pending with no jobs returned. Do not mark G2 PASS until test output is available.
- **G3 BLOCKED:** requires tapping Camera Reading in the exact APK on the target phone and confirming the screen opens once without startup crash. No device evidence available in this checkpoint.
- **Task status:** PARTIAL — G1 PASS; G2 awaiting executed test evidence; G3 awaiting target-phone evidence. Do not start CAM-A02 until G2 and G3 pass.
- **Branch/HEAD:** `task/SR-2026-12-16-new-ui-feature-completion` / `cd412a5c2def3a48a1a2c169787cc90c1e01f50f` at inspection; repository metadata confirms this is the default branch. `DEVELOPER.md` is absent (404). No source code changed.

### Part A — Camera entry, permission and controller

- [ ] **CAM-A01 App entry route:** Home Camera action → intended Camera screen. G1 Flutter navigation contract; G2 route/widget test; G3 tap from Home on APK and confirm one Camera screen.
- [ ] **CAM-A02 Permission state read:** granted/denied/permanently denied states. G1 Android runtime permission docs; G2 permission-state tests; G3 verify existing granted permission is respected and denied state gives clear recovery.
- [ ] **CAM-A03 Permission request:** request CAMERA only when needed. G1 Android permission request docs; G2 request/denial tests; G3 fresh-install permission flow.
- [ ] **CAM-A04 Camera enumeration:** obtain available cameras and valid lens descriptors. G1 Flutter camera API; G2 empty/one/multiple camera tests; G3 enumerate on device.
- [ ] **CAM-A05 Initial controller creation:** correct selected camera + resolution/audio configuration. G1 CameraX lifecycle/use-case docs and Flutter camera API; G2 controller configuration test; G3 initialize on device without uncaught error.
- [ ] **CAM-A06 Controller initialize completion:** wait for initialized state before dependent actions. G1 Flutter CameraController docs; G2 async-order regression test; G3 verify first usable state on device.
- [ ] **CAM-A07 Preview first frame:** render live texture/preview, not black fallback. G1 CameraX Preview docs; G2 widget/controller-state tests; G3 visibly verify live front and rear preview.
- [ ] **CAM-A08 Preview error state/retry:** expose failure and retry without silent black state. G1 Flutter camera error contract; G2 failure/retry tests; G3 induce/recover from unavailable camera if safely possible.
- [ ] **CAM-A09 Lens switch:** front ↔ rear and controller replacement. G1 CameraX camera selector docs; G2 switch/state tests; G3 verify both lenses render.
- [ ] **CAM-A10 Lifecycle resume:** restore controller after app resumes. G1 CameraX lifecycle docs; G2 pause/resume test; G3 background/foreground phone test.
- [ ] **CAM-A11 Lifecycle dispose:** release resources exactly once and prevent stale callbacks. G1 Flutter lifecycle/dispose docs; G2 dispose/race regression tests; G3 leave/reopen Camera repeatedly.
- [ ] **CAM-A12 Concurrent actions guard:** prevent capture/switch/dispose overlap. G1 CameraX use-case/lifecycle constraints; G2 deterministic race tests; G3 rapid tap and background/foreground device test.

### Part B — Preview geometry, orientation and responsive layout

- [ ] **CAM-B01 Sensor/display orientation:** map sensor and display rotations correctly. G1 Android CameraX rotation docs; G2 rotation mapping tests; G3 portrait/landscape preview.
- [ ] **CAM-B02 Preview frame ratio:** derive preview frame without confusing it with encoded output ratio. G1 CameraX PreviewView/rotation docs; G2 geometry tests; G3 compare on-device frame.
- [ ] **CAM-B03 Fit/crop behavior:** no stretch; verify cover/crop boundaries. G1 Flutter BoxFit + CameraX Preview docs; G2 crop geometry tests; G3 compare frame edges.
- [ ] **CAM-B04 Output aspect selection:** Original/9:16/16:9/1:1 selection state. G1 Android video/recording output docs; G2 setting tests; G3 record sample and inspect actual dimensions/rotation metadata.
- [ ] **CAM-B05 Preview/output consistency:** preview framing matches saved photo/video contract. G1 CameraX use-case and MediaStore docs; G2 exporter/metadata tests; G3 compare preview with saved output.
- [ ] **CAM-B06 Responsive controls:** compact/tall/landscape/cutout/font scaling. G1 Android window insets + Flutter layout docs; G2 screen-size widget matrix; G3 test target phone orientations and system insets.
- [ ] **CAM-B07 Loader overlay:** open/close, load script and auto-close behavior. G1 Flutter gesture/state docs; G2 loader widget tests; G3 perform load and verify overlay state.

### Part C — Each camera control (one action per leaf)

- [ ] **CAM-C01 Torch toggle:** state reflects supported lens/torch availability. G1 CameraX torch docs; G2 torch capability/state tests; G3 verify rear torch on device; front unsupported state handled.
- [ ] **CAM-C02 Zoom minimum/maximum:** clamp to device-reported range. G1 CameraX zoom ratio docs; G2 range/clamp tests; G3 verify visible zoom endpoints.
- [ ] **CAM-C03 Zoom interaction:** slider/dial updates preview. G1 CameraX zoom control docs; G2 interaction tests; G3 verify smooth visible response.
- [ ] **CAM-C04 Focus point:** tap-to-focus coordinate mapping and focus result. G1 CameraX focus/metering docs; G2 coordinate/state tests; G3 tap near/far subjects and observe.
- [ ] **CAM-C05 Exposure adjustment:** clamp and apply exposure compensation. G1 CameraX exposure docs; G2 bounds tests; G3 verify visible exposure change.
- [ ] **CAM-C06 Grid toggle:** overlay appears/disappears without affecting capture. G1 app UI contract + Flutter overlay behavior; G2 grid widget tests; G3 compare preview and saved media.
- [ ] **CAM-C07 Timer selection:** supported delay selection and state. G1 app timer contract; G2 timer state tests; G3 select each delay and verify displayed selection.
- [ ] **CAM-C08 Timer countdown:** shutter/record begins only after selected delay; cancellation works. G1 app interaction contract; G2 fake-clock/cancel tests; G3 verify on device.
- [ ] **CAM-C09 Photo/Video mode switch:** mode and controls update together. G1 CameraX capture use-case docs; G2 mode transition tests; G3 switch repeatedly on device.
- [ ] **CAM-C10 Video quality selection:** supported quality fallback is explicit. G1 CameraX QualitySelector docs; G2 unsupported-quality tests; G3 inspect resulting recording dimensions.
- [ ] **CAM-C11 FPS selection:** supported frame-rate behavior and fallback. G1 CameraX video frame-rate docs; G2 capability/fallback tests; G3 inspect sample output metadata.
- [ ] **CAM-C12 Stabilization selection:** capability-gated state, no false success. G1 CameraX stabilization docs; G2 unsupported/supported tests; G3 verify on supported device or record unsupported.
- [ ] **CAM-C13 Filter selection:** each existing filter maps to one stable selected state. G1 app filter contract; G2 filter-state tests; G3 compare live preview.
- [ ] **CAM-C14 Filter rendering:** selected filter is actually rendered and removed on reset. G1 Flutter image/color processing docs used by implementation; G2 render/export tests; G3 verify preview and saved media separately.
- [ ] **CAM-C15 Filter panel toggle:** existing double-arrow expands/collapses the side panel as specified, not a bottom sheet. G1 approved app interaction contract; G2 control callback/layout tests; G3 verify side placement on phone.
- [ ] **CAM-C16 Quick Settings menu:** three-dot opens camera quick settings only. G1 app navigation contract; G2 menu action tests; G3 open/close and apply one setting.
- [ ] **CAM-C17 Teleprompter settings:** Gear opens only scrolling/teleprompter settings. G1 app navigation contract; G2 destination test; G3 verify no camera quick-settings sheet opens.
- [ ] **CAM-C18 Every visible icon audit:** each visible icon has one documented handler, state effect and user feedback; unavailable controls are explicit. G1 relevant API docs per handler; G2 exhaustive control-map test; G3 tap each control and record result.

### Part D — Photo capture to library and user export

- [ ] **CAM-D01 Shutter eligibility:** shutter enabled only when camera is ready and not conflicting. G1 Flutter CameraController capture contract; G2 eligibility tests; G3 tap during ready/busy states.
- [ ] **CAM-D02 Native photo capture:** takePicture returns a valid file. G1 Flutter camera takePicture docs; G2 success/error tests; G3 capture on device.
- [ ] **CAM-D03 Photo validation:** file exists, non-zero, decodable image. G1 Android image/media docs; G2 corrupt/empty/decode tests; G3 open captured original.
- [ ] **CAM-D04 Photo orientation/dimensions:** metadata and displayed orientation correct. G1 Android ExifInterface docs; G2 EXIF tests; G3 portrait/landscape and front/rear checks.
- [ ] **CAM-D05 Photo persistence:** copy to app's canonical recording/media location safely. G1 Android app-specific storage docs; G2 copy/atomic-failure tests; G3 restart app and reopen photo.
- [ ] **CAM-D06 Photo indexing:** library lists only valid saved files, no duplicate rows. G1 app library contract + Android storage docs; G2 index/recovery tests; G3 confirm one item after restart.
- [ ] **CAM-D07 Photo viewer:** selected item opens correct media and returns safely. G1 Android content URI contract; G2 viewer routing tests; G3 open/back on device.
- [ ] **CAM-D08 Photo share/export:** share uses a readable content URI and temporary permission. G1 Android Sharesheet/FileProvider docs; G2 URI grant tests; G3 share to a compatible app.
- [ ] **CAM-D09 Photo download/public save:** explicit user-visible destination and success/failure feedback. G1 Android MediaStore docs; G2 insert/write/rollback tests; G3 verify file in system Gallery.
- [ ] **CAM-D10 Photo delete:** remove file and index consistently with confirmation. G1 Android storage/delete docs; G2 delete/recovery tests; G3 delete and verify absence after restart.

### Part E — Video recording state machine

- [ ] **CAM-E01 Video mode readiness:** controller/use-cases ready before countdown. G1 CameraX VideoCapture docs; G2 readiness test; G3 enter Video mode on device.
- [ ] **CAM-E02 Microphone permission:** request/deny/grant handling. G1 Android RECORD_AUDIO docs; G2 permission tests; G3 test granted and denied states.
- [ ] **CAM-E03 Countdown start:** selected delay begins exactly once. G1 app timer contract; G2 deterministic timer test; G3 verify one countdown.
- [ ] **CAM-E04 Countdown cancel:** cancel prevents native recording start. G1 app interaction contract; G2 cancellation regression test; G3 cancel on device.
- [ ] **CAM-E05 Audio-enabled controller setup:** reconfigure only when needed and await completion. G1 Flutter camera recording docs; G2 init ordering tests; G3 verify controller ready before start.
- [ ] **CAM-E06 Native recording start:** startVideoRecording reaches native active state or returns a surfaced error. G1 Flutter CameraController startVideoRecording docs; G2 null/uninitialized/throw/postcondition tests; G3 start on phone and confirm real recording.
- [ ] **CAM-E07 Recording state UI:** indicator appears only after native start succeeds. G1 app state contract; G2 state transition tests; G3 verify indicator on device.
- [ ] **CAM-E08 Recording timer:** duration begins with active recording and stops with it. G1 app timer contract; G2 fake-clock/state tests; G3 compare elapsed time with sample.
- [ ] **CAM-E09 Video content:** non-empty moving frames are recorded. G1 CameraX Recorder/VideoCapture docs; G2 fake/native integration tests; G3 play sample and verify motion.
- [ ] **CAM-E10 Audio content:** microphone audio is included when permission granted. G1 CameraX audio-enabled recording docs; G2 audio config/error tests; G3 playback and verify audio.
- [ ] **CAM-E11 Pause recording:** pause state and output continuity. G1 CameraX Recorder pause docs; G2 pause transition tests; G3 pause/resume sample.
- [ ] **CAM-E12 Resume recording:** resumes same logical session or explicit supported segment behavior. G1 CameraX Recorder resume docs; G2 resume transition tests; G3 verify sample.
- [ ] **CAM-E13 Stop request:** stop action accepted once and disables conflicting controls. G1 CameraX stop docs; G2 duplicate-stop tests; G3 tap stop and verify state.
- [ ] **CAM-E14 Finalization callback:** wait for native finalize success/error before save. G1 CameraX VideoRecordEvent.Finalize docs; G2 finalize event tests; G3 wait for finalized sample.
- [ ] **CAM-E15 MP4 validation:** verify playable container, duration and tracks, not just non-zero bytes. G1 Android MediaExtractor/MediaMetadataRetriever docs; G2 invalid/truncated/no-track tests; G3 inspect and play output.
- [ ] **CAM-E16 Private persistence:** move finalized file to canonical app storage and clean temp only after success. G1 Android app-specific storage docs; G2 copy/rollback/cleanup tests; G3 force-close/reopen and play.
- [ ] **CAM-E17 Library indexing:** index finalized valid video once. G1 app library contract; G2 missing/corrupt/duplicate index tests; G3 verify after process restart.
- [ ] **CAM-E18 Playback:** correct item opens and plays to completion. G1 Android Media3 docs; G2 playback state/error tests; G3 play on device.
- [ ] **CAM-E19 User export/download:** explicit export to public media via MediaStore or supported share flow. G1 Android MediaStore + Sharesheet docs; G2 permission/URI/rollback tests; G3 verify outside app in Gallery/files.
- [ ] **CAM-E20 Delete and cleanup:** remove selected media, index row and orphan temp safely. G1 Android storage docs; G2 delete/failure/recovery tests; G3 restart and verify absence.
- [ ] **CAM-E21 Interrupted recording recovery:** process death, app background, lens switch and storage-full errors end in a recoverable state. G1 CameraX lifecycle/finalize docs; G2 interruption/error tests; G3 safe device interruption tests and recovery check.

### Part F — App-level integration and release gates

- [ ] **CAM-F01 Photo complete journey:** Camera open → preview → photo → validate → save → library → view.
- [ ] **CAM-F02 Photo export journey:** saved photo → share → public download → system Gallery → delete.
- [ ] **CAM-F03 Video complete journey:** Video mode → permission → countdown → record → pause/resume → stop → finalize → validate → private save.
- [ ] **CAM-F04 Video library journey:** index → playback → share/export/download → system Gallery → delete.
- [ ] **CAM-F05 Cross-feature regression:** camera controls, script overlay, reader settings and navigation do not break each other.
- [ ] **CAM-F06 Automated verification:** focused tests, related regressions, full Flutter suite, Analyze, Android JVM tests.
- [ ] **CAM-F07 Exact-HEAD release verification:** ARM64 APK build, merged manifest audit, artifact SHA-256, install the exact artifact.
- [ ] **CAM-F08 Official-source review:** every leaf has source URL + relevant API/contract note; no claim exceeds what official docs establish.
- [ ] **CAM-F09 Final device acceptance:** all Photo/Video journeys and supported controls pass on target phone; attach actual results.
- [ ] **CAM-F10 Final code review + documentation:** review diffs for regressions/duplication; update this board and PROJECT_MASTER with commit SHA, test output, CI run, APK hash, device/OS and remaining limitations.

### Official reference index (use the exact relevant section for each leaf)
- Flutter camera API: https://pub.dev/documentation/camera/latest/camera/CameraController-class.html
- Flutter camera recipe: https://docs.flutter.dev/cookbook/plugins/picture-using-camera
- CameraX architecture: https://developer.android.com/media/camera/camerax
- CameraX Preview: https://developer.android.com/media/camera/camerax/preview
- CameraX image capture: https://developer.android.com/media/camera/camerax/take-photo
- CameraX video capture: https://developer.android.com/media/camera/camerax/video-capture
- Android runtime permissions: https://developer.android.com/training/permissions/requesting
- Android app-specific storage: https://developer.android.com/training/data-storage/app-specific
- Android shared media / MediaStore: https://developer.android.com/training/data-storage/shared/media
- Android Sharesheet: https://developer.android.com/training/sharing/send
- Android FileProvider: https://developer.android.com/reference/androidx/core/content/FileProvider
- Android MediaExtractor: https://developer.android.com/reference/android/media/MediaExtractor
- Android MediaMetadataRetriever: https://developer.android.com/reference/android/media/MediaMetadataRetriever
- Android window insets: https://developer.android.com/develop/ui/views/layout/edge-to-edge

**Initial status:** PLAN RECORDED / IMPLEMENTATION NOT STARTED. All leaves unchecked. Existing historical reports contain stale/conflicting statements about the video controller silent-return guard; re-read current HEAD before any fix. The latest source audit summary says the guard now throws and a service regression test exists, so do not duplicate that fix. The reported black preview and failed video still require target-device evidence. No feature is marked successful by this plan alone.
