# ChatGPT Memory — Script-reading Project

> **Purpose:** This is the persistent project memory and operating prompt for ChatGPT or any AI coding agent working in this repository. Read this file before inspecting, planning, editing, testing, committing, or merging code. Treat the current repository state as authoritative when it differs from this document, and update this file when durable decisions or verified milestones change.

**Last updated:** 2026-12-17  
**Repository:** https://github.com/abhi952817-sudo/Script-reading  
**Default branch:** `main`  
**Active development branch:** `task/SR-2026-12-16-new-ui-feature-completion`

---

## 1. Mandatory instructions for every AI agent

1. Read this file first, then inspect the repository's current branch, HEAD commit, working tree, recent commits, workflow status, and relevant source/tests. Do not assume that a prior chat's state is still current.
2. Current work branch is `task/SR-2026-12-16-new-ui-feature-completion`; Integration target is `integration/unified-app-2026-12-14`. The new UI pass is approved: preserve its visual baseline and port only verified compatible behavior. Keep `main` untouched.
3. Do not merge feature work into `main` until the user-approved completion criteria are met and the user explicitly authorizes the merge.
4. Preserve the user's chosen **single Fixed-Center Highlight reading system**. Do not introduce a second/alternative scrolling engine, duplicate modes, competing implementations, or features that the user has rejected.
5. Do not compare the app with other apps or copy another app's feature set. Follow the features and behavior already decided by the user.
6. Do not repeat a full repository audit without a concrete reason. Reuse current audit notes and verified findings; inspect only the files and behavior relevant to the next task.
7. Move quickly and intelligently: inspect the failing test/log, identify the root cause, make the smallest correct change, run focused tests, then run the required full checks. Do not waste time waiting idle for CI; continue independent safe work while a workflow runs.
8. Never claim a change, test, build, device check, commit, or merge succeeded unless the tool output or repository state verifies it. Clearly label assumptions, historical reports, and unverified items.
9. Before editing, inspect existing code and tests to avoid duplicate functionality. Preserve working behavior and avoid unrelated refactors.
10. Keep Android as the immediate implementation/build priority, while recording iOS compatibility requirements separately for later implementation/review.
11. Do not add dummy/demo placeholder behavior as a substitute for real functionality.
12. Keep the user informed with concise progress: what was inspected, what changed, exact commit/run, test outcome, and next action.

## 2. Product vision and core reading behavior

The app is a script-reading / teleprompter-style Voice Reader. The user's chosen reading behavior is:

- The **currently highlighted word/group remains stationary** in a fixed focus zone, normally around the middle of the reading area.
- Surrounding script text remains visible and moves smoothly upward through that focus zone.
- Text that has already passed the focus point moves upward and fades/disappears naturally.
- Highlight only the active word or selected word group itself. Do not draw a full-width yellow strip or distracting background band.
- The focus word/group should be visually distinct (for example through text style/size/color) while preserving the fixed-center reading position.
- The desired motion should feel smooth and natural, with text entering and leaving the focus area; do not substitute a rotating spinner or wheel animation.
- The user's latest correction is important: **the highlighted word stays fixed in the middle; the text above scrolls.** Do not implement a design where the highlighted word itself drifts vertically.
- Keep the existing chosen system; do not add another scrolling mode as a workaround.

### User-facing controls already discussed

- Highlight unit/count adjustable from one word to multiple words (up to about 10 words / available screen width, subject to sensible layout).
- Highlight line count: 1 or 2 lines in the recent Settings UI work; earlier broader discussions included 1–3 lines/paragraph. Do not expand controls without checking current implementation and the user's latest decision.
- Focus/highlight position controls, including top/middle/bottom or percentage-based placement where supported by the agreed design.
- Font size and bold/style controls.
- Auto-scroll mode.
- Optional Voice Matching mode.
- Camera effects/recording controls should remain optional and should not obstruct simple reading without camera.
- Use progressive disclosure for advanced settings rather than crowding the main settings view.

## 3. Voice matching, speech, and recording decisions

- Voice Matching is optional. When enabled, reading progression should respond to spoken content matching the active script text, using the platform speech-recognition capability where available.
- When Voice Matching is disabled, ordinary speed-based auto-scroll remains usable.
- Prefer built-in Android speech recognition / system capabilities; do not add a large custom speech model without explicit approval.
- Offline-first and local-device operation are preferred. Do not introduce a mandatory server dependency.
- The phone already has Google Text-to-Speech available; use platform capabilities where suitable.
- Recording should be optional and integrated with the existing camera implementation (CameraX/native camera already present in the project as applicable). Do not replace it with an unrelated camera stack.
- The user prefers capturing only matched/spoken segments and joining the resulting clips, rather than maintaining a heavy rolling video buffer. Earlier buffer discussion is superseded by the preference for direct matched-segment recording where technically feasible.
- Do not claim matched-segment recording is complete until implemented and tested end-to-end.
- Camera effects are optional; preserve a simple reading-only path.

## 4. Device, performance, and compatibility priorities

The user's primary Android test device is **Poco M6 5G**, approximately **4 GB RAM**, running HyperOS. The exact OS/build string was previously uncertain; verify it on-device rather than assuming Android version.

Priorities:
- Low RAM and stable performance on a 4 GB device.
- Avoid unnecessary buffers, background work, heavy models, and repeated processing.
- Prefer local processing and official platform APIs.
- Support Hindi and English text.
- Handle small screens, long words, wrapping, large fonts, system text scaling, safe areas, keyboard visibility, and orientation changes.
- Respect Reduce Motion / accessibility settings where implemented.
- Settings must remain usable on smaller screens; controls must be scrollable/reachable and not hidden behind system insets.
- Camera UI must not break the reading layout or safe-area behavior.
- Compatibility should not be achieved by adding a second reading engine.

Previously discussed test targets included narrow widths around 240/320 logical pixels, font sizes around 16–42, 2x text scaling, and 1–10 highlighted words. Treat these as test targets reported in prior work, not as proof that every case has passed on a physical device.

## 5. Repository and architecture context

- Repository: `abhi952817-sudo/Script-reading`
- App source is under `voice_reader_camera/`.
- Main language/framework in the current repository: Flutter/Dart.
- Key paths seen in the repository tree:
  - `voice_reader_camera/lib/ui/widgets/scrolling_script_view.dart`
  - `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart`
  - `voice_reader_camera/lib/ui/widgets/camera_background_view.dart`
  - `voice_reader_camera/lib/controllers/reader_session_controller.dart`
  - `voice_reader_camera/lib/models/reader_settings.dart`
  - `voice_reader_camera/lib/services/speech_controller_service.dart`
  - `voice_reader_camera/lib/services/voice_matcher_service.dart`
  - `voice_reader_camera/lib/services/camera_recorder_service.dart`
  - `voice_reader_camera/lib/services/recording_library_service.dart`
  - tests under `voice_reader_camera/test/`
- CI workflow: `.github/workflows/dart.yml`.
- Existing repository audit document: `REPOSITORY_AUDIT.md`. Read relevant sections before repeating any audit.
- Do not assume that every feature discussed in chat is already present in code. Verify the current source and tests.

## 6. Development history and recent commits

The following commit references were reported in the recent work. Current branch and commit existence were checked against GitHub for the latest item; older abbreviated references are historical context and should be rechecked before relying on them.

- `6bff015d` — reported Dynamic Padding for first/last word positioning.
- `9abb9c5e` — reported position-related tests.
- `6762d36` — Settings UI / progressive disclosure work.
- `1fa7673` — UI tests for conditional focus settings.
- `0712df191643396209d870e1dcdbb28b0f9d0690` — commit associated with failed CI run #483.
- `9aa0b774e1cb59c15599ca5b9e667f061143009e` — verified HEAD of `feature/unified-reading-recording-modes` at the time this file was written. Commit message: `test(reader): assert highlight on word in active focus group`. It changes only `voice_reader_camera/test/scrolling_script_view_test.dart`, replacing the selected test text from `पहला` to `आगे` so the assertion targets a word in the active focus group. Production scrolling code was not changed by this commit.

## 7. CI status verified on 2026-12-03

GitHub Actions API was checked during preparation of this file.

### Latest active feature-branch run

- Workflow: Android APK CI
- Run number: **484**
- Run ID: `47025173802`
- Branch: `feature/unified-reading-recording-modes`
- Commit: `9aa0b774e1cb59c15599ca5b9e667f061143009e`
- Status: `completed`
- Conclusion: **success**
- Run URL: https://github.com/abhi952817-sudo/Script-reading/actions/runs/47025173802

### Immediately preceding failed run

- Run number: **483**
- Run ID: `47023717967`
- Commit: `0712df191643396209d870e1dcdbb28b0f9d0690`
- Conclusion: **failure**
- Failure was reported in `scrolling_script_view_test.dart`, test: `focus count highlights the selected word group without a background`.
- The assertion had searched for `पहला`, which was not the active grouped-focus word; the subsequent test-only commit changed it to `आगे`.
- The separate 1/2 Lines settings test was reported as passing in run #483; do not keep treating it as an outstanding failure unless a newer run proves otherwise.

### Earlier main-branch run

- `main` HEAD was verified as `632abaf4920f92c0613899f939fc36778255e903`.
- Earlier conversation reported the CI for that commit passed Source Analysis, Unit Tests, ARM64 Release APK, and artifact upload. Recheck the workflow if those exact job outcomes are needed; do not confuse this main-branch run with the feature-branch run.

**Important current interpretation:** As of the latest API check, the previously reported failing highlight assertion has a test-only fix and feature-branch CI run #484 completed successfully. Do not continue debugging the old failure as if it were still open. First inspect run #484's jobs and current branch HEAD to identify exactly which stages passed, including whether the ARM64 APK was produced.

## 8. Current next steps — 2026-12-17

1. Resume from task branch HEAD `75f0bf1c8cb6d04f25c1014ae339d8762a3c072f`; check its exact GitHub Actions run #1925 (ID `50088217975`).
2. Run #1925 fully passed on SHA `75f0bf1c8cb6d04f25c1014ae339d8762a3c072f`: analyzer/focused 21, full Flutter 358, Android JVM 4, ARM64 APK, merged-manifest audit and artifact upload. Artifact ID `17133382573`; APK SHA-256 `f40b108dfee00aee2d5fcb1141a32034ac28ebf2a6038ee6ba38ba41e0bf8a18`.
3. After the exact-SHA APK is uploaded, inspect its ABI, package, SHA-256 and manifest; then update the existing board/master/consolidation/memory records.
4. Continue selective source tasks only after APK-01: camera file-picker revalidation, recording-store integrity, safe index replacement/deduplication, audio lifecycle, filter serialization, countdown and icon compatibility.
5. Install and verify on the target Android device. Separate CI evidence from real camera, microphone, orientation, recording, storage and ad-consent behavior.
6. Keep `main` and Google-camera-specific branches isolated; do not merge without explicit user approval.

## 9. Definition of done / release gate

Do not call the work complete merely because CI is green. Completion requires:
- Agreed Fixed-Center Highlight behavior matches the user's description.
- No duplicate/second scrolling system has been introduced.
- Settings are reachable and functional on supported screen sizes.
- Hindi and English, word grouping, font scaling, safe areas, and motion behavior are tested.
- Voice matching behaves correctly when enabled and does not interfere when disabled.
- Camera/recording remains optional and the reading-only mode works.
- Low-RAM behavior is acceptable on the target device.
- Relevant tests and Android ARM64 release build pass.
- Physical-device results are reported separately from CI results.
- User explicitly authorizes any merge to `main`.

---

## 10. Copy-ready master instruction for a new ChatGPT session

Continue Script Reading on `task/SR-2026-12-16-new-ui-feature-completion`; use `integration/unified-app-2026-12-14` as the target baseline and keep `main` unchanged. Read this memory, `DEVELOPER_WORK_BOARD.md`, `PROJECT_MASTER.md` and `BRANCH_CONSOLIDATION.md` before work. Use the approved new UI and one shared `ReaderSessionController`; do not merge old screens/controllers wholesale or create duplicate services. Inspect exact source/tests, make a small TDD change, run focused tests and exact-head CI, and distinguish CI from device evidence. Keep Android/low-RAM/local behavior as the immediate target. Update existing Markdown records concisely; do not create duplicate reports. No merge to `main` without explicit approval.

## 11. Continuation checkpoint — UI icons, typography, focus re-anchoring (2026-12-03)

**Latest active feature branch HEAD:** `87b9949c44e621cffc59ecee0db1e66c3d852e69`  
**Branch:** `feature/unified-reading-recording-modes`

### Verified changes after the earlier Run #484 checkpoint

- `06364585586b0f59dd82f19aeeb32355143e427f` — added a widget test asserting that the active word remains at the fixed focus lane while the reader index advances. This commit changes only the scrolling widget test.
- `44f1cfba485343d12ce4bcb3f0eaf8435f29a041` — added `flutter.uses-material-design: true` to `voice_reader_camera/pubspec.yaml`, because the active app uses Flutter Material `Icons.*` across its settings and controls. This explicitly bundles the Material icon font. No custom font family or extra font package was added.
- `49888e88b8774f7218171e19eb1bbbb2f6bbe649` — adjusted `ScrollingScriptView.didUpdateWidget`: moving the cursor within the same focus block no longer invalidates the focus layout and triggers an unnecessary re-anchor; line-height changes now invalidate/re-anchor because they change vertical geometry. Added a widget test for line-height re-anchoring and a narrow-screen Control Bar test.
- `87b9949c44e621cffc59ecee0db1e66c3d852e69` — extended the Control Bar widget test to assert all six Material icon glyph widgets are present.

### UI / typography / icon constraints reaffirmed

- Preserve the current Hindi labels and three-mode HomeScreen navigation; do not replace the active app entry point with the older camera-only entry point from another branch.
- Existing reading typography controls are font size (16–42), weight (Light/Normal/Medium/Bold), line spacing (1.1–2.2), plus Android system text scaling. No bundled font files or font-family selector currently exist in the active branch. Keep platform font fallback for Hindi/English unless a separate approved font-family requirement is made.
- The active branch currently uses Material icons. The old `feat/professional-tabler-icons` branch contains a reusable Tabler `AppIcons` map and 48x48 action button idea, but do not wholesale merge it: that branch is based on an older architecture and mixes unrelated UI/source changes. Its scrolling implementation reintroduces a background highlight behind the active word and applies large minimum tap targets to script words, both conflicting with the chosen text-only focus design. Any future icon migration must be selective, preserve Hindi labels, preserve the current mode navigation, and must not alter focus rendering or script layout.
- `settings_filter_sheet_test.dart` already covers 240x420, 360x800 and 800x600 viewports with large text scaling, as well as 1/2-line and focus-position controls. A new Control Bar compact-screen test now covers 240x420 at 2x text scale and its six action icons.

### CI state at checkpoint time — do not overstate

- Run #484 for commit `9aa0b774e1cb59c15599ca5b9e667f061143009e` completed successfully, including source analysis, unit tests, ARM64 release APK build and artifact upload. Artifact: `voice-reader-camera-arm64-apk`, run ID `47025173802`.
- Run #486 for `0636458...` was cancelled during ARM64 build after source analysis and unit tests had passed.
- Run #487 for `44f1cfb...` was cancelled while a later commit was pushed; source analysis and unit tests had passed before its ARM64 build was cancelled.
- Run #488 for `49888e8...` was observed in progress; no final conclusion or artifact was verified at the last check.
- Run #489 for current HEAD `87b9949...` was pending at the last check. Verify this run's job steps and artifact before claiming the latest code passes CI.
- Run #484's APK is built from an older commit and does not contain the later icon-font configuration or focus re-anchoring fix. Do not present it as the latest build.

### Immediate next steps

1. Check Run #488 and Run #489; confirm which one completed and ensure the latest HEAD `87b9949...` receives a full CI run including ARM64 APK and artifact upload. If no run exists for latest HEAD, trigger a normal push-based workflow through a meaningful source/test update rather than claiming validation.
2. If the new line-height test fails, inspect its exact assertion/log and correct the geometry behavior without changing the user's fixed-center design.
3. If the compact Control Bar test fails, fix wrapping/constraints while preserving Hindi labels, visible action labels, and accessible tap targets.
4. Continue focused compatibility tests for 240px width, large system text, Hindi/English and long tokens; distinguish widget tests from physical-device validation.
5. Keep the next UI review limited to typography and icons. Do not import the older Tabler branch wholesale. No physical Poco M6 5G test has been verified for these commits.
6. Keep all application work on `feature/unified-reading-recording-modes`; do not merge to `main` without explicit user authorization.


## 2026-12-06 — current consolidation instruction

- Current active branch is `integration/merge-readiness-fixes`; `main` must remain unchanged during consolidation.
- The user's current scope is backend/source architecture, duplicate and obsolete-code removal, tests and merge readiness only. Do not modify screens, widgets, layouts, icons, navigation or other UI source.
- Keep one implementation per responsibility, but do not collapse distinct capture modes: CameraX Normal Video, Camera2 Strict Live Matched Clips, Dual Camera and audio-only voice recording have different capture contracts.
- The old post-recording batch recognition route was removed as unreachable; live strict matching remains.
- Never mark the branch ready for `main` until exact-head CI is green and POCO device checks are completed. Do not merge to `main` without the user's explicit approval.

## 12. Current handoff — 2026-12-17

- Branch: `task/SR-2026-12-16-new-ui-feature-completion`; current CAM-01 code SHA `b079c3a478699c90cda8b6f7bf45214a64b5236f`; baseline APK code SHA `75f0bf1c8cb6d04f25c1014ae339d8762a3c072f`; Integration target `18cc95e707d3a8c0f7b08a1c367e889b059e0b17`; main `f04fefc5658334fd9e8fed213a4895e1662b36e7` remains unchanged.
- Run #1925 fully passed on code SHA `75f0bf1c8cb6d04f25c1014ae339d8762a3c072f`: 21 focused, 358 full Flutter and 4 JVM tests; ARM64 APK build, manifest audit and artifact upload also passed. Artifact ID `17133382573`; APK SHA-256 `f40b108dfee00aee2d5fcb1141a32034ac28ebf2a6038ee6ba38ba41e0bf8a18`.
- Script Book now rebuilds metadata from valid body files when the index is missing/corrupt; corrupt JSON is preserved. Three recovery tests passed. Safe atomic replacement and duplicate-row persistence are still open.
- 40 refs received graph-level dispositions; no wholesale branch merges. See `BRANCH_CONSOLIDATION.md`; board remains the only task ledger.
- CAM-01 picker-race implementation is committed and 361 Flutter tests pass; native JVM retry/new APK are pending. Device acceptance, recording-store integrity, audio lifecycle and advanced feature checks remain pending. Never label CI as physical-device verification.

