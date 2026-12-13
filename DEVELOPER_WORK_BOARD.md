# Developer Work Board — Script Reading

Last updated: 2026-12-13
Current task branch for PR #28: `task/SR-2026-12-12-ADS-PLACEMENT-FREQUENCY-01` -> `integration/unified-final-apk-2026-12-12`
Latest known Integration HEAD before this board update: `aea7a2f37ef39cd9d683da1fd188461d88c1f0e3`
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

## 2026-12-13 — Stage 1 Startup / Privacy / Splash hardening checkpoint

- **Task:** `SR-2026-12-13-STAGE-01-STARTUP-HOME`; status **IN PROGRESS**. Work is limited to completing the startup-to-Home entry UI before starting Script Book or any later screen.
- **User sequence:** finish and verify one screen/UI completely, record its source/test/CI/device status, then move to the next UI. Do not send an APK while the startup crash remains unverified.
- **Prior crash evidence recovered:** Draft PR #21 (`task/SR-2026-12-11-ANDROID-STARTUP-DIAG-01`) documents the earlier release APK failure before Flutter `main()`: WorkManager `2.7.0` with Room `2.2.5` failed while initializing `WorkDatabase`; PR #21 adds WorkManager `2.12.0` and an APK dependency check. PR #21 remains unmerged, and its override was absent from this PR #28 branch, so the fix is being ported here rather than assuming it was already integrated.
- **Startup behavior fix:** `AppStartupGate` now starts the consent-gated UMP/Ads initializer asynchronously and releases the app into Splash immediately after the notice is handled. The app no longer waits for the UMP callback / 12-second timeout before showing Splash. `AppAdsService` still owns the UMP gate and initializes Mobile Ads only after UMP allows ad requests. A failed ads initializer does not block Splash/Home.
- **Tests added:** `voice_reader_camera/test/app_startup_gate_test.dart` covers first-launch notice acknowledgement, already-acknowledged launch, pending consent not blocking Splash, and service-initialization failure not blocking Splash. These tests are committed but **not yet CI-verified**.
- **Android crash fix ported:** `voice_reader_camera/tool/bootstrap_android.sh` now idempotently pins `androidx.work:work-runtime:2.12.0`. `.github/workflows/dart.yml` verifies the release APK metadata reports WorkManager 2.12.0 and that `WorkDatabase_Impl` is packaged in DEX, then prints dependency insight.
- **Changed files:** `voice_reader_camera/lib/ui/screens/app_startup_gate.dart`; new `voice_reader_camera/test/app_startup_gate_test.dart`; `voice_reader_camera/tool/bootstrap_android.sh`; `.github/workflows/dart.yml`.
- **Commits:** startup non-blocking consent `01031e130b0f10ae81b4cd78c2f7bb446e4b9e4e`; startup tests `97341d444ccf5861a431f2894e570ff465ea1378`; analyzer cleanup `ddbea2c97f89455fea3c5c841c6641e8579b7937`; WorkManager override `1a9c5c0109dd9268b2125941dcff11dafb469344`; bootstrap newline correction `448a36962b67424e3ad7dead13256c332183647f`; CI APK verification `aa0152be3a8912afecaa9ad8e9b995cc776063b3`; CI verification syntax correction `a03b1b5e436731e7fb36bbe43f042cdd902d3bb8`.
- **Home reference check:** the supplied V3 PDF page 1 confirms the four cards, gold Settings gear, Sponsored Ad placeholder, and three bottom tabs. Current Home widget tests cover these elements and banner placement. The earlier Reading Workspace route was removed in the subsequent Home navigation follow-up below; current Simple Reading and Script Book Play entry points open SimpleReadingScreen directly.
- **CI:** exact latest-head run has not yet been observed to completion. Flutter format/analyze, new startup widget tests, existing widget tests, native JVM tests, ARM64 APK, WorkManager metadata, merged-manifest audit and artifact upload remain **PENDING / NOT VERIFIED** until the workflow finishes.
- **Physical device:** POCO M6 5G / Android 15 / HyperOS startup acceptance remains **NOT TESTED**. A successful CI build is not device acceptance.
- **Merge / release boundary:** PR #28 remains Draft/open/unmerged. No merge to Integration or main; no APK handoff.
- **Next:** inspect exact-head CI and fix every startup/Home test or build failure. Then verify startup, Privacy Notice, UMP consent, 3.4-second Splash-to-Home transition, Home card taps, Settings entry and bottom tabs. Only after this first UI is fully validated should the audit advance to Script Book.

### Stage 1 Home navigation follow-up — 2026-12-13

- **Finding fixed:** Home's Simple Reading card previously opened an intermediate `Reading workspace` with a `Simple Reading` and `Create Video` choice. This duplicated the separate Camera Reading Home card and added an unrequested tap between the Home card and its named destination.
- **Change:** Home's Simple Reading card now opens `SimpleReadingScreen` directly. Script Book's Play action also opens the loaded script directly in `SimpleReadingScreen`; the existing shared `ReaderSessionController` remains the source of script/session state. The old `ReadingModesScreen` source is left in place but is no longer used by these Home/Script Book entry points.
- **Test added:** `home_screen_test.dart` now asserts that tapping the Simple Reading card opens the Simple Reading screen and does not show Reading Workspace.
- **Changed files:** `voice_reader_camera/lib/ui/screens/home_screen.dart`, `voice_reader_camera/test/home_screen_test.dart`.
- **Commits:** direct route `4fcdfbc963f2587373e258ce79144414be8d99d7`; route widget test `e847cb2c237c8b9d9ec8928b1798dfe3ab552a23`.
- **Validation:** CI runs for earlier intermediate heads were cancelled by newer pushes; the exact current head must complete before this route change is called test-passed. No device test yet.
- **Scope:** this is a navigation correction only; the PDF page-one visual layout is unchanged. Do not begin Script Book implementation until Stage 1 startup and Home validation is complete.

### Stage 1 Home PDF copy correction — 2026-12-13

- **PDF comparison finding:** page 1 shows the title `AK Teleprompt Recorder`, the Final Library subtitle `Saved Videos`, and the Sponsored Ad placeholder `[Ad text goes here]`. The current Flutter Home had an all-caps title, `Photos, Videos & Audio`, and placeholder text without square brackets.
- **Change:** updated those three Home text values to match the supplied page-one reference. No card colors, dimensions, navigation bar or ad placement were changed in this copy-only correction.
- **Test update:** Home widget test now asserts the exact title, `Saved Videos`, and `[Ad text goes here]`.
- **Changed files:** `voice_reader_camera/lib/ui/screens/home_screen.dart`, `voice_reader_camera/test/home_screen_test.dart`.
- **Commits:** Home copy `ca9db99a5dc9d4118cbb830f0dab0ed915625137`; exact-copy tests `81b4c0538cdc7c6ac7a6715c138020ca847ccad1`.
- **Validation:** exact-head CI and POCO M6 screenshot/interaction check remain pending. Do not call the Home UI complete until both automated checks and device review are available.

### Home / Script Book data-integrity correction — 2026-12-13

- **Confirmed defect from the prior six-stage audit:** `ScriptLibraryService._writeAtomically()` deleted the existing destination before renaming the flushed temporary file. If the rename failed, the previous script body or `library.json` index could be lost.
- **Fix committed:** removed the pre-delete. The fully flushed temporary file is now renamed directly over the destination so the filesystem replacement operation preserves the prior file if replacement fails.
- **Changed file:** `voice_reader_camera/lib/services/script_library_service.dart`.
- **Commit:** `28efd42fdd1bb2e4754d6daeb3ad0932f21561ee`.
- **Existing coverage:** `script_library_service_test.dart` already exercises updating an existing script body and reopening the library. These tests still need to pass on the exact new head; no pass is claimed yet.
- **CI:** new push run #1337 (`49038489811`) is pending. Earlier run #1335 remained in progress on the previous head; it is not validation for this commit.
- **Scope:** this is a data-safety fix affecting the Script Book portion of the Home UI. Stage 1 remains open until exact-head CI, all Home/Script Book widget tests, and physical device checks succeed.

### Sequential fix-and-regression protocol — 2026-12-13

- User confirmed the execution rule: complete one issue at a time; after each fix, rerun the relevant tests and regression checks for previously completed work before advancing.
- Required loop: re-confirm finding on active branch -> minimal fix -> targeted regression test -> exact-head CI (analyze, Flutter tests, native JVM tests, ARM64 APK and APK audits) -> review previous completed scopes -> update this tracker. No issue is complete on source inspection alone.
- Stage order remains Startup/Privacy/Splash/Home, then Script Book, Reading, Camera, Final Library, Settings/device compatibility. Do not start the next screen group until the current group passes its gates.
- PR #28 remains Draft/open/unmerged. No APK distribution before exact-head CI and POCO M6 acceptance.
- Latest known active branch head at checkpoint: `74ec3589e1c2cac27517acd47fa43cefe1bb9639`.
- Latest exact-head push run: `49038715636`; PR run: `49038719525`. Both were still reported pending with no jobs exposed by GitHub at the last check. Treat as queued/unverified, not passed.
- Additional source fixes on this branch: `591657a` adds script-file recovery when `library.json` JSON is corrupt; `5e3c300` adds a corruption-recovery test; `358633a` repairs the recovery helper after source verification; `74ec358` adds a Home Settings gear navigation test.
- Prior atomic replacement fix: `28efd42` removes delete-before-rename from `_writeAtomically()`.
- Important validation caveat: the script recovery test and the latest Home Settings test have not yet completed in an exact-head successful CI run. Do not report them as passing.
- Next immediate action: obtain a runnable exact-head CI result; if it fails, inspect logs and fix the first failing test/build issue. Then complete missing Home card route tests and rerun Home/Script Book regression before advancing.


### Android network permission audit — 2026-12-13

- **Confirmed defect:** the checked-in release `AndroidManifest.xml` and Android bootstrap generator did not declare `INTERNET` or `ACCESS_NETWORK_STATE`. The app uses Google UMP / Mobile Ads and optional network speech recognition, so relying on transitive manifests for these core permissions was unsafe.
- **Fix:** added both normal permissions to the checked-in manifest; made `bootstrap_android.sh` add INTERNET, ACCESS_NETWORK_STATE, CAMERA and RECORD_AUDIO independently and idempotently; added a release merged-manifest CI assertion for both network permissions.
- **Commits:** `128d5b1` manifest; `ebe8eb6` bootstrap; `d501e90` CI audit.
- **Validation:** source-level correction committed. Exact-head CI has been triggered but is pending; no APK or device validation is claimed.
- **Scope:** this is an additional Stage 1 startup/ads prerequisite found during the full PR #28 audit. PR remains Draft/open/unmerged.

- **Follow-up defect found and fixed:** the first bootstrap permission patch used a Python string containing a literal escaped `\\n` rather than a newline. That would have written invalid text into the generated Android manifest. Corrected to a real newline in commit `4d993e6`. The Android bootstrap workflow must execute on exact-head CI to verify generated XML.

- **Audio Only lifecycle completion guard:** A late native speech callback could previously arrive after the app was backgrounded or the Audio Only route was exited, then trigger the completion interstitial. The callback now requires the route to remain mounted, app active, and voice session still listening; the ad is rechecked after native stop completes. Commit: `54efd72`. Exact-head Flutter tests/analyze still pending; this is a source-level fix, not a verified test pass.


### 2026-12-13 continuation audit — Simple Reading short-content completion
- Confirmed edge case: when a script fits entirely inside the scroll viewport (`maxScrollExtent == 0`), the first Auto Play timer tick could treat it as natural completion and request an interstitial without meaningful reading progress.
- Fixed in `voice_reader_camera/lib/ui/screens/simple_reading_screen.dart` (commit `44981a2511ff4f1f67041333ec9064681d07e5c2`): zero-scroll-extent sessions now stop Auto Play without calling the completion/ad path. Scrollable scripts retain the natural-end behavior.
- Source-level camera audit: background/inactive lifecycle is serialized; active recording is stopped/finalized before camera disposal. `PopScope` blocks route exit while a recording is active/finalizing. No camera-screen call to `showInterstitialAfterCompletedWork()` was found in the inspected camera screen.
- Final Library audit: video/audio playback pauses when app leaves foreground; player listeners and lifecycle observers are removed on dispose. Deletion routes through `RecordingLibraryService.deleteRecording`, which rejects non-regular files and paths outside the recordings root.
- Validation boundary: this is source inspection only. Exact-head Flutter analyze/tests, ARM64 APK, and POCO M6 physical acceptance remain unverified until CI/device results are available.


### 2026-12-13 continuation audit — native camera finalization race
- Confirmed race in `_stopAndFinalizeRecording`: it returned immediately when `ReaderSessionController.isRecording` was already false, before checking native CameraX/Camera2 state or the pending dual-camera output. The controller flag can lag native stop/error events, so this could skip recovery/finalization of a still-active native source.
- Removed that premature UI-state-only return in `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` (commit `037cf88faf458c936cc986e17ef7cb1d558b4ef7`). Finalization now proceeds to inspect the actual native/segment/output state.
- Home source audit confirms all four cards route to their intended screens: Simple Reading, Camera, Audio Only, and Final Library. Script Book UI already includes paste/type/import, edit, delete and saved-script open flows; existing widget tests cover create/edit/delete and text-only import guidance.
- Camera lifecycle/source review also confirms background handling queues stop/finalize before camera disposal, and route PopScope blocks leaving while recording/finalization is active. These are source-level observations, not device-test results.
- Validation remains pending: Flutter analyze/tests, native JVM tests, ARM64 APK and POCO M6 acceptance. Do not mark the camera race fix passed until exact-head CI and device validation complete.


### 2026-12-13 continuation audit — Script Book orphan-file recovery
- Confirmed failure window: `saveScript` atomically commits the script body first, then updates `library.json`. If the metadata write fails or the process exits between those operations, the body file survives but a still-valid index can omit it indefinitely.
- Fixed the active app package file `voice_reader_camera/lib/services/script_library_service.dart` (commit `2e69247d02dc523c3b370755d30fdb3823d10dde`): `listScripts()` now scans for valid unindexed `script_<timestamp>_<sequence>.txt` files, rebuilds metadata from their contents/stat, and persists the repaired index. Unreadable body files are left untouched and are not shown.
- Added a regression test for a valid empty index with an orphaned script body (test commit `2176a8a187409d89ba72ec7785fe751f4e2b7bf4`); corrected its fixture interpolation in `00cf7fd1b10903d37c3f5cd5720d9cf34ef318a1`.
- Validation: source edits and test authored; execution not yet verified. CI must run against the latest exact branch head. Do not mark Script Book data safety passed until Flutter tests/analyze and the device acceptance checks succeed.

- Follow-up hardening: recovery now also runs when `library.json` is entirely missing (not only corrupt/valid-but-incomplete); backup copy is skipped safely when no index exists. Added a missing-index regression test. Commits `0ba0e64942a37343c157fda2746ddb3dc073cb6e` and `5a4c4835acb32c343d9662ab659039435bafc697`.


### 2026-12-13 continuation — defect-ledger revalidation
- Central all-branches baseline/acceptance map: `REPOSITORY_AUDIT.md`. Detailed implementation-gap ledger: `DEVELOPER_IMPLEMENTATION_AUDIT.md`. Earlier `AUDIT_REPORT.md` is historical. Revalidate every old finding against current source before reapplying.
- Current PR #28 source fixes: Script Loader file import now rejects missing/empty files, rechecks recording/Voice Matching locks after asynchronous read, handles picker errors and synchronizes the editor only on success; Camera and Voice Reading ignore speech callbacks when disposed, backgrounded or no longer listening; recording persistence removes an unverified final file after post-rename size-check failure; Final Library avoids refreshing state after route disposal.
- Focused regression tests added for script import outcomes/lock recheck, speech callback lifecycle gating, post-rename media verification failure, and delayed Final Library deletion after disposal.
- Exact-head CI for the latest source/documentation head is pending; no test pass, Android APK, or merged-manifest/WorkManager audit is claimed.
- Stage sequence remains Startup/Privacy/Splash/Home -> Script Book -> Reading -> Camera -> Final Library -> Settings/device compatibility. The defect ledger can be read across stages, but stage completion gates remain sequential.
- PR #28 remains Draft/open/unmerged. No APK distribution until exact-head CI and POCO M6 physical acceptance pass.


### 2026-12-13 — CI regression follow-up
- Previous CI log showed the old short-script test asserting the wrong button label after start and the Home navigation test counting duplicate `Simple Reading` labels from the card and destination AppBar. Both tests have been corrected; Home now asserts `SimpleReadingScreen` route identity.
- Added explicit standard-scroll-mode short-script regression coverage through an initial highlight-style injection, so the zero-scroll-extent guard is tested independently of timed-focus mode.
- Exact-head PR CI run `49046519939` for `f1a94d450ce365dff3ab00d3cf0e7dca60a46c60` is pending. The earlier Script Book/Final Library widget-test timeouts remain unverified until this run completes.

### 2026-12-13 — Stage 1 Home route coverage extension
- Added two focused widget tests in `voice_reader_camera/test/home_screen_test.dart`:
  - Audio Only Home card opens `VoiceReadingScreen` directly and returns to Home.
  - Final Library Home card opens `SavedRecordingsScreen` directly and returns to Home.
- Existing Home coverage already checks Simple Reading direct navigation, PDF page-one labels, four card presence, banner placement and Info navigation. Existing splash test checks the splash logo is absent after Home appears.
- This extends automated route coverage; tests have only been authored, not executed yet. Camera card route remains outside this new test batch because its screen immediately initializes camera/platform capability services and needs a deterministic camera/platform test seam before a reliable widget test can be added.
- Stage 1 remains **IN PROGRESS** until exact-head CI passes and POCO M6 startup/Home acceptance is completed. PR #28 remains Draft/open/unmerged; no APK release or merge.

### 2026-12-13 — Stage 1 Camera Home route test seam
- Home's Camera card now accepts an optional `cameraScreenBuilder` test seam. Production behavior is unchanged: without an injected builder it still opens `TeleprompterCameraScreen`.
- Added a widget test that injects a lightweight camera destination, taps the Camera card, verifies the pushed route and returns to Home. This tests Home navigation without invoking Android camera/permission platform channels.
- This does **not** validate camera initialization, permissions, preview or recording; those remain Camera-stage tests.
- Test authored only; exact-head CI execution pending. Stage 1 remains IN PROGRESS until all current-head CI checks pass and POCO M6 startup/Home acceptance is performed.

### 2026-12-13 — Cross-check follow-up and corrections
- Re-reviewed the already changed startup/ads, Home navigation, Script Book persistence, camera recording storage and Final Library paths against the active branch rather than the historical audit.
- Fixed the launch-count snapshot race in the ad policy and added tests; removed an unused duplicate Script Book service in a non-package directory; validated recording output prefixes against path traversal; aligned the generated Android app label with the checked-in manifest and added an APK-label CI assertion.
- Updated the Privacy Notice heading to the approved app name.
- Latest source/test changes are on the task branch; CI for the exact latest head is pending. The earlier intermediate Analyze run failed only on an unused field that was removed in a follow-up commit. Do not count this as a pass.
- Stage 1 remains IN PROGRESS. Keep PR #28 Draft/open/unmerged and do not distribute an APK before exact-head CI and POCO M6 acceptance.

### 2026-12-13 — Audio Only picker regression
- Recheck found Voice Reading's Open text action did not catch FilePicker platform exceptions, unlike Home Script Book and Camera Script Loader.
- Added a safe failure path and injected picker seam; added a widget test for picker failure. This tests the error path only; real Android file selection remains device verification.
- Exact-head CI pending; Stage 1 remains IN PROGRESS.

### 2026-12-13 — CI source-integrity correction
- Replaced the mutating dart fix --apply step with dart fix --dry-run and removed the lint-patch artifact step. This prevents CI from analyzing/testing an uncommitted auto-fixed working tree.
- Exact committed-source CI is now the required evidence. Latest run pending; no pass claimed.

### 2026-12-13 — Speech lifecycle start/stop race
- Rechecked microphone lifecycle in Simple Reading, Audio Only and Camera Reading. Fixed the race where a native start request could finish after backgrounding had already queued a stop.
- All three screens now validate foreground/listening ownership after native start completes and stop stale starts. Permission and restart waits also re-check foreground state.
- Existing callback ownership tests cover inactive-app rejection; exact-head CI and physical interruption tests remain pending.

### 2026-12-13 — CI latest-head scheduling
- Updated workflow concurrency to cancel stale same-branch runs when a newer commit arrives. This prevents an older stalled Flutter test run from blocking the latest code verification.
- The latest exact-head workflow is pending; no pass is claimed.

### 2026-12-13 — Voice recording permission lifecycle
- Added foreground checks before and after Simple Reading's microphone permission request so a delayed Android permission result cannot start a recording after the app backgrounds.
- Source change only; exact-head CI and physical lifecycle verification pending.

### 2026-12-13 — Analyze warning corrected
- Exact-source CI on a697ff5 found one fatal warning: unused AppAdsService import in TeleprompterCameraScreen. Removed it in 492f422. Other reported findings were informational lints and are non-fatal in the workflow.
- Re-run exact latest head before claiming Analyze success.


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
