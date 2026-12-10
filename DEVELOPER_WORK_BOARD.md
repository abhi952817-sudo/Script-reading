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


## Task SR-2026-12-09-HOME-NAV-01 — Home navigation and shared Script/Updates tabs

- **Owner:** Implementation Developer — current ChatGPT session.
- **Status:** TASK RECORDED; implementation not started (0%).
- **Branch:** `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`, created from Integration HEAD `27e3491001da36f8d2794dab9317767bd1d81d81`; PR target is `integration/merge-readiness-fixes`.
- **Writable source files:** `voice_reader_camera/lib/ui/screens/home_screen.dart`, `voice_reader_camera/lib/ui/screens/saved_recordings_screen.dart`, and the existing `voice_reader_camera/test/home_screen_test.dart` only.
- **Tracking files:** this task's append-only entries in `PROJECT_MASTER.md` and `DEVELOPER_WORK_BOARD.md`; all existing task records remain untouched.
- **Objective:** replace the current three-card Home layout with the approved four-card Home arrangement, and implement exactly three bottom tabs (Home, Script, Updates) in the existing Home screen file. Reuse current workflows and storage. No new source files, icons beyond the approved reference navigation, dependency, profile system or duplicate script state.
- **Shared Script behavior:** read `last_script_text` through existing `LocalAppStorage`; the current Simple Reading and Camera Reading flows already save to this same key via `ReaderSessionController`. Refresh the tab on selection/return rather than introducing another persistence layer.
- **Card destinations:** Simple Reading + voice recording → existing `SimpleReadingScreen`; Voice Recording Library → existing `SavedRecordingsScreen` in voice-only mode; Camera video + script reading → existing `TeleprompterCameraScreen`; Video Recording Library → existing `SavedRecordingsScreen` in video-only mode. Default library behavior for existing in-app callers remains combined.
- **Updates:** initially show a neutral no-updates state and reserved content for app release notes, new features and official website links; no unverified URLs or fake updates.
- **Settings:** retain the gold gear on Home and preserve privacy options. Profile configuration is deferred until product fields/behavior are supplied by the user.
- **Acceptance criteria:** exactly three navigation icons; four distinct Home cards; shared persisted script display; separate library filtering; privacy option remains reachable; Updates has no fabricated content; nested workflows still work; no new files/dependencies/duplicate services.
- **Dependencies:** `ReaderSessionController`, `LocalAppStorage`, `RecordingLibraryService`, existing screens, `PrivacyOptionsButton`, and `ConsentedBannerAd`.
- **Test plan:** extend existing Home widget tests; focused voice/video library mode checks if existing harness permits; full `flutter analyze`, `flutter test`, ARM64 release build, merged manifest audit and exact-head GitHub Actions CI. Device acceptance is separate.
- **Remaining work:** implementation, tests, CI, PR review. No changes to `main`; no merge without explicit approval.


### Progress — SR-2026-12-09-HOME-NAV-01 — 2026-12-09

- **Implementation:** source changes complete on task branch. Home now has four cards and three bottom tabs; Simple Reading opens the existing SimpleReadingScreen, Camera Reading opens TeleprompterCameraScreen, Script uses existing `last_script_text`, Updates shows no fabricated entries, and the two separate recording cards reuse the existing library with filters. Existing combined-library behavior remains default.
- **Source files:** `home_screen.dart`, `saved_recordings_screen.dart`; existing tests: `home_screen_test.dart`, `splash_screen_test.dart`; tracking: `PROJECT_MASTER.md` and this board. No new source files or dependencies.
- **Failure fixed:** CI surfaced missing `SharedPreferencesAsyncPlatform` initialization and stale splash assertions. Async in-memory test adapter added to existing Home test; script persistence is loaded lazily on Script-tab selection; splash assertions updated to the four-card / three-tab Home.
- **Verification:** exact-head commit `a413e6f67ca5f8d56e0a5e631d0eab5105b61f04` run `48252173438` passed Analyze and full Flutter tests; native app JVM test step had not finished at last check. Latest head `ee2b66cd4b791ab43430f32d5701d753a821e9c0` run `48252340242` was queued. This is not yet a complete CI pass.
- **Status:** implementation complete; validation in progress (~80%).
- **Remaining:** latest-head CI native tests / ARM64 build / manifest audit / artifact; final PR review; physical POCO acceptance separately. Keep PR draft until validation and coordinator review; no main merge.


### Final implementation checkpoint — SR-2026-12-09-HOME-NAV-01 — 2026-12-09

- **Latest implementation checkpoint:** `2817ace5998c98d00b557d5f69d789796d7c80ab` (task branch).
- **Implementation:** complete. Four distinct Home cards, exactly three bottom tabs, Script from shared `last_script_text`, truthful Updates empty state, gold Settings/Profile placeholder, direct SimpleReadingScreen route, and voice/video filtered views using existing recording service methods.
- **Responsive:** taller two-column cards and corrected ad/navigation safe-area inset; no new assets/icons beyond the approved four card icons, gold Settings gear and three bottom tabs from the reference. Home-only theme does not modify pushed reader/camera screen themes.
- **Writable paths now owned by this task:** `home_screen.dart`, `saved_recordings_screen.dart`, existing `home_screen_test.dart`, existing `splash_screen_test.dart`; append-only updates in the two tracking documents. No new source/test files.
- **Test failure root cause:** Home previously initialized `SharedPreferencesAsync` before the test platform adapter was set, and Splash tests asserted the old static Home logo/card layout. Fix: defer `LocalAppStorage` creation until Script selection, initialize the in-memory async platform in Home widget tests, and align existing Splash expectations with the new Home screen.
- **Verified checkpoint:** Actions run `48252173438` on `a413e6f` passed Flutter Analyze, full Flutter tests and four native app JVM tests; ARM64 build was in progress, so no APK/permission audit success is claimed for that older checkpoint.
- **Current exact-head CI:** `48253015473` was queued against `2817ace5998c98d00b557d5f69d789796d7c80ab` before this documentation update. Verify the new workflow created for the resulting latest head; all steps must pass before task closure.
- **PR:** #18 OPEN / DRAFT / not merged, base Integration. Main unchanged. Do not merge without coordinator review/user approval.
- **Status:** implementation complete (~95%); exact-head CI and review remain pending. POCO M6 physical acceptance NOT RUN.


### Final exact-head verification — SR-2026-12-09-HOME-NAV-01 — 2026-12-09

- **Latest verified HEAD:** `32568635b04f38e6b221f84bf6a473a12e510014`.
- **Exact-head PR CI:** Actions run [`48253494203`](https://github.com/abhi952817-sudo/Script-reading/actions/runs/48253494203), run #855 — **SUCCESS**.
- **Verified:** Flutter Analyze, complete Flutter tests, four native Android app JVM policy tests, ARM64 release APK, merged manifest permission audit and artifact upload all completed successfully.
- **Artifact:** `voice-reader-camera-arm64-apk` (ID `16259304069`, 14,801,541 bytes; expires 2026-12-23).
- **PR #18:** OPEN / DRAFT / NOT MERGED → Integration. No merge to `main`; main and Integration refs remained unchanged.
- **Implementation:** COMPLETE. Only existing source/test/tracking files changed; no new source files, dependencies or duplicate code managers.
- **Not yet accepted:** POCO M6 5G physical-device UI verification and coordinator/user PR review. Do not claim device acceptance from CI.


### Home UI reference-fidelity refinement — 2026-12-09

- **Task:** `SR-2026-12-09-HOME-NAV-01` (continuation; same owner, same branch and existing file ownership). Do not overlap other tasks.
- **Branch:** `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`; PR #18 → `integration/merge-readiness-fixes`.
- **Files changed:** existing `voice_reader_camera/lib/ui/screens/home_screen.dart` and `voice_reader_camera/test/home_screen_test.dart`; appended this task's progress to `PROJECT_MASTER.md` and `DEVELOPER_WORK_BOARD.md`. No new source files/dependencies/assets.
- **Visual target:** exact uploaded 864×1536 screen composition, omitting only the non-app iPhone frame/status/home-indicator chrome. Four card locations/names/subtitles and colors are fixed to reference. Custom Canvas vector illustrations now replace standard feature/nav Material glyphs; metallic Settings gear, white glass navigation, card gloss/highlights/shadows and central liquid connector have been authored.
- **Test changes:** exact card text and ordering plus responsive viewport layout, shared Script storage, three tabs and existing workflow entry point coverage.
- **CI defects and root causes:** Analyzer runs identified an incorrect Flutter test API call first, then synchronous assignment lines incorrectly prefixed by `await`; custom painter compilation issues were also found (missing math import, non-const MaskFilter, malformed drawLine arguments). These are corrected in the current branch checkpoint; do not mark successful until latest-head run passes.
- **Latest commit:** `a41075c994c8294946e79f45e19c7e61a8b3c008`.
- **Latest exact-head CI:** run `48267759345` / #865 was PENDING at this update. Required gates remain Analyze, full Flutter tests, native JVM tests, ARM64 APK, manifest audit and artifact upload.
- **Status:** visual implementation in progress; CI currently pending, prior attempts failed and have code/test fixes. Physical POCO M6 screenshot comparison NOT RUN. Pixel-perfect parity not yet claimed. PR remains DRAFT / unmerged; no Integration or main changes.


- **Latest Analyze defect:** run `48267759345` / #865 identified a non-const `Rect.fromCircle` call and unused `_gold` field in Home painter code. Corrected both in commit `da442cc26aac960fbcca0b37540390d6b4ea6383`. Await the new exact-head CI; do not mark success until full workflow completes.


- **Latest validation root causes:** run `48268072633` / #868 passed Analyze but failed Flutter tests because `_LiquidConnectorPainter`'s four-color gradient lacked stops and Splash expectations still named the previous cards. Fixed in `home_screen.dart` (explicit 0/0.35/0.7/1 stops) and existing `splash_screen_test.dart` (Simple Reading, Camera Reading, Audio Only, Final Library and their reference subtitles). Regression test in existing `home_screen_test.dart` now also checks nine custom-painted Home artwork elements.
- **Commits:** `7477ea56107fc1273d177f934a3dc4cb19d026b2` (custom-paint regression assertion), `9495b852ab4b64a31870e11525081ea0c3ef211b` (gradient stops), `63f78bd76d1d7d3530781637a21cbe9e30169230` (Splash test update); `PROJECT_MASTER.md` tracking update `c6cfcd8e0175e10d82de54d2e1872375df47f718`.
- **Current exact-head validation:** run `48268485656` / #871 is in progress on `63f78bd76d1d7d3530781637a21cbe9e30169230`; full test/build/artifact status is pending. No physical POCO screenshot verification yet. PR #18 remains Draft; no merge.


- **Visual proportion refinement:** separated horizontal and vertical card gaps to match the reference's narrow center channel and larger row gap; reduced outer page gutters, card radius and custom illustration scale; retuned blue/coral/purple/teal gradients; reduced the ad thumbnail to a compact size and hand-drew the gray landscape placeholder; enlarged selected bottom-nav capsule and rescaled the custom nav symbols.
- **Files:** existing `home_screen.dart` and `home_screen_test.dart` only for these refinements; no new assets/dependencies/source files. Test now asserts ten `CustomPaint` elements including the ad thumbnail.
- **Commits:** `034d64b56b2fa6b80814e4c37fdec51560d0f34a`, `2b377ba70aa764e4df5a63e712345efbfae44dd2`, `1859c4864c5a4a3d811d773177cb86b248f28382`; Master tracking update `d2fc7d8a2963c05db7e10b1bdfad6ff7e90295b8`.
- **CI:** prior run #871 (`48268485656`) passed Analyze but test failures were subsequently corrected (explicit liquid connector gradient stops; Splash tests updated to Audio Only / Final Library labels). Await latest-head CI for the proportion/test refinements and all APK/manifest/artifact steps.


- **Latest spacing-split analyzer fix:** run #876 (`48269148772`) caught one remaining `SizedBox(width: gap)` in the second card row after introducing separate horizontal/vertical gaps. Corrected to `horizontalGap` in `be201b04d531defe7843f594b66f6749347a8261`. Latest exact-head Analyze/tests/ARM64 APK/manifest/artifact verification remains pending.


- **Home test-harness stabilization:** run #881 (`48269400758`) passed Analyze but exposed framework-internal `CustomPaint` count (15 rather than the authored count of 10) and a non-visible Simple Reading card tap in the route test. Fixed in existing `home_screen_test.dart` commit `29d66fbaeac7ebfa3854b8ca52d971b16fa5237a`: shared 432×768 viewport helper for all Home widget tests, artwork assertion is `>= 10`, and `ensureVisible` is applied before tapping the Simple Reading card title.
- **Latest run #882 (`48269919861`):** clean Android generation, Flutter Analyze and full Flutter test suite passed; Android JVM policy tests are still running. ARM64 APK, manifest permission audit and artifact upload are not yet verified. Master tracking commit `7ca5ffb0a12c2397b203670d164260c8420053a` now records this checkpoint; validate the tracking-inclusive head separately.
- **Device acceptance:** POCO M6 physical screenshot comparison remains NOT RUN. PR #18 is OPEN / DRAFT; no Integration/main merge.


### Home UI screenshot geometry audit — SR-2026-12-09-HOME-NAV-01 — 2026-12-09

- **Branch/owner/file boundary unchanged:** `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`; existing Home screen, Home/Splash widget tests and append-only task tracking entries only. No overlap with another task; no new app dependency or source file.
- **Reference review:** original 864×1536 upload reopened; compare the rendered app content, not the external phone mockup. Current Home preserves the centered title, gold Settings gear, 2×2 cards/order/subtitles, two column-specific glass connectors, single compact ad tile and three-icon glass navigation.
- **Code refinements:** card radius 23 dp, softened shadow, per-card illustrated canvas sizes (114×96 book/mic; 100×84 camera; 98×82 audio mic; 96×80 video folder), connector canvas 40×54 dp for each column, single-line fitted sponsored subtitle and reduced ad vertical padding, selected navigation capsule 122×54 dp. Card palette endpoints tuned to the reference samples.
- **Geometry regression test:** 393×845 viewport; first card row around 264 dp; second around 461 dp; ad around 665 dp; bottom bar around 745 dp. Top SafeArea is not double-applied. The test asserts both independently positioned connectors and their size and checks the ad subtitle stays one line.
- **Commits:** source `e4cddbbca259f010964140f25ea953608a991f36`, palette `f11169291831a6a22b773ac080cd7e6629177ee5`, radii/ad fit `0d727242a74d678e4b02c1d638b95a106e1aa78a`; test geometry `12e5187e3505a8012af5e4aa663aa275e766c985`, `3c4b33ba705d817d4276e3265bd4fa5a07c3ae23`, connector/ad regression test `0cb8fc0370a9b38ca0ceb7e8618df98a7e816137`; Master tracking commit `144a7c9e96cacd2e26ff52a31c01d5e01cf01a3a`.
- **CI:** workflow #902 (`48340501993`) ran on `0cb8fc0370a9b38ca0ceb7e8618df98a7e816137`; it was in progress at the time of the Master tracking update. The new tracking commits will trigger a newer exact-head run; verify that final run through APK build, manifest audit and artifact upload.
- **Acceptance still open:** no screenshot from the current APK has been captured on POCO M6 and image-diffed. Pixel-level visual acceptance is NOT VERIFIED. PR #18 remains OPEN/DRAFT; no Integration or `main` merge.


- **Final geometry refinement:** 393×845 dp reference test viewport now targets 170.5×~174 dp cards; first row y=265, second row y≈463, ad y≈670 with ~62 dp height, and bottom bar y≈749 with height66. Settings y≈133 and title y≈82. Horizontal grid gap16; vertical gap24.3. Geometry is mapped from the source's 864×1536 display region after excluding the mockup bezel/status/home-indicator chrome.
- **Visual corrections:** both per-column connectors are narrow 40×54.3 dp glass ribbons; card corner radii consistent at23 dp; softened shadows; independent icon art sizes for book/mic, camera, mic/audio, folder/video; Sponsored Ad caption is fitted to one line and panel height constrained to reference proportions; nav selected capsule width122 dp.
- **Latest commits:** `8bfa5039cc6496ebeb0c836dee20c67f943cea7e` (layout); `87b6c5c581a603dce0b6239c8b7ae2fc3af912cd` and `1aa48bcaa2eca926785b5313bfa5977f16b65618` (geometry/connector tests); Master tracking `10f8c1e2689e5c1effc43e3f3e97417edccec1cb`.
- **CI:** run #906 (`48341021099`) was PENDING for code/test head `1aa48bcaa2eca926785b5313bfa5977f16b65618` at checkpoint. This tracking commit also needs its own latest-head workflow verification.
- **Unfinished acceptance:** no POCO M6 screenshot of this exact APK exists yet for pixel diff, so raster-level/pixel-perfect acceptance remains NOT VERIFIED. PR #18 stays OPEN/DRAFT; do not merge.


- **Final test-file cleanup:** removed temporary geometry `print()` diagnostic from `home_screen_test.dart`; exact keyed position/size assertions remain. Latest source geometry is in `8bfa5039cc6496ebeb0c836dee20c67f943cea7e`; test assertions in `87b6c5c581a603dce0b6239c8b7ae2fc3af912cd` and `1aa48bcaa2eca926785b5313bfa5977f16b65618`; diagnostic cleanup `ec3b209d59c81c00324b62f88dd0112bd0c9ce16`.
- **Current validation evidence:** run #902 (`48340501993`) passed Flutter Analyze and full Flutter tests on the previous `0cb8fc0` source checkpoint; Android JVM tests were still running. Do not mark final validation complete from that run. A new exact-head run for the current branch plus the new tracking docs must pass Android JVM tests, ARM64 APK build, merged permissions audit and upload.
- **Device:** physical POCO M6 screenshot and pixel-diff remains NOT RUN. PR #18 stays OPEN/DRAFT; no merge.


- **Center alignment test added:** existing `home_screen_test.dart` now asserts title, Settings, ad panel and navigation all use the same 196.5 dp centerline; left/right liquid connectors are centered on their matching card columns. Commit `53efa2acc6cacf4a93a7579a8de5e9059b61cfbe`.
- **Validation:** run #902 passed Analyze, Flutter tests and Android JVM tests on an earlier visual checkpoint; ARM64 APK was still building on the last check. It does not validate final centering assertions/updated geometry. Await exact latest-head Actions through APK, merged-permission audit and artifact upload. Physical POCO M6 pixel diff remains NOT RUN.


- **Per-icon sizing:** reference image pixel bounds were measured by type; Home icon canvases now use Simple/book+mic 114×96 dp, Camera/camera+eye 97×87 dp, Audio/mic+sound 100×89 dp, Final Library/folder+video 91×89 dp. Stable keys and widget tests assert these exact canvas sizes. Commits `c36abac99023c6f7a59e169d6bc6db925e2a9eb6` and `be27138da25885787e14b9b9ff228744cfd9e107`.
- **Latest CI evidence:** older run #902 passed Analyze, all Flutter tests and Android JVM tests; ARM64 build was still running. These new per-icon sizes and regression tests are not yet validated by a completed exact-head run; await current branch's next Actions workflow through build, permissions audit and artifact upload.
- **Device pixel acceptance:** POCO M6 capture and raster diff remain outstanding; do not mark pixel-perfect. PR #18 remains OPEN/DRAFT and unmerged.


## Task SR-2026-12-09-HOME-NAV-01 — continuation 2026-12-11

- Continue on the existing branch `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`; no new branch.
- Extend this task's writable scope to the existing `voice_reader_camera/lib/ui/screens/app_startup_gate.dart`, only to stop waiting for network UMP/Google Mobile Ads startup before showing Splash/Home. Existing UMP `canRequestAds()` gating remains in force; this is not a consent bypass.
- Home reuses existing routes: Simple Reading → `SimpleReadingScreen`; Camera Reading → `TeleprompterCameraScreen`; Audio Only → `VoiceReadingScreen`; Final Library → `SavedRecordingsScreen` with video filter. No duplicate screen/service/storage.
- Settings gear now opens the existing `SettingsFilterSheet` backed by `ReaderSettings` and `LocalAppStorage`; changes persist. Camera/voice-only controls remain in their existing screens.
- Script Book uses the locally stored script and returns to existing Simple Reading to edit/read. Info shows only app/version/local-storage information and existing privacy options; placeholder copy removed.
- Existing files touched in this continuation: `home_screen.dart`, `app_startup_gate.dart`, `home_screen_test.dart`; task tracking appended to `PROJECT_MASTER.md` and this board. No new source file, asset, dependency or branch.
- Commits: `2222bd2eaaadc4b9c3b815531a4d98ac02442c73`, `5165346b07b800181e45cdc75cac3b233432b28d`, `5bd055bfb405d423e1664c69bc747b9a4490c4e9`, `af37e2881b1fa39eed6350a4728914bf535dd4f1`.
- CI #947 revealed missing `dart:async` import for `unawaited`, an unused placeholder widget, duplicate Script Book heading in tests, and eager LocalAppStorage creation before Splash transition. These causes were corrected. Verify exact latest-head CI after this tracking update.
- Physical POCO M6 APK launch/screenshot comparison and real test-banner display remain NOT RUN. Keep PR #18 DRAFT until CI, device acceptance and review. No main merge.


### SR-2026-12-09-HOME-NAV-01 — route and test correction 2026-12-11

- Restored the old working reading entry path: the PDF **Simple Reading** tile opens the existing `ReadingModesScreen` chooser, which offers the original Simple Reading and Voice Reading/Voice Match routes. No new screen or duplicate implementation.
- Home routes now: Simple Reading → `ReadingModesScreen`; Camera Reading → `TeleprompterCameraScreen`; Audio Only → `VoiceReadingScreen`; Final Library → `SavedRecordingsScreen(video filter)`.
- Existing Home test asserts the Simple Reading tile opens `ReadingModesScreen` and that Voice Reading remains available.
- Source/test commits: `012598abf56efa99728e8f0b853856f16074c424`, `ada39b2f74f242aa04a463b00d03786edbb33d6b`. Keep the Home task on the current branch only.
- Run #949 passed Analyze and full Flutter tests on the preceding test head; native Android JVM tests were still running. It is not evidence for the later route correction. Run exact newest CI through all gates. Camera screen overflow and POCO M6 physical launch/device verification remain open.


## Task SR-2026-12-09-HOME-NAV-01 — downstream destination overflow repair (2026-12-11)

- Continue on existing branch `task/SR-2026-12-09-HOME-NAV-01-home-script-updates`; do not create a branch.
- CI runs #940/#941 confirmed 130 px right overflow on the existing `VoiceReadingScreen` and 147 px right overflow on the existing `TeleprompterCameraScreen` at 393 dp.
- File ownership audit: PR #19 does not edit either destination screen; it owns Simple Reading and its dedicated reading-style widget/tests only. The prior Teleprompter Style 1/2 task is explicitly superseded/cancelled before implementation and has no application-source changes. No active source owner was found for these two destinations.
- Add current existing source files `voice_reading_screen.dart` and `teleprompter_camera_screen.dart`, plus test coverage in existing `home_screen_test.dart`, to this Home task's writable boundary.
- Fix only layout/responsiveness: make Voice Reading's editor action buttons wrap at narrow width; collapse the Camera AppBar's action group into a compact menu when needed, preserving all existing handlers and services.
- Re-add focused Home route tests for Audio Only and Camera Reading and ensure no RenderFlex exception at 393 dp. Do not edit PR #19's files, shared controller/model, camera or recording services, shared settings widgets or common session controls.
- Run exact-head Flutter Analyze, full tests, native Android JVM tests, ARM64 APK, manifest permission audit and artifact upload. POCO M6 screenshot/launch acceptance remains separate and pending.


### SR-2026-12-09-HOME-NAV-01 — old destination layout repairs — 2026-12-11

- Continue on existing Home task branch only; no new branch.
- **Voice Reading:** replaced the old fixed-width action Row with a responsive Wrap. Existing callbacks/services unchanged.
- **Camera Reading:** render-tree diagnosis isolated the overflow to AppBar title Row: icon 34 dp + gap 10 dp + “Voice Reader” text measured 264 dp, exceeding 257 dp at 393dp and 184dp at 320dp. Put title text in Expanded with one-line ellipsis; no camera action/service/recording behavior changed.
- **Scope/ownership:** no overlap with PR #19 (Simple Reading source/widget/tests) or cancelled teleprompter task; two existing destination screens and Home regression test are within this task's approved layout-only scope.
- **Tests:** Audio Only and Camera Reading route tests exercise 393dp and 320dp, asserting no Flutter layout exception. Temporary render-tree debug output removed.
- **Commits:** `29bb8dad7bd61588192cdcc71afbe0277a75fa48`, `33bd15a71c0c007e8f3741e6909550b66a4bf325`, `dc26c9e76eb79f27cd02f7659cb0efbba3cfd86f`, `d7caff5ecfb5978b10ec6c0b9f51b190531808b7`, `c07e133f76a3b775b8f841c41436d51702cba708`.
- **CI #959:** Analyze and full Flutter tests passed, including both Voice and Camera routes at 393dp/320dp. Native JVM step failed due external HTTP504 while downloading Kotlin compiler 2.3.20 from GitHub mirror; retry attempt queued.
- **CI #960 exact HEAD:** Analyze and full Flutter tests passed; native Android JVM step is in progress. ARM64 APK, merged manifest and artifact steps remain pending.
- **Physical POCO M6 acceptance:** NOT RUN. PR #18 stays OPEN/DRAFT; no merge.
