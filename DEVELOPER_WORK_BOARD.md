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


## Task SR-2026-12-09-SIMPLE-READING-UI-01 — Simple Reading dual scroll/highlight UI

- **Owner:** Developer A — current ChatGPT session.
- **Status:** IMPLEMENTED IN TASK BRANCH / 82%; CI failure corrections committed; exact-head CI and physical device QA pending.
- **Branch:** `task/SR-2026-12-09-SIMPLE-READING-UI-01-dual-highlight-scroll`.
- **Base Integration:** `27e3491001da36f8d2794dab9317767bd1d81d81`.
- **References:** `31145(1).webp` = Style 2 Word Highlight; `31146(1).webp` = Style 1 Fade / Fixed Focus Line. Their camera preview/video controls are not part of Simple Reading; only the reading viewport and two distinct scroll/highlight behaviors are adapted.
- **Writable files:** existing `voice_reader_camera/lib/ui/screens/simple_reading_screen.dart`; new `voice_reader_camera/lib/ui/widgets/simple_reading_script_view.dart`; new `voice_reader_camera/test/simple_reading_script_view_test.dart`; new `voice_reader_camera/test/simple_reading_screen_test.dart`; task tracking files only otherwise.
- **Read-only:** shared `scrolling_script_view.dart` (also present in PR #6), `ReaderSessionController`, `ReaderSettings`, `ScriptToken`, parser, timing service, local storage, voice recorder, Settings sheet, ad component. Reuse their contracts; do not rewrite them.
- **Behavior:** Style 1 = focus-line anchoring + faded surrounding lines; Style 2 = active-word highlight with visible script context. Both share the existing timed progression engine, allow tap-to-jump, switch without cursor reset, and keep voice recording separate from voice matching. Screen remains camera-free.
- **Keep:** local restore/save/import, speaking format, speed control, Auto Play/Pause, background pause/resume, remaining duration, mic lifecycle, local voice-recording save, Settings and existing ad policy.
- **Tests:** style rendering and state preservation; selector/swipe; current line/word auto-reveal; manual jump; Hindi/English line wrap; short/long scripts and 320/360/393dp with text scale 1×/1.5×/2×; reduced motion; existing recorder/import flows; complete CI through ARM64 APK/manifest/artifact; POCO M6 physical verification.
- **Risk/boundary:** do not modify `scrolling_script_view.dart`; no new cloud/AI/OCR/camera/speech services. Home PR #18 files remain untouched. No Integration or main merge without review and explicit approval.


### Implementation checkpoint — SR-2026-12-09-SIMPLE-READING-UI-01 — 2026-12-09

- **Branch:** `task/SR-2026-12-09-SIMPLE-READING-UI-01-dual-highlight-scroll`; base Integration `27e3491001da36f8d2794dab9317767bd1d81d81`.
- **Actual changed paths (six):** `simple_reading_screen.dart`, new `simple_reading_script_view.dart`, new `simple_reading_script_view_test.dart`, new `simple_reading_screen_test.dart`, `PROJECT_MASTER.md`, `DEVELOPER_WORK_BOARD.md`. PR #18/Home paths and the shared scrolling renderer are untouched.
- **Style 1:** active visual line is centered and receives a restrained gold focus lane; adjacent/distant visual lines fade but remain readable. **Style 2:** the current word alone receives a gold highlight; neighboring script remains full-opacity. Both support tap-to-jump, center reveal, swipe switching and the same WPM/timing progression.
- **Performance:** paragraphs are measured into viewport-width visual lines; a lazy `ListView.builder` renders visible lines; only the active word uses a GlobalKey instead of allocating one per token. No package/cloud/AI/OCR/camera dependency was added.
- **Preserved:** local restore/import/format/load; timer pause/resume with remaining duration; timing profile; speed changes; local audio recording and lifecycle; ad policy. New dedicated settings sheet replaces the obsolete shared focus-line switch on this screen only.
- **Tests added:** two visual modes; active word/line indicators; style changes preserve current index; word tap callback; horizontal swipe; 900-token lazy rendering; 320/360/393dp widths at 1×/1.5×/2×; screen selectors/48dp hit areas; settings; editor load; style switch during active Auto Play; screen responsive cases.
- **Latest task head before tracking update:** `10f000f6997eccab405d089f44a4138046e4fd68`; Integration compare: 23 commits ahead, 0 behind, six in-scope paths only. Exact-head CI not yet verified. Next: create Draft PR, fix failures by root cause, verify all CI stages, then physical POCO M6 checks.
- **Status:** 75% code/tests. Do not claim full CI or pixel-perfect device match until verified. PR to remain DRAFT and unmerged; no merge to Integration/main without coordinator review and explicit user approval.


- **CI #919 (`48360386096`) findings and corrections:** Analyze passed; tests found stale `धन्यवाद` test text vs the English context token (updated to `Thank`), 82px RenderFlex overflow at 320×700/1.5x scale (replaced fixed Expanded body with scrollable adaptive viewport) and a swipe test that relied on release velocity (replaced with raw horizontal PointerListener movement, 56dp threshold and vertical-dominance guard). Fix commits: `8725727685b96383fe5c0d4e1f2279a6072f8caa`, `d20833ef2a37293374f81b663f1b9eb91153e842`, `e5175747dd06fbd3962f99d65e600733afa0ae1d`.


- **Analyze-only correction after #925:** analyzer flagged `_StyleChoice`'s now-unused private `super.key` optional parameter (`unused_element_parameter`). The stable key already resides on the inner animated tappable control; removed the unused constructor parameter in `98059d6880ef07a56e73bebaaf7fc14b32305210`. Exact current-head CI #926 (`48361959790`) started on this checkpoint; all later test/build stages are pending.


- **Auto Play selector hit-test failure:** #926 passed Analyze and all other tests, but the style-switch-during-playback integration test failed: the outer page was scrolled by `Scrollable.ensureVisible()` while the inner script's active word advanced, moving the Style selector out of view. Fixed in `9d46b84c012a2d6e57a7380d40292d630ced73c6` by revealing only with the nearest inner `ScrollableState.position.ensureVisible()`, preserving the outer screen position. #927 (`48362077536`) targets the older code checkpoint; latest-head CI after this fix remains required.
