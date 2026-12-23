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

## Task SR-2026-12-23-CAMERA-PHOTO-RESTORE-01 — Restore existing Photo Capture

- **Branch:** `fix/restore-camera-photo-capture-2026-12-23`; based on `integration/merge-readiness-fixes`.
- **Finding:** Photo capture was present on `integration/unified-app-2026-12-14` (`CameraRecorderService.takePhoto`, photo persistence/indexing and Final Library preview), then disappeared from current Integration. Selectively restoring this vertical slice; no wholesale branch merge.
- **Changed existing files:** Camera recorder, recording file store/library, Camera Reading screen/control bar, Saved Recordings screen; focused existing tests.
- **Behavior:** Photo/Video selector; Photo shutter calls CameraX `takePicture`, applies the existing countdown, persists JPEG/PNG in app-private `recordings/`, and exposes preview/share/delete in Final Library. Video remains the default mode.
- **Preserved:** current in-recording Front/Rear switch via segmented CameraX recording and the separate Strict Live Camera2 lens-switch path; current Dual Camera service; current Word/Line UI. No Blur, Color Grading or Audio Meter added. Existing filter implementation retained; no new filters added.
- **Tests added:** collision-safe photo persistence/empty-file rejection; photo-library indexing; Photo/Video selector and shutter action. CI and physical-device verification are pending.
- **Acceptance:** Flutter Analyze + full tests + ARM64 APK CI PASS; verify Photo capture/save/preview/share/delete, Photo/Video mode lock during recording, countdown, front/rear switching during video, Dual Camera compatibility and orientation on target handset.
- **Status:** implementation committed to task branch; NOT merged. `main` and Integration remain unchanged.

- **Review:** PR [#35](https://github.com/abhi952817-sudo/Script-reading/pull/35) opened against Integration and is OPEN / READY FOR REVIEW / NOT MERGED. Latest documentation commit will trigger exact-head CI. Exact-head CI run has not yet appeared; do not call tests or APK verified until it does.


## Task SR-2026-12-23-CIRCULAR-ZOOM-01 — Compact semicircular camera Zoom
- **Owner:** Coordinator / current assistant session.
- **Branch:** task/SR-2026-12-23-CIRCULAR-ZOOM-01; stacked on PR #35 head 501605a0ad02de3dc63075d6f05d67d767fc46b5 to avoid overwriting its photo-capture work.
- **Scope:** add a small Zoom-value button and upward-opening semicircular 1×–10× dial with 0.1× tick intervals; retain every existing camera action and D-pad control; hide surrounding screen controls while open and restore them on outside tap or Back.
- **Files:** existing teleprompter_camera_screen.dart, settings_filter_sheet_test.dart, DEVELOPER_WORK_BOARD.md, PROJECT_MASTER.md; new focused camera_zoom_dial.dart widget and test.
- **Adjacent-control audit:** Flash calls the real torch service; Microphone runs Voice Match; Countdown is shared by photo and video; HD opens the camera resolution/quality settings; Three-Dots opens Quick Settings; D-pad, Gallery, Record/Pause, Photo/Video and lens switch retain their existing callbacks. Blur/Color Grading remain clearly unavailable notices, not working effects.
- **Quick Settings audit:** Encoded video aspect ratio and Fit/Fill are persisted video-output settings applied during video export. They do not currently set still-photo framing or preview dimensions. PR #35 restores still-photo capture but does not add photo-specific aspect-ratio framing.
- **Acceptance:** drag updates existing bounded camera zoom service; unsupported levels cannot exceed device maximum; outside-tap/Back dismisses dial; existing controls return unchanged; ratio/crop callback tests; formatter, Flutter Analyze, focused/full tests, ARM64 APK CI and physical handset touch/Quick Settings QA.
- **Review:** PR #36 is OPEN / READY FOR REVIEW, stacked on PR #35; not merged. CI is not triggered because the workflow only accepts PRs targeting main or Integration. Retarget after PR #35 merges; handset checks remain pending.
- **Status:** implementation committed to task branch; verification pending.


## Task SR-2026-12-23-ANDROID-RESPONSIVE-SETTINGS-01 — Camera Settings and Android display audit
- **Branch:** task/SR-2026-12-23-CIRCULAR-ZOOM-01 (kept with the current camera work; no extra branch).
- **Verified Video Output:** 16:9, 9:16, 1:1 and Fit/Fill are named as encoded-video output. Normal Video stop passes the saved values into CameraRecorderService.stopVideoRecording() and VideoFilterExportService.applyCaptureProfile(); camera-switch and matched-video finalizers also pass them to export. Still-photo capture does not use these options; live preview aspect is separately driven by the camera stream. The UI copy is accurate, but these settings do not alter the photo itself.
- **Quick Settings inventory:** capability-bounded Zoom and Exposure; centre/tap Focus; Composition Grid; Full-screen Preview; More Camera Settings. The deeper sheet contains video quality target, capability-filtered FPS, capability-filtered stabilization, preview stream size, encoded output ratio/crop, max duration, Dual Camera composition/PiP sizing and position, filters where shown, concurrent-camera capability status, and Normal/Strict Matched recording mode with pre/post-roll and retention settings.
- **Limitations found:** 480p/720p/1080p/4K/Maximum are quality targets, not guaranteed output sizes; active device may select a lower supported stream. FPS and stabilization are capability-filtered. Video output ratio/crop is export-only, not live preview or photo framing. Quick Settings is scrollable and SafeArea-aware.
- **Responsive status:** Camera Reading has a height-based compact branch (maxHeight < 620) and safe-area padding; Quick Settings uses scrollable SafeArea. Existing responsive test covered Reading Settings only. Added a Camera Quick Settings viewport test for 240×420, 320×568, 360×800 and 800×480 with text scaling. Main live-camera screen still needs physical QA for narrow/short/large screens, display cutouts, system bars, landscape and orientation changes; no claim of universal-device PASS.
- **Acceptance:** no overflow/clipping/overlap; settings remain scrollable and operable at listed sizes; test compact portrait, standard portrait, landscape, large text, edge-to-edge and system insets; test target handset and at least one additional Android screen profile. Hardware-dependent camera capabilities must hide or safely fall back rather than promise unsupported values.
- **Status:** source audit recorded; automated layout test added, execution pending.


## Task SR-2026-12-23-CAMERA-IMAGE-GEOMETRY-AUDIT-01 — Photo / Video distortion review
- **Branch / HEAD:** `task/SR-2026-12-23-CIRCULAR-ZOOM-01` / `9046748f761b4e35386f822c9e497de4be14a8b6`; PR #35 and #36 remain OPEN and unmerged.
- **Confirmed preview defect:** `camera_background_view.dart` puts `CameraPreview` inside a full-screen `StackFit.expand` and full-size `GestureDetector`. camera 0.12.2's `CameraPreview` uses `AspectRatio`; tight full-screen constraints can override that ratio and stretch the CameraX preview. This is a strong code-level match for flattened faces / elongated bodies. Fix by giving the preview loose constraints and an explicit aspect-preserving contain/cover policy; never stretch to fill.
- **Preview brightness:** CameraX preview always receives a black overlay at 20% opacity. This darkens only the on-screen preview, not the saved JPEG or normal CameraX video.
- **Photo/filter mismatch:** selected color filter is applied to the live preview, but `takePhoto()` calls CameraX `takePicture()` and the file store copies the JPEG/PNG unchanged. Saved photos therefore do not include the selected preview filter.
- **Saved image display:** full photo preview uses `BoxFit.contain` (aspect preserved); small library thumbnail uses `BoxFit.cover` (intentional crop, may cut face/edges). Photo persistence does not resize/re-encode the source.
- **Video paths:** normal video profile export uses Media3 `Presentation` scale-to-fit or scale-to-fit-with-crop; no non-uniform stretch found. Strict Camera2 preview uses `Center + RotatedBox + AspectRatio` and muxer orientation hint. Dual-camera Fit letterboxes and Fill crops; PiP sizing uses the unrotated front stream ratio and needs portrait-sensor QA.
- **Zoom:** CameraX zoom is clamped to the active lens' reported min/max; Strict Camera2 uses its reported digital zoom range. In-range digital zoom may reduce detail/noise performance, but no aspect-ratio stretch is applied by the zoom callback.
- **Test gaps:** no CameraPreview aspect-ratio/geometry widget test, no photo EXIF-orientation/dimension test, no front-camera mirror test, and no saved-photo visual test. PR #35 CI passed its own SHA; PR #36 exact-head CI is absent; physical-device QA remains NOT RUN.
- **Next fix / acceptance:** correct CameraX preview constraints without moving controls; add portrait/landscape aspect-ratio tests and photo metadata tests; compare original saved files (not thumbnails) at 1× and supported zoom levels. Verify normal photo, normal video, Strict Live and Dual Camera separately on handset. **No application code changed in this audit.**


## Task SR-2026-12-23-ZOOM-IMAGE-QUALITY-AUDIT-01 — Zoom / photo quality pipeline audit
- **Audited ref:** `task/SR-2026-12-23-CIRCULAR-ZOOM-01`; PR #36 HEAD before this documentation update: `e4420c2d23e0795ef36b457961f20aa3ddeb07b5`. PR #35 and #36 are OPEN / unmerged; no source changes made.
- **CameraX zoom:** min/max are queried from the active CameraController and values are clamped before `setZoomLevel`. This enforces device limits, not image-quality limits. No 1×–5× image-detail/MTF/blur benchmark or per-level quality fallback exists. The dial is capped at 10× and device maximum; no promise of clean 5× output.
- **Strict Camera2 zoom:** reads `SCALER_AVAILABLE_MAX_DIGITAL_ZOOM` and applies `SCALER_CROP_REGION`; this is digital sensor crop, not an app-selected optical telephoto path. Strict Live is a video recorder, not the still-photo path.
- **Lens selection:** app selects front/rear by lens direction; no explicit telephoto physical-camera selection/optical lens handoff is implemented in the inspected Flutter service. CameraX may internally manage a logical multi-camera device; handset proof required.
- **Photo resolution coupling:** CameraController is initialized with a ResolutionPreset derived from the *video quality* setting; `takePhoto()` calls `CameraController.takePicture()` on that controller. There is no separate photo-resolution selector or verified full-resolution still path. Confirm actual output dimensions on devices and decouple photo quality from video quality if the plugin/backend permits.
- **Photo processing:** saved JPEG/PNG is copied into the library without resize/re-encode. No RAW capture, multi-frame super-resolution, denoise, detail reconstruction or photo sharpening pipeline was found. HDR/Ultra HDR photo is explicitly excluded in CAMERA_FEATURES.md. 5× enhancement is therefore not implemented.
- **Preview / appearance:** CameraBackgroundView still applies a 20% black overlay to the preview. Preview filters are Flutter ColorFiltered effects; `takePhoto()` does not bake them into saved photos. Existing preview layout retains full-screen tight Stack constraints around CameraPreview; aspect-ratio preservation needs a dedicated widget regression test and handset validation (code risk, runtime distortion not reproduced here).
- **Video processing:** Media3 capture-profile export handles video aspect/crop/filter after recording; it is not a still-photo super-resolution pipeline. Dual Camera EGL Fit/Fill preserves geometry by letterboxing or cropping; no non-uniform scale was found in its crop shader. Portrait PiP and rotation remain device QA items.
- **Test gaps:** current zoom tests cover dial gestures/clamping presentation only. No tests inspect CameraController zoom output, captured photo dimensions/EXIF, image sharpness/noise at 1×/2×/3×/5×, multi-camera lens transitions, or pixel-level saved-photo quality. No representative-device image set or handset QA attached.
- **Audit conclusion:** confirmed limitations are (1) digital zoom is capability-bounded but not quality-aware, (2) no Super Resolution/photo enhancement, (3) photo resolution is tied to video-quality preset with no separate photo control, (4) Strict Camera2 zoom is digital crop, (5) no explicit telephoto handoff in app code, (6) preview-only filter and 20% overlay, (7) missing image-quality regression tests. CameraX internal logical-lens switching and actual photo dimensions/5× quality remain device-dependent and unverified.
- **Next plan (not implementation):** collect device capability + original photo metadata; compare identical static scene at 1×/2×/3×/5×; inspect logical/physical camera IDs and lens transitions; then design separate tasks for preview geometry, photo-resolution configuration, optical lens handoff where supported, and optional multi-frame enhancement. No code changed; no PR merged; no hardware quality claim.


## Task SR-2026-12-23-CAMERA-FILTER-QUALITY-AUDIT-01 — Filter / face-detail / photo pipeline
- **Audited ref:** `task/SR-2026-12-23-CIRCULAR-ZOOM-01`. Source-only audit; no app code changed.
- **Current filters:** `none`, `vivid`, `warm`, `cool`, `mono`. Flutter preview uses simple `ColorFilter.matrix`; Android Media3 saved-video export uses matching RGB multipliers in `CameraEffectFactory.kt` (Vivid 1.12/1.12/1.12, Warm 1.08/1.0/0.94, Cool 0.96/1.0/1.08, Mono grayscale). These are global color transforms, not face-aware/skin-aware filters.
- **Face / skin processing:** no face detection, skin segmentation, beauty/skin-smoothing, local tone mapping or skin-specific exposure pipeline found. Background Blur and real-time Auto/Manual Color Grading are explicitly unavailable UI notices. No Instagram-style filter catalogue or user-adjustable filter strength/preview comparison exists.
- **Saved photo gap:** CameraX `takePhoto()` calls `takePicture()` and copies JPEG/PNG unchanged. Selected filter is not applied to still photos. Current settings text correctly describes preview + processed recording; it does not establish photo filter support.
- **Saved video:** selected preset is applied after recording through Media3 export; export failure preserves original video. Preview uses Flutter ColorFilter; saved-video processing uses Media3 RgbMatrix. Values are aligned, but no pixel-level parity test proves exact visual match across GPU/display/codec color spaces.
- **Pixel quality / artifacts:** current filters multiply RGB channels without face masks, spatial processing or explicit clipping protection. Vivid can push bright channel values toward clipping; Warm/Cool shift channel balance. This is not geometric pixel stretching, but may reduce highlight/color detail. No tests cover clipping, banding, skin-tone neutrality, color-space/range handling, 8-bit gradients, low-light noise, face/hair/eye detail or filter output resolution. No JPEG photo re-encode path exists because photos are currently saved unfiltered.
- **Tests found:** Flutter export tests verify MethodChannel arguments and failure behavior; settings tests verify UI. They do not inspect rendered pixels or saved MP4 frames. No photo filter export tests or filter image-quality fixtures.
- **Safe product direction:** do not add skin-lightening or race-altering presets. If user-approved, support neutral creative color looks and corrective controls (white balance, exposure, contrast, saturation, temperature/tint) with adjustable intensity, preserving natural skin tone and facial texture. Test across varied lighting and skin-tone reference charts without ranking or targeting a skin color.
- **Audit conclusion:** current video filters work as global RGB effects; still-photo filters are absent; face-aware effects are absent; exact preview/export parity and pixel integrity are unverified. A filter may not inherently stretch pixel geometry, but clipping/noise/color banding can reduce perceived detail. Hardware/output-image testing required.
- **Next verification:** create controlled color-chart/portrait test fixtures; compare preview and exported video frames; inspect RGB histograms/clipped highlights and output dimensions; then design a separate photo-filter export path only if needed. No source change, CI run or handset validation performed.


## 2026-12-23 — Camera Preview Root-Cause Research Addendum

- **Scope:** read-only code/API research on Integration and comparison with the PR #36 task branch. No application code or tests changed.
- **Confirmed layout cause:** `CameraBackgroundView.build()` places `CameraPreview(ctrl)` inside a non-positioned child of `Stack(fit: StackFit.expand)`. The Stack supplies tight full-screen constraints; Flutter camera 0.12.2's `CameraPreview` internally wraps its rotated texture in `AspectRatio`, which cannot preserve its preferred ratio under incompatible tight constraints. Treat this as a confirmed code-level aspect-ratio constraint defect; physical visual severity still needs handset evidence.
- **Related interaction risk:** `CameraBackgroundView` normalizes focus taps against the full preview container. Once FIT letterboxing or FILL cropping is introduced, this mapping must be transformed to the visible source-image rectangle; otherwise taps near bars/cropped edges can focus the wrong sensor point. Existing metering tests cover simple normalized coordinates only, not preview-to-sensor transforms for CameraX.
- **Other paths:** Strict Camera2 explicitly computes rotated aspect ratio, uses `RotatedBox` + `AspectRatio`, and maps metering points for 0/90/180/270 degrees. Dual Camera renders through an EGL compositor and uses a centered aspect-ratio Texture; its renderer has explicit FIT/FILL viewport/crop handling. Keep these paths separate and add portrait/landscape device checks rather than applying a CameraX-only fix globally.
- **Existing test gap:** no `camera_background_view` widget/layout test exists in the Integration test directory. Existing `camera_metering_point_test.dart` checks normalized values/clamping/non-finite input only; no geometry-aware mapping test. No runtime/device proof is claimed.
- **Preferred no-new-dependency solution:** keep the current Flutter `camera: ^0.12.2` plugin. Give CameraPreview loose constraints (e.g. a centered ratio-constrained child) for FIT, or use an aspect-preserving cover/FILL layout with an explicit source-to-viewport transform. Do not add a second camera plugin just for layout. Reuse official CameraX scale semantics: FIT_CENTER letterboxes; FILL_CENTER preserves ratio and crops. For native CameraX PreviewView paths, use its built-in ScaleType rather than custom non-uniform scaling.
- **Overlay finding:** the 20% black overlay is an intentional readability scrim, not capture processing. Keep it separate from the camera texture; assess a configurable/lower-opacity or localized script scrim only after preview geometry is corrected. Do not treat it as a photo/video quality defect.
- **Required acceptance:** widget tests for FIT/FILL at portrait, landscape, square and short/tall viewports; assert source ratio is preserved and expected crop/letterbox bounds; test tap-focus mapping at center/corners and reject taps outside the displayed image; test orientation changes and front/rear cameras on device; verify no change to saved photo/video dimensions.
- **Official references:** Flutter camera package source (`CameraPreview` uses `AspectRatio` and orientation-aware `RotatedBox`); Android CameraX `PreviewView.ScaleType` / preview guide (`FIT_CENTER` letterboxes, `FILL_CENTER` crops while preserving ratio); Flutter testing guidance (widget tests plus real-device integration tests).
- **Disposition:** solution researched and recorded; implementation NOT STARTED. This addendum supplements `SR-2026-12-23-CAMERA-IMAGE-GEOMETRY-AUDIT-01`; do not create a duplicate task/report.


## 2026-12-23 — Still Photo Capture / Resolution Solution Research

- **Scope:** read-only source comparison: Integration baseline versus the photo-restoration/Zoom task branch, plus official Flutter CameraX and Android CameraX/Camera2 documentation. No app source/tests changed.
- **Branch distinction:** Integration's camera_recorder_service.dart has no still-photo takePhoto/takePicture path. The PR #35 stacked task branch adds CameraController.takePicture(), guarded against recording/unsupported modes, then persists the JPEG/PNG in the private recordings library. Photo restoration therefore remains PR-only until merged.
- **Confirmed resolution coupling on task branch:** CameraRecorderService.initCamera() constructs one Flutter CameraController using _resolutionPresetFor(settings.videoQuality); the restored takePhoto() calls that controller's takePicture(). Flutter's official camera_android_camerax implementation uses the preset-derived ResolutionSelector for Preview and ImageCapture, while VideoCapture uses its corresponding QualitySelector. The app has no separate photo-resolution setting or still-capture configuration path.
- **Persistence status:** RecordingFileStore.persistPhoto() checks existence, non-empty bytes and JPEG/PNG extension, then uses the collision-safe private-library persistence path. Tests cover byte preservation, empty-file rejection, collision-safe names, photo listing and library actions. No test verifies a real CameraX photo's pixel dimensions, EXIF orientation, JPEG quality, full-resolution output, front-camera mirroring or image decode integrity.
- **Library presentation:** photo tiles use BoxFit.cover (thumbnail crop only); full photo preview uses BoxFit.contain. Keep original file bytes unchanged unless a separate, explicit image-processing export is designed.
- **Official solution candidates:** (1) First inspect resolved camera_android_camerax version because the repository has no committed pubspec.lock. Flutter's upstream CameraX plugin has an official change for ResolutionPreset.max to prefer high-resolution JPEG still sizes on supported devices; this is a low-integration candidate but still couples the choice to the shared preset and may increase capture time/memory. (2) For truly independent Photo Quality vs Video Quality, extend the existing Flutter CameraX backend/platform interface to configure ImageCapture's ResolutionSelector and capture mode separately before binding; do not bind a second independent CameraX session alongside the plugin. (3) Camera2 fallback can enumerate supported JPEG sizes through SCALER_STREAM_CONFIGURATION_MAP, but must respect supported simultaneous stream combinations and active logical/physical camera behavior.
- **Rotation/metadata:** CameraX ImageCapture target rotation determines output rotation; its reported sensor resolution may differ from the final upright image dimensions. Validate the actual saved file, not just the configured preset or sensor size. AndroidX ExifInterface is the official metadata inspection/update API; do not rewrite EXIF unless a defined normalization requirement exists.
- **Recommended implementation direction (not started):** preserve current plugin ownership; first test the official upstream plugin version/ResolutionPreset.max behavior on supported devices. Then design a small, isolated ImageCapture configuration extension for independent Photo Quality only if required. Keep Video Quality, Preview and recording behavior unchanged. Avoid adding a second camera plugin or parallel CameraX session.
- **Acceptance:** test front/rear camera; photo dimensions and EXIF at each advertised quality; rotation 0/90/180/270; aspect ratio and actual image decode; file bytes/metadata persistence; repeated capture/collision handling; no regression to video FPS/resolution/recording or preview performance. Report actual dimensions per device and distinguish requested from delivered resolution.
- **Official references:** Flutter camera_android_camerax source and upstream high-resolution ResolutionPreset.max change; Android CameraX ImageCapture.Builder.setResolutionSelector, ImageCapture.getResolutionInfo and capture mode; Camera2 SCALER_STREAM_CONFIGURATION_MAP; AndroidX ExifInterface.
- **Disposition:** source and solution research recorded; implementation NOT STARTED. PR #35/#36 remain separate from Integration; do not mark photo capture complete until the PR is integrated and exact-head CI/device acceptance pass.


## 2026-12-23 — Camera Effects, Color Grading and Background Blur Solution Research

- **Scope:** read-only audit of existing preview/export effects and official AndroidX Media3 + Google AI Edge MediaPipe options. No app code/dependencies changed.
- **Current code:** CameraBackgroundView applies Flutter ColorFilter.matrix for None/Vivid/Warm/Cool/Mono. CameraEffectFactory.kt applies Media3 RgbFilter/RgbMatrix equivalents to saved video. The five presets are global RGB transforms; no adjustment strength, HSL/LUT grading controls or face/background segmentation exists. Saved still photos remain unfiltered.
- **Unavailable features:** SettingsFilterSheet's Background Blur and Auto/Manual Color Grading are unavailable notices, not functioning effects. Do not expose them as working toggles until a real preview and export pipeline exists.
- **Existing dependency advantage:** tool/bootstrap_android.sh already adds AndroidX Media3 Transformer + Effect 1.8.0. Avoid adding a second video editor/export framework. Media3 officially provides Brightness, Contrast, RgbAdjustment, HslAdjustment, ColorLut/SingleColorLut, GaussianBlur, OverlayEffect and custom GlEffect building blocks.
- **Recommended color-grading architecture:** define one immutable effect-profile/config as the source of truth (preset + intensity + brightness/contrast/saturation + temperature/tint + optional LUT). Translate the same profile into preview and Media3 export implementations; retain original media and use the existing verified temp-export/swap path. Add pixel-level parity, clipping, banding, color-space and output-resolution tests. Distinguish sensor exposure compensation (already exposed through CameraX EV APIs) from post-capture brightness grading. Do not add skin-tone-targeted lightening; grading should preserve natural skin tone and facial detail.
- **Smart official reuse for saved video:** extend the existing CameraEffectFactory with Media3 Effect/GlEffect implementations, starting with built-in RgbMatrix/RgbAdjustment/HslAdjustment/ColorLut and bounded strength. Use a custom GlEffect only when a built-in effect cannot express the required correction. Media3 Transformer already handles decode/effect/encode and supports effect chaining.
- **Background Blur candidate:** use official Google AI Edge MediaPipe Tasks Image Segmenter with the Selfie Segmenter model to produce a person confidence mask, then composite the sharp foreground over a blurred background in a GPU shader. MediaPipe's official Android sample demonstrates CameraX + ImageAnalysis + live-stream segmentation and CPU/GPU delegates; reuse the helper/model-loading/lifecycle pattern, not the entire sample app. Smooth mask edges (e.g. joint bilateral filtering) and add temporal stabilization to reduce flicker/halos.
- **Critical integration constraint:** current Flutter camera plugin owns CameraX lifecycle and binds Preview/ImageCapture/ImageAnalysis use cases. Do not start a second ProcessCameraProvider/session for segmentation. Extend the existing camera_android_camerax backend or a single native CameraX owner so segmentation receives frames from the already-bound session; use a bounded latest-frame pipeline and drop stale frames to protect preview FPS. Native preview and saved-video processing must share mask/effect semantics where feasible.
- **Saved-video blur:** use a Media3 custom GlEffect/ByteBufferGlEffect or a controlled MediaPipe VIDEO-mode preprocessing stage to create the mask per decoded frame, then composite with a GPU blur. Benchmark memory, latency and export time on the target handset before enabling. Whole-frame GaussianBlur alone is not background blur and must not be presented as such.
- **Dependency/model gate:** MediaPipe is not currently present in the project. Before adding it, verify current MediaPipe Tasks artifact compatibility with generated Flutter Android host (compileSdk 36/minSdk 24), model license/redistribution terms, APK size, GPU delegate support and target-device thermal/memory behavior. Prefer official google-ai-edge/mediapipe-samples over unmaintained third-party wrappers.
- **Acceptance:** live preview mask quality around hair/shoulders, low light and moving backgrounds; no excessive lag/thermal throttling; foreground remains sharp; portrait/landscape and front/rear; stable mask across frames; saved video/photo matches preview intent; export failure preserves original; compare pixel outputs and inspect histograms/clipped highlights; fallback to normal preview when unsupported.
- **Official references:** AndroidX Media3 Transformer/effect API and built-in GlEffect classes; Google AI Edge MediaPipe Samples Android Image Segmentation confidence-mask/category-mask demos; official MediaPipe Selfie Segmentation GPU graph and mask guidance.
- **Disposition:** solution research recorded; implementation NOT STARTED. Existing filter audit remains the evidence baseline; this addendum provides candidate implementation sources and integration plan without duplicating the audit.


## 2026-12-23 — Video Capture Quality / Encoder Solution Research

- **Scope:** read-only comparison of Normal CameraX, Strict Camera2 and Dual Camera encoder configuration; official Flutter CameraX, Android CameraX QualitySelector and Media3 Transformer APIs. No app code changed.
- **Normal CameraX path:** CameraRecorderService maps 480/720/1080/2160/Max to Flutter ResolutionPreset and passes supported FPS only. It does not pass the CameraController videoBitrate or audioBitrate parameters, and ReaderSettings has no explicit bitrate/audio-quality fields. Flutter camera API supports these parameters without a new package; add bounded settings only after measuring actual target-device output and storage/performance tradeoffs.
- **FPS capability gap:** CameraRecordingCapabilityProbe filters 24/30/60 from Camera2 CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES. This is a sensor AE range, not proof that the requested resolution + FPS + encoder combination can run together. Keep capability claims conservative and verify the actual recording metadata.
- **Strict Camera2 path:** LiveCamera2SegmentEngine uses fixed 30 FPS and chooses AVC bitrate from output pixels (8 Mbps below 1080p, 12 Mbps at/above 1080p, 24 Mbps at/above 4K); it sets a 1-second I-frame interval. This is a fixed policy, not a user-adjustable or per-device encoder-capability-aware profile.
- **Dual Camera path:** ConcurrentDualCameraRecordingEngine caps its composed output to a 720p-class long side (1280 landscape / 720 portrait), fixed 30 FPS, AVC at 6 Mbps VBR, AAC-LC mono at 48 kHz / 128 kbps. This intentionally limits encoder/memory load; it is not a 4K dual-camera output and should be labelled/treated accordingly.
- **Official low-integration options:** Flutter CameraController already accepts videoBitrate/audioBitrate; pass them during initialization rather than writing a second recording stack. Android CameraX QualitySelector supports ordered quality fallback and querying actual supported resolutions. For post-export Media3 Transformer, VideoEncoderSettings supports explicit bitrate and VBR/CBR where justified. Do not assume a requested profile is delivered exactly.
- **Recommended smart design:** one shared quality profile resolver maps requested resolution/FPS/bitrate/audio settings to per-mode capabilities. Normal CameraX uses plugin constructor settings; Strict Camera2 and Dual Camera translate the same profile into their native MediaFormat settings but may expose lower supported caps. Display the actual captured profile after recording where useful; do not advertise 4K/60 when the active mode cannot deliver it.
- **Verification gap:** current tests validate settings serialization and some capability mapping, but no device test validates actual output dimensions, average FPS, bitrate, codec, audio sample rate/channels, sync, or quality at each mode. Add MediaMetadataRetriever/MediaExtractor-based metadata tests for deterministic fixtures and real-device capture matrix for hardware output.
- **Acceptance:** test Normal/Strict/Dual separately; 480/720/1080/4K requests; 24/30/60 only where supported; front/rear; pause/resume; audio on/off where allowed; portrait/landscape; thermal/memory behavior; verify source and post-processed exports preserve duration, A/V sync, dimensions and playable output. Treat CameraX fallback and encoder-specific limits as expected behavior, not silent success at the requested setting.
- **Official references:** Flutter camera CameraController API (videoBitrate/audioBitrate); Android CameraX QualitySelector and VideoCapture architecture; AndroidX Media3 Transformer VideoEncoderSettings.
- **Disposition:** research recorded; no implementation started. AI High Quality / AI Compressed Video export remains deferred to the final phase as requested.


## 2026-12-23 — Processing Recovery / Safe Finalization Solution Research

- **Scope:** read-only audit of recording library inventory, filter-export recovery, CameraX segment merge, Strict Live A/V mux and matched-clip cleanup. No source/tests changed.
- **Existing safeguards:** processing inventory is read-only; it ignores symlinks, scans each item up to 10,000 entities, reports partial/temp files and never claims automatic Strict Live resume. Ordinary library deletion rejects symlinks, traversal and files outside the recordings root. Interrupted filter swap restores the original backup when the destination is absent/empty.
- **Confirmed recovery limitation (by design):** Strict Live accepted-word timing/alignment and session state are held in memory, not persisted. After process restart, retained video/audio source files cannot reconstruct the exact accepted clip windows; automatic matched-clip resume must remain disabled until a durable session manifest exists.
- **Bounded-scan gap:** each processing item has a 10,000-entity cap, but enumeration of top-level entries in recordings/.processing has no global item/time/byte cap. A very large number of top-level artifacts can still make the library refresh slow. Add a global scan budget and report scan truncation explicitly.
- **Final-output verification gap:** CameraX segment merge and Strict Live matched export primarily verify output existence and non-zero length (plus a returned duration for the combined A/V source). They do not independently parse MP4 tracks/duration/dimensions or verify decodable frames before deleting raw inputs. Treat native Transformer completion as useful evidence, but not the only recovery gate.
- **Recommended smart solution:** use Android framework MediaExtractor (or Media3 metadata APIs) to validate MP4 container, expected video/audio tracks, positive duration, dimensions, codec and sample presence; where affordable, decode representative first/last frames before cleanup. Validate audio-only output similarly. Keep source segments/audio until all expected final outputs pass validation; only then perform cleanup. Failed validation preserves raw inputs and surfaces a recoverable status.
- **Durable recovery design (future implementation):** write a versioned, app-private session manifest atomically with session ID, mode, original source paths, segment paths/order, media timestamps/offsets, accepted line/window metadata, expected outputs, retention preference and per-file size/hash/state. Update state at explicit checkpoints (capturing, source-finalized, muxed, matched-exported, verified, cleanup-complete). On restart, inventory only; offer user-confirmed recovery/export of complete originals. Do not auto-resume a matched clip unless timing/transcript state is complete and consistent.
- **Additional safety:** global scan limits, path canonicalization, no symlink following, bounded file counts/bytes, stale-session reporting, idempotent cleanup, and a user confirmation before destructive removal. Keep processing inventory read-only by default.
- **Acceptance:** simulate process death after each checkpoint; missing/empty/truncated/corrupt MP4; one missing track; wrong duration; disk full; permission/storage errors; duplicate cleanup; symlink/traversal; very large .processing folder; verify source bytes remain until final outputs are validated and that restart never invents missing transcript timing.
- **Disposition:** code-level risks and solution plan recorded; no recovery implementation started. This supplements existing Strict Live lifecycle and Processing Recovery audit tasks; do not create duplicate report files.


## 2026-12-23 — Responsive Camera UI / Test Architecture Solution Research

- **Scope:** read-only source/test/workflow inventory on Integration and current PR #36 task branch. No application code changed.
- **Current responsive foundations:** Camera Reading already uses SafeArea, LayoutBuilder and a compact branch below 620 logical pixels; Quick Settings is scrollable and SafeArea-aware. PR #36 adds viewport coverage for Quick Settings at 240×420, 320×568, 360×800 and 800×480 with text scaling. This does not certify the complete live-camera screen.
- **Confirmed test gaps:** no dedicated TeleprompterCameraScreen widget test and no CameraBackgroundView geometry widget test are present in the Integration test directory. Existing tests exercise smaller widgets/services and settings, not the full idle/starting/recording/paused/saving camera screen. No integration_test directory was found in the checked-in tree.
- **Recommended no-new-package UI solution:** keep Flutter built-ins (LayoutBuilder, SafeArea, MediaQuery.textScaler, constraints, scroll views and existing state). Use one responsive layout policy for control bounds/spacing; avoid fixed screen coordinates and avoid introducing a second responsive-layout package. Test each camera state at compact portrait, normal portrait, landscape, large text and system insets. Golden tests may compare layout geometry, but must not be treated as hardware-camera evidence.
- **Recommended test layers:** (1) unit tests for settings/capability/geometry transforms; (2) widget tests for CameraBackgroundView, toolbar, D-pad, loader, zoom overlay and all recording states; (3) Flutter integration_test for end-to-end app flows on a device/emulator; (4) physical handset acceptance for real CameraX texture, permissions, camera rotation, lens switching, torch, FPS, filters, thermal load and saved media. Use Patrol only if a test must operate native permission dialogs or other native system UI.
- **Bootstrap source-of-truth:** tool/bootstrap_android.sh deletes and regenerates the Android host project with flutter create, then adds Media3 dependencies and copies Kotlin sources from tool/android into the generated app. Therefore, native dependency additions must be encoded in bootstrap_android.sh and native source must live under tool/android; editing generated android/ files alone is temporary and will be erased on the next bootstrap. CameraEffectFactory.kt and other native engines follow this source-to-generated-host pattern.
- **CI / PR checkpoint:** PR #35 remains OPEN / NOT MERGED at head 501605a0ad02de3dc63075d6f05d67d767fc46b5; its earlier exact-head Android CI run 51195361358 succeeded, but handset acceptance is not proven. PR #36 remains OPEN / NOT MERGED, stacked on PR #35, at head f36bcaaf6d7daaad3fba5694b64a694fb28f7082. The current PR #36 combined commit-status response is empty and its stacked base does not trigger the Android workflow; no exact-head CI success is claimed. Retarget to Integration after PR #35 is integrated, then run exact-head CI.
- **Acceptance:** no overflow/clipping/overlap; minimum touch targets and readable labels; all controls remain reachable; state-specific visibility is correct; orientation and safe-area transitions do not lose state; no unintended filter/focus/scroll gestures; full camera screen works on target handset and one additional Android display profile.
- **Disposition:** research recorded; no implementation or test execution performed in this addendum. Do not mark device/CI gates PASS from source inspection alone.


## 2026-12-23 — Zoom / Optical Lens Switching Solution Research

- **Scope:** supplements existing Zoom/Image Quality audit with official CameraX 1.4+ and Camera2 multi-camera APIs. No source code or dependency changes.
- **Current code:** CameraX reads min/max zoom for the active CameraController lens and clamps setZoomLevel to that range. Strict Camera2 reads SCALER_AVAILABLE_MAX_DIGITAL_ZOOM and applies SCALER_CROP_REGION. No explicit physical telephoto camera selector or active-lens reporting path was found in the app's Flutter service.
- **Official CameraX route:** CameraX 1.4.0+ CameraSelector.Builder.setPhysicalCameraId can target a specific physical camera within a logical multi-camera, subject to device support. CameraX ZoomState exposes activeIntrinsicZoomRatio; on logical multi-camera devices this can indicate which physical lens is currently contributing frames. A requested zoom ratio does not guarantee a specific lens transition, so query and report actual active-lens metadata.
- **Strict Camera2 route:** Android API 30+ CONTROL_ZOOM_RATIO supports a combined optical/digital zoom ratio and can let a logical multi-camera transition between lenses; retain SCALER_CROP_REGION as the compatibility fallback. Physical lens selection requires querying getPhysicalCameraIds() and focal lengths and using supported logical multi-camera configuration. Do not infer telephoto from the zoom number alone.
- **Integration recommendation:** first inspect the resolved camera_android_camerax and CameraX versions (repository has no committed pubspec.lock). If CameraX 1.4+ is already present, extend the existing Flutter CameraX backend/platform interface to expose supported physical camera IDs, focal lengths and activeIntrinsicZoomRatio; apply a physical selector only when the device advertises logical multi-camera support. Avoid opening a second CameraX session. Strict Camera2 should use CONTROL_ZOOM_RATIO on API 30+ only after capability checks, with existing crop-region fallback.
- **Quality boundary:** hardware range clamping is not quality-aware and high digital zoom can lose detail. No official drop-in super-resolution pipeline was identified in the current project. Do not promise enhanced optical detail from software zoom; first measure saved-image dimensions, detail/noise and lens transitions at 1×/2×/3×/5×/10× on the target phone. Any later multi-frame enhancement needs a separate model/compute/thermal/quality feasibility audit.
- **Acceptance:** log requested zoom, applied ratio, active intrinsic lens ratio/physical ID where available, actual photo/video dimensions and frame rate; test transitions in daylight/low light and during recording; ensure focus/exposure and preview geometry remain aligned; verify fallback on devices without logical multi-camera support.
- **Official references:** AndroidX CameraX CameraSelector.Builder.setPhysicalCameraId and ZoomState.activeIntrinsicZoomRatio; Android Camera2 multi-camera documentation and CONTROL_ZOOM_RATIO.
- **Disposition:** solution path researched; implementation NOT STARTED. Existing zoom dial remains a control/UI feature, not proof of optical lens switching or high-zoom image quality.


## 2026-12-23 — Native Camera / Audio Lifecycle Failure-Path Research

- **Scope:** read-only review of LiveCamera2SegmentEngine, ConcurrentDualCameraRecordingEngine, LiveMatchedAudioEngine and bootstrap-generated MainActivity ownership. No code/tests changed.
- **Existing safeguards:** Camera2 stop signals encoder EOS, joins drain thread with timeout and preserves complete segments on startup/runtime failure. Dual Camera serializes work through its worker Handler, has pause/resume/finalize paths and closes both camera sessions, EGL compositor, audio/video encoders and muxer. Live audio uses bounded capture/pipe joins, recognizer cancellation and preserves non-empty partial audio on failure.
- **Confirmed test gap:** checked-in native JVM tests cover StrictLiveSpeechErrorPolicy only. No native unit/instrumentation tests exercise Camera2 session callbacks, MediaCodec drain, MediaMuxer finalization, EGL compositor, dual-camera pause/resume or LiveAudio resource cleanup. Flutter service tests cannot prove these native lifecycle paths.
- **Code-level risk — main-thread shutdown:** bootstrap-generated MainActivity calls LiveCamera2SegmentEngine.close() from Activity.onDestroy(). If recording is active, close() synchronously joins the encoder drain thread for up to ENCODER_STOP_TIMEOUT_MS (20 seconds) before releasing resources. This can block the Activity/main thread during destruction and risks an ANR/slow teardown. Move blocking drain/cleanup to a dedicated cleanup executor/HandlerThread and keep Activity callbacks non-blocking.
- **Code-level risk — drain timeout race:** LiveCamera2SegmentEngine.close() attempts a timed join but does not explicitly handle a still-alive drain thread before closing the current segment and releasing encoder/muxer resources. A timed-out thread may race cleanup. Define one idempotent shutdown state machine: stop input, signal EOS once, await drain completion off-main, then finalize segment and release resources; if timeout, mark output incomplete and preserve recoverable files without concurrent muxer access.
- **Code-level risk — LiveAudio deferred cleanup:** cleanupSessionAfterFailure() releases recorder/encoder/muxer only when captureThread is no longer alive after bounded joins. If it remains alive, resources are retained, but no explicit follow-up cleanup is scheduled after the thread eventually exits. Add a final cleanup continuation or managed executor ownership; never release a recorder while its capture thread is still using it.
- **Dual Camera path:** close() normally posts finalization to its worker (good isolation), but fallback cleanupWithoutFinalize() can be synchronous if the worker is already absent. Verify this path cannot block the main thread with a live encoder/GL thread. Pause/resume errors route through failActive; test duplicate Stop/Pause/Resume and callbacks racing with teardown.
- **Recommended smart solution:** retain the current native engines; introduce explicit lifecycle states (IDLE, STARTING, RECORDING, PAUSED, STOPPING, FINALIZED, FAILED), one serialized owner thread per engine, exactly-once result delivery, idempotent close/release, bounded waits only off-main, and injectable ports around camera/codec/muxer/audio/GL boundaries for deterministic failure tests. Do not replace the engines with a second camera stack.
- **Acceptance:** inject camera open/disconnect/configure failure, first-frame timeout, encoder configure/drain/EOS timeout, muxer start/write/stop failure, audio read/stop failure, GL init/render/release failure, duplicate commands, Activity destroy/background, permission revocation and storage exhaustion. Assert no main-thread blocking, no double callback/release, no leaked thread/resource, no corrupt file presented as complete, and source segments/partial audio remain recoverable.
- **Disposition:** lifecycle risks and test strategy recorded; no implementation started. Physical-device stress and Android instrumentation remain mandatory before declaring native camera/recording lifecycle stable.


## Task SR-2026-12-23-CAMERA-UI-CORRECTIONS-01 — Camera corrections

- **Branch / PR:** `task/SR-2026-12-23-CAMERA-UI-CORRECTIONS-01` → [PR #38](https://github.com/abhi952817-sudo/Script-reading/pull/38), Draft, Integration base; not merged.
- **Included work:** PR #35 still-photo capture/private library/share/delete and PR #36 hardware-clamped semicircular zoom, carried onto one Integration-based validation branch.
- **Preview/focus:** use Flutter CameraPreview’s applicable orientation rules; center-crop with BoxFit.cover rather than stretch; transform tap focus from visible crop to the full preview surface and map the focus indicator back. Portrait/landscape ratio, invalid-ratio fallback, crop mapping and round-trip tests added.
- **Zoom/UI:** outside tap and Android Back close only the zoom overlay. Dial maps horizontal movement deterministically, tracks the latest value for commit and clamps to supported zoom. Word/Line mode supports direct tap on accessible 48dp controls and slow horizontal swipe. Quick Settings section labels wrap on narrow screens.
- **Touch targets:** visible toolbar glyphs remain compact; filter, overflow, saved-library, lens and other top/bottom icon controls now expose 48dp targets. D-pad geometry stays compact.
- **Native lifecycle:** generated MainActivity abort/teardown closes Audio/Camera2/Dual Camera on one serialized background worker; unopened lazy audio engine is not created during Activity teardown. Camera2 encoder drain is joined before segment/codec/muxer release, preventing concurrent worker/resource access.
- **Regression coverage:** portrait/landscape preview ratio, invalid-ratio fallback, center-crop and focus mapping; zoom range/commit/outside tap/Back; Word/Line direct tap + swipe, 48dp selector and toolbar targets; Quick Settings compact/large-text viewports; existing photo persistence/library and recording behavior tests.
- **Validation:** intermediate head `adfdb7aa` run [#51227017725](https://github.com/abhi952817-sudo/Script-reading/actions/runs/51227017725) passed Flutter Analyze, full Flutter unit/widget tests and native Android JVM tests. ARM64 APK build was still running at last check; merged-manifest audit and artifact upload were not complete. Latest head `1d139721` run [#51228404475](https://github.com/abhi952817-sudo/Script-reading/actions/runs/51228404475) is pending. Intermediate results do not certify the latest head.
- **Physical QA:** NOT RUN. POCO M6 4GB still needs preview aspect/rotation, focus alignment, photo capture, zoom/Back, Word/Line tap/swipe, lens switch and recording-coexistence checks.
- **Boundary:** no AI model/runtime/dependency added; no main or Integration merge. No merge requested. Phase 1 defect closure remains first.
