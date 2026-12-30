## SR-2026-12-30 Normal Video pipeline audit
- **Source finding:** Countdown completes in `_toggleRecord`, then `_startRecordingSession` requests Camera + Microphone, reinitializes CameraX with audio, and calls `startVideoRecording()`. UI recording state + duration stopwatch start only when `CameraRecorderService.isRecordingVideo` becomes true.
- **Confirmed silent-failure path:** `CameraRecorderService.startVideoRecording()` returns without error when controller is null/uninitialized. The screen has no `else` status/error for this false postcondition. Therefore this path produces exactly “countdown ends; no recording indicator/timer/error”. It is a proven code defect, but whether this condition occurs on the user's phone is not yet proven.
- **Lifecycle race to instrument:** app background handling can dispose CameraX while recording startup is in flight; lifecycle and capture have separate queues, while the service serializes native camera operations. Check controller identity/initialized state immediately before and after start, plus lifecycle transitions.
- **Stop/save flow:** Normal Video Stop calls CameraX `stopVideoRecording()`, then persists its returned cache file into app-private `recordings/`; storage currently checks existence/non-zero length, not MP4 playability/duration. Library indexing is a later stage. No device evidence yet reaches this stage.
- **Coverage gap:** current service tests fake a permanently initialized controller and a successful start; no test covers null/uninitialized controller or screen-level Countdown→start→recording-state transition. No code changed in this audit.
- **Branch review:** current canonical branch `task/SR-2026-12-16-new-ui-feature-completion` HEAD `f3a489e`; compared Camera correction, photo-recovery, matched-recording and countdown branches. They are divergent/behind; no safe whole-file port. Run #2452 passed all four CI jobs on code SHA `c0996c6`; Run #2458 for current docs HEAD is pending. Device test remains required.
- **Next:** add a failing service regression test for null/uninitialized controller; make the service fail loudly rather than silently return; add screen postcondition/status coverage and lifecycle-race diagnostics; then run focused/full tests, Analyze, Android JVM, exact-HEAD ARM64 APK/manifest, and verify front/rear preview + video on phone. Keep preview rendering as a separate issue.

## Camera device report correction — 2026-12-30
- User clarified Camera permission is available/allowed. The earlier report that the permission option was absent was mistaken; do not treat it as a confirmed Manifest defect. Actual symptoms: photo is saved and visible in Gallery while in-app live preview remains black; Video button/recording does not work. Investigate preview initialization/rendering and Normal Video start/finalization separately. Relevant paths: `_initCamera` → `CameraRecorderService.initCamera` → `CameraBackgroundView`; `_startRecordingSession` → `CameraRecorderService.startVideoRecording` / `_stopAndFinalizeRecording`. No root cause or fix verified.

## Camera Reading responsive UI task — 2026-12-26
- **2026-12-30 user device regression — PARTIAL/BLOCKED:** User reports both camera previews black in Run #2452 APK and camera settings not responding. Source shows black is the fallback for null/uninitialized CameraController or missing previewSize; actual initialization error is only stored as status text. Extra middle row is `CameraFeatureControls` (Word/Line dots + unavailable Blur/Color Grading); filter arrow currently opens a bottom sheet instead of the expected side panel. Runtime cause remains unknown; request camera permission state and visible status/log before modifying camera initialization. No code change in this audit.
- **Implementation checkpoint 2026-12-26:** screenshot-aligned top HUD, middle highlight/effect controls, D-pad position, SafeArea inset handling and Camera-only empty-prompt suppression are in the active default branch through `8f19f07`. HDR, live Background Blur and Color Grading are explicitly unavailable. CameraX/Camera2/dual preview frame composition and photo/video export paths are wired to existing aspect/crop settings; photo settings copy now reflects actual Fit/Fill still-photo export. Verification remains pending exact-HEAD CI and device tests.
- Task `SR-2026-12-26-CAMERA-RESPONSIVE-UI-01` is active on the default branch. Use the supplied full-screen Camera Reading blueprint as the visual authority; preserve existing handlers/services and the separate aspect-ratio bars.
- Responsive scope includes width + height classes, portrait/landscape, safe insets/cutouts, font scaling, loader/D-pad states, capture modes and preview/capture ratio. Existing toolbar metrics and SessionControlBar tests are not full-screen responsive acceptance.
- Baseline finding: the camera body combines a full-screen Stack, a Column with a fixed 76dp top spacer and a separately positioned top toolbar. The preview uses BoxFit.cover over a black backing. Validate the resulting geometry before changing it.
- Relevant camera branches were compared; they are divergent/behind. Select individual verified behavior only; no whole-screen port. Run #2398 verifies the earlier toolbar-capsule commit only; this task remains unverified and device checks are pending.
- A stale camera-correction branch has a height-aware SafeArea/scrollable-loader pattern, but its large screen delta is unsuitable for a whole-file port. Current default has no full TeleprompterCameraScreen widget acceptance test; the existing 240×420 SessionControlBar test is scroll-wrapped and does not verify whole-screen clipping. Build screen-level coverage before layout edits.
- Latest user-provided full-screen camera screenshot supersedes conflicting historical camera layout proposals for this task. Preserve the older PDF/Gallery feature inventory, but do not use it to override the screenshot's positions/icons. Verified handler discrepancy: current bottom double-chevron calls the filter sheet, while the prior approved control rule assigns it to camera-controls expand/collapse; the separate aperture icon is the filter entry. Gear already opens Teleprompter Quick Controls; Three Dots already opens Camera Quick Settings. Background Blur is unsupported and must remain visibly unavailable rather than fake.
- `CameraAspectRatio` controls final encoded output, not the live preview aspect. Preview letterboxing requested by the user is a separate geometry requirement and must be designed/tested independently of encoded crop/fit-fill.

## Current code audit checkpoint — 2026-12-23
- **Audited app-code HEAD:** `c665923857ee70eed7cf3fcf228b0b36c101e387` on `task/SR-2026-12-16-new-ui-feature-completion`. Existing code fixes: `17b6599` (remove duplicate selector key) and `c665923` (pin Line/Word selector below the editor scroll area).
- **Verified exact-HEAD checks, Run #2383:** Flutter Analyze + focused UI 35/35 PASS; full Flutter suite 431/431 PASS; native Android JVM policy tests 30/30 PASS. ARM64 release APK build and merged-manifest audit are the remaining CI stage at this checkpoint.
- **Product inventory:** Home routes/tabs, Script Book CRUD/TXT, Audio Only VoiceReading, Final Library, Settings and core Simple/Camera Reading paths have source and automated coverage. Presence is not device acceptance; keep device labels separate.
- **Simple Reading gaps:** requested compact circular D-pad, visible reading timer, top-position Voice Match, default 140 WPM and YouTube/Blog/Podcast AG preset cycling are not implemented. Current Line/Word selector and core editor/Auto Play/Voice Match/local recording are implemented. Existing `AG Format` dialog handles Automatic/Natural speech/Read code symbols; presenter profiles exist separately.
- **Info gaps:** the first-launch screen is a privacy advisory/acknowledgement, not a full Terms & Conditions screen; Info contains an in-app privacy summary; Feedback copies text to clipboard instead of submitting it.
- **Camera limits:** manual white balance, RAW/DNG, Night Vision, manual microphone source and live background blur are unavailable; photos save original JPEG. Video filters have a native Media3 export bridge and method-channel tests, but physical export still needs verification. Auto Color Grading/AI Face Tracking/Blur remain deferred.
- **Voice/Bluetooth/device:** recognizer continuity and Hindi/English accuracy, actual camera/photo/video/audio output, orientation 0/90/180/270, HID remote pairing and Media3 export remain physical-device checks. Audio Only means camera-free Voice Reading, not a separate audio-file recorder.
- **Deferred by decision:** Analytics and TTS models; no billing/cloud analytics work. Keep user-approved low-RAM and local-first constraints.
- **Next:** complete the ARM64 APK + manifest/artifact gate; then address the confirmed Simple Reading UI/pace gaps before Analytics. Do not mark device verification complete from CI.

## PDF/Gallery reference map — source audit checkpoint 2026-12-23
- Authoritative PDF: `AK Teleprompter V3 Glass Concept - Reference UI (1).pdf`, 11 pages; GitHub Gallery reference images include Camera Reading expanded/collapsed loader, line/word highlight, filters and audio-level meter. Do not delete matching behavior.
- P1 Home: four cards (Simple Reading, Camera Reading, Audio Only, Final Library), Settings, sponsored slot, Home/Script Book/Info tabs. Current Home has all four cards/tabs and consent-gated slot.
- P2 Script Book: Paste, Type, Import TXT; saved entries with Play/Edit/Delete and word/line counts. Current Home-embedded Script Book and ScriptLibraryService/tests exist.
- P3 Settings: local profile/info, Remote Control + Play/Pause/Scroll Up/Down, Simple Script Scrolling, Camera Recording & Video, Delete App Data; Logout copy must reflect no-login architecture. Current Settings screen exists; verify each action and avoid fake account UI.
- P4 Info: installed version/build, What's New, Guide and FAQ are embedded in Home; Feedback currently copies text only, and Privacy/Terms is an in-app summary rather than a published legal destination.
- P5–6 Simple Reading: editor/TXT/import/load, Line/Word, Auto Play, Voice Match and local voice recording exist and current exact-head tests pass. Missing vs user request: compact circular D-pad, visible timer, top Voice Match placement, 140-WPM default and YouTube/Blog/Podcast AG preset cycle.
- **P5 lower control bar (exact distinction):** Speed 30 with up/down arrows at left; red Recording control; Voice Match mic; Auto Play at right. This is the Simple Reading control bar, not the Home/Script Book/Info app navigation. Match the PDF layout and wire existing actions.
- P7–11 Camera Reading: loader, Photo/Video, recording/countdown, exposure/zoom/focus, audio meter, filters, aspect, flash/grid/stabilization/quality and mic routes exist. Manual white balance, RAW/DNG, Night Vision, manual mic source and live background blur are unavailable; still photos remain original JPEG. Video export path is native Media3 but needs device validation.
- Current UI source inventory: splash/startup gate, Home, reading mode chooser, Simple Reading, Voice Reading, Camera, Saved Recordings; shared logo, audio meter, camera background/filter/settings sheets, consent banner, privacy button, quick controls, highlight selector, countdown, script formatter, scrolling view and session controls. These are reference/feature candidates, not automatically obsolete.
- **Potential old-UI deletion candidates:** none approved yet. The codebase currently has one Home screen; old route/feature widgets cannot be removed merely by age/name. First identify exact duplicate visual implementation and verify no PDF/Gallery actions or dependencies.
- No app source was changed or deleted during this reference pass.

## UI reference preservation rule — 2026-12-18
- User instruction: do not remove any code/UI that matches the uploaded **AK Teleprompter V3 Glass Concept** PDF or GitHub Gallery reference images.
- Before deleting a candidate, compare its visible UI, route and behavior with the PDF/Gallery, then trace dependencies. If uncertain, retain it and report it.
- Preserve PDF Home four cards, Settings, consent-gated sponsored slot and Home / Script Book / Info navigation; preserve the referenced Script Book, Settings, Info, Simple Reading, Camera Reading and recording/library flows. Camera references include loader expanded/collapsed, controls, recording, audio level and style behavior; do not remove just because a control is device/capability-gated.
- Current APK source and active branch app code are identical; active branch is six docs-only commits ahead of APK source. Cleanup is an audit, not a UI redesign. No source files or branches deleted.
- Remaining review: verify each reference page/gallery screen against current widget/routes and action handlers; inventory only genuine duplicate/unreachable code; separately list unimplemented or device-pending reference actions. Keep all uncertain code.

## APK consolidation checkpoint — 2026-12-18 (cleanup pass 1)
- Active branch HEAD: `bb2dee52af94b143eefbec72e4962ad71cb98ff9`; APK source: `d834b421a4966f74831b189cb65c6778f1420ac5` (Run #2019, success).
- Active branch is 6 commits ahead of APK source; commit comparison shows **only** `PROJECT_MASTER.md` and `DEVELOPER_WORK_BOARD.md` changed. No app source delta exists to merge from another branch for this APK.
- Both trees contain 179 entries. Run #2019 artifact `voice-reader-camera-arm64-apk` downloaded and inspected: APK 27,708,541 bytes; package `com.voicereader.voice_reader_camera`; Android manifest retains camera, microphone, network and foreground-service permissions; no broad shared-storage permissions.
- AOT symbol inspection confirms the APK includes the major app modules checked: Home/reading/camera, Script Book/storage, speech, camera recording, Strict Live/Matched recording, Dual Camera, video export, ads and countdown. These are not cleanup candidates merely because device support or a UI entry is conditional.
- The active camera screen directly owns the Matched/Strict Live, Camera2 and Dual Camera service paths. Keep their Dart/native source and tests.
- Cleanup rule: remove only a runtime feature proven absent/unreachable from the APK and not a shared dependency. Keep tests, Android bootstrap/native sources, policy helpers, platform config and reference data unless independently proven obsolete. No source file or branch was deleted in pass 1.
- Next: complete per-file reachability/dependency review; then remove only confirmed dead runtime code on this branch and run exact-HEAD tests/APK audit. `main` and Integration remain unchanged.

# PROJECT MASTER — Script Reading

Last updated: 2026-12-18

## Current direction — updated 2026-12-18

- The new UI is the only visual baseline. Do not restore old Home/cards/screens or old layout just to recover a feature.
- Bring forward only verified feature behavior, services, data contracts and tests; adapt their presentation to the new UI. Build genuinely new interactions only where the new design requires them.
- Reuse the shared `ReaderSessionController`, storage services and existing capture pipelines. Do not create a second engine/service for an already-owned responsibility.
- A card/feature is complete only after UI actions, navigation, shared state, persistence, permissions, loading/empty/error states and targeted tests pass. Source presence alone is not completion.
- Track source review, automated test, CI, APK and physical-device evidence separately.
- First gate: Script Book Play → shared script session → Simple Reading or Create Video. Script Book must keep one saved script usable by both modes.
- Consolidate all required, compatible feature work into the existing task branch `task/SR-2026-12-16-new-ui-feature-completion`; do not spread implementation across new branches. Keep `main` and Integration read-only.
- Use only the existing Markdown records (`DEVELOPER_WORK_BOARD.md`, `PROJECT_MASTER.md`, `BRANCH_CONSOLIDATION.md`) as the handoff; keep them concise and update in place.

## Resume checkpoint — 2026-12-18

- **Crash task:** `SR-CRASH-2026-12-18-01` is in progress on the existing task branch. POCO bugreport and Run #2016 APK both confirm WorkManager 2.7.0 automatic `WorkDatabase` initialization is the startup failure path.
- **Fix audit:** Prior task baseline `7467499b` and Integration bootstrap contained no WorkManager fix. The current generator adds one metadata-removal rule and one guarded initialization call; no duplicate call/block found. Run #2017 APK manifest retained AndroidX Startup but contained no `WorkManagerInitializer` (older version; manifest fix verified).
- **CI diagnosis:** Run #2018 failed on Maven Central HTTP `429` while resolving Kotlin Gradle plugin BOM `2.2.20`, not on source compilation or tests. Flutter analysis/focused/full tests and Android JVM tests passed; APK audit/upload did not run. Run #2019 for version `1.0.1+2` remains in progress; APK artifact and POCO cold launch are not yet verified.
- **Build verified:** Run #2019 on `d834b421` passed all four jobs. ARM64 release APK artifact downloaded; merged manifest confirms version `1.0.1` (versionCode 2), AndroidX Startup retained, no WorkManager initializer, and no broad shared-storage permissions. APK archive integrity passed. Physical POCO install/cold launch is the remaining crash acceptance step.

- Active branch: `task/SR-2026-12-16-new-ui-feature-completion`; latest code/test checkpoint `808d85896f7922c4bdb1e05f29d2050acaf6e7c3`, followed by this board/master documentation update. Integration `18cc95e707d3a8c0f7b08a1c367e889b059e0b17` — **185 ahead / 0 behind**; 40 refs. `main` and Integration unchanged.
- Run #2010 on `f78ab720`: Analyze/focused UI, full Flutter suite and Android JVM **PASS**; ARM64 APK build still in progress; manifest audit/artifact upload pending.
- Run #2011 on `bcd6480`: cancelled before jobs; no result. #2012–#2014 were retained in the queue; #2015+ follow the documentation commits. Queue retention is visible, but exact sequential execution still needs confirmation.
- New tests: consent-gated banner fail-closed behavior (`consented_banner_ad_test.dart`) and Home card/navigation bounds at 320/360/393dp (`home_screen_test.dart`). Exact-head CI is pending.
- T02 OPEN. Automated card routes, tabs, Script Book CRUD, selected-script chooser, same-script mode flow and back/reopen are covered. A fresh ScriptLibrary instance reopens saved local data in tests. Physical process restart, real-device UMP/banner behavior, touch/layout checks and final legacy/reference review remain.
- Home has one implementation, four PDF cards and three bottom tabs. Banner is placed only on Home, uses UMP eligibility separate from notice acknowledgement, and is hidden until consent + SDK initialization. Ad IDs remain Google demo/test IDs.
- New chats: read this file, `DEVELOPER_WORK_BOARD.md` and `BRANCH_CONSOLIDATION.md`; verify live HEAD, Integration comparison and exact-SHA CI before editing. Continue first unchecked T02 item.
- Keep `main`/Integration read-only. No final APK claim without exact-head build/manifest audit and physical-device evidence.

## Current task execution — 2026-12-17

- User-approved order: complete feature-source consolidation into this one branch → make the PDF UI the sole UI and remove superseded presentation → whole-app exact-SHA tests + ARM64 APK/manifest audit → physical-device gap audit → small confirmed fixes → defer large new features.
- Work branch: `task/SR-2026-12-16-new-ui-feature-completion`; Integration target: `integration/unified-app-2026-12-14`. `DEVELOPER_WORK_BOARD.md` is the sole task ledger.
- Historical baseline code SHA: `75f0bf1c8cb6d04f25c1014ae339d8762a3c072f`; GitHub Actions Run #1925 passed (4/4 jobs): analyzer/focused 21, full Flutter 358, Android JVM 4, ARM64 APK, merged-manifest audit and artifact upload.
- Baseline APK artifact ID `17133382573`; package `com.voicereader.voice_reader_camera`; APK size 27,515,420 bytes (27.5 MB); APK SHA-256 `f40b108dfee00aee2d5fcb1141a32034ac28ebf2a6038ee6ba38ba41e0bf8a18`. It contains `arm64-v8a` libraries. Manifest audit found no broad shared-storage permissions and no automatic `MobileAdsInitProvider`; AdMob application ID remains Google's demo/test ID until production IDs are provided.
- Startup fix: Splash → Privacy Notice → Home no longer blocks on UMP/Ads callbacks; the stalled-initializer regression passes. Native consent/ad timing still needs device verification.
- Saved Library tooltip and Splash test expectations are fixed. Script Book index recovery is implemented and covered for orphan, missing-index and corrupt-index cases; atomic replacement/duplicate-row cleanup remain open.
- All 40 branch refs have graph-level dispositions in `BRANCH_CONSOLIDATION.md`; detailed selective ports remain open. No whole branch was merged.
- CAM-01 post-picker script-mutation guard is committed at `b079c3a478699c90cda8b6f7bf45214a64b5236f`. Run #1926: analyzer/focused 21 and full Flutter 361 passed. Android JVM job attempt 1 hit Maven Central HTTP 429; attempt 2 is running. New-SHA APK remains pending.
- Physical-device acceptance remains pending. CI is not device verification. `main` and Integration are unchanged; Google Camera-specific work remains isolated.

## Repository guardrails
- Repository: `abhi952817-sudo/Script-reading`.
- Active development branch: `task/SR-2026-12-16-new-ui-feature-completion`; Integration target: `integration/unified-app-2026-12-14`.
- Do not modify or merge into `main` unless the user explicitly approves.
- Keep work on the active feature branch; do not mix files from other branches without a file-level comparison.
- Treat CI success, automated tests, and physical-device verification as separate evidence.

## Product decisions
- Android baseline: features should remain practical on 4GB RAM devices; avoid always-on heavy processing and cloud dependencies.
- Cloud AI / external AI APIs are not part of the Android first-version camera plan.
- Custom hand-gesture training/control and AI/ML object tracking are **PENDING** for a future iOS / higher-capability-platform evaluation. Do not implement them in the Android 4GB baseline. No ML Kit or MediaPipe dependency is approved for the Android first version.
- Auto exposure/lighting, autofocus, white balance and Bluetooth remote remain separate lightweight candidate features; they are not cancelled by the gesture/tracking deferral and must be capability-checked before implementation.
- Previously approved Smart Voice Follow design on `feature/poco-camera-settings` is design-only; do not copy it into this branch without a separate implementation plan and compatibility check.

## Current verified development state
- Historical branch checkpoint: `7977f962a1abf3bf1ef66db75345da9f6e4a6ecf` (2026-12-04; superseded by the integration checkpoint recorded below).
- Latest feature: splash-to-home logo particle transition, implemented in `voice_reader_camera/lib/ui/widgets/script_reader_logo.dart` and wired in the Splash/Home Hero widgets.
- Related coverage: splash particle-flight layer and post-transition Home logo plus all three Home cards in `voice_reader_camera/test/splash_screen_test.dart`.
- Exact-head Android APK CI run: [47304298327](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47304298327) — pending at this checkpoint.
- Earlier rapid CI runs were cancelled by newer pushes; the latest exact-head run is the relevant successful result.
- CI success confirms the workflow passed; it does not establish physical-device camera, microphone, layout, performance or recording compatibility.
- No merge to `main` is recorded here.

## Historical next development target (2026-12-07)
- Resume the previously identified landscape recording aspect-ratio issue on this same branch. First inspect the current camera preview/recording orientation and export paths, then reproduce the issue with tests before changing implementation.
- After the landscape issue, continue the remaining ordered feature/audit backlog; inspect the icon branch separately and do not merge it blindly.

## Open verification
- Physical-device verification on the target POCO M6 5G / Android 15 / HyperOS 2 remains pending unless the user supplies new test results.
- Verify all three reading routes, quick-focus 1/2/3-line behavior, long Hindi/English scripts, scaling and orientation changes.
- Verify camera preview aspect ratio, landscape recording/export orientation, front/rear switching, recording audio, playback/share/delete and lifecycle recovery.
- Do not mark any physical-device check complete based only on CI.

## Change log
- 2026-12-03: Recorded Android 4GB compatibility boundary and deferred custom hand gestures / AI object tracking to future iOS or higher-capability evaluation; recorded exact branch head and successful CI for three-line Quick Focus; set landscape recording aspect-ratio as next implementation target.


## 2026-12-03 — landscape recording orientation work
- Code commit: `3bb13416023c2a17064a638dec7f4f8168d391f3` updates `voice_reader_camera/lib/services/camera_recorder_service.dart`.
- Normal Video now locks the current device capture orientation when recording starts, retains that orientation across CameraX lens-switch segments, reapplies it to the replacement controller, and unlocks after the logical recording ends or fails.
- This is a source-level mitigation for orientation changes; it is **not yet confirmed on a physical handset**. The code has not yet been proven to fix the user's landscape aspect-ratio symptom.
- CI run `47062568000` was started for the code commit. It is being superseded by this documentation checkpoint so the next exact-head run can validate both the code and this master file. No final CI result is claimed yet.
- Next: inspect the exact-head CI result; if analysis/tests/build pass, install the resulting APK and test portrait start, landscape start, rotation during recording, and front/rear switch during a recording. Verify actual MP4 width/height/rotation metadata and playback aspect ratio. Keep device verification open until the user reports results.
- Current code commit before this documentation update: `3bb13416023c2a17064a638dec7f4f8168d391f3`.


## 2026-12-04 — branded Android splash-to-home animation

- Approved artwork: user's selected transparent 3D Script Reader logo, stored as a 384×384 transparent WebP asset at `voice_reader_camera/assets/images/script_reader_logo.webp` to keep runtime decoding light while preserving its layout and aspect ratio.
- Android native splash uses this same image and a dark navy background on both older Android releases and Android 12+.
- Flutter then fades, gently scales and lifts the logo into view; an 880 ms Hero flight carries it into the Home Screen header while Home content fades/slides in.
- Home remains the first destination after the splash. Existing Reading workspace, Camera recording and Saved library cards and their routes are retained.
- Camera Screen is intentionally unchanged and does not display the logo. iOS splash and launcher icon work are out of scope.
- Implementation: `lib/main.dart`, `lib/ui/screens/splash_screen.dart`, `lib/ui/screens/home_screen.dart`, `lib/ui/widgets/script_reader_logo.dart`, `assets/images/script_reader_logo.webp`, `pubspec.yaml`, `tool/bootstrap_android.sh`, and Home/Splash widget tests.
- Verification: local bootstrap simulation and XML parsing passed; GitHub Actions CI pending. Physical POCO M6 5G / Android 15 / HyperOS 2 verification remains pending and must not be inferred from CI.


## 2026-12-04 — detailed logo feature-pop and sparkle intro

- Splash sequence extended to 3.4 seconds: logo fade/zoom, sequential camera / microphone / book focus pulses, soft native UI click + selection haptic at each cue, a final alert-style sparkle cue, then the existing 880 ms Hero flight into the Home header.
- Feature focus uses lightweight Flutter canvas glows/rings and anchor-based scale pulses; no camera/microphone permissions, third-party audio package, downloaded sounds or network are added.
- Sound cues use Android system UI sounds; actual sound output depends on device sound settings/system implementation. No custom audio track is bundled.
- Existing Home cards/routes remain intact; Camera Screen stays unchanged.
- Updated splash widget test covers the longer sequence. Exact-commit CI and physical-device sound/animation tuning remain pending.


## 2026-12-04 — particle-to-logo Hero transition

- User-approved transition: after the full splash logo and feature cues, the logo must not travel as a complete image. It dissolves into many small multicolored glowing star particles, moves with the Hero flight into the Home header position, then the original logo fades back in as the particles gather.
- Implementation adds a custom Hero flight shuttle and deterministic lightweight Canvas particles; the same logo asset is revealed at the destination. Home cards/routes and Camera Screen remain unchanged.
- Updated splash test checks that the particle-flight layer appears during the route transition and that Home/logo/three cards remain present afterward.
- Exact-head CI, APK artifact verification, visual alignment, particle appearance/performance and physical POCO M6 5G QA are pending. The effect is a particle approximation around the logo, not pixel-by-pixel extraction from the artwork; inspect the rendered result before calling the visual polish complete.
- Prior exact-head CI for parent commit `c6dd501` passed all steps including analysis, unit tests, ARM64 release APK build and artifact upload (run 47302590405). This does not validate the new particle transition.

- Follow-up compile-safety fix: particle animation curve inputs and clamped alpha values are explicitly converted to `double` in commit `0ce6b46`; CI for this exact head is pending.

## 2026-12-04 — branded Android launcher icon

- Updated `voice_reader_camera/tool/bootstrap_android.sh` so every regenerated Android host project installs the user's selected `assets/images/script_reader_logo.webp` as the actual Android launcher icon.
- Android 8+ uses an adaptive icon with a dark navy background and an inset logo foreground; Android 7.1 and below use a legacy bitmap resource. The generated generic Flutter launcher PNGs are removed so they cannot override the branded icon.
- Manifest keeps the `@mipmap/ic_launcher` reference and also sets the same branded resource as `roundIcon`; app label remains **Voice Reader**.
- No extra Flutter package, runtime animation, camera processing, or permission was added. Splash/Home branding remains separate and unchanged; Camera Screen remains unchanged.
- Code commit: `2765da944502ea23d5ab1da7cd773b2dc3763c56`.
- Pending: exact-head CI (Android resource linking + release APK build), artifact check, and one complete user test on POCO M6 5G / Android 15 / HyperOS 2. Do not call the icon change complete on-device until the rebuilt APK is installed and checked.

## 2026-12-04 — persistent bottom banner ad

- Added Google Mobile Ads Flutter plugin `google_mobile_ads: ^9.2.0` and initialized the SDK on Android only.
- Added a fixed bottom anchored adaptive banner in the root `MaterialApp.builder`, so it remains in the same bottom slot while navigating between Home, Reading, Camera and Saved Library routes. The banner uses SafeArea and reserves its height only after a successful load; failed/no-fill requests leave no blank strip and are disposed cleanly.
- Uses Google's official Android test App ID `ca-app-pub-3940256099942544~3347511713` and test banner unit `ca-app-pub-3940256099942544/9214589741` only. These are test IDs, not production monetization IDs. Replace them with the user's own AdMob Android App ID and banner Ad Unit ID before publishing.
- Android metadata is injected by `tool/bootstrap_android.sh` because the Android project is regenerated during CI. No camera permission, background polling, interstitial, or rewarded ads added. iOS ads are intentionally not configured.
- Adaptive banner API follows current Google Flutter documentation; automatic refresh frequency is configured in AdMob, and refresh only happens while the banner is visible.
- Relevant commits: dependency `e510932`, root placement `e2dd68c`, banner widget `fb04b62`, Android test App ID metadata `94ccb0c`, launcher-script newline correction `243ef8c`, Android-only initialization guard `b318e37`, Android-only adaptive-size request guard `4904779`.
- Pending verification: exact-head GitHub Actions analyze/tests/ARM64 release APK; inspect Android resource manifest output; install and confirm banner remains below screens without obscuring Camera controls. Production activation also needs the user's AdMob App ID + Banner Ad Unit ID, plus Play Console ads/privacy declarations.


## 2026-12-04 — Ad SDK privacy, consent and feedback audit checkpoint

- User approved beginning the privacy/ads work on the active branch only. Do not touch `main`.
- Current source finding: `google_mobile_ads: ^9.2.0` is already present. `main.dart` currently calls `MobileAds.instance.initialize()` at startup and the root banner widget can request ads from every route. This is a consent-ordering and screen-placement defect; do not add more ad formats until fixed.
- The checked-in `pubspec.lock` and generated Android Gradle project files are absent (404 on active branch). Android is regenerated by `tool/bootstrap_android.sh`; therefore the final merged manifest and exact resolved Gradle graph are not yet available from source alone.
- The google_mobile_ads 9.2.0 package changelog declares Android Google Mobile Ads SDK 25.5.0 and Android UMP SDK 4.0.0. Treat this as package-declared dependency metadata, not proof from a built APK/Gradle resolution.
- UMP consent APIs (`requestConsentInfoUpdate`, `loadAndShowConsentFormIfRequired`, `canRequestAds`, privacy-options status/form) are exposed by the existing `google_mobile_ads` Flutter package; a second UMP package is not required.
- Google documents automatic Mobile Ads SDK collection/sharing of IP address, app/product interactions, diagnostics and device/account identifiers for ads, analytics and fraud prevention. Developers remain responsible for the Play Data Safety disclosure.
- ML Kit Language ID processes the supplied text on-device; its documented diagnostics/analytics include device/app information, performance/configuration/event data and identified languages. Google says the listed ML Kit data is encrypted in transit and not transferred to third parties. Do not equate this with zero SDK telemetry.
- Speech recognition is a separate data path. App setting `allowNetworkRecognition` defaults to false and the speech service passes `onDevice: !allowNetworkRecognition`. If the user enables network recognition, the Android speech provider may use a remote service; Android's SpeechRecognizer documentation warns that the default API implementation is likely to stream audio to remote servers. The on-device API is distinct and availability-dependent.
- Reader code stores the pasted script through local app storage and uses ML Kit language identification. Ad requests currently use a plain `AdRequest()` and do not intentionally attach script text, business ideas, filenames, voice recordings or camera media. This is a source-review finding only; network traffic testing is still required before making an absolute no-transmission guarantee.
- File import uses Android's user-selected picker flow for TXT files; explicit app manifest currently declares CAMERA and RECORD_AUDIO, while merged-manifest/transitive permissions still require a generated build inspection.
- Privacy UI decision: first-run advisory checkbox is an acknowledgement that the user read the warning, not a substitute for legally required advertising consent. The advisory must accurately explain SDK technical data and warn against entering confidential information into features that may use external speech recognition. Do not falsely claim that AdMob receives pasted scripts or that the checkbox itself authorizes all processing.
- Ads must not initialize or request until the UMP consent flow has been updated and `canRequestAds()` allows requests. On every launch, refresh UMP consent status; expose the privacy-options entry point whenever UMP says it is required.
- Feedback decision: preserve Google's own AdChoices/advertising disclosure UI. Add an app-level Ad Feedback/report path only after its delivery destination is defined; do not place a custom clickable control so close to the ad that it risks accidental ad clicks. Publisher Ad Review Center reporting is an advertiser/publisher tool, not an end-user in-app reporting API.
- Still pending: inspect all transitive dependencies and exact merged manifest; run a test build and network inspection using dummy content; decide feedback delivery destination (support email or backend); implement advisory + UMP gate; correct banner placement to the previously approved screen/activity rules; add feedback UI; add tests and run exact-head CI/APK/device verification.
- No source code changed in this audit checkpoint. Do not mark consent, feedback, screen-aware ad placement, or data-flow isolation as implemented.


## 2026-12-04 — consent-gated, screen-aware AdMob implementation

- User approved the previously agreed ad locations and asked to leave every ad unit in Google's test mode until their real AdMob IDs are supplied. No live/production IDs have been invented or added.
- Implementation parent: `af39d3488868ef2b55970436f8f64312a0900b70`; active branch: `feature/unified-reading-recording-modes`. `main` remains untouched.
- Replaced the old root-level persistent banner and unconditional startup SDK initialization. `main.dart` now enters `AppStartupGate`; the Android ads service starts only after the one-time privacy notice and current-launch UMP consent flow.
- Added a first-launch privacy advisory with a required read/understood checkbox. The checkbox is only an acknowledgement of the advisory, not legal advertising consent. The notice covers Ad SDK technical information, separates optional network speech recognition from ad requests, warns against entering confidential information, and clarifies that camera/microphone permissions are still requested only when their feature needs them.
- UMP refresh is requested each Android app launch. Required UMP consent forms are shown before SDK initialization; all banner/full-screen requests are gated by UMP `canRequestAds()`. A Home toolbar privacy-options entry is shown only when UMP reports it is required.
- Banner mounts are now screen-specific: Home, Reading Workspace mode chooser, Simple Reading only before its current script starts and after natural completion, and the Saved Library list. Voice Reading, Camera Recording, active Simple Reading, and both audio/video playback screens have no banner.
- Added interstitial test ad loading; it is called only when Simple Reading reaches the natural end of the script. Pause, Back, manual stop, and backgrounding do not invoke it. Frequency limits: maximum one interstitial per process session and a persisted 15-minute global cooldown.
- Added App Open test ad loading; it is considered only at the end of the branded startup splash, not on in-app navigation. First ten successfully reached Home launches are skipped; later cold starts need a persisted four-hour cooldown. If the ad is not already loaded, Home proceeds immediately.
- Google Android test IDs are in use: banner `ca-app-pub-3940256099942544/9214589741`, interstitial `ca-app-pub-3940256099942544/1033173712`, App Open `ca-app-pub-3940256099942544/9257395921`; test App ID remains `ca-app-pub-3940256099942544~3347511713` in the generated Android manifest script.
- Ad requests use plain `AdRequest()`; scripts, file names, audio/video, photos, transcripts and reading history are not attached as request data.
- Added unit tests for ten-launch suppression, four-hour App Open cooldown, one-per-session interstitial and 15-minute global cooldown.
- Code is committed but not yet validated by Flutter CI/build. Pending: exact-head format/analyze/tests, ARM64 release APK, generated merged-manifest and resolved dependency inspection, runtime UMP and banner placement checks, plus network inspection with dummy content. No physical POCO device verification is claimed.
- Production activation remains pending owner-provided AdMob Android App ID and production Banner/Interstitial/App Open Ad Unit IDs. Keep all demo IDs until supplied. Ad-free purchase/Play Billing and an end-user Ad Feedback delivery destination remain future tasks; no fake upgrade or feedback inbox has been created.


### First CI attempt and analyzer correction

- Exact-head CI run `47325685607` on initial ad commit `998947c19ee0247300e6e553c14a3a7b1c00e52b`: Android bootstrap and `flutter pub get` passed; `flutter analyze` failed on one error, `const_with_non_const` at `ConsentRequestParameters()`. Unit tests and APK build were skipped by the workflow.
- Corrected the non-const constructor call. Added a 20-second fail-closed UMP response timeout so a network/UMP stall cannot hold the app at startup indefinitely; a late valid UMP callback can still enable ads. Splash now catches startup-ad errors and continues to Home.
- Re-run CI on the correction commit before treating analysis, tests or APK build as passed.


### Follow-up CI result and reliability corrections

- Exact-head CI run `47326049478` on `251db754abe2bb257d0e947112967d4aa983cd19`: Android bootstrap, dependency install and `flutter analyze` passed. The unit-test step failed in the existing Splash particle-transition widget test because its fixed-time assertion did not find the Hero flight key at the expected frame; APK build was skipped.
- The failure points to the splash route transition being delayed by awaiting the SharedPreferences launch counter. The counter is now persisted asynchronously so it cannot hold the Hero route transition. App Open is still awaited only when already loaded and eligible.
- Added a shared Flutter `RouteObserver` so an underlying banner is disposed as soon as another route covers it and is reloaded only when its own route becomes visible again. This prevents Home/Reading/Library banners from staying active beneath Camera, Voice or Playback screens.
- Reduced the fail-closed UMP timeout from 20 seconds to 12 seconds to limit startup delay when UMP/network is unavailable. Ads remain disabled unless UMP explicitly allows requests.
- Re-run analysis, tests and ARM64 build on this correction before treating the feature as build-ready.


### 2026-12-04 — post-CI ad placement correctness follow-up

- Exact-head CI for `ff93b170d973d95c5b65adaf2de9a243a5947f87` passed Android bootstrap, dependency install, `flutter analyze`, all unit tests, ARM64 release APK build, and artifact upload. Run: `47326536747`; artifact: `voice-reader-camera-arm64-apk` (14,706,346 bytes, expires 2026-12-18). This is a CI artifact, not a physical-device/runtime consent check.
- Additional source review found a RouteObserver lifecycle edge case: an ad widget may subscribe after the current route's initial `didPush` event. The widget now seeds visibility from `route.isCurrent` during dependency setup, so the initial visible screen can load its banner; later pushes still dispose covered banners and `didPopNext` can reload the visible route.
- Tightened Simple Reading banner lifetime: once the user starts the current script, the banner stays hidden through pause, stop, and natural completion. It returns only when a new/different script is loaded; the natural-completion interstitial remains a separate allowed placement.
- These two follow-up corrections are not yet validated by CI. Re-run exact-head analyze/tests/ARM64 build after commit. No device test is claimed.


### 2026-12-04 — merged Android manifest permission audit

- A binary-manifest inspection of the successful ARM64 test APK from CI run `47326536747` confirmed the test AdMob App ID and these merged permissions: CAMERA, RECORD_AUDIO, INTERNET, ACCESS_NETWORK_STATE, AD_ID, ACCESS_ADSERVICES_AD_ID, ACCESS_ADSERVICES_ATTRIBUTION, ACCESS_ADSERVICES_TOPICS, WAKE_LOCK, FOREGROUND_SERVICE, plus legacy READ/WRITE_EXTERNAL_STORAGE declarations. The app uses the SAF file picker for imported text and stores recordings under its app-private documents directory; it does not use shared-storage APIs.
- The Android bootstrap script now adds manifest-merger removal directives for legacy `READ_EXTERNAL_STORAGE` and `WRITE_EXTERNAL_STORAGE`. Camera-plugin documentation explicitly recommends removing READ_EXTERNAL_STORAGE when neither the app nor its dependencies need it. Existing Camera and RECORD_AUDIO runtime permissions are retained for the selected camera/voice features.
- CI now runs `aapt dump permissions` against the built release APK, saves the merged permission report into the artifact, and fails if broad legacy shared-storage permissions remain. The Privacy Sandbox and advertising identifier permissions contributed by Google Mobile Ads are intentionally not silently stripped; they remain governed by the SDK and configured consent choices.
- Parent commit for this hardening change: `93a4d46c4112143f7da975e44c483210ba1c2304`. CI for this follow-up patch is pending. Do not claim the storage permissions are removed until the next APK audit report confirms it.


### 2026-12-04 — Simple Reading completion state correction

- Final source review found that the banner-lifetime tightening had removed the `_running = false` state update from natural completion while correctly keeping the banner hidden. Restored the reading-complete state update without resetting `_hasStartedCurrentScript`; pause UI is now reset and the banner remains hidden until another script is loaded or the screen is exited.
- This correction is included in the next exact-head CI/APK run. The prior CI run will be superseded by the latest commit.


### 2026-12-04 — prevent pre-consent Ad SDK startup

- Inspection of the successful test APK's binary AndroidManifest found the legacy GMA provider `com.google.android.gms.ads.MobileAdsInitProvider`. Because it is a process-start ContentProvider, delaying the Dart `MobileAds.initialize()` call alone does not establish that the SDK has not begun startup initialization before UMP.
- Android bootstrap now adds a manifest-merger removal directive for that provider. The app retains explicit `MobileAds.instance.initialize()` only after UMP `canRequestAds()` is true, then issues ad requests.
- CI now also dumps the built APK's merged manifest tree and fails if the GMA startup provider is present. The report is included in the artifact alongside the permission list.
- This hardening change is pending exact-head CI. Runtime traffic inspection on an Android device remains required before claiming that the ad SDK performs no network activity before consent.


### 2026-12-04 — final test-mode AdMob APK and merged-manifest verification

- Exact source commit built: `fd43e4bedcb90eeb72b66b0b1226907a19a44d4f`; active branch: `feature/unified-reading-recording-modes`. No changes were made to `main`.
- Exact-head GitHub Actions run `47330574669` completed successfully. Android host bootstrap, `flutter pub get`, `flutter analyze --no-fatal-infos`, all `flutter test --reporter expanded` unit/widget tests, ARM64 release APK build, merged APK permission audit and artifact upload all passed.
- Artifact: `voice-reader-camera-arm64-apk`, ID `15839554148`; uploaded 2026-12-04 and expires 2026-12-18. APK SHA-256: `f0208e2bdf29d780c36a7957a9822eab6395a29ad863b0b371ab76915295b36a`. The verified local copy is `/mnt/data/voice-reader-camera-test.apk`.
- The artifact's merged permission report contains CAMERA, RECORD_AUDIO, INTERNET, ACCESS_NETWORK_STATE, AD_ID, ACCESS_ADSERVICES_AD_ID, ACCESS_ADSERVICES_ATTRIBUTION, ACCESS_ADSERVICES_TOPICS, WAKE_LOCK and FOREGROUND_SERVICE plus the app-private dynamic receiver permission. Broad shared-storage permissions (READ_EXTERNAL_STORAGE, WRITE_EXTERNAL_STORAGE, MANAGE_EXTERNAL_STORAGE and READ_MEDIA_*) are absent.
- The artifact's binary merged manifest does not contain `com.google.android.gms.ads.MobileAdsInitProvider`; its presence would have failed CI. The test App ID is `ca-app-pub-3940256099942544~3347511713`.
- All ad unit IDs remain Google's official test IDs: banner `ca-app-pub-3940256099942544/9214589741`, interstitial `ca-app-pub-3940256099942544/1033173712`, App Open `ca-app-pub-3940256099942544/9257395921`. No production AdMob IDs have been inserted.
- Source/CI evidence confirms the intended screen placement, frequency guards, UMP API call order and absence of the legacy GMA automatic startup provider in the built manifest. It does not prove zero network traffic before consent; that still requires runtime network inspection on an Android handset. UMP messages/real-world geography and consent UX also need a device check.
- Physical-device install and visual/interaction test on POCO M6 5G / Android 15 / HyperOS 2 remain pending user testing. Do not mark the ads feature fully production-verified until that test is complete.
- Ad-Free upgrade/Play Billing and the end-user Ad Feedback delivery destination remain pending separate product decisions. An Ad-Free purchase would disable ads only; it does not by itself disable optional network speech-recognition processing.


### 2026-12-04 — Simple Reading voice recording feature

- Added a dedicated `Record Voice` control to the existing Simple Reading screen. It records the user's narration through the device microphone using the `record: ^7.2.0` package (AAC-LC, mono, 44.1 kHz, 64 kbps). This is ordinary local audio capture only; it does not invoke speech recognition or voice matching.
- Microphone permission is requested only after the user taps Record Voice. The screen labels the behavior as device-local voice recording with no voice matching. Existing `RECORD_AUDIO` manifest permission is reused; no broad storage permission is introduced.
- The user can stop and save manually. A recording is also finalized when Simple Reading naturally completes, the app goes inactive/background, or the Simple Reading screen is disposed. If the user pauses auto-scroll, the microphone recording continues until stopped.
- Active takes are written under the hidden app-private `recordings/.processing` folder. Only after recorder stop and non-empty-file verification are they renamed into the visible recordings root. This prevents interrupted/incomplete takes from appearing as completed gallery items.
- The existing Saved Recordings screen now has a separate `Voice Recordings` section. Items can be played, shared, and deleted using the existing private-folder safety guard. Existing Strict Matched Clips `Clean Audio` exports remain in their own section.
- New library test confirms Simple Reading voice files are listed separately from Clean Audio exports. Existing recording library tests remain in place.
- Implementation commits: `17e010ac820eb94fb64365146f1945f617f99926` and finalization/lifecycle correction `5d234cc0f116ecbe8b17c3ebc536975f9b53d383`.
- Exact-head CI run `47333292912` for commit `17e010ac820eb94fb64365146f1945f617f99926` passed dependency installation, `flutter analyze`, and all unit tests. The ARM64 APK build and manifest audit were still in progress when this checkpoint was written. The follow-up commit `5d234cc` cancels/supersedes that run; a new exact-head run must validate the final atomic-file and stop-future corrections before calling the APK build-ready.
- Physical-device microphone permission, record/stop/save, interruption/background behavior, playback, share/delete and low-end-device behavior remain pending user test. Do not mark device QA complete until tested on POCO M6 5G / Android 15 / HyperOS 2.


## 2026-12-04 — cross-branch CI failure audit (latest GitHub state)

- Repository checked: `abhi952817-sudo/Script-reading`; 17 existing branches enumerated. No branch was merged, deleted, or force-updated during this audit.
- Active branch remains `feature/unified-reading-recording-modes`; current HEAD is documentation checkpoint `7134f3f31db7e63598a9c7f30bf86644c2744940`, whose parent code commit is `5d234cc0f116ecbe8b17c3ebc536975f9b53d383`.
- Latest exact-code CI run: [47333292912](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47333292912) on `5d234cc` — SUCCESS. Flutter analysis passed, all 236 unit/widget tests passed, ARM64 release APK built (27.1 MB), merged-manifest permission audit passed, and artifact upload completed.
- Artifact: `voice-reader-camera-arm64-apk`, ID `15840483943`, expires 2026-12-18. APK zip SHA-256: `165986ea4fedc9afd389499b38382fd28a90cbc84ff872cb8f849ace7f257e9f`. Artifact page: https://github.com/abhi952817-sudo/Script-reading/actions/runs/47333292912/artifacts/15840483943
- Merged APK permissions include CAMERA, RECORD_AUDIO, INTERNET, ACCESS_NETWORK_STATE, Google advertising/Privacy Sandbox identifiers, WAKE_LOCK and FOREGROUND_SERVICE. CI confirms broad shared-storage permissions (READ/WRITE_EXTERNAL_STORAGE, MANAGE_EXTERNAL_STORAGE, READ_MEDIA_*) are absent, and the automatic `MobileAdsInitProvider` is absent. This is the intended permission audit result for current source; device/runtime behavior remains untested.
- Intermediate CI failures on this branch were inspected and are not current-head failures:
  - Run `47325685607`: analyzer rejected a non-const `ConsentRequestParameters()` invocation in `app_ads_service.dart:107`; a later correction removed this analyzer error, and current exact-code analysis passes.
  - Run `47326049478`: a Splash particle-transition widget test expected `script-reader-particle-flight` at a fixed frame and found no widget. The later route-transition timing correction was followed by successful run `47326536747`; the latest exact-code run `47333292912` also passes the full suite.
  - Other failed rapid-push runs were superseded by later commits; do not treat cancelled runs as code failures.
- Other branch-head CI evidence:
  - `feature/universal-speech-recognition-compat`: current HEAD `42e2412`, run `47330578111` SUCCESS.
  - `fix/logo-particle-animation-performance`: current HEAD `ce33881`, run `47307739489` SUCCESS.
  - `main`: latest HEAD run `47028760846` SUCCESS; main was read-only during this audit.
  - `feature/matched-audio-video-recording`: last known head run `46358301255` SUCCESS (not a new run for this audit window).
  - `feat/complete-app-icons-launcher`: last known head run `46335879965` SUCCESS (not a new run for this audit window).
  - `fix/phase-1-voice-speech`: last known head run `46345240970` SUCCESS (not a new run for this audit window).
  - Remaining branches with no workflow run attached to their current HEAD are **UNVERIFIED**, not passed: `docs/audit-report-2026-11-30`, `docs/icon-audit`, `feat/professional-tabler-icons`, `feat/universal-reading-modes`, `feature/poco-camera-settings`, `fix/flutter-analyzer-camera-speech`, `fix/flutter-ci-analysis`, `fix/phase-2-script-rendering`, `fix/poco-hyperos2-speech-controls`, and `test-base/particle-5b4eab9` (its latest run was cancelled).
- Outcome: no currently failing CI job was found on the latest active code commit. No new source fix was necessary; previously failing intermediate commits are superseded by later passing commits. Do not create cosmetic commits just to erase historical failed runs.
- Still pending: install the verified APK and complete one user-led physical-device test on POCO M6 5G / Android 15 / HyperOS 2, including microphone permission, voice record/stop/save, app interruption/background, playback/share/delete, and splash animation/performance. CI does not replace this device QA.

## 2026-12-05 — transparent collapsible Camera Script Loader UI

- User-approved UI behavior implemented on `feature/unified-reading-recording-modes`; `main` remains untouched.
- In `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`, the always-visible script editor was moved into an expandable Script Loader controlled by a transparent chevron button.
- Collapsed state uses `SizedBox.shrink()`: the editor/actions are removed from layout, leaving only the chevron. Expanded state animates in a borderless/transparent text editor and transparent Paste, Gallery / Upload, and Load on Screen actions.
- Paste reads plain text from the system clipboard. Gallery / Upload reuses the existing FilePicker and its currently supported text extensions; PDF/DOCX parsing is **not** added by this UI change.
- Load on Screen commits the editor text to the existing ReaderSessionController and closes the panel. Existing save, speaking-format and clear actions remain available inside the expanded panel.
- Added a red recording indicator and elapsed MM:SS label above the chevron, using the existing recording Stopwatch. The periodic UI refresh also runs when no maximum recording-duration limit is configured; configured auto-stop behavior remains intact.
- Code commits: initial UI `98518da7d2b20ae50becd3ce38991b229cbbe36c`; recording timer alignment `7fe9dcc9b2f44b59658f39527e0328979b2b4914`.
- Latest source was fetched back from GitHub and verified to contain the toggle, clipboard paste, Load on Screen action and recording timer. Exact-head CI run `47494250244` was in progress when this checkpoint was prepared; its result is not yet confirmed.
- Still pending: exact-head Flutter analysis, unit/widget tests, ARM64 release APK, merged-manifest audit, artifact upload and physical POCO M6 5G / Android 15 / HyperOS 2 UI interaction test. Do not mark UI complete until CI and device verification are reviewed.

## 2026-12-06 — source correctness audit and latest CI verification

- Audited the active development branch `feature/unified-reading-recording-modes` at exact HEAD `c2c3b621984c727275bd9aa23c8c8e0eadf17a2a`; `main` HEAD was `773cd175b8aa70dd055c72556808c5de3c894eb7`. No changes were made to `main`.
- Latest exact-HEAD Android APK CI run [47602228253](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47602228253) completed **SUCCESS** on 2026-12-06. The workflow build job passed. Earlier failed runs `47601811669` and `47601658514` failed at the unit-test step; they are older commits and were superseded by later fixes. Cancelled runs are not current code failures.
- The latest branch already contains fixes for issues found during the 2026-12-06 script/reading work:
  - Mode-aware newline normalization escape handling corrected.
  - Hard-wrapped line reflow is limited to Fixed Highlight + speed-based progression + Normal Video; explicit line boundaries remain intact for Voice Matching and Strict Matched Clips.
  - Restored reading cursor is clamped after script reformat so it cannot point past the new token list.
  - Strict matching is protected from Fixed-mode reflow so expected spoken line boundaries are preserved.
  - Regression tests and settings-widget selectors were updated to match the Fixed Highlight label and behavior.
- Targeted source review covered the script loader, reader session controller, strict line matcher, speech timing profile service, reading timing loops, reader settings, settings sheet, and camera recording orientation-lock paths. No additional reproducible source defect was confirmed in this pass; therefore no speculative code patch was made.
- Exact CI success does **not** prove real camera, microphone, speech-provider, orientation, low-storage, thermal, or UI behavior on a physical handset. Physical verification on the target POCO M6 5G / Android 15 / HyperOS 2 remains open.
- Existing verification items remain open: landscape/portrait recording and MP4 metadata after rotation/lens switch; front/rear camera lifecycle; voice matching with long Hindi/English scripts; Simple Reading voice-recording lifecycle; playback/share/delete; UMP consent and ad placement/network behavior; dual-camera/Strict Live A/V synchronization.
- No PR was merged, no branch was deleted, and no force-push was performed.

## 2026-12-06 — UX / functional quality audit and corrections

- Scope: active repository `abhi952817-sudo/Script-reading`, active branch `feature/unified-reading-recording-modes`. All source changes remain on this branch; `main` was not modified and no merge was performed.
- Source review found and corrected these user-facing defects:
  1. Simple Reading exposed the shared Voice Matching progression selector even though that screen has no speech-matching workflow. The selector and its explanatory copy are now hidden when voice settings are not applicable.
  2. Simple Reading's Auto-scroll start path and Fixed Highlight word advancement incorrectly depended on the shared progression mode. Simple Reading now advances its own focus cursor independently, so a Voice Matching preference retained for Camera/Voice Reading cannot make Simple Reading's Auto-scroll button inert.
  3. Simple Reading hid its Auto-scroll speed control when the shared progression preference was Voice Matching. The speed control now remains available in the speed-only screen.
  4. Reading-mode onboarding incorrectly claimed Simple Reading did not use a microphone, although optional local Voice Recording exists. The description now accurately states that optional local recording is available.
  5. Quick Controls exposed a manual Speech Language dropdown even though the controller deliberately enforces script-based on-device language detection and resets manual locale values to Auto. The misleading non-functional selector was removed and replaced with a read-only explanation of automatic detection. Voice-recognition controls now appear only while Voice Matching is selected.
  6. Quick Controls exposed focus-word count, focus position and line-count controls while Fixed Highlight mode was off, when those controls had no visible effect. They are now shown only when Focus Line mode is enabled.
  7. Camera Script Loader labelled a text-document picker as “Gallery / Upload”. The label and icon now correctly say “Open text file”.
  8. Camera Script Loader paused timing scroll before validation and before opening the file picker. Timing now pauses only after valid text is ready to load, so rejected or cancelled actions do not unexpectedly stop the reading session.
  9. Voice Reading could request microphone permission with an empty script. It now checks that a script exists before requesting microphone access.
  10. Voice Reading did not provide a recovery route after permanent microphone permission denial. It now offers an Android Settings action and checks widget lifecycle after the permission request.
  11. Simple Reading's local Voice Recording checked permission but did not request Android runtime permission itself. The screen now requests permission before starting and provides an Open Settings recovery action for permanently blocked permission.
  12. Simple Reading did not reliably mark the app inactive or stop local voice capture when backgrounded/interrupted. Lifecycle state is now tracked; an active voice take is finalized when the app becomes inactive/backgrounded, and it is not automatically restarted.
  13. Simple Reading, Voice Reading and Camera could overwrite a text draft typed while asynchronous saved-script restoration was still running. Restoration now preserves a non-empty user draft; Simple Reading also avoids auto-starting the restored script over that draft.
  14. Saved Library exposed raw file/system exceptions and had no in-page retry action after a list-loading failure. User-facing messages are now clearer and a Try again action is available; delete/share/playback errors no longer display raw exception details.
  15. Saved Library's Home card description now includes voice recordings as well as video and clean audio.
- Regression coverage added/updated for: Simple Reading's mode-specific settings and Auto-scroll speed, truthful reading-mode copy, Quick Controls' automatic language guidance, Voice Matching-only controls, and focus controls being hidden until Focus Line mode is enabled.
- Important CI history: an intermediate run `47603721492` failed at Flutter analysis because two newly added widget tests were appended outside their `main()` function. This was a test-file structure error, not a runtime app failure. Both test files were corrected and the subsequent exact-code run `47603883334` passed Flutter analysis and the full unit/widget test step; ARM64 APK build and merged-manifest permission audit were still running at checkpoint time. Do not mark the APK build or manifest audit passed until that run completes.
- The latest code commit under test is `00b3b6225a3709499589f82b944a0c0234bfd2bc`. Additional documentation checkpoint commit follows separately.
- Physical-device QA remains pending and cannot be certified by CI: verify microphone permission grant/deny/permanent-deny flows, Simple Reading Voice Record start/stop/save, interruption/background auto-finalization, camera front/rear switching, portrait/landscape MP4 output, long Hindi/English voice matching, playback/share/delete, dual-camera synchronization, and thermal/storage behavior on POCO M6 5G / Android 15 / HyperOS 2.
- No branch was deleted, force-pushed, or merged. Existing feature work in other branches was not mixed into this audit.

## 2026-12-06 — Reading and recording UX audit

- Active branch remains `feature/unified-reading-recording-modes`; no work was applied to `main`.
- UX fixes on this branch: Simple Reading now advances independently using its own speed-based auto-scroll even if the shared camera/voice progression preference is Voice Matching; Voice Matching progression controls are hidden in Simple Reading while its speed control remains available.
- Corrected mode descriptions and saved-library wording so optional local voice recording is not misrepresented as unavailable.
- Quick Controls now show focus word count, highlight position and line-count controls only while Focus Line mode is enabled; voice-recognition guidance and network-recognition control appear only in Voice Matching mode. Removed a language dropdown that did not actually change the speech service locale; the UI now accurately describes automatic script-based language detection.
- Voice Matching now checks that a script exists before requesting microphone access. Microphone permission denial is handled with a recovery path to Android App Settings when permission is permanently denied/restricted.
- Simple Reading voice recording now requests runtime microphone permission and stops capture when the app is backgrounded/interrupted.
- Script editors preserve an unsaved non-empty draft when screens are resumed instead of overwriting it with the last saved script.
- Camera text-file picker pauses timing only after a file is actually selected; cancelling the picker no longer interrupts the current reading timer. Validation is performed before timing is paused for script replacement/formatting.
- Saved Recordings now provides a retry action after load failure and uses user-facing error messages rather than exposing raw exception details.
- Corrected the camera script import action label from “Gallery / Upload” to “Open text file”.
- Added/updated widget tests for Simple Reading mode-specific controls, Quick Controls voice-mode visibility, and Focus Line conditional controls. Test files were adjusted so new widget tests remain inside `main()`.
- Verification status: GitHub Actions build run [47603883334](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47603883334) was triggered for code commit `00b3b6225a3709499589f82b944a0c0234bfd2bc`. The active branch is one documentation-only commit ahead of that code commit; therefore this run covers the current code, but its final result must still be checked. Older rapid runs were cancelled or failed during intermediate commits and are not evidence of the final state.
- Physical-device verification remains pending: microphone permission denial/recovery, background interruption during voice capture, draft preservation, Simple Reading auto-scroll, Quick Focus settings, and saved recording retry behavior.
- No merge to `main` is recorded.
- Next: wait for the exact-code CI result, inspect any failing job logs and fix only confirmed issues; then perform physical-device checks on the target handset before marking UX verification complete.


## 2026-12-06 — prioritized UI/UX blueprint

- Added the single UI source-of-truth document: `UI_UX_BLUEPRINT.md` (commit `ae92ce69a93bc4cd46a976ff5f92b153f1f7da3a`) on `feature/unified-reading-recording-modes`.
- The blueprint is based on inspection of the active branch screens, existing widgets, `ReaderSettings`, and `voice_reader_camera/docs/CAMERA_FEATURES.md`. It defines P0 direct actions, P1 Quick Controls, P2 rarely used Advanced Settings, P3 contextual recovery/information, screen-by-screen layout, card/typography rules, shared arrow collapse behavior, proposed UI project tree, and cross-branch comparison/merge rules.
- Key UI decisions: keep navigation cards visible; use the same collapsible Script Loader in Camera, Simple Reading and Voice Reading; in its closed state only the chevron remains and its content takes no layout space. Put Paste / Open text file / Load on Screen first, with Save / Format / Clear / Share as secondary actions.
- Camera priority: direct Record / Stop / Pause, timer, lens switch, rear torch and visible zoom value; Quick Controls for hardware-bounded zoom scrub, exposure, filter strip, output aspect ratio and Fit/Fill; technical resolution/FPS/stabilization/duration/PiP settings stay in Advanced Settings.
- Reduce duplicate actions: move Share Script into Script Loader, file import out of the bottom Session Control Bar, and keep one Settings entry point. Show Voice Matching and Focus Line controls only in the relevant mode.
- Source audit found no `ImageCapture` or `takePicture` implementation in the active branch; do not add a non-functional Photo/Video toggle. Zoom must use the active device/lens capability range; do not hard-code 20x.
- Flagged a documentation/UI discrepancy for Dual Camera: `CAMERA_FEATURES.md` describes the native composition pipeline, while Settings copy still says it is under development. Reconcile implementation and physical-device evidence before labelling it fully ready.
- This commit is **documentation/specification only**; no runtime UI code was changed, no CI result is inferred from this docs commit, and no branch was merged or modified outside the active feature branch.
- Next: use `UI_UX_BLUEPRINT.md` as the baseline for branch-by-branch UI comparison; adopt one component/feature group at a time, then test and verify on device. Wait for user direction before applying the visual redesign itself.


## 2026-12-06 — non-UI branch consolidation

- Active consolidation branch: `integration/merge-readiness-fixes`; the `main` branch remains unchanged.
- Consolidation baseline: `feature/unified-reading-recording-modes` at `bf293629adf74d5a1f29ccf6e2775d99a3767d51`. The source history already contains the earlier universal-reading, matched-audio/video, Phase 1 speech, Phase 2 rendering and test-base work; those branches are not independently re-merged.
- Current code commit before the documentation merge: `80255b8a7d22f6157a9d63dfb7d2bd22c1cfe917`.
- This pass is deliberately non-UI: no screen, widget, layout, icon, navigation or visual-control source file is changed.
- Selected backend additions: Android offline speech capability inspection, native bridge and tests; conservative shared SpeechToText lifecycle; punctuation pause handling; shared recordings-directory resolution; shared Media3 camera-effect factory.
- Obsolete post-recording batch recognition was removed because no app caller used it; the live strict-matching, timestamp alignment, Camera2 segment capture, AudioRecord capture, synchronized export and CameraX lens-switch merge paths remain.
- The timing-reference JSON stays in the repository as research provenance but is not bundled into the APK; runtime timing continues to use the service's compiled WPM constants.
- Fixed Highlight's model-only one-line restriction was not retained because the current Settings UI still exposes 1/2/3 lines. Keep model and current controls consistent until the later approved UI pass.
- Exact-head CI run `47607725190` passed on `385d9c8186995e845fa664a38fa2a36edded6e1d`, and exact-head run `47608616757` also passed on `80255b8a7d22f6157a9d63dfb7d2bd22c1cfe917`. Both runs passed bootstrap, dependency installation, Flutter analyze, all unit tests, ARM64 release APK build, merged APK permission audit and artifact upload.
- POCO M6 5G / HyperOS physical-device verification remains pending. CI is not device validation.


## 2026-12-06 — full branch comparison after coordinator authorization

- User authorized completing outstanding work across all repository branches, including unfinished features, and consolidating validated work into the integration branch. This expands the earlier non-UI-only pass; visual/UI work may now be reviewed and completed where it preserves approved behavior. `main` remains protected: no merge without explicit user approval.
- Fresh GitHub branch inventory: 19 branches total (including `main` and `integration/merge-readiness-fixes`). Integration HEAD at audit start: `f514d40001c6f57fa143f38fa73f4cdf03d86854`; main HEAD: `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- Compared every non-main branch against integration. Branches with no unique commits ahead of integration: `docs/audit-report-2026-11-30`, `docs/icon-audit`, `feat/universal-reading-modes`, `feature/matched-audio-video-recording`, `feature/unified-reading-recording-modes`, `fix/flutter-ci-analysis`, `fix/phase-1-voice-speech`, `fix/phase-2-script-rendering`, and `test-base/particle-5b4eab9`. Their histories are already represented or they are behind; do not re-merge blindly.
- Branches with unique commits requiring file-level review: `feat/complete-app-icons-launcher` (2 ahead; settings filter sheet and workflow), `feat/professional-tabler-icons` (28 ahead; theme, saved recordings, teleprompter and shared widgets), `feature/poco-camera-settings` (18 ahead; camera screen, script loader widget/test, design asset and branch-specific master file), `feature/universal-speech-recognition-compat` (16 ahead; Android capability bridge/service/tests/docs), `fix/fixed-highlight-scroll-ux` (14 ahead; reading settings, scroll view, screen, timing and tests), `fix/flutter-analyzer-camera-speech` (96 ahead; older broad implementation—do not wholesale replace newer integration code), `fix/logo-particle-animation-performance` (6 ahead; isolated logo painter optimization and master/workflow docs), and `fix/poco-hyperos2-speech-controls` (3 ahead; settings and Android bootstrap changes).
- Open draft/review PRs remain #3 (`feat/complete-app-icons-launcher`), #6 (`feat/professional-tabler-icons`) and #7 (`fix/logo-particle-animation-performance`), all based on integration. No PR conversation comments or submitted reviews were found for these three PRs at this checkpoint.
- Preliminary risk findings from the visible PR diffs: PR #3 reintroduces a manual speech-language selector despite the current integration's script-based automatic locale detection; do not import that behavior without reconciling the actual speech service contract. PR #6 is a broad UI/icon patch across multiple live screens and must be reviewed file-by-file against newer integration code, not merged wholesale. PR #7 is a targeted allocation/drawing optimization candidate; its own branch notes still require CI, widget coverage, visual review and POCO frame-pacing verification.
- No source implementation was changed in this branch-comparison pass. These findings are a review queue, not a claim that the branches are fully audited or features are complete. Next: inspect exact source diffs and branch CI for each ahead branch, then port only compatible changes in small groups with regression tests. Keep physical-device verification separate from CI.


## 2026-12-06 — refreshed branch and speech-recognition audit checkpoint

- Refreshed GitHub branch inventory: 19 branches total. All comparisons in this checkpoint use `integration/merge-readiness-fixes` as the base; `main` was not modified.
- Branches with no unique commits ahead of integration at this refresh: `feat/universal-reading-modes`, `feature/matched-audio-video-recording`, `feature/unified-reading-recording-modes`, and `fix/phase-2-script-rendering`. Do not merge them again; retain their history as represented in integration.
- Still requiring file-level review: `feat/complete-app-icons-launcher` (2 unique commits; settings widget + workflow), `feat/professional-tabler-icons` (28; multiple UI/shared widgets), `feature/poco-camera-settings` (18; camera screen, script loader and tests), `feature/universal-speech-recognition-compat` (16; speech capability/service/docs/workflow), `fix/fixed-highlight-scroll-ux` (14; reading/timing/settings/tests), `fix/flutter-analyzer-camera-speech` (96; broad legacy changes across core services, screens, bootstrap and tests), `fix/logo-particle-animation-performance` (6; logo painter/workflow/docs), and `fix/poco-hyperos2-speech-controls` (3; settings/bootstrap).
- Confirmed by Git blob SHA that integration and `feature/universal-speech-recognition-compat` contain identical versions of `speech_controller_service.dart`, `speech_recognition_capability_service.dart`, `speech_recognition_capability_service_test.dart`, and `SpeechRecognitionCapabilityHandler.kt`. These implementations must not be copied or merged a second time.
- The speech compatibility branch's `tool/bootstrap_android.sh` is older than integration: integration additionally removes the legacy MobileAds startup provider behind the consent gate and installs the current launcher artwork. Do not replace the integration bootstrap with the older branch version.
- Preliminary speech-service review confirms partial results are forwarded with their `finalResult` flag; strict matching/cursor advancement must be checked at the caller boundary, not assumed from this callback alone. The controller contains provider-failure/retry helper methods; verify whether they are exercised or merely dead code, and add focused tests only after tracing all call sites.
- Current exact-code CI evidence recorded above: run `47608616757` completed successfully for code commit `80255b8a7d22f6157a9d63dfb7d2bd22c1cfe917`. This does not verify a later source commit or physical-device behavior.
- No source code, UI, branch refs, PRs, or `main` were changed in this audit checkpoint. This entry records verified comparison results and the remaining review queue; it does not mark all branches or speech recognition complete.
- Next tasks, in order: (1) trace speech callback consumers and prove interim results cannot advance the script; (2) test cancellation/restart races, singleton listener ownership, provider errors/retry behavior, Hindi/English locale resolution and offline/network policy; (3) inspect Android capability-channel registration/teardown and bootstrap idempotence; (4) review Fixed Highlight timing/rendering changes against current controls; (5) review camera settings/script loader without losing current recording behavior; (6) reconcile icon/theme branches without duplicating shared widgets; (7) review logo performance changes with allocation and widget tests; (8) inspect the 96-commit analyzer branch for genuinely unique fixes only; (9) run exact-head analyze, tests, ARM64 build and permission audit after each source batch; (10) keep POCO M6 5G physical checks pending until user/device evidence is supplied.


## 2026-12-06 — detailed developer implementation audit

- Added `DEVELOPER_IMPLEMENTATION_AUDIT.md` (commit `aeb3b4bb9409d32d0539ecbb97ad8217633156d0`) as the implementation handoff for the next developer. It records branch dispositions, source paths, methods, confirmed test gaps, risks to reproduce, implementation steps, acceptance criteria, and device/CI verification requirements.
- Speech Recognition audit identifies seven work items: injectable recognizer adapter/lifecycle tests; process-wide owner and stale status callback protection; shared retry policy; route/handoff race tests; transcript-to-cursor integration tests; mixed-language/short-script detection policy tests; native capability bridge and POCO device verification. Strict Live's AudioRecord/segmented-word-timing path is documented separately from normal Voice Reading and Simple Reading.
- Confirmed the speech controller source blob is identical between `feature/universal-speech-recognition-compat` and integration (`80e33b24646bb35cd39719fca1ec26249f1e3430`); do not port it again.
- Latest exact-head workflow for the audit commit: [47646056771](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47646056771), status in progress at documentation checkpoint. No CI success is claimed until completed.
- This task changed documentation only. No runtime source code, PR state, branch refs, or `main` were changed. Device verification remains pending.


## 2026-12-06 — Fixed Highlight / Scroll detailed implementation audit

- Added the method-level `fix/fixed-highlight-scroll-ux` dossier to `DEVELOPER_IMPLEMENTATION_AUDIT.md` (audit document commit `e1133b1d032426c7e50ced314d9a82deb31384a8`).
- Compared candidate HEAD `63325a763022fa757c44c05300288b8097fbe874` with integration HEAD `2b75eae4d6adefcbb6e97ad7a45e1c6ba93634dd`: 14 unique commits ahead, 94 behind. Do not merge the candidate branch wholesale.
- Confirmed and documented implementation tasks: keep the active line (not the whole 2/3-line group) at the focus lane; render paragraph spacing; add text-only current-word size emphasis and progressive read-word fade; derive line transition duration from the selected word timing profile; consider frame-elapsed Ticker movement for normal scrolling; prove or complete focus-unit setting behavior end-to-end.
- Keep integration's 1/2/3-line settings, mode-independent Simple Reading progression, microphone permission recovery, background recording finalization and draft-preservation behavior. The candidate branch is an archive/source of isolated ideas only.
- No runtime source was changed, no feature branch or PR was merged, and `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- At this audit checkpoint, candidate CI run `47603172411` passed; the latest integration exact-head run `47647532859` was still in progress at last check. Recheck CI after the audit-document update. POCO physical verification remains pending.
- Next branch dossier: `feature/poco-camera-settings`; refresh its branch HEAD and changed-file list before review.



## 2026-12-06 — POCO Camera Settings / Script Loader branch audit

- Added a full developer handoff section to `DEVELOPER_IMPLEMENTATION_AUDIT.md` for `feature/poco-camera-settings` (candidate HEAD `70398d6ddde893dfdb9788298b31ae41e35a52ed`).
- At the comparison point, candidate was 18 unique commits ahead and 701 behind integration; it is not a safe branch merge. Its camera UI board and branch-local project master are design/planning material, not camera feature implementation.
- The only direct code additions of note are the simple `ScriptLoaderToggle`, four basic widget tests, and a red recording timer in an older camera screen. Current integration already has a richer in-screen Script Loader and a Stopwatch-based recording timer; do not replace those with the candidate versions.
- Confirmed follow-up work: add `_isStartingRecording` to the current file-picker guard and recheck after picker returns; collapse/unfocus after successful file load; resolve the duplicate `फ़ाइल जोड़ें` bottom-bar action; bring the arrow target to 48×48 dp; test async guards, restored draft and picker cancellation. Treat the candidate component as a reference only until it has an async, draft-aware API.
- Candidate branch did not implement the advertised hardware camera settings. Current integration already includes camera frame-rate/stabilization/aspect-ratio/crop/duration settings and capability checks; continue only with device-verified settings and do not claim unsupported H.265/anti-banding features.
- No runtime source was changed, no candidate branch or PR was merged, and `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- Candidate HEAD had no GitHub Actions run; the candidate workflow does not trigger on its feature-branch pushes. Integration run `47647698653` for the previous `7528aac` commit was still in progress at last check. Recheck latest exact-head CI after this documentation commit. Physical POCO validation remains pending.
- Next: audit the icon implementation branches, starting with `feat/professional-tabler-icons` and `feat/complete-app-icons-launcher`; refresh both branch heads before comparing.



## UI scope clarification — 2026-12-06

- **No UI changes are authorized during the current audit.** Do not edit screens, widgets, layout, styling, icons, controls, copy, navigation or visual assets; do not port candidate UI.
- UI information exists but is incomplete. `UI_UX_BLUEPRINT.md` is a partial working brief, not a complete final approved visual specification.
- `design/camera-ui/full-camera-ui-design.svg` is a partial camera concept; its review is incomplete and it does not specify every camera state/control.
- The assigned developer must receive and reconcile the existing blueprint, approved decisions in this master, `DEVELOPER_IMPLEMENTATION_AUDIT.md` and camera concept. Clearly separate confirmed requirements, proposals, missing decisions and hardware-dependent behavior.
- If UI implementation is separately authorized later, the developer may propose compatibility-led solutions for missing details based on actual Android/device capabilities, POCO M6 5G / 4 GB RAM constraints, screen size/orientation, accessibility and existing architecture. Present the proposal and rationale for review before changing UI.
- Camera capability/source review is allowed now; changing the camera UI to match a mockup is not.



## 2026-12-06 — Camera UI compatibility audit handoff

- Integration baseline reviewed: source HEAD `ab365b561134965102de6b6c6a9f1d05e92adc48`; documentation handoff added on `integration/merge-readiness-fixes` in commit `793f898234dcb4b2b5994741edab858b94bd7716`.
- Candidate `feature/poco-camera-settings` remains at `70398d6ddde893dfdb9788298b31ae41e35a52ed`; compared with the integration baseline it has 18 unique commits and is 707 commits behind. The branches are divergent; do not merge it wholesale.
- Detailed source-by-source compatibility, capability matrix, conflicting panel models, Script Loader gaps, test plan and developer execution order are recorded in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Camera UI compatibility handoff — 2026-12-06**.
- Preserve `UI_UX_BLUEPRINT.md` as the current product-level UX baseline, but it is incomplete and not a final approved design. The candidate SVG `design/camera-ui/full-camera-ui-design.svg` is a partial concept only; the candidate's branch-local `PROJECT_MASTER.md` is additional design input, not implementation truth.
- Developer must reconcile all three design references against the actual integration sources and hardware capability services. Do not combine left/right edge panels, top Quick Settings and a separate bottom Filter drawer literally; prepare one consistent, accessible, portrait/landscape-safe interaction model for review.
- Candidate-only Photo/Portrait/Snapshot, Grid, countdown Timer, H.265, anti-banding, HDR and Beauty controls are not established as working integration features. Do not add them to the UI without real implementation and capability proof. The existing integration supports real capability-aware zoom/EV/torch/FPS/stabilization/quality targets, encoded aspect-ratio and Fit/Fill processing, current filters, and capability-gated Dual Camera/PiP as detailed in the audit.
- Current Script Loader is richer than the candidate widget. Keep its existing callbacks and current reader/recording architecture. The audit records a non-visual _pickTxtFile() start/finalization race, missing post-picker state recheck, and inconsistent successful-load collapse/unfocus behavior for a separate source-fix pass.
- **No UI or runtime source was changed in this audit.** No candidate UI was ported, no feature branch was merged, and `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- CI run [47648632935](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47648632935) was observed running against source commit `ab365b5`; it does not verify the documentation-only commit above. Check the workflow for the latest exact integration HEAD before claiming CI success. POCO M6 5G physical-device verification remains pending.


## 2026-12-06 — Icon family and launcher branch compatibility audit

- Integration source HEAD reviewed: `374a0c15484b8231701b97db4b8dab12b6b8364b`. This commit contains speech runtime memory/OOM handling; preserve it. Documentation audit commit: `bdd7060ab68292f16b3c7c2293218223586ff01a`.
- `feat/professional-tabler-icons`: 28 unique commits ahead / 710 behind; 9 changed files; divergent. PR #6 is open and GitHub reports it as not mergeable. The candidate `AppIcon`/`AppIconButton` wrapper has useful centralized mapping, tooltip and 48dp target ideas, but its package, font rendering, coverage and behavior are unverified. Do not port its full screen patches or `main.dart`.
- `feat/complete-app-icons-launcher`: 2 unique commits ahead / 699 behind; only its Settings sheet and workflow are unique in the current compare. PR #3 is open and not mergeable. Its Settings patch reintroduces a manual Hindi/English locale selector and predates current settings contracts; do not port it. Its workflow filter is not a replacement for the current integration workflow.
- Active integration already has `material_ui` and `uses-material-design: true`; the old `ICON_AUDIT.md` note saying the Material font flag is absent is stale. Verify actual glyph rendering in the current release APK before introducing a second icon package.
- Future icon work should use one icon family only, keep a small semantic vocabulary, preserve primary-action text labels and verify tooltips/TalkBack, enabled/disabled state, 48×48dp targets, font bundling and on-device rendering. The complete screen coverage and test plan are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Icon-family and launcher branch compatibility audit — 2026-12-06**.
- No icon dependency, theme, launcher asset, UI source or visual asset was changed. No candidate branch or PR was merged. `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- Workflow run [47649207141](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47649207141) was in progress for source HEAD `374a0c1`; it does not verify the documentation-only icon audit commit. Recheck CI for the latest exact integration HEAD. POCO M6 5G physical verification remains pending.


## 2026-12-06 — Logo particle performance branch audit

- Integration baseline reviewed: `809fb930c68f1caed4b66052ecb3f389040ee112`; audit documentation commit: `7fc68df48acedbfabd59be1e02dd94d16d91b0ea`.
- Candidate `fix/logo-particle-animation-performance` at `ce338812b35ef5132eb770cd40c7150849aea9ba`: 6 unique commits ahead / 209 behind, with only workflow, branch-local master notes and `script_reader_logo.dart` changed. PR #7 remains open/unmerged and is reported not mergeable. Candidate CI `47307739489` passed, but no POCO performance evidence exists.
- The key runtime optimizations are already in integration: 36 deterministic particles; one static star Path; reusable Paint instances; canvas transforms; no per-particle blur; progress-based repaint. Integration and candidate logo source differ only in five explicit `.toDouble()` casts; preserve integration's typed version and do not overwrite it.
- Existing `test/splash_screen_test.dart` checks the splash-to-home route and particle-flight presence, not frame pacing or allocations. Physical POCO M6 5G / 4 GB RAM frame-time, jank, memory and thermal checks remain pending.
- No animation, logo asset, source UI, workflow or PR was changed. Candidate branch was not merged. `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- Latest current integration CI must be rechecked against the exact latest HEAD; no device result is inferred from candidate CI.


## 2026-12-06 — HyperOS speech-controls branch compatibility audit

- Integration source HEAD reviewed: `1d6d653030635e1ed10e43cd7be02745d91d8048`; documentation audit commit: `db15d953ec2435446ad1a3fca5403df7d72924a1`.
- Candidate `fix/poco-hyperos2-speech-controls` at `7aa161ba0e70860c78a8be5b4dac6bcb51b31682`: 3 unique commits ahead / 708 behind, with only `settings_filter_sheet.dart` and `bootstrap_android.sh` changed. No candidate CI run or new test file was returned for its head.
- Do not port its old Settings sheet: it is much smaller than current integration, omits newer reading/focus/timing/camera settings and reintroduces a manual locale dropdown that has no `auto` option, conflicting with `ReaderSettings.localeId: auto` and automatic script-language detection.
- Do not replace current `bootstrap_android.sh` (936 lines) with the candidate's 116-line script. The candidate's newline escaping correction is already present in current resource generation; current bootstrap also owns current permission, launcher/splash, ads consent, Media3, Camera2/Dual Camera and SpeechRecognitionCapabilityHandler wiring.
- The candidate does not prove HyperOS-specific speech compatibility. Device claims require POCO M6 5G / Android / HyperOS / provider evidence.
- Detailed source comparison, regressions and future tests are recorded in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **POCO HyperOS 2 speech-controls branch compatibility audit — 2026-12-06**.
- No Settings UI, bootstrap, native channel or locale behavior was changed; candidate branch was not merged. `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- Source commit `1d6d653` added duplicate/cancelled speech-start guards and tests; its CI run [47649625976](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47649625976) was queued at audit time. Check exact latest integration CI separately.


## 2026-12-06 — Legacy analyzer/camera/speech branch audit

- Integration source baseline reviewed: `3d03d061544244c3d254c2eee169249f125e6eae`; audit documentation commit: `9f3e66a8d064692128df05bade1a1e3d5bd7517a`.
- Candidate `fix/flutter-analyzer-camera-speech` at `7f3b0192de0454d90d05b366bad3987bbc4dc5e1`: 96 unique commits ahead / 719 behind, 23 changed paths. Current integration versions of the screens, controllers, services, storage, tests, workflow, manifest and bootstrap are materially more complete.
- The legacy branch's PR #1 was merged historically at old head `e2f6a341850815c65b933cac66549680aa92e270` using merge commit `0dd564c05c4c4f35a706bcde12edc6577c1200ff`. That does not include or approve the present 96 unique commits at current branch head. No push CI run was found for current candidate head `7f3b019`.
- Do not replace current ReaderSessionController, SpeechControllerService, VoiceMatcherService, CameraRecorderService, storage/library, Camera/Saved Recording screens, settings, manifest, pubspec, workflow or Android bootstrap. The current test files at the candidate-added paths are already present and substantially expanded.
- Specific regressions to avoid: legacy single confirmed cursor instead of interim-preview/confirmed cursor separation; symmetric prefix voice matching; missing optional Arabic-mark normalization; older storage/library path checks; deleting manifest `allowBackup=false` and optional camera/mic declarations; direct camera home bypassing AppStartupGate/Splash; and stale Redmi/API31/preview-only-filter README claims.
- Full 23-path disposition, exact current-vs-legacy sizes, test comparisons and developer rules are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Legacy Flutter analyzer / camera / speech branch audit — 2026-12-06**.
- No runtime source, manifest, dependency, workflow, test or UI was changed during this audit. Candidate branch retained; no merge/deletion. `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- The source commit `3d03d061` fixes failed-start cleanup and cancellation tests; its previous CI run must be checked separately against the latest exact HEAD. Documentation update CI will be independently verified.


## 2026-12-06 — Universal speech-recognition compatibility branch audit

- Integration baseline reviewed: `88717a5f9c4576c4be41bfd4b0f2adc38d7e191c`; compatibility audit committed as `5e811ca2f042fe4f61d268e38edb2648f38d4868`.
- Candidate `feature/universal-speech-recognition-compat` at `42e24120518a24cb5f45720aed063ebbddd1b665`: 16 unique commits ahead / 163 behind. Candidate CI run `47330578111` passed for its own branch head, not current integration. No open PR was found.
- Keep integration's newer SpeechRecognizerAdapter/SessionCoordinator, memory-aware capability service and native Kotlin handler, Simple Reading voice-recording lifecycle, and expanded capability tests. Do not port the older branch service/screen/bootstrap/test files.
- Retain its API policy in the developer audit: API <31 fails closed for offline-only; API 31–32 checks on-device service then validates language at runtime; API 33+ accepts only matching installed local models; API 34+ Strict Live also requires real provider segmented results and word timing. Never download language models automatically or silently use the network. Low-RAM classification is advisory; actual memory pressure is checked separately.
- Corrected the stale README statement claiming Hindi/English locale choices are exposed in Settings. README now correctly says script language is detected automatically, there is no manual language picker, and network recognition is explicit opt-in. Documentation-only commit: `c090bc833f4b6036856fd8c556dc79c942c7d2b1`.
- Full source, policy, test and device-verification findings are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Universal Android speech-recognition compatibility branch audit — 2026-12-06**. No UI was changed and no candidate code was merged. `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Fixed Highlight Scroll compatibility audit

- Current integration baseline audited: `bdc1697b280b202f5455f3d95d3bf0a8ee7ee2f9`; candidate `fix/fixed-highlight-scroll-ux` at `63325a763022fa757c44c05300288b8097fbe874` has 14 unique commits ahead / 122 behind. No PR found. Candidate CI run `47603172411` passed on candidate head; latest integration CI was still running at the time of this audit.
- **No UI changes authorized.** Preserve existing Settings UI, control layout, labels and navigation. Developer handoff must explain current UI controls and wire their existing settings without replacing them.
- Preserve independent `focusLineMode`, `focusAnchorAuto/focusAnchorPosition`, `focusLineCount` (1–3), `focusWordCount` (1–10), `focusContentMode`, timing profile/manual speed and progression mode. Candidate's forced single-line sanitizer and replacement of 1/2/3 chips are rejected.
- Candidate Simple Reading calls `advanceByAutoScroll()`, which returns false outside speedAutoScroll; this can end reading when Voice Matching is the shared setting. Candidate also removes microphone permission handling, background recorder stop and editor-draft preservation. Reject these changes.
- Candidate frame-aligned Ticker and duration-aware focus transition may be tested as isolated optimizations only. No source change yet. Current integration remains the baseline.
- Full function map, UI contract, source path-by-path disposition, developer steps and acceptance tests are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Fixed Highlight Scroll UX branch — detailed compatibility and developer handoff (2026-12-06)**.
- Documentation-only update; no production source, test, workflow or UI changed. Candidate branch not merged; `main` remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Speech Recognition RAM / Strict Live OOM implementation pass

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `SR-RAM-OOM-2026-12-06-01`
- **Branch:** `integration/merge-readiness-fixes`
- **Integration HEAD when this handoff was prepared:** `534612ceb6661de40025aaccd947de1c0d5ef78d`
- **main:** unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`; no merge or PR merge was performed.

### Existing memory policy confirmed

- The current Android capability bridge reports `lowRamDevice`, current `ActivityManager.MemoryInfo.lowMemory`, memory-info availability and memory values.
- Low-RAM device classification remains advisory; it does not block a phone based only on a RAM category. A current Android low-memory signal blocks a new recognition start. Missing memory information is not treated as proof of insufficient memory.
- Normal Voice Matching rechecks current memory after memory-related provider errors. A critical-memory block cannot be bypassed by opting into network recognition.
- The camera screen renders `ReaderSessionController.statusMessage`; the existing memory/error status is visible. No UI/screen/layout copy was changed in this pass.

### Confirmed defect and implementation

- **Confirmed:** after native Strict Live capture finalization returned a `PlatformException` following an OOM/capture failure, `LiveMatchedRecordingService.stop()` propagated the exception without resetting its local `_active` flag or cancelling the event subscription. The Android native slot had already been cleared, but the Dart service could remain logically active and prevent the next Strict Live recording on the same screen.
- Commit `87dcd53cca07579844f99d0711e6527e1786e8b6`: injectible native channel/event stream for deterministic tests; on native stop/missing-plugin/null-result failure, reset local active/timing state, cancel the event subscription, preserve the first failure message and allow a fresh session.
- Commit `ab33517f00cb8d9e65c96f33fd75c28a5e719878`: regression test simulates native OOM finalization failure, verifies the service becomes inactive and starts/stops successfully again using the same instance.
- Commit `a3128668d33769220bbc8eee85e8c76c2810c15b`: native Strict Live recognizer errors recheck current Android low-memory status and low-RAM classification. The recognition PCM pipe catches `OutOfMemoryError` separately, stops recognition without discarding a still-valid source capture, signals completion rather than waiting for an absent provider callback, and preserves the first actionable OOM/error message instead of replacing it with a generic timeout. Strict Live remains on-device; no network fallback was added.
- Another developer's duplicate pending-start Future change `caf1c0f21f2908aeeef19a77108bcfba9825030c` initially introduced a test that waited on a deliberately unresolved Future; this was reported, and the test was corrected in `bdc1697b280b202f5455f3d95d3bf0a8ee7ee2f9`. No concurrent edit was made by this implementer to that developer-owned test file.

### Verification status

- Workflow run `47651384583` on `ab33517`: Flutter Analyze passed; the new Strict Live recovery test passed. The whole suite failed only because of the duplicate-start test timeout described above; ARM64 build was skipped.
- Workflow run `47652142851` on `534612ceb6661de40025aaccd947de1c0d5ef78d`: Flutter Analyze passed and all 289 Dart unit tests passed, including the Strict Live recovery test and duplicate-start regression test. ARM64 release build failed while resolving Kotlin dependencies because Maven Central returned HTTP 429 (Too Many Requests); it was retried and failed with the same external rate limit. This was not a source compile error. Permission audit and APK upload were skipped.
- Native Kotlin compile and ARM64 APK are therefore **not yet verified**. Rerun exact-head CI after the Maven rate limit clears; complete merged-APK permission audit and artifact upload.
- POCO M6 5G physical-device verification remains pending: test low-memory preflight, actual provider error, Strict Live recognition-only failure, capture OOM recovery, retry on the same screen, camera/audio stop and saved-recording recovery.
- **Reviewer handoff:** coordinator/auditor to review the three implementation commits and confirm native event/error state handling. Do not merge to `main` until the user explicitly authorizes it.


## 2026-12-06 — POCO camera settings / partial camera UI branch audit

- Candidate feature/poco-camera-settings at `70398d6ddde893dfdb9788298b31ae41e35a52ed`: 18 unique commits ahead / 730 behind; 5 changed paths; no PR found. Integration baseline at audit start: `534612ceb6661de40025aaccd947de1c0d5ef78d`.
- No camera UI redesign is authorized. Current 2,789-line TeleprompterCameraScreen and its SettingsFilterSheet/SessionControlBar are the source of truth; candidate's 381-line camera screen is an obsolete CameraX/basic-speech snapshot and must not replace it.
- Current inline Script Loader already provides Paste, Open text file, Load on Screen, Save, Format for speaking and Clear with active-session guards. Candidate ScriptLoaderToggle provides only a collapsed chevron, paste, TXT upload and load; its callback bypasses current guards and does not pause timing, synchronize editor state or close/focus-cleanup after load. Keep it as partial reference only; no source import now.
- SVG full-camera-ui-design.svg is a proposal, not a mandate. It illustrates Photo/Video/Portrait, HDR, flash/grid/timer, filters, advanced settings, gallery and landscape. Photo capture, portrait/beauty, HDR, snapshot, timer and anti-banding are not established current capabilities; do not add them without separate API/capability audit and approval.
- Current camera feature ownership, Script Loader behavior, settings capability gates, unsupported SVG features, candidate test gaps and safe developer handoff are documented in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **POCO camera settings and partial camera UI branch — detailed integration audit (2026-12-06)**.
- No source, test, workflow or UI changes made during audit. Candidate branch retained, not merged. Main unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Professional Tabler Icons branch audit

- Candidate feat/professional-tabler-icons at `efa209d9603a6b86136dd99269ede9e6c76805da`: 28 unique commits ahead / 733 behind; 9 changed paths. PR #6 remains open/draft targeting integration; no merge action taken. No push CI run was returned for candidate head.
- User has not authorized a UI redesign. Candidate AppIcon/AppIconButton/AppIcons provides useful 22px theme-aware glyph and 48×48 hit-target/tooltip patterns, but Tabler glyph replacement is visual work and is not imported.
- Candidate main/camera/saved-recordings/scrolling/session-control/settings/pubspec files are older subsets. Do not replace current startup gate/route observer, advanced camera flows, audio/video recording library, fixed-highlight renderer, timing/pause/quick controls, or full settings. Candidate pubspec also omits current ML Kit, Ads/consent, record and logo asset dependencies.
- Detailed per-file decisions, current UI ownership and safe adoption sequence are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Professional Tabler Icons branch — detailed UI-safe audit (2026-12-06)**.
- No source, tests, dependency or UI changes made. PR #6 remains draft/open; main unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Complete app icons / launcher branch audit

- Candidate feat/complete-app-icons-launcher at `9dba364ad1b51d25223e30e971f8d50ba624b03e`: 2 unique commits ahead / 724 behind; only workflow and SettingsFilterSheet differ. PR #3 remains open to integration; candidate CI run `46335879965` passed on candidate snapshot.
- Launcher adaptive/legacy icon generation and Voice Reader label are already present in current integration bootstrap/manifest; do not duplicate.
- Candidate workflow does not trigger for integration; keep current integration workflow. Candidate SettingsFilterSheet is an older subset that omits current focus/timing/camera/Strict Live capabilities; do not replace it.
- Full findings are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Complete app icons / launcher branch — current integration comparison (2026-12-06)**.
- No source, workflow, settings or UI changes. PR #3 left open; no merge. Main unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Logo particle-animation branch audit

- Integration head at audit time advanced to `48d528025c3177699afc603718cfbc61f7a0f807` (workflow concurrency changed to `cancel-in-progress: false`; preserve this concurrent update).
- Candidate fix/logo-particle-animation-performance at `ce338812b35ef5132eb770cd40c7150849aea9ba`: 6 unique commits ahead / 235 behind. PR #7 remains open/draft and its live base is integration despite stale PR body text mentioning test-base. Candidate CI run `47307739489` passed for exact candidate head.
- Current integration script_reader_logo.dart already has 36 deterministic particles, static shared star Path, reused Paint objects and no per-particle blur. Only candidate difference is removing explicit `.toDouble()` conversions; no performance gain to port. Keep integration source and workflow.
- Exact device frame-time/jank measurement on POCO M6 5G is still pending; CI success does not prove GPU smoothness.
- Full comparison and device verification checklist are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Logo particle-animation performance branch — current integration disposition (2026-12-06)**.
- No source, workflow, splash UI or tests changed. PR #7 remains open/draft; main unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — POCO HyperOS 2 speech-controls branch audit

- Candidate fix/poco-hyperos2-speech-controls at `7aa161ba0e70860c78a8be5b4dac6bcb51b31682`: 3 unique commits ahead / 733 behind. PR #2 is closed/unmerged and explicitly superseded by PR #3. No push CI run found for current candidate head.
- Candidate SettingsFilterSheet (107 lines) is an obsolete subset; current integration's 723-line settings includes focus/timing/progression, camera capability, Dual Camera/PiP and Strict Matched Clips. Do not replace it.
- Candidate 116-line bootstrap is critically stale and removes broad-storage permission removal, ads startup-provider removal/consent gating, allowBackup=false, optional camera/mic declarations, selected WebP launcher asset, Media3 filter export and current speech/Strict Live/Dual Camera native source/MethodChannel wiring. Do not port or run as a replacement.
- Current integration capability service/native bridge is the source of truth for Android/POCO speech policy. Physical POCO M6 5G/provider test remains pending.
- Full findings are in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **POCO HyperOS 2 speech-controls branch — legacy bootstrap risk audit (2026-12-06)**. No source/UI/manifest/dependency changes. Main unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Refreshed branch inventory

- Latest comparison baseline: integration/merge-readiness-fixes `5d3abbe0f824ade933dd336a9182fd94b136dfd7` (documentation refresh commit follows).
- Unique commits remain only on these reviewed/deferred branches: legacy analyzer/camera/speech 96; professional Tabler icons 28; POCO camera settings 18; speech compatibility 16; fixed-highlight 14; logo particle performance 6; HyperOS speech controls 3; complete launcher/settings 2. Their per-branch current ahead/behind counts and dispositions are recorded in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Refreshed branch inventory — 2026-12-06 at integration 5d3abbe**.
- No unique commits relative to integration on matched-audio-video-recording, unified-reading-recording-modes, flutter-ci-analysis, phase-1-voice-speech, phase-2-script-rendering, universal-reading-modes, docs/audit-report-2026-11-30, docs/icon-audit or test-base/particle-5b4eab9. Keep historical branches; no deletion authorized.
- Exact-head CI run `47653495591` was pending when checked. Do not report latest integration as green until the exact current HEAD has a successful run.
- Main remains unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`. This update is documentation only.


## 2026-12-06 — CI active-run cancellation fix

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `CI-CONCURRENCY-2026-12-06-01`
- **Commit:** `48d528025c3177699afc603718cfbc61f7a0f807`
- **File:** `.github/workflows/dart.yml`
- **Confirmed cause:** `concurrency.cancel-in-progress: true` caused an active Android APK build to be cancelled whenever another audit/documentation push arrived on the same branch.
- **Fix:** set `cancel-in-progress: false`. One active run is allowed to finish; newer pending runs can replace older pending runs. This prevents documentation-only audit commits from interrupting an active source verification.
- **Current verification at handoff:** workflow run `47653035287` on `9bc8ec77e432f3c18b02df464887ce5b8c9c0ec2` has passed Flutter Analyze and the full unit-test suite; ARM64 build remains in progress and permission audit/APK upload remain pending. The source code in that run includes `a312866` and the preceding Strict Live/RAM fixes. The later branch commit `48d5280` changes workflow concurrency only.
- **Next:** allow the active build to finish, then verify the current workflow definition through its pending/latest run. Do not claim APK or permission-audit success until the corresponding steps pass.


## 2026-12-06 — Branch audit revalidated

- **AI-ROLE:** Coordinator/Auditor + Documentation Maintainer
- **Task ID:** `BRANCH-REVALIDATION-2026-12-06-01`
- **Branch:** `integration/merge-readiness-fixes`
- **Audit base:** `3419ad53748690b2f6fab5478b752de899e08b78`
- **Documentation commit:** `d8708606a96544f18b11f7e89453b0a6f024ea6f`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged; no merge).

All 19 repository branches were enumerated and compared again against integration. Exactly 8 non-integration feature branches retain unique commits; their current ahead/behind counts, changed-path counts and disposition are recorded in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Branch inventory and legacy-source revalidation at integration HEAD 3419ad5**. The other historical branches have zero unique commits relative to integration and are retained without deletion.

The 96-commit `fix/flutter-analyzer-camera-speech` branch was revalidated at head `7f3b0192de0454d90d05b366bad3987bbc4dc5e1`: 96 ahead / 746 behind / 23 changed paths. Its camera, speech, reader controller, recording library, saved recordings, local storage, manifest, pubspec, workflow and Android bootstrap are older snapshots. No unique behavior justified a source cherry-pick or whole-file replacement. Keep its branch history; do not merge it wholesale.

**No UI, runtime source, tests, manifest, dependencies or workflow code changed in this task.** Only `DEVELOPER_IMPLEMENTATION_AUDIT.md` was refreshed. Current PR state: #3 open, #6 draft/open, #7 draft/open; #2 closed/unmerged. No PR merge or branch deletion was performed.

**Verification:** exact integration-head CI run `47653701156` completed Flutter Analyze and full unit tests successfully; ARM64 APK build was still running and permission audit/APK upload were pending at last check. This documentation commit is newer than that CI head, so final green status must be established against the latest integration HEAD. POCO M6 5G device verification remains pending.


## 2026-12-06 — Speech recognition audit status refresh

- **AI-ROLE:** Coordinator/Auditor + Test Reviewer
- **Task ID:** `SPEECH-STATUS-REVALIDATION-2026-12-06-01`
- **Audit source HEAD:** `c76e82f57060a563d6eb9659cc31d78e75e3b567`
- **Audit documentation commit:** `980df852afb1c52b4d7631c4af705574ec1abb4f`
- **Current pending work remains on:** `integration/merge-readiness-fixes`; no UI/source change.

The original S-01..S-07 gap labels were stale in places. Current source and test revalidation is recorded in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Speech recognition S-01..S-07 revalidation at integration HEAD c76e82f**:

- S-01 injectable recognizer adapter: resolved in source and unit tests.
- S-02 process-wide owner/session generation: resolved in source and unit tests.
- S-03 shared retry classification/recovery policy: implemented and used by both Voice Reading and Camera screens.
- S-04 cross-route/lifecycle overlap: mitigated in source; route/device proof pending.
- S-05 interim/final cursor, duplicate/empty results and Strict Live timestamp/alignment invariants: core unit coverage exists; composition-level fake-recognizer-to-controller test still pending.
- S-06 language detection: core mixed/short/long-script cases covered; punctuation-only, URL-heavy and quoted foreign-word edge tests remain.
- S-07 Android capability bridge: source and Dart policy tests exist; POCO provider/API matrix and actual native channel/device verification remain pending.

Next focused tasks:
1. `SPEECH-E2E-2026-12-06-01` — test recognizer adapter → reader callback wiring end-to-end without UI changes.
2. `LANG-DETECT-EDGE-2026-12-06-01` — add focused language-detection edge tests.
3. `ROUTE-HANDOFF-2026-12-06-01` — exercise serialized Camera/Voice Reading handoff and background/dispose behavior.
4. `POCO-SPEECH-DEVICE-2026-12-06-01` — record actual POCO M6 5G OS/API/provider/locale results; cannot be completed by source review alone.

CI at this handoff: run `47653701156` on source HEAD `3419ad5` has Analyze and Unit Tests successful, while ARM64 build is still in progress and permission audit/artifact upload have not passed. Documentation commit `980df85` has its own workflow run `47654639371` pending. Do not claim latest-head CI green until the exact latest integration commit passes all jobs. Main remains untouched at `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-06 — Speech cursor and language edge tests advanced

- **AI-ROLE:** Coordinator/Auditor + Test Reviewer
- **Task IDs:** `SPEECH-E2E-2026-12-06-01`, `LANG-DETECT-EDGE-2026-12-06-01`
- **Current reviewed source HEAD:** `590f6b1eb5883cca57bacf72502ba7538f42f8a6`
- **Documentation follow-through:** `DEVELOPER_IMPLEMENTATION_AUDIT.md` section **Speech integration and language-sampling test follow-through**.

Current findings:
- S-05: an existing stronger `speech_to_cursor_integration_test.dart` composes fake recognizer → real speech coordinator/service → real reader controller. It covers interim correction, final-only cursor/log advancement, duplicate final and stale callbacks after stop/script replacement/new session. We removed a temporary duplicate test file rather than keep redundant coverage.
- S-06: URL filtering is now in `ScriptLanguageDetectionService`; tests cover punctuation-only/URL-only inputs, URL exclusion from natural-language samples and ambiguous quoted foreign phrases. Three-window tests now assert distinct English/Hindi/French sample sections; actual newline split was corrected at commit `590f6b1`.
- S-07: Android bootstrap asserts that generated MainActivity has exactly one speech capability handler registration. This is not a replacement for physical device verification.
- S-04: source cleanup and shared session ownership remain in place; actual Camera ↔ Voice Reading routes and lifecycle handling still need POCO device proof.

**CI:** run `47655027651` on `42700ac` passed Flutter Analyze and the full unit-test step; ARM64 build was in progress at last poll. Latest source HEAD `590f6b1` has run `47655206533` pending. Do not mark latest-head CI green until its build, permission audit and artifact upload finish.

**No UI changes.** Main is unchanged at `773cd175b8aa70dd055c72556808c5de3c894eb7`. No PR merge or branch deletion authorized.


## 2026-12-06 — Speech route/session race tests

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `ROUTE-HANDOFF-2026-12-06-01`
- **Branch:** `integration/merge-readiness-fixes`
- **Implementation commit:** `d717d587e1f2ec92d201048c8bb21557ef6e32ec`
- **New test:** `voice_reader_camera/test/speech_session_lifecycle_race_test.dart`
- **Coverage added:** Stop while native `listen()` is still pending revokes the owner generation immediately, returns a failed start, then serializes native stop after the pending operation and suppresses its stale callback. A second test starts a new screen while the previous screen's Android capability inspection is pending; only the new owner opens the microphone, and a late stop from the old screen cannot stop the new owner's recognizer.
- **Related verified evidence:** existing `speech_to_cursor_integration_test.dart` composes the fake recognizer, real speech coordinator/service and real reader controller. Run `47655027651` on `42700ac` passed Analyze, all Unit Tests, ARM64 APK build, merged APK permission audit and artifact upload. This run includes the S-05 composition test and the bootstrap exact-one-registration assertion.
- **Current exact-head verification:** run `47655558575` on `d717d587e1f2ec92d201048c8bb21557ef6e32ec` has passed Flutter Analyze and the full Unit Test Suite, including the new S-04 tests. ARM64 release build is still in progress; merged permission audit and artifact upload are not yet verified for this head.
- **S-06 language sampling:** URL filtering and punctuation/URL/quoted-foreign/three-section tests are included in this source history; the above latest-head CI will also verify them.
- **No UI, route layout, labels, manifest or `main` changes.** Physical POCO M6 5G route/background/recognizer-provider verification remains pending. Current `main` SHA is `773cd175b8aa70dd055c72556808c5de3c894eb7`; no merge or PR action was performed.


## 2026-12-06 — Route race coverage and full integration CI verified

- **AI-ROLE:** Coordinator/Auditor + Test Reviewer
- **Task ID:** `CI-ROUTE-REVALIDATION-2026-12-06-02`
- **Reviewed integration source HEAD:** `99615e0a1a2ff134de93be48deb78c7786a665b8`
- **Audit documentation commit:** `0daf86a70d3f85ff80f737bdded486a6bd161fd5`
- **Current protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7`.

### Verified
- Exact source-head GitHub Actions run `47656521056` completed **success** on `99615e0`.
- Passed steps: Flutter setup, clean Android project generation, dependency install, Flutter Analyze, complete unit tests, ARM64 release APK build, merged APK permission audit and APK artifact upload.
- Artifact: `voice-reader-camera-arm64-apk`, ID `15990618605`, size 14,785,536 bytes, SHA-256 `0a24ec12ad2fe5f5ec382b074812e5c8d63916a63edf03f9631255fb3dd2e8ea`; expires 2026-12-20. Workflow: https://github.com/abhi952817-sudo/Script-reading/actions/runs/47656521056.
- Route-race tests were implemented by the other integration developer in commit `d717d587e1f2ec92d201048c8bb21557ef6e32ec`, file `voice_reader_camera/test/speech_session_lifecycle_race_test.dart`. They cover stop during pending native listen and a new screen superseding an old pending Android capability inspection. Run `47656521056` includes the tests and is green.
- S-05 cursor composition and S-06 URL/script-sampling edge tests are also included in the same successful exact-source CI.
- Refreshed all 19 branch comparisons at `99615e0`: 8 feature branches still contain unique commits; 9 history-only branches contain zero unique commits relative to integration. Complete ahead/behind table is in `DEVELOPER_IMPLEMENTATION_AUDIT.md` under **Final route-race, CI and branch inventory revalidation at integration HEAD 99615e0**.

### Still not verified
- S-04 physical Camera → Voice Reading → Camera route and background/foreground behavior on POCO M6 5G.
- S-07 actual native capability method-channel response and speech provider's Hindi/English installed/pending/unsupported locale matrix on POCO; ensure offline mode does not fall back to network.
- Real-device frame pacing, recording stability and low-memory behavior on the 4GB-RAM handset.
- Latest documentation-only audit commit `0daf86a` is newer than the exact source CI head `99615e0`; the source changes themselves are verified by run `47656521056`. Do not confuse doc-only verification trigger status with source test status.

**No UI, runtime source, test, manifest, dependency or workflow code was changed by this task.** Only audit documentation changed. PRs #3, #6 and #7 remain open for separate review. Do not merge them or merge integration into main without explicit approval. No historical branch deletion authorized.


## 2026-12-06 — POCO device acceptance matrix prepared

- **AI-ROLE:** Coordinator/Auditor + QA Planner
- **Task ID:** `POCO-DEVICE-ACCEPTANCE-2026-12-06-01`
- **Branch:** `integration/merge-readiness-fixes`
- **Acceptance matrix location:** `DEVELOPER_IMPLEMENTATION_AUDIT.md` section **POCO M6 5G — physical acceptance matrix (not yet executed)**.
- **Test handset:** POCO M6 5G, 4GB RAM. Exact Android API/build/provider must be recorded from the phone; do not infer from HyperOS release text.

Prepared explicit device test cases for offline Hindi/English recognition, API 33+ pending/downloadable/unsupported locale handling, API 31–32 limits, airplane-mode no-fallback check, low-memory handling, Camera ↔ Voice Reading owner handoff, background/foreground cleanup, microphone permission denial/return, Strict Live timing and normal recording stability.

**Every physical test remains NOT RUN.** No physical handset is connected to this audit session; do not mark device acceptance complete from CI alone.

Latest verified source checkpoint remains `99615e0a1a2ff134de93be48deb78c7786a665b8`; CI run `47656521056` passed Analyze, all Unit Tests, ARM64 APK build, APK permission audit and artifact upload. Artifact `voice-reader-camera-arm64-apk` SHA-256 is `0a24ec12ad2fe5f5ec382b074812e5c8d63916a63edf03f9631255fb3dd2e8ea`.

The latest changes since that CI source checkpoint are documentation-only acceptance-matrix entries. No UI, runtime code, tests, manifest, dependencies or workflow were changed. Do not merge integration into main without explicit approval.


## 2026-12-06 — Draft integration-to-main audit PR opened

- **AI-ROLE:** Coordinator / Auditor
- **Task ID:** `PR-INTEGRATION-AUDIT-2026-12-06-01`
- **PR:** [#17 — Audit consolidated integration branch before main review](https://github.com/abhi952817-sudo/Script-reading/pull/17)
- **State:** OPEN, DRAFT. **Not merged.**
- **Base:** `main` at `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- **Head:** `integration/merge-readiness-fixes` at `b04bc0cb430214cdc8d3aa13077db3e04c6b3a4c` when PR was opened.
- **GitHub compare:** 747 commits ahead, 0 behind; 116 changed files, 34,695 additions and 673 deletions. This is a broad accumulated integration diff and requires file-area review; it is not a small isolated change.
- **Mergeability:** GitHub initially reported mergeable=true. This is only GitHub's mergeability calculation, not review approval or release acceptance.
- **Latest exact-head CI:** push run `47678917576` was pending with no jobs reported at audit time. PR-triggered run `47679354734` was in progress. Do not claim the PR head CI passed until a completed successful run is verified.
- **Last fully green source checkpoint:** `99615e0a1a2ff134de93be48deb78c7786a665b8`, run `47656521056` success (Analyze, full unit tests, ARM64 APK build, merged APK permission audit and artifact upload).
- **Device acceptance:** POCO M6 5G `DEV-SPEECH-01..07`, `DEV-ROUTE-01..04`, `DEV-STRICT-01`, `DEV-DEVICE-01` remain NOT RUN.
- **UI constraint:** no UI source or UI behavior was changed as part of this PR-creation/audit task. The existing integration diff does contain UI screen/widget files; opening this PR does not approve those accumulated changes. Review them separately and preserve the current UI unless the coordinator explicitly authorizes a change.
- **Next gates:** verify exact-head CI; continue source-area review; execute physical POCO acceptance; resolve findings in isolated tested commits; obtain explicit coordinator approval before any merge to `main`.


## 2026-12-06 — PR #17 source-diff audit: UI scope blocker

- **AI-ROLE:** Coordinator / Auditor
- **Task ID:** `PR-UI-SCOPE-BLOCKER-2026-12-06-01`
- **PR:** [#17 — Draft integration audit](https://github.com/abhi952817-sudo/Script-reading/pull/17)
- **Finding:** comparing `integration/merge-readiness-fixes` with `main` shows existing UI source changes, including `simple_reading_screen.dart`, `teleprompter_camera_screen.dart`, `scrolling_script_view.dart`, and `settings_filter_sheet.dart`. The settings sheet patch changes the visible settings layout/controls; this is not a documentation-only or internal refactor.
- **Coordinator constraint:** no UI changes are authorized. Therefore these accumulated UI changes are a **merge blocker** for PR #17. Do not merge the PR as-is. The UI paths must be restored to the authorized baseline or explicitly approved by the coordinator, with no unilateral UI redesign.
- **Other reviewed source areas:** speech service introduces adapter/coordinator ownership and generation guards; reader controller introduces script-locale detection and separate preview/confirmed cursor state; Android bootstrap modifies permissions/provider behavior and generates native Android source. These require continued focused review and exact-head CI; green CI alone does not authorize merge.
- **No runtime source, test, manifest, UI or workflow code was changed by this audit task.** Only this project decision record and PR description were updated.
- **Latest head before this note:** `efbd27f59796831100229ddba29d20c69c84d23c`. The documentation update creates a new integration head; verify the new exact-head CI before claiming it green.
- **Pending:** inspect remaining camera/recording/storage/native bridge diffs; verify exact-head CI; execute POCO physical acceptance matrix; keep PR #17 draft and unmerged until all gates and coordinator approval.


## 2026-12-06 — Feature-branch consolidation and PR inventory

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `BRANCH-CONSOLIDATION-PR-MAP-2026-12-06-01`
- **Integration branch:** `integration/merge-readiness-fixes`
- **Integration HEAD at inventory:** `a43f0ac3d2a05f85bb7a87ffb8fd58480f97cc8a`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).

### PR tracking — all feature PRs target the same Integration branch

| PR | Source branch | State | Integration disposition |
|---|---|---|---|
| #3 | `feat/complete-app-icons-launcher` | OPEN / DRAFT | Launcher artwork/app label are already represented. Candidate SettingsFilterSheet/workflow snapshots are stale; do not wholesale merge. |
| #6 | `feat/professional-tabler-icons` | OPEN / DRAFT | 28 unique commits / 9 paths. Candidate icon-family/UI replacement is a visual/product change; held for explicit UI authorization and separate accessibility review. |
| #7 | `fix/logo-particle-animation-performance` | OPEN / DRAFT | 36-particle/shared Path+Paint/no-blur optimization is already integrated. Candidate adds no new proven performance improvement. Physical POCO profiling pending. |
| #12 | `feature/poco-camera-settings` | OPEN / DRAFT | 18 unique commits / 5 paths. Old camera screen rejected; ScriptLoaderToggle is a partial UI reference and must not replace current guarded inline loader. |
| #13 | `feature/universal-speech-recognition-compat` | OPEN / DRAFT | 16 unique commits / 10 paths. Current adapter/coordinator, capability/memory policy and Android bridge supersede candidate source. No re-import. |
| #14 | `fix/fixed-highlight-scroll-ux` | OPEN / DRAFT | 14 unique commits / 10 paths. Current 1/2/3-line and timing contracts take precedence. Candidate Ticker idea remains deferred; no screen/UI behavior changes without authorization. |
| #15 | `fix/flutter-analyzer-camera-speech` | OPEN / DRAFT | 96 unique commits / 23 paths, but a stale snapshot. No wholesale merge or source replacement. Individual fixes require exact defect proof and tests. |
| #16 | `fix/poco-hyperos2-speech-controls` | OPEN / DRAFT | 3 unique commits / 2 paths. Old settings/bootstrap conflict with current capability/consent/launcher/media wiring; no wholesale merge. |

PRs #3, #6, #7 and #12–#16 are the 8 unique-work feature branches. All target `integration/merge-readiness-fixes`; none targets `main`. PR #17 is a separate DRAFT audit from Integration to protected `main`, not a feature-branch merge PR; its UI-scope blocker remains unresolved and it must not be merged as-is.

### Branches already represented in Integration

The following nine historical branches compare with **0 unique commits ahead / 0 changed paths** against Integration at this inventory. They remain available as history; do not create empty PRs or merge them again:

- `docs/audit-report-2026-11-30`
- `docs/icon-audit`
- `feat/universal-reading-modes`
- `feature/matched-audio-video-recording`
- `feature/unified-reading-recording-modes`
- `fix/flutter-ci-analysis`
- `fix/phase-1-voice-speech`
- `fix/phase-2-script-rendering`
- `test-base/particle-5b4eab9`

### Consolidation policy / blockers

- Integration is the single accepted-work branch. Historical source branches are retained; do not delete them.
- “All branches accounted for” does not mean merging stale snapshots. For each unique branch, keep a PR review record and either port a compatible isolated change with tests or explicitly reject/supersede its diff.
- The current integration-to-main draft PR #17 compares 749 commits / 116 files against main and includes unapproved UI screen/widget changes. This is a **merge blocker** until the coordinator authorizes the UI scope or the diff is isolated/restored. Do not merge #17.
- The no-UI-change audit boundary remains active. Do not port Tabler glyph/UI replacements, ScriptLoaderToggle/UI refactors, Simple Reading Ticker behavior, settings layout or other visual/interaction changes without explicit approval.
- Exact-source CI last fully green at `99615e0a1a2ff134de93be48deb78c7786a665b8`, run `47656521056`: Analyze, complete unit tests, ARM64 release APK build, merged APK permission audit and artifact upload all passed. Integration commits after that source checkpoint are documentation-only; latest exact-head run on `a43f0ac3d2a05f85bb7a87ffb8fd58480f97cc8a` was pending when this inventory was written. Recheck before claiming latest-head CI green.
- POCO M6 5G physical acceptance matrix remains NOT RUN; CI cannot establish actual Android API/provider/offline-locale/memory/route behavior.
- No PR merge, source-branch deletion, or merge to `main` was performed in this task. Main remains `773cd175b8aa70dd055c72556808c5de3c894eb7`.


## 2026-12-07 — PR #17 exact-head CI and focused Android audit checkpoint

- **AI-ROLE:** Coordinator / Auditor / Code Reviewer
- **Task ID:** `PR17-ANDROID-AUDIT-CI-2026-12-07-01`
- **Active branch:** `integration/merge-readiness-fixes`
- **Verified integration HEAD:** `8f26895caf17c99892a8907affe96ce5379e3ad6`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).
- **PR:** [#17 — Draft integration audit](https://github.com/abhi952817-sudo/Script-reading/pull/17), OPEN / DRAFT / NOT MERGED.
- **Current compare:** 751 commits ahead, 0 behind; 116 changed files; 34,776 additions and 674 deletions. This remains a broad accumulated diff, not a safe single-purpose merge.
- **Exact-head CI:** push run [47679738196 / #785](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47679738196) and pull-request run [47679744264 / #786](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47679744264) both completed SUCCESS on the exact integration HEAD. Verified job steps: Android project bootstrap, dependency install, `flutter analyze`, full unit tests, ARM64 release APK build, merged APK permission audit and artifact upload all passed. This is CI evidence only, not physical-device acceptance.
- **Focused source review:** Android manifest requests CAMERA and RECORD_AUDIO only and marks camera/microphone hardware optional; bootstrap recreates Android host files, applies storage-permission and ad-init-provider removals, configures app branding and registers the speech capability bridge. UMP consent is checked before explicit Mobile Ads initialization; test ad unit IDs are still in use. Strict Live uses bounded PCM queueing, disk-backed media, a 512 MB free-storage reserve and fail-closed on-device recognition. These are source observations, not proof of handset/provider compatibility.
- **Confirmed merge blocker remains:** the integration-to-main diff contains screen/widget/settings/navigation/UI changes, contrary to the current no-UI-change authorization. PR #17 must remain DRAFT and must not be merged as-is. Do not restore, redesign, or cherry-pick UI paths without the coordinator's explicit decision.
- **Physical-device acceptance:** POCO M6 5G / 4 GB RAM / HyperOS test matrix remains NOT RUN. CI success does not validate real offline Hindi/English availability, recognizer/provider timestamps, camera concurrency, orientation, audio/video synchronization, storage-pressure recovery, thermals or memory stability.
- **No application source, tests, UI, manifest, workflow or dependencies were changed in this audit checkpoint.** This record is documentation-only. Verify CI again for the new documentation commit before describing the branch's latest HEAD as green.
- **Next:** continue the targeted review of Strict Live audio/camera lifecycle, export failure recovery, and recording storage cleanup; record only reproducible/source-confirmed findings. Keep PR #17 open and draft; no merge to `main` without explicit approval.


## 2026-12-07 — Native Android test coverage gap recorded

- **AI-ROLE:** Coordinator / Auditor / Code Reviewer
- **Task ID:** `NATIVE-ANDROID-TEST-COVERAGE-2026-12-07-01`
- Reviewed integration source ref: `8f26895caf17c99892a8907affe96ce5379e3ad6`.
- Confirmed by recursive Git tree inspection: seven Kotlin native implementation files exist under `voice_reader_camera/tool/android/`, but the reviewed tree contains no `androidTest`, Kotlin `src/test`, or native test source.
- This is a **test-coverage gap**, not a proven production defect. Flutter unit tests do not directly validate Android AudioRecord, SpeechRecognizer, Camera2, MediaCodec, or Media3 runtime lifecycle.
- Required follow-up: add pure Kotlin tests for deterministic helpers and Android instrumentation/device tests for native capture, recognizer callback/timing, camera lifecycle/switch/recovery, segment finalization and export failure recovery. Do not change UI to add this coverage.
- CI #785 and #786 passed for source head `8f26895`; latest documentation head `1360397` still requires its own CI completion check. POCO M6 5G physical acceptance remains NOT RUN.


## 2026-12-07 — Strict Live lifecycle, export recovery and storage audit

- **AI-ROLE:** Coordinator / Auditor / Code Reviewer
- **Task ID:** `STRICT-LIVE-RECOVERY-AUDIT-2026-12-07-01`
- **Active branch:** `integration/merge-readiness-fixes`
- **Audited branch HEAD:** `fa0a44d2028df8443b57c61611d7765cdc92012c`; parent source checkpoint: `not returned`.
- **Scope:** `LiveMatchedAudioEngine.kt`, `ConcurrentDualCameraRecordingEngine.kt`, `MatchedRecordingProcessor.kt`, `live_matched_recording_service.dart`, `live_camera2_recording_service.dart`, `matched_recording_processor_service.dart`, `recording_file_store.dart`, `recording_library_service.dart`, and Strict Live stop/recovery call sites.
- **Positive source finding:** matched export keeps the synchronized source until both matched video and clean-audio outputs have been created, finalized and verified. The original is deleted only after both final outputs pass checks. The Dart processor also preserves source segments/audio when mux or matched export fails.
- **Confirmed recovery-management gap:** failed/interrupted Strict Live sessions deliberately leave media under the private `recordings/.processing` tree. The current Recording Library enumerates only top-level recordings and recovers `.original.tmp` filter-swap backups; it does not discover, retry, or manage abandoned Strict Live processing folders. The camera screen can report the private recovery path, but there is no in-app recovery-list/retry flow in the reviewed source. This can leave user media consuming storage without a normal library management path.
- **Coverage evidence:** existing Flutter tests cover recording-library listing/deletion, filter-swap backup restoration, recording-file allocation and one native-stop failure/retry simulation. They do not cover abandoned `.processing` recovery, full mux/export failure preservation, or native Kotlin thread/resource lifecycle.
- **Native lifecycle risk to test, not a confirmed production defect:** dual-camera finalization uses bounded joins for audio input and encoder-drain threads but does not explicitly fail finalization when those threads remain alive after the timeout before codec/muxer teardown. The emergency cleanup path also performs only a short video-drain join. Add deterministic Kotlin tests where possible and instrumented/device stress tests for slow stop, camera disconnect, backgrounding, low storage and encoder failure before changing teardown logic.
- **Strict Live audio path:** OOM and capture failures are fail-closed; partial audio is retained for recovery, and native resource release is guarded against duplicate release. No reproducible source-level data-loss defect was confirmed in this pass.
- **Disposition:** audit/documentation only. No application source, tests, UI, Android manifest, workflow, dependency, or branch merge was changed. Preserve the no-UI-change boundary; any recovery UI or automatic cleanup policy requires coordinator approval and must never delete recoverable user media silently.
- **Next:** define a safe recovery inventory/retry and user-confirmed cleanup policy; add native Kotlin/instrumentation coverage for Strict Live and dual-camera lifecycle; then fix only issues reproduced by those tests. Keep PR #17 OPEN / DRAFT and do not merge to `main`.


## 2026-12-07 — Resume audit checkpoint / PR #17 refreshed

- **AI-ROLE:** Coordinator / Auditor / Code Reviewer
- **Task ID:** `STRICT-LIVE-RECOVERY-AUDIT-RESUME-2026-12-07-02`
- **Integration HEAD verified before this note:** `7e78b5f0fad81a5723116b1a95029022c6373692`.
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).
- **PR #17:** OPEN / DRAFT / NOT MERGED. Description refreshed to match current refs and latest Strict Live recovery findings.
- **Compare:** 755 commits ahead, 0 behind; 116 changed files. Broad accumulated integration diff remains unsuitable for merge without file-area approval.
- **Exact current-head CI:** push run `47721099543` (#792) and PR run `47721104603` (#793) are PENDING; jobs endpoint returned no jobs at recheck. Do not report latest head as CI-green. Source head `8f26895` still has verified successful runs #785 and #786.
- **Strict Live recovery finding:** abandoned or failed capture files can remain in `recordings/.processing`; the Recording Library does not inventory/retry/manage those directories. Treat as a confirmed recovery-management gap, not evidence of file corruption or data loss.
- **Native lifecycle risk:** dual-camera finalization waits for audio/video drain threads with bounded joins but proceeds toward codec/muxer teardown without an explicit failure when a worker remains alive after timeout. This remains a test-required risk, not a confirmed runtime defect.
- **Positive export invariant:** source video/audio are retained until synchronized source and matched video/clean-audio outputs are finalized and verified. No reproducible source-level data-loss defect was confirmed.
- **No application source, tests, UI, manifest, workflow, dependencies, or native engine code were changed by this resumed audit.** Only PR description and this decision record were updated.
- **Remaining:** verify #792/#793; plan a safe non-destructive recovery inventory/retry and user-confirmed cleanup policy; add Kotlin/instrumentation coverage; execute POCO M6 5G physical acceptance. Keep no-UI-change constraint and no-main-merge rule active.


## 2026-12-07 — Strict Live processing recovery inventory implementation

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `STRICT-LIVE-RECOVERY-INVENTORY-2026-12-07-01`
- **Branch:** `integration/merge-readiness-fixes`
- **Implementation source base:** `3a0506df743c3b504764f95d34b748e5d74cf6d7`
- **Implementation/test commits:** `bb8fd1c7f245349cd5cd22ab32f9db37eebd45b1`, `bdf6a8dd2241646b226757b2cc52760a1e236331`, `22aaa887c10ca4286c980a9e6d5ba00c002965b9`, `b25d95b273ad385cf50462a6a5a6157a282bf570`, `e0e0455fdbb8da3ddb553867def7521afde71631`.
- **Current Integration HEAD when this note was prepared:** `e0e0455fdbb8da3ddb553867def7521afde71631`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged; no merge performed).

### Confirmed gap and implementation

The audit confirmed that failed/interrupted Strict Live source media can remain in the private `recordings/.processing` directory, while the normal Recording Library enumerates only top-level finalized recordings. The source files were preserved, but not inventoried by the library service.

Implemented in `lib/services/recording_library_service.dart`:
- `RecordingRecoveryItem` and `listProcessingRecoveryItems()` provide a read-only inventory of top-level processing items.
- Identifies `live_camera_*`, `live_audio_*`, and other temporary-processing entries.
- Reports regular-file count, total bytes, most recent modification time, partial/tmp-file presence, bounded-scan count and scan completeness.
- Does not follow symlinks; each item scan is bounded to 10,000 filesystem entities.
- Never moves, renames, deletes or modifies media.
- Explicitly reports that automatic matched-clip resume is unavailable: accepted-word timings/alignment state are in memory and are not persisted with the raw source files.
- The existing general `deleteRecording()` guard rejects nested `.processing` paths; a regression test proves retained segment bytes remain intact.

Tests added in `test/recording_library_service_test.dart` cover camera/audio inventory and byte totals, partial-file detection, empty inventory, symlink exclusion, non-destructive reads, and protection from ordinary library deletion.

### Exact-head CI status

- Run `47722921496` (push) and run `47722926216` (PR) target `e0e0455fdbb8da3ddb553867def7521afde71631`.
- At this record: Flutter Analyze **PASSED**; full Unit Test Suite **PASSED**; ARM64 release APK build **IN PROGRESS**; merged APK permission audit and artifact upload **PENDING**.
- The preceding run `47722707086` failed only because one new test omitted the `.m4a` suffix in its expected filename. This was corrected in `e0e0455`; do not treat the earlier failure as a production-code defect.
- Do not claim exact-head CI fully green until both build and permission audit complete.

### Scope and remaining gates

- No UI, screen, widget, settings, navigation, manifest, native engine or dependency changes were made.
- This is a service-level inventory foundation, **not yet an in-app recovery screen**. The current no-UI-change review boundary remains active. A user-facing recovery/retry/cleanup flow requires coordinator approval; no automatic deletion or automatic resume is permitted.
- Native Kotlin/Android instrumentation coverage and the dual-camera worker-thread timeout risk remain separate follow-ups; no unproven teardown change was made.
- POCO M6 5G physical acceptance remains NOT RUN.
- PR #17 stays OPEN / DRAFT with its unapproved UI-scope merge blocker; no merge to `main`.

### Branch consolidation checkpoint

Latest comparison against Integration: 8 unique-work branches remain and each has an OPEN / DRAFT feature PR to this Integration branch. Nine historical branches have 0 unique commits / 0 changed paths and are retained without empty PRs or duplicate merges. No branch was deleted or merged wholesale.

| PR | Source branch | State |
|---|---|---|
| #16 | `fix/poco-hyperos2-speech-controls` | OPEN / DRAFT |
| #15 | `fix/flutter-analyzer-camera-speech` | OPEN / DRAFT |
| #14 | `fix/fixed-highlight-scroll-ux` | OPEN / DRAFT |
| #13 | `feature/universal-speech-recognition-compat` | OPEN / DRAFT |
| #12 | `feature/poco-camera-settings` | OPEN / DRAFT |
| #7 | `fix/logo-particle-animation-performance` | OPEN / DRAFT |
| #6 | `feat/professional-tabler-icons` | OPEN / DRAFT |
| #3 | `feat/complete-app-icons-launcher` | OPEN / DRAFT |



## 2026-12-07 — Native Strict Live error-policy JVM tests added

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `NATIVE-ANDROID-JVM-POLICY-TESTS-2026-12-07-01`
- **Implementation commit:** `b1f2afc09f7741e58111815e8ba8d59738cade91`
- **Assertion correction commit:** `8df45baa6facaa033af85e4672d6dc78067bbf19`
- **Files:** `tool/android/StrictLiveSpeechErrorPolicy.kt`, `tool/android/StrictLiveSpeechErrorPolicyTest.kt`, `tool/android/LiveMatchedAudioEngine.kt`, `tool/bootstrap_android.sh`, `.github/workflows/dart.yml`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).

### What changed

- Extracted Strict Live's deterministic low-memory / low-RAM / generic provider-error message selection into pure Kotlin `StrictLiveSpeechErrorPolicy`. The Android engine still obtains its live `ActivityManager.MemoryInfo` snapshot and maps `SpeechRecognizer.ERROR_CLIENT`; the helper itself has no Android dependency.
- Added four JUnit tests: current low-memory warning, low-RAM + client error, low-RAM classification not mislabeling unrelated provider errors, and ordinary-device client error.
- Bootstrap now copies the helper into generated Android main sources, copies its JUnit test into generated `src/test/kotlin`, and idempotently adds `junit:junit:4.13.2`.
- CI now runs `./gradlew testDebugUnitTest` after Flutter unit tests and before the ARM64 APK build.
- No UI, settings, manifest, camera/codec teardown, recording format or network-fallback behavior changed.

### Verification

- Local Kotlin compilation passed; the local JVM harness executed all four policy cases successfully after the assertion wording was corrected.
- The initial Gradle run on `b1f2afc` found one test expectation mismatch (expected wording did not match the existing low-memory message). The test, not production wording, was corrected in `8df45baa`.
- Exact latest Integration CI run `47724380975` (PR) and `47724377345` (push) target `8df45baa`. At this record: Flutter Analyze **PASSED**, Flutter Unit Tests **PASSED**, native Android JVM tests **IN PROGRESS**; APK build, merged permissions audit and artifact upload are **PENDING**.
- Do not mark native Kotlin tests or latest-head CI complete until the Gradle test step and subsequent build/audit steps pass.
- This is pure JVM policy coverage only. Android runtime/instrumentation tests for AudioRecord, SpeechRecognizer callbacks, Camera2/MediaCodec lifecycle and POCO M6 5G remain pending.


## 2026-12-07 — Native JVM test scope correction

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `NATIVE-JVM-TEST-SCOPE-2026-12-07-01`
- **Workflow commit:** `a239a860239d46797b927e0de9a5b5f12e67dd44`
- **File:** `.github/workflows/dart.yml`
- **Root cause:** unqualified root `./gradlew testDebugUnitTest` executed unit-test tasks for every Flutter plugin subproject. 165 unrelated `google_mobile_ads` / plugin Robolectric tests failed through Android `AndroidInterceptors.java:88` reflection `IllegalAccessException`. Flutter Analyze and Flutter tests passed. The `:app:testDebugUnitTest` task itself completed without failure before plugin module tests failed.
- **Correction:** target only `./gradlew :app:testDebugUnitTest --tests com.voicereader.voice_reader_camera.StrictLiveSpeechErrorPolicyTest`. The workflow also parses the app JUnit XML and fails unless exactly four tests ran with zero failures/errors. This prevents unrelated third-party plugin tests from being treated as app regressions and prevents a zero-test false pass.
- **Latest Integration HEAD when recorded:** `a239a860239d46797b927e0de9a5b5f12e67dd44`
- **Current exact-head CI:** push run `47725582411` is `in_progress/pending`; PR run `47725588491` is `in_progress/pending`. Flutter Analyze and Flutter tests have passed in the push run; native Gradle app test is in progress. APK build, permissions audit and artifact upload are pending.
- **Next:** wait for this scoped app-only Gradle test to finish. Do not claim native JVM CI or full exact-head CI green until the XML assertion, ARM64 build and permissions audit pass.
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` unchanged.


## 2026-12-07 — Native Android JVM test report correction

- **AI-ROLE:** Coordinator / Auditor / Code Reviewer
- **Task ID:** `NATIVE-JVM-REPORT-CI-FIX-2026-12-07-03`
- **Active branch:** `integration/merge-readiness-fixes`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).
- **Prior failing source checkpoint:** `08dcf59d68e39682bcfd6f841fda6582db234850`.
- **Root cause confirmed from run `47726951521`:** Flutter Analyze and all 300 Flutter tests passed. `./gradlew :app:testDebugUnitTest` completed with `BUILD SUCCESSFUL`, but the workflow then failed because it could not find an app JUnit XML report. APK build and permission audit were skipped.
- **Bootstrap correction:** `tool/bootstrap_android.sh` now explicitly enables JUnit XML reports for generated Android app `Test` tasks and assigns a deterministic per-task report directory.
- **Workflow correction:** `.github/workflows/dart.yml` validates only the `StrictLiveSpeechErrorPolicyTest` report and requires exactly four tests with zero failures/errors. Additional future app test classes will not break this assertion.
- **Commits:** `cac16ef9952388c253defe1b8e0516d1a4ff7e2f` introduced the report configuration; `a79da6a5070e7541f6f32d48f152af77c0e9409f` corrected the generated Kotlin Gradle block to contain real newlines; `07d8ee83f2fa3d118ce2acaa42a420b343941e4b` narrowed the XML assertion to the intended test suite.
- **Verification status:** The prior run proves the Gradle app test task itself completed successfully but did not prove the JUnit test count. The new report-enabled exact-head CI must complete before these four tests are called CI-verified. APK build, merged manifest permission audit and artifact upload are also still required.
- **Scope:** No application runtime source, UI, settings, navigation, camera/audio engine, manifest, or dependency changes were made in this correction. The existing no-UI-change rule remains active.
- **Next:** inspect the exact-head report-enabled CI logs; if XML now appears, verify all four named tests and the subsequent ARM64 build/manifest audit. If not, fix the report path from actual Gradle output rather than weakening the test-count guard. Keep PR #17 OPEN / DRAFT; no merge to `main`.


## 2026-12-07 — Native JVM test execution evidence and exact-head CI pass

- **AI-ROLE:** Implementation Developer + Tester
- **Task ID:** `NATIVE-ANDROID-JVM-CI-OUTPUT-GUARD-2026-12-07-02`
- **Branch:** `integration/merge-readiness-fixes`
- **Implementation commits:** `07c216f2446ab78265e825aa8a44330ec26a5105`, `90234738ef7930c1b7b101ee9d78a1801324261c`
- **Current Integration HEAD:** `90234738ef7930c1b7b101ee9d78a1801324261c`
- **Protected main:** `773cd175b8aa70dd055c72556808c5de3c894eb7` (unchanged).

### Root causes fixed

1. On `f4ff309f`, the Gradle app test task completed successfully, but the expected JUnit XML report was not present where the workflow searched for it. This blocked the workflow after Gradle had returned BUILD SUCCESSFUL; it did not prove the tests had executed.
2. Workflow validation now filters to `com.voicereader.voice_reader_camera.StrictLiveSpeechErrorPolicyTest`, checks the checked-in/generated test source is present, and reads Gradle's actual test-event output. CI requires exactly four `PASSED` events and rejects failed/skipped or missing test events.
3. Gradle test logging explicitly emits passed/skipped/failed events. `failOnNoMatchingTests` is configured inside the Gradle `filter { }` block (not directly on the `Test` task), following Gradle's documented DSL.

### Exact-head verification

- Push run [47730008928](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47730008928) and PR run [47730014988](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47730014988) both completed **SUCCESS** on exact source HEAD `90234738ef7930c1b7b101ee9d78a1801324261c`.
- Passed steps: Flutter bootstrap, Android project generation, dependency install, Flutter Analyze, full Flutter Unit Tests (300), native Android app JVM tests (four named Strict Live policy tests), ARM64 release APK build, merged APK permission audit, and artifact upload.
- CI log confirms all four named native tests ended in `PASSED`; the count guard printed `Strict Live Android JVM policy tests: 4 passed.`
- Merged APK permission audit passed. Manifest includes CAMERA and RECORD_AUDIO plus network, ad and foreground-service permissions; it contains no broad shared-storage permission and no automatic `MobileAdsInitProvider`.
- Artifact: `voice-reader-camera-arm64-apk`, ID `16020574526`, size 14,785,655 bytes, SHA-256 `18297042a3404dee2167349762c8a1303681c6a79c3ca2fd10300354903cc1b2`, expires 2026-12-21T01:46:00Z.

### Scope and remaining gates

- No UI, settings, navigation, manifest, native capture lifecycle, camera/codec teardown or recording behavior changed in these CI fixes.
- JVM coverage validates only deterministic Strict Live error-message policy. It does not replace Android instrumentation/device testing of AudioRecord, SpeechRecognizer callbacks, Camera2, MediaCodec, Media3 export or POCO M6 5G physical acceptance.
- Dual-camera thread shutdown after bounded joins remains a test-required risk, not a confirmed production defect; no teardown change was made.
- `PR #17` remains OPEN / DRAFT / NOT MERGED; its accumulated unapproved UI diff remains a merge blocker. No merge to `main` is authorized.
- Eight unique-work feature branches still have separate DRAFT PRs targeting Integration; nine historical branches compare with zero unique commits/paths. No source branches were deleted or wholesale-merged.


## 2026-12-07 — Developer task split and ownership board

- **Task board:** `DEVELOPER_WORK_BOARD.md`, committed as `b2246aea724143f6bdfcbb8b8abad7fee95cbd1e`.
- **Active branch:** `integration/merge-readiness-fixes`; protected `main` remains `773cd175b8aa70dd055c72556808c5de3c894eb7`.
- **Task SR-2026-12-07-A:** current ChatGPT session owns exact-head CI verification and any evidence-backed CI/bootstrap-only repair. Its writable source paths are limited to `.github/workflows/dart.yml` and `voice_reader_camera/tool/bootstrap_android.sh`; UI and app runtime sources are excluded.
- **Task SR-2026-12-07-B:** parallel ChatGPT Developer B is handed off a report-only Strict Live native lifecycle test-plan task. Its sole writable output is `voice_reader_camera/docs/audits/strict_live_native_test_plan.md`, on its own audit branch. Runtime engine changes are prohibited.
- **Task SR-2026-12-07-C:** parallel ChatGPT Developer C is handed off a report-only processing-recovery audit. Its sole writable output is `voice_reader_camera/docs/audits/processing_recovery_test_plan.md`, on its own audit branch. Recovery service/tests/UI and user media are out of scope.
- **Task SR-2026-12-07-D:** coordinator review of B/C report PRs and approval of any implementation follow-up.
- **Handoff status:** B and C task instructions are READY FOR PICKUP; this records a handoff, not confirmation that another ChatGPT instance has acknowledged or completed the tasks.
- **Current exact-head CI:** push run `47731301256` on source checkpoint `6e97db4`; Flutter setup, bootstrap, dependency install, Analyze and Flutter tests passed. Native JVM test step was still running at the time of this update; ARM64 APK, merged-manifest audit and artifact upload remain unverified on this exact head.
- **Scope:** no UI change, no runtime behavior change, no main merge. PR #17 remains draft and blocked by unapproved UI changes.


### Developer task branch handoff update — 2026-12-07

- Task board update: commit `b47ce633ece436a5de9b96a3377583177c25005e`.
- Developer B branch created: `audit/strict-live-native-test-plan-2026-12-07`, based on Integration checkpoint `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd`. Sole report path: `voice_reader_camera/docs/audits/strict_live_native_test_plan.md`.
- Developer C branch created: `audit/processing-recovery-test-plan-2026-12-07`, based on the same Integration checkpoint. Sole report path: `voice_reader_camera/docs/audits/processing_recovery_test_plan.md`.
- Both branches are isolated, report-only handoffs and are READY FOR PICKUP. No work by those parallel developers is claimed until their report commits are submitted.
- Current task A exact-head push run: `47731855985` is pending against `e7c8757`. Earlier push run `47731301256` on `6e97db4` had passed Flutter tests but was still on the native JVM test step at last inspection; no current-HEAD native/APK/manifest/artifact success is claimed.


## 2026-12-07 — branch inventory refresh and two-lane release workflow

- **Task ID:** `SR-2026-12-07-E`
- **Owner:** Coordinator / Integrator
- **Scope:** Documentation-only branch inventory and release workflow update. No app source, tests, UI, workflow, PR state, or `main` ref changed by this task.
- **Current refs at audit:** `main` = `773cd175b8aa70dd055c72556808c5de3c894eb7`; `integration/merge-readiness-fixes` = `777f1cdc21f235ae896769d8816872bbd460c26a`.
- **Compare:** Integration is 779 commits ahead, 0 behind main; the live compare currently reports 119 changed paths. This remains an accumulated development diff and must not be merged as one unreviewed PR.
- **Exact-head CI:** push run [47731927529](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731927529) and PR run [47731932974](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47731932974) both completed SUCCESS on Integration HEAD `777f1cdc`. Both passed Android bootstrap, dependency install, Flutter Analyze, all Flutter tests, four named Strict Live JVM policy tests, ARM64 release APK build, merged-APK permission audit and artifact upload. This is CI evidence, not physical-device acceptance.
- **Physical QA:** POCO M6 5G / 4GB / HyperOS acceptance matrix remains NOT RUN. Native runtime coverage beyond the four pure-JVM policy tests remains required.
- **Branch inventory:** 21 branches observed: 2 long-lived refs (`main`, Integration), 8 unique-work feature branches, 9 branches whose commits are already represented in Integration or are historical documents, and 2 report-only audit branches with no pushed report commits.
- **Already represented / no second merge:** `feat/universal-reading-modes`, `feature/matched-audio-video-recording`, `feature/unified-reading-recording-modes`, `fix/flutter-ci-analysis`, `fix/phase-1-voice-speech`, `fix/phase-2-script-rendering`, `test-base/particle-5b4eab9`, `docs/audit-report-2026-11-30`, and `docs/icon-audit`. These have zero commits ahead / zero changed paths relative to current Integration; this does not certify all product/device acceptance is complete.
- **Unique branch work, all still review-only (not safe for wholesale merge):**
  - `feat/complete-app-icons-launcher`: 2 commits; launcher generation is already represented, candidate settings/workflow snapshot is stale.
  - `feat/professional-tabler-icons`: 28 commits; icon/screen/settings/UI changes held for final UI/accessibility pass; no current-head push CI run returned.
  - `feature/poco-camera-settings`: 18 commits; old camera screen is superseded; ScriptLoaderToggle is partial reference only; no current-head push CI run returned.
  - `feature/universal-speech-recognition-compat`: 16 commits; current Integration has newer equivalent speech/capability implementation; no re-import.
  - `fix/fixed-highlight-scroll-ux`: 14 commits; preserve current 1/2/3-line, focus-word and timing contracts; select compatible behavior only after targeted tests.
  - `fix/flutter-analyzer-camera-speech`: 96 commits; legacy broad snapshot superseded; no wholesale merge or file replacement.
  - `fix/logo-particle-animation-performance`: 6 commits; shared Path/Paint and reduced particle optimization is already represented in Integration; candidate CI passed, but POCO frame-pacing proof remains.
  - `fix/poco-hyperos2-speech-controls`: 3 commits; old settings/bootstrap are superseded by current capability, consent, launcher and media wiring.
- **Open Draft PRs:** #3, #6, #7, #12, #13, #14, #15, #16 target Integration. PR #17 targets main and remains OPEN / DRAFT. Do not merge #17 as one 119-path integration diff. PRs #8–#11 were documentation-only merges into Integration; PR #1 is an older implementation baseline already merged to main.
- **Parallel audit handoffs:** `audit/strict-live-native-test-plan-2026-12-07` and `audit/processing-recovery-test-plan-2026-12-07` remain at `e7c8757501de6e59a7cc25afc1bcdf4c1f6bb9dd`, two commits behind Integration, and no report file/commit is visible on GitHub. Local unpushed work cannot be inferred. Rebase/recreate from latest Integration before continuing.
- **Updated UI authority:** the earlier blanket no-UI-change instruction is superseded by the user's 2026-12-07 direction. Allow only small functional UI wiring/controls needed to complete an approved feature. Defer final visual redesign, global icon replacement, layout polish and final camera UI pass until feature work is stable. The final-UI branch may remain a reference branch until that later pass.
- **Two-lane branch policy:** keep exactly two long-lived branches: `main` (release/stable) and `integration/merge-readiness-fixes` (single development source of truth). Use short-lived `task/<Task-ID>-<slug>` branches for independent work and parallel developers; those are temporary, not permanent branches.
- **Feature flow:** task branch from latest Integration -> isolated PR to Integration -> required tests/analyze/ARM64 APK/permission audit -> review -> merge to Integration. Never work in parallel on the same file. Record file ownership and acceptance tests in the board before implementation.
- **Release flow:** do not send the whole Integration diff to main. For each completed, independently releasable feature, create a short-lived release PR based on main containing only that feature and its full required dependency set, or wait until dependencies are ready and group the smallest coherent vertical slice. Run exact-head CI and required physical acceptance, review the diff, then merge only after explicit user approval. Sync main back into Integration after release merges.
- **All-branch disposition rule:** every old branch must receive one recorded outcome: already represented, selectively ported with tests, superseded/obsolete, or retained as final-UI/reference. “All branches accounted for” does not mean merging every historical commit or replacing current files with stale snapshots. Keep branches until final code disposition and user-authorized cleanup.
- **Branch protection warning:** GitHub branch-list metadata currently reports `main.protected=false`, and repository rulesets query returned an empty list. Reading the classic branch-protection endpoint was denied to this connector (403), so the exact settings could not be inspected. Before release merges, enable PR-only protection, required CI checks and review requirements in GitHub settings. Do not rely only on process instructions.
- **Next order:** (1) refresh B/C report branches from latest Integration; (2) complete Strict Live/recovery audits; (3) build the branch-to-feature dependency matrix and identify the first main-release vertical slice; (4) complete that feature with only minimal functional UI; (5) test on POCO; (6) release through a narrowly scoped PR to main.
- **Status:** branch inventory and two-lane workflow documented; no merge or application code change performed.


## Task SR-2026-12-09-TELEPROMPTER-UI-01 — Teleprompter Recorder Style 1 / Style 2 UI

- **Owner:** Developer A — current ChatGPT implementation session.
- **Priority:** P1 — next user-approved screen UI after Home.
- **Status:** TASK REGISTERED; source review complete; implementation not started.
- **Branch:** \`task/SR-2026-12-09-TELEPROMPTER-UI-01-style1-style2\`.
- **Base Integration HEAD:** \`27e3491001da36f8d2794dab9317767bd1d81d81\`.
- **Reference basis:** Library reference images \`31145(1).webp\` (Teleprompter Recorder / Style 1 Fade), \`31146(1).webp\` (Teleprompter Recorder / Style 2 centered line highlight), plus \`image_2100964f-c4eb-40a6-bfad-338640704530.webp\` (workflow overview identifying screens 04 and 05).
- **Scope decision:** Style 1 and Style 2 are two display modes inside the existing Camera Teleprompter screen, not two separate navigation routes or two camera engines. The one camera preview, script session, recording service and speech service remain shared.
- **Writable application files (exclusive to this task):**
  1. \`voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart\` — existing screen shell integration only.
  2. \`voice_reader_camera/lib/ui/widgets/teleprompter_reader_workspace.dart\` — new UI-only presentation widget for loader, mode switch, reading surface and thumb-reachable action layout.
  3. \`voice_reader_camera/test/teleprompter_reader_workspace_test.dart\` — new isolated widget regression tests.
  4. \`PROJECT_MASTER.md\` and \`DEVELOPER_WORK_BOARD.md\` — task tracking only.
- **Read-only dependencies:** \`ReaderSessionController\`, \`ReaderSettings\`, \`ScriptLoaderService\`, \`ScrollingScriptView\`, \`CameraBackgroundView\`, \`CameraRecorderService\`, \`SpeechControllerService\`, \`SessionControlBar\`, \`QuickReaderControlsSheet\`, \`SettingsFilterSheet\`, \`LocalAppStorage\`. Do not change their source or service contracts in this task.
- **Reference details to implement:** dark camera preview behind compact translucent glass panels; Android-safe top bar with back/title/settings; centered recording indicator/timer; anchored Script Loader chevron with editor, truthful local text-file import, paste/format/load actions and no reserved space while collapsed; clear Style 1 Fade / Style 2 Word Highlight switch; large unobstructed reading area; compact bottom actions for speed down/up, Record, Voice Match and Auto Play; keep camera lens/torch/advanced controls available through contextual controls without cluttering the reading lane.
- **Behavior mapping:** Style 1 uses the existing normal/fade rendering path; Style 2 uses the existing focus-line/text-only word-highlight path and honors saved 1/2/3 focus-line and focus-word preferences. Switching visual styles must not start/stop recording, toggle Voice Matching, reset the reader cursor, or change the saved progression mode. Buttons call the existing callbacks/service paths only.
- **Explicit exclusions:** no fake Gallery OCR (current importer accepts text files, not image OCR); no new VAD implementation; no cloud/AI; no ML Kit/MediaPipe, face tracking, gestures, dual-camera engine rewrite, new recorder/service, new navigation route, or broad camera Settings redesign. PiP/Split remain capability-gated; Normal Video remains fallback. Do not port the old UI source from PR #12 or the global icon redesign from PR #6.
- **Dependencies:** existing reader state and camera/speech services only. No new packages, icons or network dependency.
- **Acceptance criteria:** (1) one screen with explicit accessible Style 1/Style 2 selection and swipe or tap switching; (2) existing camera preview/recording/microphone/voice progression paths preserved; (3) collapsed loader leaves only its chevron and zero editor gap; (4) active line remains the largest stable region and is never hidden by controls; (5) previous/current/next context and saved 1/2/3 focus-line preference remain intact; (6) every interactive hit target at least 48×48 dp; (7) 320/360/393 dp widths, 1×/2× text scale, portrait/landscape produce no clipped controls or overflow; (8) no invented image OCR/VAD/unsupported camera features; (9) no regression in recording, voice matching, timing scroll, camera switch, pause/resume, settings or library routes.
- **Test plan:** Flutter Analyze; new pure widget tests for both display modes, switch behavior, loader expanded/collapsed geometry, action callback wiring, touch target sizes and no side effects to reader/recording state; existing \`scrolling_script_view_test.dart\`, \`reader_settings_test.dart\`, \`session_control_bar_test.dart\`, speech/recording tests; full Flutter test suite; native JVM tests; ARM64 release APK; merged manifest permission audit; artifact upload; physical POCO M6 5G visual and behavior checks separately.
- **File conflict audit:** Home PR #18 owns \`home_screen.dart\`, \`saved_recordings_screen.dart\`, Home/Splash tests and task tracking on its own branch. This task will not touch those files. Parallel Developer B/C tasks own only their isolated audit-report files. PR #12 is an old unmergeable camera/Script Loader candidate and PR #6 is a stale shared-icon candidate; their source is not an active file owner and will not be ported.
- **Progress:** 0% implementation; source/reference audit complete. Remaining: implement presentation widget; integrate screen shell; add tests; run exact-head CI; create Draft PR to Integration; obtain review and user approval before merge.
- **Merge boundary:** no direct Integration/main edits. No merge performed or authorized.


### Scope correction — 2026-12-09

- **Task disposition:** SUPERSEDED / CANCELLED BEFORE IMPLEMENTATION. User clarified that the next requested work is Simple Reading with two scrolling/highlight presentations, not Camera Teleprompter Style 1/2.
- No application source or test files were changed on this branch. Do not create a PR from this task.
- Replaced by `SR-2026-12-09-SIMPLE-READING-UI-01` on `task/SR-2026-12-09-SIMPLE-READING-UI-01-dual-highlight-scroll`.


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
- **Status:** IN PROGRESS — first camera-first UI source pass committed; validation pending. This is not a phase completion record.
- **User-approved visual behavior:** PDF camera references are pages 7–11 of the actual 11-page PDF. The camera preview is the transparent/dark underlying surface; do not move the reference icons. The left vertical control is exposure compensation with neutral EV at its midpoint (zero); upward increases exposure and downward decreases it. The double-chevron on the opposite side is reserved for the filter panel. The microphone beside flash is Voice Matching. The bottom library shortcut opens the saved-video library.
- **Source commits:** `5c02da57f9af2c7cc7f38e25f21d145ab2c635b5` — removed the conventional AppBar, added compact translucent top camera controls, moved supported exposure compensation to a vertical EV slider, and reserved vertical space for the top capsule; `b6857353c99e93fccd270734e0e9de2e109eff97` — added the Script Loader heading and aligned Import Text/Load labels; `51403c2270b0ba5d4362457a9961763af341ba8e` — restyled existing recording controls as a translucent rounded glass panel.
- **Files changed:** `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`; `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`.
- **Existing behavior reused:** torch, Voice Matching callback, camera lens switch, camera settings sheet, existing script paste/TXT import/format/load, video recording, pause/resume, Quick Controls, and saved recordings library. No camera, speech, recording, or lifecycle service was rewritten.
- **Feature limits respected:** no fake PHOTO capture control, HDR, countdown timer, audio-level visualization, background blur, or new color-grading engine was added. Existing exposure is shown only when the active camera reports an adjustable EV range. Existing filter presets remain available through the existing settings path; the dedicated double-chevron filter interaction is not yet wired.
- **Validation:** GitHub Actions push-run lookup for current head `51403c2270b0ba5d4362457a9961763af341ba8e` returned no push-triggered runs. No local Flutter SDK/runtime is available through the GitHub file-edit path, so Analyze/widget/unit/JVM/ARM64 tests are still pending. Do not claim test success.
- **Next:** wire the dedicated filter-chevron action to the existing filter controls without changing its PDF position; refine the bottom capsule/control placement; add targeted widget coverage; run exact-head PR CI and review responsive geometry. POCO M6 physical acceptance remains pending.
- **Historical record correction:** the earlier progress checkpoint listed short SHAs `f748257` and `6077d3e` as source commits. Those are not the source commits verified on the current branch head; use the full source commit SHAs listed in this checkpoint as the verified implementation record.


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


## APK / repository feature inventory — 2026-12-18
- APK baseline: Run #2019 was built from source commit `d834b421`. Before this cleanup, branch `task/SR-2026-12-16-new-ui-feature-completion` differed from that APK source only in Markdown docs. Therefore no newly implemented feature was confirmed as repository-only/not compiled into that APK; the verified gaps were UI reachability, optional advanced controls and unsupported placeholders.
- Current cleanup changes after that APK: Script Book Play now opens Simple Reading directly; the obsolete Reading Modes chooser and its dedicated test were removed. A new APK is required to include this navigation cleanup.

### Retained repository features and how they work
| Feature | Code path / behavior | UI status |
|---|---|---|
| Presenter profiles | `ReaderSettings.applyPresenterProfile` changes focus/text/pace settings for Standard, YouTube Long, Reels/Shorts, Vlog and Video Podcast. It does not change video aspect ratio. | Already available in Simple Reading Settings and Camera Quick Controls; keep. |
| Speech timing profiles | `SpeechTimingProfileService.durationForWord` calculates word duration by selected pacing profile and punctuation. | Already selectable when focus-line + speed auto-scroll are active; keep. |
| Automatic speech-language detection | ML Kit samples the script on-device, applies a confidence threshold, and resolves the recognizer locale before Voice Match. Uncertain text is not guessed. | Internal automatic behavior with status text; no separate control needed. |
| Camera audio-level meter | Camera screen receives the recognizer's `onSoundLevelChange` callback and feeds `AudioLevelMeter`; it reuses the speech input and does not open a second microphone. | Implemented while Camera Voice Match is active; matches PDF P10. Keep. |
| Dual Camera | Native concurrent front/rear capture is composed into one MP4 with synchronized microphone audio; Split and PiP layouts, size and placement are configurable. Unsupported devices fall back to Normal Video. | Advanced Camera Settings; capability/device dependent. Keep. |
| Strict Matched Clips | Camera2 video and matched speech windows are processed into clips for accepted script lines; pre/post-roll and original-retention options are supported. | Advanced Camera Settings recording mode; preserve as an extra feature. |
| Video output processing | Normal/camera-switch/matched outputs can use Original/16:9/9:16/1:1, Fit/Fill, and post-capture filters; export failure preserves the source recording. | Camera settings/filter sheet; keep. |
| Capture helpers | Self Timer, recording limit (paused time excluded), grid, zoom, focus/exposure, torch, supported FPS/quality/stabilization. | Existing Camera UI; keep and verify on device. |

### Not implemented by the current repository
- RAW/DNG capture, manual white-balance temperature, Night Vision/low-light enhancement, live background blur, and manual microphone-source selection are informational `Unavailable` / `JPEG only` capability notes, not working engines. Do not list them as ready-to-wire repository features or show them as active controls.
- No other reference-matching, working backend-only feature was proven missing from all UI entry points in this pass. Re-check after the next APK/device test if a control is absent on the actual phone.

### Cleanup decision
- Removed only `voice_reader_camera/lib/ui/screens/reading_modes_screen.dart` and its dedicated test. Script Book Play now routes directly to Simple Reading, matching the Script Book workflow; Camera Reading remains a separate Home card.
- No service/controller/recording/camera helper was deleted. No other old UI file has yet met the evidence threshold for safe removal.

- Additional reference cleanup: removed the secondary bottom banner placements from Simple Reading and Final Library; keep the consent-gated Sponsored Ad Panel on Home only. The shared banner/ad service and Home placement remain.
- Remaining UI widget review: Script Format Dialog is used by all reading screens; privacy controls are used by Home/Settings; camera background, countdown, session bar, filters, audio meter, highlight selector and settings sheets are used by the reference workflows. No further UI-only deletion was justified in this pass.


### Highlight style interaction — shared swipe behavior (2026-12-18)
- Simple Reading and Camera Reading must use the same two-way horizontal swipe selector: swipe right = Style 1 / Line; swipe left = Style 2 / Word Highlight. Show the active style; changing style must preserve script and reading position.
- Source check: Simple Reading already has a horizontal-drag handler plus two visible style buttons (simple_reading_screen.dart, around lines 890–953). Camera Reading currently uses the shared ReadingHighlightStyleSelector, which is tap-only (reading_highlight_style_selector.dart); camera screen wires it around line 3080.
- Next implementation: upgrade the shared selector to support both horizontal swipes and tap selection, then use it in both screens and remove duplicated selector UI/gesture code where safe. Add tests for both swipe directions, taps, active state, and reading-position preservation. No source implementation or tests changed in this update.

### Delivery sequence — Simple Reading before next Home card
- Complete task SR-2026-12-18-07 in stages 07A–07E: shared swipe selector, Simple Reading integration, Camera Reading integration, tests, then full validation and APK/device check.
- Mapping: swipe right = Style 1 / Line; swipe left = Style 2 / Word Highlight. Tap selection remains available. Preserve script and current reading position.
- Do not begin the next Home card until the Simple Reading task passes code/tests/build and the APK has been checked on the target phone. Documentation task breakdown only; implementation remains pending.

## 2026-12-23 — Canonical branch and camera selective port
- Repository default is `task/SR-2026-12-16-new-ui-feature-completion`; `main` is preserved.
- Continue all implementation on this branch. Do not switch or create development branches.
- Today's successful camera APK source was audited at Run #2314. Only missing, compatible behavior was ported; existing photo/library/countdown/settings functionality was retained.
- Crop-aware preview/focus mapping and the semicircular zoom dial are now integrated with tests. Native bootstrap teardown was made lazy/serialized/off-UI-thread.
- PR #39 remains Draft/Audit Only because the source and target diverged; do not merge it wholesale.
- Exact-head CI and physical-device QA are still pending; the port is not release-complete.

- Camera port follow-up: compact Photo/Video controls + expandable D-pad are adapted to the canonical shared session; top toolbar adds capture-countdown and video-quality shortcuts with narrow-width handling. Exact-head CI remains pending.

- Code-review fixes: D-pad Play preserves selected Word/Line mode; timer has a dedicated icon; removed unused photo callback; native Camera2 restart waits/retries while deferred cleanup is active. Zoom value is a read-only dial display, not text input. Latest exact-head CI pending.

- Camera review follow-up: zoom dial uses the actual supported device range and has a low-maximum hardware regression test; quality shortcut routes to Camera Settings. Native cleanup retry and timer/D-pad corrections are in the canonical branch; CI is still pending.

- Auto Scroll now preserves the selected Word/Line highlight throughout the shared playback path, not just the camera D-pad callback.


## 2026-12-26 — Camera Quick Settings routing checkpoint
- Task `SR-2026-12-26-CAMERA-QUICK-SETTINGS-01`: Three Dots now routes to the existing `CompactCameraSettingsSheet`, not reader-only `QuickReaderControlsSheet`.
- Reused existing settings implementation; no duplicate UI/service. Gear and D-pad/filter actions were not changed.
- Source commits: `1059db97451dff69f58bed5c10f235a9315c1c27` (explicit callback contract), `597e858073b3dc4fb92b46fdd979a1d1d0650028` (screen wiring). Regression callback test added in `9efb7db85c102952b3c70cc70efde81e6f515430`.
- Verification remains pending: Flutter tests/analyze, exact-head CI, APK and device interaction. Task is PARTIAL, not DONE.

- Verification follow-up for `SR-2026-12-26-CAMERA-QUICK-SETTINGS-01`: Run #2392 failed at analyze due to an out-of-scope callback in the regression test harness; corrected in `b16ebc95d0bfeeda1ed7ac0891ccae3230af1ccd`. No test suite/APK result from that failed run; corrected-head CI and device test remain pending. Source review confirms the camera settings sheet uses the existing `updateSettings` persistence path and guarded camera reconfiguration.


## 2026-12-26 — Camera 23-file behavior recheck
- PR #39 is an audit source only; all 23 changed paths exist on the default task branch with target-specific implementations. No wholesale merge or duplicate files.
- Crop-aware preview/focus geometry, zoom dial, capture/library/countdown and encoded-video aspect/crop paths are already present.
- Aspect Ratio + Fit/Fill alter encoded video output after recording; still photos remain original JPEG. Zoom is optical/digital magnification, not preview-window resizing. No separate camera preview resize/fullscreen toggle found.
- Three Dots opens the existing Camera Settings sheet. During active recording, lens/output-recording configuration changes are rejected; zoom/exposure/focus and queued filters are separate live controls.
- Preview preserves proportions but uses center-crop. Reported photo/video distortion still needs real-device reproduction and output metadata; CI cannot establish camera optics or capture behavior. Exact-head Actions pending; status PARTIAL.


## Camera UI checkpoint — 2026-12-26
- User-approved full-screen blueprint: top toolbar capsule removed by making its background transparent; icon positions, sizes, actions and 54dp toolbar height preserved. Script Loader dark/transparent panel and aspect-ratio letterboxing remain separate and unchanged.
- Source commit: `557f652488788dbfddb3ee8983df9bfbe1398af3`; task/status and verification gates are in `DEVELOPER_WORK_BOARD.md` under `CAM-UI-2026-12-26-01`.

## SR-2026-12-30 Camera recording guard fix
- **Branch:** `task/SR-2026-12-16-new-ui-feature-completion`; regression test added first, then service + screen guard fixes.
- **Changed:** `camera_recorder_service.dart` now throws when the controller is null/uninitialized or a recording is already active; `teleprompter_camera_screen.dart` requires the recording postcondition before setting UI state/timer and routes failure to the existing status handler. `camera_recorder_service_test.dart` adds an uninitialized-controller regression case.
- **Official behavior reference:** Flutter requires successful `CameraController.initialize()` before preview/capture; CameraX binds Preview/VideoCapture use cases to a lifecycle. See Flutter camera recipe and Android CameraX architecture docs.
- **Verification:** no local Flutter/Android SDK execution available in this session; regression RED/GREEN, exact-HEAD CI, APK and phone test remain pending. Preview-black issue is separate and unresolved. **Status: PARTIAL.**


## SR-2026-12-30 Camera follow-up — source recheck
- **Current HEAD at review:** `1db86886d72394e3ae75b0227af898f96ff6da0c` (docs-only commit after code parent `3866c51f`). `DEVELOPER.md` is absent; this branch remains the authorized work branch.
- **Normal Video guard is already implemented:** `CameraRecorderService.startVideoRecording()` throws if controller is null/uninitialized, and the screen checks the recording-state postcondition. Existing `camera_recorder_service_test.dart` includes the uninitialized-controller regression test. Do not duplicate this fix. Exact-head CI Run #2465 is pending; no jobs or APK artifact are available yet.
- **Preview black path:** `CameraBackgroundView` deliberately renders black when controller is null, uninitialized, or has no `previewSize`. `_initCamera` catches initialization errors into session status; the screen renders status text inline. Photo saving confirms the still-capture path but does not prove the Flutter preview texture is rendering. No source evidence yet identifies which black-preview condition occurs on-device.
- **Frame size vs capture resolution:** the Advanced Camera Settings Aspect Ratio changes the preview output-frame geometry and the saved photo/video frame; it does not change the physical sensor or the CameraController resolution preset. Video Quality changes the controller preset and reinitializes it. The current settings callback persists aspect/crop changes and notifies the screen; quality/FPS/stabilization changes reinitialize the controller. Device confirmation of visible frame resizing is still missing.
- **Official reference:** Android CameraX recommends a lifecycle-bound Preview use case connected to PreviewView; Flutter camera requires a completed controller initialization and CameraPreview for display. Google Camera's proprietary app source is not publicly available, so its internal code cannot be compared directly. Current custom preview compositor, controller lifecycle and actual preview texture require device-level validation.
- **Branch comparison:** Camera correction branch is highly divergent (101 ahead / 690 behind at this comparison); no wholesale port is safe. Keep canonical implementation and port only individually verified fixes.
- **Status: PARTIAL/BLOCKED for final camera acceptance.** No code change in this follow-up because black-preview root cause and nonresponsive size/buttons are not reproducible from source alone. Next: exact-head CI/APK; inspect on-device controller initialized/previewSize/status and CameraX preview surface; verify each control (lens, zoom, exposure, aspect frame, quality/FPS/stabilization, photo, video start/stop/save/playback) on the target phone. Do not mark DONE without that evidence.


## Camera end-to-end acceptance map — 2026-12-30
- Granular parent task CAM-E2E-2026-12-30-01 is in DEVELOPER_WORK_BOARD.md.
- It covers launch/permissions/lens/init/first preview frame/lifecycle; frame ratio and responsive layout; every visible button; photo capture → validate → persist → index → view → share → delete; video permission → countdown → native start → indicator/timer → pause/resume → stop/finalize → MP4 validation → app save → library → playback → export/download → delete/recovery; tests, exact-SHA CI/APK and phone verification.
- Every child is independently checkable. Status is task decomposition only; no code change and no child is marked passed. Reuse existing camera, storage, library and test files.


## Camera execution rule — CAM-3G-2026-12-30-02
- Camera work is decomposed into atomic leaf behaviors in `DEVELOPER_WORK_BOARD.md`; each leaf has three mandatory gates: (G1) official API contract + exact source trace, (G2) focused regression test + minimal implementation, (G3) integrated target-device/runtime proof.
- No next dependent leaf starts until all three gates PASS. CI does not replace physical-device verification. A feature is complete only after all component leaves and final photo/video journeys pass.
- Official reference index and 78 atomic leaf tasks are maintained in the existing work board. No new report file or duplicate camera implementation is authorized.
- CAM-A01 checkpoint: G1 Flutter route contract + Home Camera → `_openScreen` → `MaterialPageRoute` source trace PASS; G2 existing route test awaits exact-head execution; G3 target-phone APK route check BLOCKED. No dependent camera task starts until both remaining gates pass.
- Initial state: plan recorded; no leaf implementation claimed complete. Resume from first unchecked leaf and verify current HEAD/source before changes.
