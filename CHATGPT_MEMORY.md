# ChatGPT Memory — Script-reading Project

> **Purpose:** This is the persistent project memory and operating prompt for ChatGPT or any AI coding agent working in this repository. Read this file before inspecting, planning, editing, testing, committing, or merging code. Treat the current repository state as authoritative when it differs from this document, and update this file when durable decisions or verified milestones change.

**Last updated:** 2026-12-03  
**Repository:** https://github.com/abhi952817-sudo/Script-reading  
**Default branch:** `main`  
**Active development branch:** `feature/unified-reading-recording-modes`

---

## 1. Mandatory instructions for every AI agent

1. Read this file first, then inspect the repository's current branch, HEAD commit, working tree, recent commits, workflow status, and relevant source/tests. Do not assume that a prior chat's state is still current.
2. Work on the existing active feature branch `feature/unified-reading-recording-modes`, unless the user explicitly changes that instruction. Do not silently create another implementation branch.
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

## 8. Current next steps — resume from here

1. Re-read this file and inspect current GitHub state. The branch may have advanced since the timestamp above.
2. Confirm run #484 job-by-job, especially Source Analysis, Unit Tests, ARM64 Release APK, and artifact upload. Download/inspect the artifact only if needed.
3. Check whether there are newer commits or CI runs before editing.
4. If run #484 is fully green and an APK artifact exists, report that precisely and proceed to the next planned compatibility task; do not re-fix the already corrected test.
5. Continue targeted review of Fixed-Center Highlight behavior and settings on narrow screens, large font/text scale, Hindi/English, long words, safe areas, keyboard, and orientation.
6. Build/install and test on the Poco M6 5G when a real device/test path is available. Clearly distinguish emulator/CI verification from physical-device verification.
7. Continue the user's agreed feature plan in small, testable steps: reading UX first, then optional voice matching and matched-segment recording integration, while preserving existing architecture and camera implementation.
8. Before each change, identify the exact files and reason; after each change, run the focused tests and relevant full CI. Keep a short record of commits, tests, and remaining work in this file when the state materially changes.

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

You are continuing development of the user's Script-reading repository. First read `CHATGPT_MEMORY.md` completely, then inspect the current GitHub repository state and the relevant sections of `REPOSITORY_AUDIT.md`. Work only on the existing branch `feature/unified-reading-recording-modes` unless the user explicitly directs otherwise. Preserve the single Fixed-Center Highlight system: the active word/group stays stationary in the focus zone while surrounding text moves upward smoothly; highlight only the word/group itself, with no full-width highlight strip. Do not create a second scrolling engine, duplicate features, compare with other apps, or perform repeated full audits. Prioritize compatibility, Hindi/English, low RAM, offline/local operation, and the Poco M6 5G target. Inspect before editing, make the smallest correct change, run focused tests, and verify CI/build results before claiming success. Do not wait idle for CI when independent safe work can continue. Keep Android first and iOS compatibility documented for later. Do not merge into main without the user's explicit authorization and the agreed release gate. Update this memory file whenever durable decisions, verified commits, CI outcomes, or next steps change. Clearly distinguish verified facts from assumptions and historical reports.
