# Developer Work Board — Script Reading

Last updated: 2026-12-07
Active development branch: `integration/merge-readiness-fixes`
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

---

# AUTHORITATIVE CONTINUATION HANDOFF — 2026-12-14
> This section supersedes older active-branch, PR-head, UI-stage and ad-placement statements above wherever they conflict. It is written so development can continue without relying on ChatGPT memory. Preserve all earlier history; do not erase historical records.

## 1. Repository identity and scope
- Repository: `abhi952817-sudo/Script-reading`.
- Product: Android app, **AK Teleprompt Recorder** (repository/project has historically also been called Script Reading / Voice Reader Camera).
- This is NOT the separate `AK TEST SERIES` repository. Never mix the two projects, code, tasks or requirements.
- Current work is Android only. No iOS implementation is in scope.
- App source root: `voice_reader_camera/`.
- Main project references: `PROJECT_MASTER.md`, `DEVELOPER_WORK_BOARD.md`, `UI_UX_BLUEPRINT.md`, `REPOSITORY_AUDIT.md`, `DEVELOPER_IMPLEMENTATION_AUDIT.md`, `AUDIT_REPORT.md`, `ICON_AUDIT.md`, and `voice_reader_camera/README.md`. Read these before broad changes; older entries can be stale and this handoff is the latest summary.
- Design authority: user-supplied 11-page PDF, `AK Teleprompter V3 Glass Concept - Reference UI (1).pdf`. Compare actual page images, not only extracted text or old mockups. User says the PDF reflects the newer design; the old app screen/logo must not override it.

## 2. User's permanent development rules
1. Work on the named task branch and use PRs. Do not commit directly to `main`; do not merge any PR or branch without the user's explicit approval.
2. One screen at a time. Fully inspect source, compare against the PDF, correct, test, review and report the current screen before moving to the next screen.
3. The current UI sequence is six stages. **Stage 1 only (Startup / Privacy / Splash / Home) is active. Do not start Script Book / Stage 2 until Stage 1 is fully complete and verified.**
4. Preserve existing working code and services. Modify or remove the mismatching implementation in the existing files; do not create duplicate screens, renderers, controllers, widgets or parallel architecture.
5. Do not blindly merge a feature branch. Compare exact files and behavior, keep the strongest compatible implementation, record dispositions for unique work, and remove no historical branch without user approval.
6. Keep PRs Draft while work/audit/testing is incomplete. No final APK until startup/root crash and all release gates are fixed and verified. A diagnostic test build is not a final APK and must be explicitly distinguished.
7. Never claim source inspection is a test, CI pass is physical-device verification, or a planned action has been completed. Report separately: source review, Flutter format/analyze, unit/widget tests, native tests, CI/build/APK, manifest audit, and physical device.
8. Do not invent features or show fake controls. Hide unsupported features or clearly disable them with an accurate explanation.
9. Before every GitHub write, fetch the current branch head and current file SHA; write sequentially to the same path. Preserve unrelated changes. Record changed files, commits, tests, CI IDs/results, artifact, device status and next action in BOTH tracking files after every phase.
10. User prefers concise Hindi explanations; explain technical English terms in Hindi where useful. Use copy-ready, exact file/branch/commit references.

## 3. Current branch and PR state (verified 2026-12-14)
- Current task branch: `task/SR-2026-12-13-FH-01-active-line-anchor`.
- Current branch HEAD: `f9779b7a3e0c35b7c764a26185fbe34f1d7a7509`.
- PR #29: [FH-01](https://github.com/abhi952817-sudo/Script-reading/pull/29), Draft / Open / Unmerged.
- PR #29 base: `integration/unified-final-apk-2026-12-12`; latest head above; metadata reports 74 commits, 23 changed files, 888 additions and 666 deletions. It is an accumulated task branch; review the diff, not only the latest commits.
- Latest PR #29 workflow lookup for both `push` and `pull_request` events at HEAD `f9779b7...` returned no workflow runs. Flutter tests/analyzer and device tests are therefore NOT VERIFIED for this head.
- No merge to Integration or `main` is authorized. PR #29 body includes shared Style 1/2 active-line anchoring, shared `ReaderSettings.highlightStyle`, local persistence, framed Simple/Audio reading viewports and tests; cross-PR blockers are documented below.
- PR #22: [Camera-first UI](https://github.com/abhi952817-sudo/Script-reading/pull/22), Draft / Open / Unmerged; current PR metadata head `729db15edd4c3b79b501ed48938641179a8bb8bd`, base `integration/merge-readiness-fixes`. A prior exact-head run #1004 / `48721194579` passed at older head `a0eb741b145b85c83852663062a9c07197c43260`; do NOT apply that pass to newer head `729db15...` without rerunning checks.
- PR #19 (Simple Reading UI) is Draft/unmerged and introduces a duplicate `simple_reading_script_view.dart` renderer. Do not merge it or leave duplicate rendering architecture; audit imports/callsites and port only unique required behavior into the shared existing renderer.
- PR #22 uses an older `cameraWordHighlightStyle` path in some code; reconcile it with shared `ReaderSettings.highlightStyle` before any merge.
- Keep `main` untouched. Older board references to `integration/merge-readiness-fixes` as the active branch are historical and superseded by the current PR #29 base/branch above.

## 4. Product, device and privacy constraints
- Android baseline: Poco M6 5G / Android 15 / HyperOS 2 / 4GB RAM. Prioritize smoothness and low memory use; do not add always-on heavy processing, unnecessary dependencies or cloud services.
- User previously reported app startup failure on Poco M6: launch icon is tapped, a report/error indicator appears briefly, then app closes/returns. A crash report was discussed earlier. Root cause is NOT yet established as fixed. Do not send a final APK until the startup crash is diagnosed and fixed; request the crash report again only if it is not available in project files/context.
- Guest-first: no mandatory login or payment. Local profile, scripts, preferences and recordings. No unauthorized cloud upload. Login is reserved for future optional advanced smart features.
- Offline/local-first. No cloud sync or AI fallback. Do not claim local-only behavior for any SDK/provider path without checking the actual implementation and network behavior.
- No cloud AI / external AI API is approved for the Android first-version camera plan. Heavy custom gesture training, object tracking and ML Kit/MediaPipe tracking are deferred; do not add them to the Android 4GB baseline. Hardware/camera capability must be checked before exposing advanced options.
- Bluetooth remote remains a lightweight candidate/approved direction, but check actual code before claiming it is implemented.
- No unsupported HDR, photo capture, countdown, background blur, audio-level meter, or new grading engine should be shown as working unless implemented and tested.
- Preserve user media; do not delete or rewrite scripts/recordings during recovery/audit without explicit user action.

## 5. Exact Home / Splash design requirement — current highest priority
### Home Screen (PDF page 1)
- The updated PDF Home Screen has **NO brand logo**. Do not display any app logo, icon, thumbnail or reserved logo slot in the Home header.
- Show the centered text title **AK Teleprompt Recorder** by itself.
- Preserve the PDF layout: centered large gold Settings gear and Settings label; 2×2 feature cards in this order: Simple Reading (purple; Script + Voice Match), Camera Reading (red; Script on Camera), Audio Only (violet; Voice + Scrolling), Final Library (teal; Saved Videos); Sponsored Ad panel immediately beneath the four cards; bottom pill navigation Home / Script Book / Info.
- Keep working routes and existing card artwork. Do not add non-PDF decorative liquid connectors.
- Existing file to modify: `voice_reader_camera/lib/ui/screens/home_screen.dart`. No duplicate Home screen file/widget.
- Home source was already structurally close to page 1. The 2026-12-14 change removed the logo row, leaving the centered title; it did not redesign every dimension from scratch. Compare rendered UI against PDF and record exact mismatches before declaring pixel/layout fidelity.
### Splash Screen logo
- User supplied a new reference logo image in chat: white rounded-square outer tile, blue/lavender inner rounded panel, colorful ribbon-style AK letters (purple/blue/cyan and gold/orange), red dot near top-right, open book below. This is the approved direction; it replaces the older logo artwork inside the existing splash animation.
- User's exact behavior: keep the existing splash animation style and timing/feature cues; show the new logo during startup only; it must not remain on Home. It should visually reach the Home-header destination/transition point and then disappear, leaving only the Home title. Do not add a permanent logo to Home.
- Existing splash animation source: `voice_reader_camera/lib/ui/screens/splash_screen.dart`; shared logo widget/effect source: `voice_reader_camera/lib/ui/widgets/script_reader_logo.dart`; image asset: `voice_reader_camera/assets/images/script_reader_logo.webp`; asset declaration in `voice_reader_camera/pubspec.yaml`.
- Current Splash source still references the existing asset `assets/images/script_reader_logo.webp`; the newly supplied logo image has **NOT** yet been successfully installed/replaced in that asset. A Git blob was created during an unsuccessful asset attempt (blob SHA `a183d481cc2aa10f1d76c526efaffb5ca84366ec`) but was NOT linked into the branch tree; do not treat it as an app asset or claim the new logo is installed.
- Current splash code has a 3,400 ms controller, logo fade/intro scale/rise, feature pulses for camera/microphone/book, system click/alert sounds and haptic cues, then an 880 ms route fade/slide into Home. The old particle Hero flight helper remains in `script_reader_logo.dart`, but the latest change removed the Hero wrapper from Splash and Home. Consequently the prior particle Hero flight is currently NOT running. This is a known gap: implement a transition that preserves the approved existing animation feel, moves/dissolves the logo at the Home destination and removes it before Home settles, without adding a persistent Home logo. Do not state that the old Hero/particle handoff is preserved until tested.
- Keep existing splash timing and cues unless a source-level reason requires adjustment; do not change the 3.4 s sequence casually. New artwork must be optimized to an appropriate transparent/rounded WebP/PNG asset and tested on the low-RAM target.
### Current Home/Splash commits and source state
- Home logo removal: commit `aa665f49963dd3af5e812ef289b0e98ffcdcc759`.
- Splash Hero wrapper removal: commit `ef9629841c35481d5ebca5a6001ffc0140a6789a`.
- Home test changed to assert no permanent Home logo: commit `870434875b2d1e162f2badede053bd6358935de4`.
- Splash test updated to assert Home has no logo: current latest commit `f9779b7a3e0c35b7c764a26185fbe34f1d7a7509`.
- Latest source blob SHAs at branch HEAD: `home_screen.dart` = `4d98d2bee6f5af72cecf28de6979b9da102ab285`; `splash_screen.dart` = `5cea2c2ac9763abf011ac639d7eb8589cc353f82`; `home_screen_test.dart` = `26059aadb0a33b67d784b4d1e432a7de1d7ad9c3`; `splash_screen_test.dart` = `6c0192d45241e0b3dddf821def251e5c923b8aef`; `script_reader_logo.dart` = `69d4ffd2de092625bb2cc4f28a8ef372de1dee7b`.
- Tests have source assertions only; no Flutter test run has been executed on latest HEAD. The splash test pumps 2.8 s to inspect the feature sparkle and then advances through route transition; test behavior still needs to be executed.
- Home's existing layout still contains Settings, four cards, sponsored ad and bottom navigation. Check actual Home content and ad panel against page 1.

## 6. Reading UI shared requirements (PR #29)
- One shared reading renderer/controller across Simple Reading, Audio Only and Camera Reading. No parallel/duplicate renderer or route.
- Fixed focus lane stays at a fixed screen position; text scrolls through it.
- User changed highlight from gold/yellow bar to **text color only** (blue); no yellow line, background strip, pill, border or highlight box.
- Style 1: every word on the current active visual line turns blue; previously read lines progressively shrink as they move upward; upcoming lines remain normal.
- Style 2: only the current word turns blue; all text keeps identical font size and line height. No background/pill/border.
- Style selection is shared and persisted via existing `ReaderSettings.highlightStyle` / `LocalAppStorage`; changing style must not reset cursor, timer, speed progress, pause/resume state or restart recording.
- Simple Reading and Audio Only use PDF-like reading frame around the viewport; Camera Reading overlays text on camera preview without a frame.
- Simple Reading / Audio Only Script Editor collapse arrow must reclaim all available viewport area; collapsed editor must not leave reserved blank gap.
- Test wrapped/multi-line active-line anchoring and style switching while reading/recording.
- PR #29 description lists active visual line anchoring, per-line keys, shared style enum/persistence and framed viewports. Review exact source before relying on that description as proof.

## 7. Camera Reading constraints (PR #22 and PDF pages 7–11)
- Camera UI must remain camera-first, dark/translucent glass; preserve PDF icon locations and thumb reach.
- Expandable Script Loader: chevron above panel; expanded editor and actions; collapsed state removes panel height and blank gap.
- Top camera capsule; supported exposure compensation on left vertical slider, zero EV at midpoint, up increases and down decreases; show only if hardware reports a valid range.
- Bottom two-row translucent control panel; camera switch at bottom-right; dedicated double-chevron opens filter-only sheet; top gear opens advanced camera settings.
- Microphone near flash is Voice Matching. Saved-video/library shortcut opens local saved videos.
- Existing camera filters: Original/None, Vivid, Warm, Cool, Mono. User corrected earlier lockout: filters must be selectable while recording. Standard CameraX path changes segments, remembers per-segment preset, exports each segment with its preset then joins. This can create a brief boundary/audio gap and needs physical testing. Do not claim identical per-change filter timeline for Strict Live/dual-camera paths.
- Auto Scroll D-pad replaces PHOTO/VIDEO selector above record: Up/Down speed ±2 (range 5–100), center Auto Scroll, Left/Right font ±1sp (range 16–42); no text label; active center gold and Play/Pause. Record button 70dp, aligned under D-pad; adjacent round controls 54dp. Narrow layout wraps to prevent overflow.
- Auto Scroll starts with a loaded script, automatically enables Focus Line on first start to keep active text visible, switches Voice Matching to speed progression where appropriate, and must refuse incompatible Strict Matched Clips recording. Bottom Pause is for recording pause/resume, not reading.
- No fake PHOTO/HDR/countdown/audio meter/background blur/new color grading. Camera capability controls are shown only when supported.
- Current PR #22 metadata head is `729db15...`; prior CI #1004 passed only on older `a0eb741...`. Re-run exact-head checks before considering merge.
- Standard filter segment switching smoothness/audio continuity on Poco M6 is pending physical verification.

## 8. Ad placement and frequency — latest user decision overrides older master entries
- Banner ads: exactly two placements only:
  1. Home Screen directly below the four feature cards.
  2. Script Management / Script Book page at the bottom.
- No banner on Info, Reading, Voice Match, Camera Recording, Final Library / Saved Library, Playback.
- Full-screen ad: only after a successful user completion of either Simple Reading or Audio Only. No ad on pause, manual stop, back, interruption or startup. Minimum four-hour interval between eligible full-screen ads. Skip the first ten successful app launches.
- User explicitly said this is NOT App Open startup advertising. App Open OFF. No extra ad locations.
- Long session exception discussed: if a single session lasts about four hours or more, a full-screen ad may be allowed at completion; this is an optional future exception and must not be implemented without checking the final exact user rule.
- All current Google test IDs remain test-only; real IDs must be supplied by user later. Never invent production AdMob IDs.
- Important source mismatch to audit: current `splash_screen.dart` calls `AppAdsService.instance.showAppOpenOnStartup()`. This conflicts with the latest user instruction that App Open ads are OFF. Remove/disable the App Open call and audit AppAdsService gating/call sites before claiming ad compliance.
- Earlier master history describes other placements/cooldowns (Reading Workspace, Saved Library, 15-minute interstitial, four-hour App Open). Those are superseded by the exact two-banner/after-completion rule above. Preserve history but implement latest decision only.

## 9. Local data, imports and product behavior
- Guest-first/local-first. No mandatory account. Local scripts and recordings should remain usable offline.
- Script Book is the user's local script collection; preserve save/edit/delete/import behavior and truthful errors.
- File import currently supports TXT only; do not claim PDF/DOCX import. Existing text picker should say Open text file, not Gallery/Upload.
- Saved Library is local saved videos/audio; retry and user-friendly error paths were added in earlier source work. Preserve local media.
- Speech language should be automatic/script-based where that is what the controller actually implements. Do not expose a manual language selector that does not affect provider locale.
- Optional network speech recognition is a separate provider path; do not claim zero network use when it is enabled. User has not authorized uploading script/media to cloud.
- Existing services should be reused; don't duplicate local storage, speech, camera, recording, or reader controllers.

## 10. Six-stage UI audit workflow
- Stage 1: Startup / Privacy / Splash / Home — ACTIVE and not complete.
- Do not begin Stage 2 (Script Book) until Stage 1 source, PDF comparison, tests/CI and visual/device review are complete.
- The user wants full screen-by-screen audit from first app launch through all screens; keep a clear list of what is verified and what is still pending.
- For Stage 1 verify native Android splash resources, Flutter Splash animation, new logo asset, transition timing, App Open ad disabled, first-launch privacy/UMP behavior, Home title/no-logo, Settings, four cards/routes, Sponsored Ad position, bottom navigation, responsive layout and no startup crash.
- Never conflate launcher icon (Android app icon outside app) with Splash logo or Home header. User's latest request concerns only the Splash logo and no Home logo. The launcher icon is a separate asset/scope and must not be changed unless requested.

## 11. Release gates and required evidence
- Source review and PDF mapping complete.
- Focused widget/unit tests + full Flutter tests + `flutter analyze` pass on exact PR HEAD.
- Native JVM tests pass where applicable.
- ARM64 release APK build succeeds; inspect actual APK artifact and merged manifest/permissions.
- Verify test ad IDs and no unintended ad placement.
- Install and test on POCO M6 5G / Android 15 / HyperOS 2 / 4GB: cold launch, crash/root issue, splash animation/frame pacing, Home geometry, navigation, scripts, microphone/camera permissions, recording, orientation, playback/share/delete, background/interruption and low-memory behavior.
- Record each item PASS / FAIL / BLOCKED with evidence. CI does not prove device behavior.
- No final APK or merge until the root startup crash and relevant release gates are resolved and the user explicitly authorizes release/merge.

## 12. Current immediate next work
1. Stay on Stage 1 / PR #29. Re-fetch latest branch head before every write.
2. Correct the Splash/Home behavior: new user-supplied logo asset must replace the old asset; preserve the existing startup feature cues/animation style; create a final dissolve/particle transition that visually reaches the Home title position and disappears; Home stays logo-free. The current code has removed Hero on both ends and therefore does not yet implement that destination handoff.
3. Verify Android native splash uses the intended image too, if it currently references the same asset; inspect generated resources/bootstrap script before changing.
4. Remove/disable the App Open startup-ad invocation and audit all ad placements against Section 8.
5. Run the Home/Splash widget tests and Flutter analyze on exact HEAD; fix actual failures. Do not call source assertions a passed test.
6. Inspect current crash evidence and root cause; only request a re-upload if no report/file is accessible.
7. Render/install a diagnostic build only when needed and clearly label it non-final; test on Poco M6.
8. Finish the entire Stage 1 audit, update both tracking files again, then and only then begin Stage 2.

## 13. Documentation rule
This handoff is the current continuation source if ChatGPT memory is cleared. At the start of a future session, read this handoff in both tracking files, fetch the live PR #29 metadata/head, and inspect the current code before making claims. If repository state differs, GitHub HEAD/source wins over this text; update this handoff with a dated correction rather than silently carrying stale information.
