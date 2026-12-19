# Developer Work Board — Script Reading

Last updated: 2026-12-19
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


## Task SR-2026-12-18-SIMPLE-READING-CONTROLS-01 — Simple Reading compact controls

- **Status:** IMPLEMENTATION UPDATED 2026-12-19; exact-head CI run 50422453455 is pending. Native tests/APK and physical-device acceptance remain unverified.
- **Branch:** `task/SR-2026-12-18-SIMPLE-READING-CONTROLS-01`, created from `integration/merge-readiness-fixes`.
- **User-approved target:** Voice Match mic in the top bar beside Settings; timer and collapsible loader/editor; `Style 1 (Line)` / `Style 2 (Word Highlight)`; bottom contains only circular Recorder + circular D-pad. D-pad: Up/Down speed +/- 5 (5–100), Left/Right font size +/- 1 (16–42), center Auto Play/Pause. Icon-only controls with separate touch zones.
- **Verified baseline:** active Integration's `simple_reading_screen.dart` currently has an expanded editor/actions, separate speed +/- row, text Auto-scroll/Voice Record buttons and timer; its recording service supports start + stop/save, not pause/resume. Its Simple Reading widget test path was not present on the active Integration branch.
- **Reusable reference (not yet merged):** `integration/unified-app-2026-12-14` contains a richer Simple Reading screen, injected session/recorder test seams, Style 1/Style 2 swipe selector and an existing `simple_reading_screen_test.dart`. Its Camera D-pad is implemented in `session_control_bar.dart` with direction callback tests. Compare before reuse; do not copy camera-only dependencies or assume this branch is already part of Integration.
- **Test-first gates:** Auto Play progression and pause; speed bounds; Voice Match start/stop and speech callbacks; voice-record start/stop/save and timer; loader expand/collapse/auto-collapse; style switching without cursor loss; responsive geometry at 240/320/360/393 dp and large text.
- **Implementation scope after tests:** Simple Reading screen + narrowly scoped reusable control widget + focused widget tests. Reuse existing ReaderSessionController, SpeechTimingProfileService, SimpleVoiceRecordingService and existing loader/format code. Do not add a second reading engine or duplicate recording service. Pause/resume recording is not to be invented; implement only if the existing recorder API and file lifecycle can support it safely, otherwise retain a single start/stop action and record the limitation.
- **Acceptance:** header Voice Match + Settings; footer only Recorder + circular D-pad; Up/Down speed, Left/Right font size, center Auto Play/Pause; recorder and Voice Match mutually exclusive; Auto Play continues after speed changes; Style 1/2 preserve script position; reloaded Line Highlight resets scroll; loader collapses after load and starts collapsed on short screens; all controls remain in bounds.
- **Validation required:** focused Flutter widget/unit tests, format, analyze, full Flutter tests, native JVM tests, ARM64 release APK and exact-head CI. Physical-device layout/touch/recording test remains separate. No APK or completion claim before evidence.


- **Latest verification checkpoint (2026-12-18):** task HEAD `fdce6dc3fda766c656b0552d5712da0a7c07d2c4`; fixed missing `dart:io` and malformed line-highlight interpolation, then removed an unused import. CI run `50306156056`: Flutter Analyze PASS; unit tests currently running at checkpoint; native tests/APK build not yet reached. Widget tests inject fake speech/recording callbacks, so they verify screen/controller wiring but do not prove Android microphone/speech plugin behavior. Physical-device acceptance remains pending.
- **Test correction:** first post-fix run passed Flutter Analyze and all but two Simple Reading widget assertions; one expected transparent style color incorrectly as null, and one timer test relied on fake-time pumping while using a real Stopwatch. Both test assertions were corrected; rerun is pending.


- **Latest implementation checkpoint (2026-12-19):** approved top Voice Match + Settings / bottom Recorder + circular D-pad implemented. Four arrow touch targets are 48dp and placed inside the 132dp circle; centre Auto Play button 40dp. Fixed manual Auto Play continuity after speed changes, short/landscape compact layout and Line Highlight scroll reset on script reload. Voice Match now closes the loader after draft load; first confirmed final speech match hides the pre-reading banner. Regression tests cover draft language detection, interim/final cursor, mutual mic exclusion, D-pad geometry, Auto Play, reload, rotation and short screens. Latest app/test commit `523d53963bce6bdd003c1205a577f4551543a254`. CI run `50423840342`: Flutter Analyze PASS; Flutter tests IN PROGRESS at last check. Native tests, ARM64 APK, permission audit and physical-device acceptance remain pending.


- **Landscape editor follow-up (2026-12-19):** compact-height layout now renders the expanded editor as a bounded 136dp scrollable overlay, leaving the script viewport and bottom Recorder/D-pad row in place. Added a 720×360 expanded-loader regression test. Latest source/test checkpoint `497a51286d5266fe2a9c6e0cced5d88b0e4cd3e5`; Latest app/test checkpoint `55f63b16a3b3eb97a72a6ba536ee69cf19d8ffe5`; added a stable key and <=136dp viewport assertion for the landscape overlay. CI `50424697938` is pending on this source/test update. Previous CI `50424524301` was cancelled; older CI `50423840342` still showed Analyze PASS and tests IN PROGRESS before the overlay refactor. Native/APK/device acceptance remains unverified.

 
## Task SR-2026-12-19-SIMPLE-READING-WPM-ENGINE-01 — shared Line/Phrase/Word timing
- **Status:** IMPLEMENTATION COMMITTED; exact-head CI and runtime/device checks pending.
- **Branch:** `task/SR-2026-12-18-SIMPLE-READING-CONTROLS-01`; depends on the Simple Reading controls task above.
- **Scope:** persisted `readingSpeedWpm` (140 default, 80–190 bounds); D-pad ±5; shared per-word cadence; Phrase highlights 3 consecutive words; Line follows rendered lines; pauses: comma 120ms, semicolon/colon 220ms, sentence end 350ms, paragraph 550ms.
- **Compatibility:** legacy `autoScrollSpeed` 5–100 and reference timing profiles remain unchanged for other reader flows. Simple Reading uses WPM directly, so reference profiles cannot override D-pad speed.
- **Acceptance:** three selectable modes; 140 WPM = 429ms/token before pauses; phrase dwell scales by word count; Hindi danda/question marks and English punctuation are retained; WPM persists/clamps; Auto Play continues after speed changes.
- **Files:** `reader_settings.dart`, `local_app_storage.dart`, `speech_timing_profile_service.dart`, `simple_reading_screen.dart`, focused tests, and the two existing project Markdown trackers.
- **Verification:** Flutter format/analyze/tests, native tests, ARM64 APK, exact-head CI and physical Hindi/English calibration remain pending.


- **Checkpoint 2026-12-19:** latest app/test commit before tracker refresh `c2576a703c25965f754f32ac2238013f8f7897cf`. PR #32 description now includes the WPM subtask and expanded file scope. CI run `50431929418` failed Flutter Analyze on an intermediate malformed timing-service version; the timing service has since been reconstructed with the legacy method preserved, and the D-pad regression test now sets WPM rather than legacy scroll speed. Fresh exact-head CI is required; do not treat the failed intermediate run as validation of the repaired code.


## 2026-12-19 — Phrase timing and highlight correction
- Code review found the first Phrase implementation only changed the focus-word setting; the shared reader widget still highlighted one word and the timer advanced one token at a time. This did not satisfy a true 3-word phrase dwell.
- Corrected by adding an opt-in grouped-highlight flag to `ScrollingScriptView`, a phrase group-size/duration calculation that stops at sentence/paragraph boundaries, and group-step progression in Simple Reading. Existing reader modes retain their previous behavior because the new widget flag defaults to false.
- Added service tests for 3-word dwell (1287ms at 140 WPM), sentence/paragraph group boundaries, and a widget test that expects the cursor to advance from token 0 to token 3 only after 1287ms.
- Line mode continues one-token timing while highlighting the active explicit script line; Word mode highlights and advances one token. Physical device and exact-head CI remain pending.

- Additional regression guard: switching Line/Phrase/Word clears any leftover timer remainder from the previous mode, so a one-word remainder cannot shorten a newly selected 3-word phrase (or vice versa).
## 2026-12-19 — Simple Reading full-control wiring follow-up

- **Status:** source and regression tests updated; exact-head CI `50444646102` is in progress at Flutter setup. Analyze/tests have not yet run; no APK or physical-device pass is claimed. PR #32 remains Draft.
- **Branch/head:** `task/SR-2026-12-18-SIMPLE-READING-CONTROLS-01`; screen focus-position commit `46d2d60b7b2aae3054d6bb80625b5c91d88da368`; latest regression test commit `2502ebcc0f4e236d62b9fed79fdb4c4cf6a6bfcc`; Settings cleanup commit `1e5707c4c03de49a2eeed1f7a33bf33604db91fd`.
- **Control fixes:** D-pad is 136dp round with four 48dp circular directional targets and a 40dp centre Auto Play target; their hit areas are tangent, not overlapping. Speed/font limits remain enforced. Tooltips announce the current WPM/font value. Empty scripts disable Format/Load; loader actions and editor share consistent microphone-busy gating.
- **Settings:** Simple Reading exposes WPM, font/weight/line-spacing, Auto Play-after-load, focus position/Auto reset applies in Word, Phrase and Line; hides unused presenter profile, legacy scroll speed, 1/2/3-line count and analyzed timing-profile controls.
- **Lifecycle/error handling:** microphone permission denials and speech failures show feedback; Back waits for an in-flight mic start, stops Voice Match, and saves an active recording before leaving. Recorder shows a progress state while starting/saving; timer dot is neutral when idle and red while recording.
- **Added tests:** editor action enablement, TXT import, formatter Apply, live settings + Auto Play continuity, microphone permission denial, D-pad circular touch separation/centre toggle and 240dp footer fit, Back while recording (save-before-pop), focus-position/Auto reset, Line-mode focus-position scroll recalculation and deterministic Voice Match startup. The VoiceMatch test wait uses fake-clock pumps; the Recorder timer test retains one real one-second Stopwatch check.
- **Acceptance still pending:** exact-head Flutter format/analyze/full test result; native JVM tests; ARM64 APK; merged-manifest permission audit; physical Android touch/layout, Hindi/English speech and saved-audio checks. Latest exact-head CI `50444943858` is pending; Analyze/tests have not yet run. Do not merge or mark complete until these gates pass.

## 2026-12-19 — CI failure repair iteration (SR-2026-12-18-SIMPLE-READING-CONTROLS-01)
- PR #32 remains Draft on `task/SR-2026-12-18-SIMPLE-READING-CONTROLS-01`; source/test checkpoint: `794d42744bb2f9b8b06cc69da66d7dee45f9e467`.
- Test corrections: TXT import now waits for real file/preferences async work; permission test explicitly dismisses the Voice Match SnackBar before Recorder; Back test uses bounded frame pumps while the recorder ticker is active; Settings test closes the modal before checking the underlying Auto Play icon while still verifying cursor progression.
- Line Highlight now invalidates its scroll calculation when focus position/Auto changes and retries a bounded number of times if ScrollPosition content metrics are not ready; target uses the actual viewport dimension and clamps to scroll extents.
- **Validation pending:** no exact-head Actions run was returned for this API-created commit. The previous exact-head run `50445002670` failed six widget tests; no Analyze/test/native/APK/manifest/device pass is claimed for this checkpoint. Re-run CI on this exact HEAD before considering the task complete.

### 2026-12-19 follow-up — recorder-save test timing
- Back-navigation regression now waits for the injected recording file to be written via real async IO before pumping the bounded route transition; this avoids both FakeAsync filesystem stalls and an unbounded periodic-timer settle.
- Latest test checkpoint: `f342270b278a24402f1396b8ff97e22f6a4d5573`. Exact-head CI is still absent; all validation gates remain pending.
