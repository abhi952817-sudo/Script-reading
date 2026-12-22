# Script-reading — Master Branch Audit Report

> **Historical snapshot notice (2026-12-06):** This is the November 30 audit snapshot, not a current branch-state report. Use `BRANCH_CONSOLIDATION.md` for the latest selected code paths and outstanding risks. No current source behavior should be inferred from this historical audit without checking the integration branch.


**Audit date:** 2026-11-30  
**Repository:** abhi952817-sudo/Script-reading  
**Application:** Flutter app in voice_reader_camera/  
**Audit mode:** Source-level review of six branches; no code fixes or merges were performed during these audits.  
**Report branch:** docs/audit-report-2026-11-30  
**Report status:** Initial consolidated audit snapshot. Update this file as fixes and tests are completed.

---

## 1. Project decisions and audit rules

1. Android is the first release target. iOS is a later release target, but both platforms are reviewed now so that avoidable platform-specific design mistakes are not carried forward.
2. Keep three implementation categories separate:
   - **Android Release:** Android-only build, permission, storage, native integration and device issues.
   - **iOS Future Release:** iOS project setup, permissions, native integrations, assets and device testing.
   - **Shared Flutter:** UI, state, matching, persistence, lifecycle and package-level issues that can affect both platforms.
3. Also track Icons/UI/UX, security/privacy, automated tests, physical-device tests and build status.
4. A code-level observation is marked **Confirmed in source** only when the checked source supports it. Runtime consequences remain **Device test required** unless reproduced on a device.
5. A successful CI run for an older commit does not count as a pass for a newer branch head.
6. Do not merge a branch into main until the useful changes are selected, all accepted fixes are completed, current-head CI passes and required Android device tests pass. iOS implementation can follow the Android release, but all iOS gaps remain recorded.
7. Do not delete or archive branches until the final branch comparison and preservation decision are complete.

## 2. Audit outcome at a glance

| Branch | Audited head | Relation to main at audit | Scope / summary | CI evidence |
|---|---|---|---|---|
| main | 0dd564c05c4c4f35a706bcde12edc6577c1200ff | Baseline | Original camera-reader flow; basic controls and local code | Run 46260681150 passed at the audited main head |
| feat/complete-app-icons-launcher | 9dba364ad1b51d25223e30e971f8d50ba624b03e | 13 ahead, 0 behind; 10 changed files | Launcher generator, camera/speech controls, save/share and icon coverage | Run 46335884524 was still in progress at the time of that audit; do not assume its final result |
| feat/universal-reading-modes | a6f41c3ea5c029da54fe699b09f01f69a10e1ab8 | 144 ahead, 0 behind; 28 changed files | Three reading modes, Focus Line, stronger session/storage/recording and video-filter flow | Run 46333569679 passed all listed steps |
| fix/flutter-analyzer-camera-speech | 7f3b0192de0454d90d05b366bad3987bbc4dc5e1 | 96 ahead, 1 behind; 23 changed files | Older combined Camera/Voice path with local recording library | Run 46259893262 passed on older head e2f6a341850815c65b933cac66549680aa92e270; current head is 4 commits newer |
| fix/flutter-ci-analysis | 36bdd24f3c6a85ac4f6bd90a288904a78cd2fb35 | 0 ahead, 1 behind; no unique changed files | Stale CI/source snapshot; incomplete Flutter host setup | No run found for this branch in the queried run list |
| fix/poco-hyperos2-speech-controls | 7aa161ba0e70860c78a8be5b4dac6bcb51b31682 | 10 ahead, 0 behind; 7 changed files | POCO/HyperOS speech controls, network-recognition opt-in, responsive control bar and launcher script | Run 46278590283 passed on older head 3b46d681d07f661e58d90ce5177bab76e18f0e5c; current head is 3 commits newer |

**PR status snapshot**
- PR #1 for fix/flutter-analyzer-camera-speech is closed and merged, but it merged an earlier head; the current branch has later commits.
- PR #2 for fix/poco-hyperos2-speech-controls is closed and not merged.
- PR #3 for feat/complete-app-icons-launcher was open at its audit snapshot.
- PR #4 for feat/universal-reading-modes was open at its audit snapshot.
- No merge is authorized by this report.

## 3. Android Release — consolidated findings

### 3.1 main

- **M-001 — iOS platform scaffolding is absent:** Xcode project, Podfile and complete Runner configuration were not present in the inspected tree. The presence of Info.plist alone is not a complete iOS app project. **Blocker for iOS; confirmed in tree.**
- **M-002 — Android-only CI:** workflow checks Flutter, tests and Android ARM64 APK; no iOS build or test stage. **High for future iOS; confirmed in workflow.**
- **M-003 — Android-only bootstrap:** bootstrap generates Android host scaffolding, not iOS. **High for future iOS; confirmed in script.**
- **M-004 — Settings icon coverage:** settings controls including typography, opacity, line spacing, voice matching, language, front camera and filters lacked consistent icons in the base branch. **Low; confirmed in UI.**
- **M-005 — launcher resources:** launcher icon reference existed, but a complete custom launcher generation flow was not present in the base bootstrap. **Medium; source review.**
- **M-006 — recording playback progress:** player progress UI needed a live controller listener in the parent screen. **Medium; code review finding, runtime verification required.**
- **M-007 — voice-follow scrolling:** verify that the active word remains visible and is centered smoothly during recognition. **Medium; device test required.**
- **M-008 — camera/voice runtime:** camera, microphone, speech permissions, recording and lifecycle require physical-device tests. **High; not tested in audit.**

### 3.2 feat/complete-app-icons-launcher

- **B-001 — Playback progress refresh:** the reviewed playback progress UI did not have the required parent-level listener in that branch snapshot. **Medium; code review finding.**
- **B-002 — incorrect startup wording:** Network Recognition could be enabled while the initial screen text still said offline voice recognition was starting. **Low; confirmed in source.**
- **B-003 — README stale:** documentation did not describe the optional network-recognition mode. **Low; confirmed.**
- **B-004 — Android/Google-specific wording:** network speech description was tied to Android/Google wording, which should not be copied into shared cross-platform UI. **Medium; confirmed.**
- **B-005 — automated coverage gap:** new camera switch, network speech, save/share and related UI flows lacked dedicated automated screen/integration tests. **Medium; coverage gap.**
- **B-006 — mixed-language UI:** English and Hindi controls were mixed without a complete language/localization choice. **Low; confirmed in source.**
- **B-007 — launcher appearance:** generated launcher resources need visual verification on real launchers, masks and device sizes. **Medium; device test required.**
- The branch has useful launcher generation and broader screen/control icons. Keep its unique launcher work for comparison with the universal branch; do not merge the branch wholesale.

### 3.3 feat/universal-reading-modes

**Strongest feature baseline found during this audit**, subject to fixes and device tests.

- **A-031 — provider-specific error wording:** speech errors mention Google Speech Services even though the app should communicate provider-neutral status where possible. **Low; source-level finding.**
- **A-032 — Focus Line layout:** verify current-line centering, line sizing, auto-scroll rate, long Hindi words, punctuation and narrow screens on actual phones. **Medium; device test required.**
- **A-033 — Hindi/English recognition:** verify real speech, accents, pauses, skipped words and recognition corrections with actual providers. **High; device test required.**
- **A-034 — camera operations:** test lens switch, permission denial, recording start/stop and audio/video synchronization on physical devices. **High; device test required.**
- **A-035 — Simple Reading:** test long scripts, manual scroll, pause/resume, Focus Line and background/resume behavior. **Medium; device test required.**
- **A-036 — recording/export:** test large videos, interrupted export recovery, unsupported codecs, playback, share and delete. **Medium; device test required.**
- **A-037 — widget/integration coverage:** core Reading Screens, Focus Line and Camera UI still need widget/integration tests. Existing unit tests are not a replacement. **Medium; coverage gap.**
- Positive source findings: separate Simple Reading, Voice Reading and Camera Recording screens; common session/settings layer; interim preview separated from confirmed cursor; Hindi/English normalization tests; file-copy verification; recording file store; camera operation serialization; playback progress listener; filter export with original-file fallback; consistent settings icons.
- Android CI run 46333569679 passed project generation, dependency install, analyze, unit tests, ARM64 APK build and artifact upload.

### 3.4 fix/flutter-analyzer-camera-speech

- **C-001 — Interim speech advances confirmed position:** teleprompter callback ignores the isFinal flag and calls the controller for interim and final updates in the same way. **High; confirmed in source.**
- **C-002 — skipped-word logging:** controller can log every token between old and new cursor even if the recognizer skipped a token. **High; confirmed in source.**
- **C-003 — playback progress:** playback controller listener is missing, so slider/time do not refresh continuously during playback. **Medium; confirmed in source.**
- **C-004 — synchronous file sorting:** recording list uses statSync; file races and larger collections may block the UI or throw during refresh. **Medium; confirmed in source.**
- **C-005 — recording persistence verification:** cache-to-documents copy has no partial-file write, byte-length verification or source cleanup. **Medium; confirmed in source.**
- **C-006 — async controller lifecycle:** controller initialization and async operations can notify after the screen/controller has been disposed. **Medium; lifecycle risk confirmed in source.**
- **C-007 — camera operation serialization:** camera initialize/start/stop/dispose actions are not protected by a service-level operation queue. **Medium; race test required.**
- **C-008 — approximate auto-scroll:** scroll position is estimated from cursor progress rather than locating the actual current word. **Medium; confirmed in source.**
- **C-009 — small-screen controls:** five controls are placed in a single Row, creating overflow risk on narrow phones. **Medium; device test required.**
- **C-010 — preview crop:** BoxFit.cover can crop camera preview edges. **Low; confirmed in source, device visual test required.**
- **C-011 — preview-only effects:** filters affect the live preview but not the saved video. **Medium; confirmed in source and README.**
- **C-012 — backup policy:** Android manifest does not explicitly set allowBackup=false; decide and test what local scripts/settings/recordings should be backed up. **Medium; policy review required.**
- **C-013 — runtime validation:** permissions, camera/speech lifecycle, background/resume, and recording sync still need device testing. **High; not tested.**
- CI run 46259893262 passed on older commit e2f6a341850815c65b933cac66549680aa92e270. Current head has four later commits, so current-head CI remains required.

### 3.5 fix/flutter-ci-analysis

This branch has no unique commits ahead of main and is one commit behind. It is a stale snapshot rather than an independently useful fix branch.

- **E-001 — Hindi normalization failure:** regex [^a-zA-Z0-9\\s] strips Devanagari characters, so Hindi normalized tokens become empty and Hindi speech matching cannot work as intended. **Critical; confirmed in source.**
- **E-002 — missing camera import:** CameraBackgroundView references CameraController/CameraPreview while the inspected file did not import camera.dart. **High; source-level compile risk.**
- **E-003 — permission over-prompting:** initialization requests camera, microphone and speech permissions together on app opening, rather than requesting each only when its feature is started. **High; confirmed in source.**
- **E-004 — silent no-camera handling:** camera service returns without a clear status when no camera is found. **Medium; confirmed.**
- **E-005 — recording state may be reported before start confirmation:** screen updates UI without verifying the recording actually started. **High; confirmed.**
- **E-006 — speech errors hidden:** initialization and recognition errors do not consistently reach the UI. **High; confirmed.**
- **E-007 — false listening state:** UI can remain in listening state when recognition has not actually started. **Medium; confirmed.**
- **E-008 — interim/final handling:** final flag is not used to protect confirmed progress. **High; confirmed.**
- **E-009 — approximate scroll position:** cursor progress is converted to a proportional scroll offset rather than revealing the active word. **Medium; confirmed.**
- **E-010 — temporary recording path:** stopped video is returned from plugin temporary storage without durable app-private copy. **High; confirmed.**
- **E-011 — no complete recordings library:** saved list, playback, share and delete are absent from that branch snapshot. **Medium; confirmed.**
- **E-012 — no local persistence layer:** saved script/settings persistence is absent from the inspected source. **Medium; confirmed.**
- **E-013 — fixed-width controls:** control bar uses one Row and may overflow on narrow devices. **Medium; device test required.**
- **E-014 — preview crop:** BoxFit.cover can crop camera preview. **Low; confirmed.**
- **E-015 — lifecycle handling:** camera and speech lifecycle/background-resume management is incomplete. **High; confirmed.**
- **E-016 — preview-only filters:** filter affects preview, not encoded saved video. **Medium; confirmed.**
- **E-017 — speech service query:** manifest lacks the speech RecognitionService query declaration used by later branches. **Medium; Android compatibility review required.**
- **E-018 — launcher resources:** launcher icon reference exists but custom launcher resource assets were not present in this branch tree. **Medium; confirmed in tree.**
- CI has no Android APK build/artifact step and can skip tests if the test directory does not exist. No test directory was found in the audited tree. The README describes this snapshot as source/config files rather than a complete generated Flutter platform project.
- **Disposition:** keep for historical reference until all branch decisions are complete; no unique changes warrant a standalone merge.

### 3.6 fix/poco-hyperos2-speech-controls

- **P-001 — Interim speech advances confirmed cursor:** teleprompter callback discards isFinal and forwards every result as a confirmed transcript. **High; confirmed in source.**
- **P-002 — Google-specific status:** speech service error text assumes Google Speech Services, instead of a provider-neutral message. **Low; confirmed in source.**
- **P-003 — wrong startup text:** UI says “Starting offline voice recognition” even when network recognition is enabled. **Medium; confirmed in source.**
- **P-004 — microphone permission sequence:** camera service initializes CameraController with enableAudio=true while initial camera setup requests only Camera permission. This may initialize audio capture before explicit microphone permission. **High; permission/device behavior must be reproduced on devices.**
- **P-005 — unsafe delete path check:** RecordingLibraryService validates only a string prefix and does not resolve the selected file and parent directory to canonical paths or reject symlinks. The check does not prove that the target is inside the recordings directory; traversal/symlink containment must be tested and replaced with canonical-path validation. **High; unsafe validation pattern confirmed, exploitability/device regression test required.**
- **P-006 — synchronous recording sort:** statSync is used during recording-list sorting. **Medium; confirmed in source.**
- **P-007 — unverified recording copy:** copied recording is not checked for expected byte length and source cleanup is not handled. **Medium; confirmed in source.**
- **P-008 — playback progress listener:** VideoPlayerController listener is absent, so playback position/time will not refresh continuously. **Medium; confirmed in source.**
- **P-009 — approximate scrolling:** scroll offset is estimated by token count and total scroll distance rather than positioning the active word. **Medium; confirmed in source.**
- **P-010 — camera operation races:** lifecycle operations are queued in the screen, but CameraRecorderService itself does not serialize all camera operations; settings-driven lens changes can overlap lifecycle events. **Medium; race/device test required.**
- **P-011 — async controller lifecycle:** controller lacks a disposed guard around async initialization/persistence callbacks. **Medium; lifecycle test required.**
- **P-012 — filter recording mismatch:** README states camera colour filters only affect preview, not the saved MP4. **Medium; confirmed in README.**
- **P-013 — UI language consistency:** control bar labels are Hindi while settings, status and most screen labels are English. **Low; confirmed in source.**
- **P-014 — small-screen/responsive behavior:** control bar uses Wrap, which is better than the old single Row, but test on POCO/HyperOS screen sizes, font scaling and landscape is still required. **Medium; device test required.**
- **P-015 — backup/privacy policy:** Android manifest does not explicitly state backup policy. Decide if scripts/settings and recordings must be excluded. **Medium; policy review required.**
- **P-016 — current-head CI:** run 46278590283 passed on 3b46d681d07f661e58d90ce5177bab76e18f0e5c. Current head is 3 commits newer; current-head CI must be rerun.
- Positive findings: network recognition is an explicit opt-in and defaults to false; selected speech locale and network option are persisted; control bar uses responsive Wrap; language choices include Hindi India, English India and English US; launcher generator has a later newline-escaping correction.
- PR #2 is closed and not merged. Keep branch unmerged pending cross-branch selection and fixes.

---

## 4. iOS Future Release — consolidated findings

All six inspected branches contain at most the iOS Runner Info.plist snippet in the inspected tree. No complete iOS platform host was found in any branch snapshot.

- **IOS-001 — Xcode project missing:** no complete Runner.xcodeproj/project workspace and associated build settings. **Blocker; confirmed in trees.**
- **IOS-002 — Podfile/platform host missing:** no complete iOS dependency and CocoaPods project setup. **Blocker; confirmed in trees.**
- **IOS-003 — iOS CI missing:** no iOS simulator build/test workflow. **High; confirmed in workflow.**
- **IOS-004 — speech verification missing:** Hindi and English speech recognition, on-device/network choice, interim/final behavior and provider availability need iOS implementation and device tests. **High; not tested.**
- **IOS-005 — camera/audio verification missing:** permission prompts, front/back camera, microphone, recording, interruption and background/resume need iOS implementation and device tests. **High; not tested.**
- **IOS-006 — video filter exporter missing:** universal-reading-modes contains an AndroidX Media3 MethodChannel implementation; an iOS-native equivalent does not exist in the inspected tree. **High for feature parity; confirmed.**
- **IOS-007 — AppIcon/launch assets missing:** iOS AppIcon catalog and launch-screen configuration were not present in the inspected tree. **Medium; confirmed.**
- **IOS-008 — file and share verification missing:** TXT picker, local recordings, video playback and share behavior need iOS-specific verification. **Medium; not tested.**
- **IOS-009 — platform permission strings:** Info.plist includes Camera, Microphone and Speech Recognition usage descriptions, but strings and request timing still need iOS user-flow review. **Medium; partial configuration present.**

The Android app can be completed first, but shared Flutter APIs should not hardcode Android-specific labels, file paths, native channels or permission assumptions.

## 5. Shared Flutter issues and preferred implementation direction

### 5.1 Shared code patterns to fix or retain

1. Prefer universal-reading-modes for the shared session, interim/final cursor model, word anchoring, camera queue, verified recording store and recording export fallback, after tests and review.
2. Ensure confirmed voice progress advances only from final/corrected recognition results. Interim recognition must remain a visual preview.
3. Only log tokens that the matcher actually matched; do not fill skipped words into the log range.
4. Use exact current-word/line anchors for auto-scroll instead of a proportion of token count.
5. Protect async controller operations after dispose.
6. Serialize camera initialize, switch, recording stop and dispose operations in one service-level queue.
7. Save recordings using a partial file, verify size/validity, atomically rename and only then clean up the temporary source.
8. Resolve canonical file paths and reject symlinks/traversal when deleting recordings. Do not rely only on startsWith().
9. Add a video-player listener and remove it during dispose.
10. Keep provider-neutral speech status messages. Make the user-facing status accurately reflect the selected on-device/network option.
11. Request camera and microphone permissions only when the user starts the feature that needs them. A silent camera preview should not initialize audio capture before microphone permission.
12. Ensure controls use responsive layouts and are accessible with tooltips/semantics and readable labels.
13. Keep filters and export capability claims accurate: preview-only effects must not be described as saved-video effects.
14. Sanitize persisted settings and test corrupted/legacy values.

### 5.2 Suggested base selection

- **Preferred feature baseline:** feat/universal-reading-modes, because it has the broadest set of reading modes and the strongest source-level improvements.
- **Selective additions:** compare launcher generation from feat/complete-app-icons-launcher and responsive speech controls from fix/poco-hyperos2-speech-controls.
- **Historical/reference branches:** fix/flutter-analyzer-camera-speech and fix/flutter-ci-analysis should not be merged wholesale.
- **Do not merge the 144-commit universal branch wholesale without file-level review.** Pick and validate the required features in small, testable changes.

This is a recommendation from source review, not merge approval.

## 6. Icons and UI/UX inventory

| Area | Base / older branches | Better coverage found in | Remaining work |
|---|---|---|---|
| Launcher | Android icon reference only / generator absent in main | feat/complete-app-icons-launcher; universal bootstrap; poco bootstrap | Visual verify adaptive mask, legacy size, contrast and iOS AppIcon later |
| Reading | File, book, scroll, pause/play | universal-reading-modes | Standardize tooltips, labels and sizes |
| Voice | Mic/mic-off, graphic equalizer, language | universal-reading-modes and poco branch | Provider-neutral status, accessibility labels |
| Camera | Video, camera switch, front camera | universal-reading-modes and poco branch | Consistent camera states and permission guidance |
| Recordings | Play, refresh, share, delete | universal-reading-modes | Add progress listener, test file errors and empty states |
| Settings | Font, opacity, line spacing, look-ahead, language, network, camera, filter | universal-reading-modes and poco branch | Consistent alignment, localization, help text and semantics |
| Responsive controls | Older fixed Row | universal-reading-modes and poco branch Wrap | Device testing in portrait/landscape, small width and large text |

No icon set is accepted as final solely because the icon source exists; test visual clarity and interaction on real Android devices.

## 7. Test and release gates

### Android first release — required before merge/release

- Run Flutter analyze and all unit tests on the exact candidate commit.
- Build ARM64 release APK on the exact candidate commit.
- Add widget tests for Home, Simple Reading, Voice Reading, Camera controls, Settings and Saved Recordings.
- Add regression tests for interim/final voice results, skipped-word logs, disposed async callbacks, path traversal/symlink deletion, file-copy verification and camera operation serialization.
- Test Hindi and English recognition with actual speech providers and real scripts, including punctuation, pauses, skipped words, long text and correction of interim transcripts.
- Verify Focus Line and normal scrolling, word centering, manual tap-to-jump, speed adjustment and end-of-script behavior.
- Verify camera preview, permissions denied/granted, front/back switch, audio/video recording, background/resume and audio/video sync.
- Verify recording storage, interrupted saves, playback progress, seek, share and delete.
- Test POCO/HyperOS 2 and at least one other Android device/screen size; include narrow screen, landscape and increased font scale.
- Review local storage backup/privacy policy and make it explicit in Android configuration.

### iOS later release — required before iOS release

- Generate/commit full iOS Runner/Xcode/Podfile configuration.
- Build on macOS/Xcode and test iOS simulator plus physical iPhone.
- Complete permission declarations and prompts for camera, microphone and speech recognition.
- Verify speech locale support, camera capture, video playback, file picking, document storage, share sheet and filter export.
- Add iOS AppIcon and Launch Screen assets.
- Add iOS CI after the platform host project exists.

## 8. Current audit state

- Six branch source audits completed.
- No feature branch was merged during these audits.
- No code fixes were performed during these audits.
- This report is an audit record, not a claim that listed bugs have already been fixed.
- Physical Android tests were not executed as part of this source-only audit. iOS builds and device tests were not executed.
- Branch heads and CI states can change; refresh exact refs before every future fix, test or merge.

**Next workflow:** consolidate issues into a fix plan, select the best implementation for each file, apply small fixes on a dedicated working branch, run current-head CI, then test on Android devices. Keep iOS tasks separately tracked for the later iOS phase.


---

## 9. Second-pass completeness review (2026-11-30)

This section was added after re-reading the complete saved report and refreshing all six Git trees. It clarifies what was actually present in each snapshot, identifies omissions in the first summary, and prevents source-review findings from being mistaken for executed tests.

### 9.1 Refreshed branch heads and tree coverage

All six branch heads still matched the audited SHAs at the time of this second pass. All six recursive Git trees returned `truncated=false`.

| Branch | Current head verified | Files in tree | Dart files | Test files | Platform files found |
|---|---|---:|---:|---:|---|
| main | 0dd564c05c4c4f35a706bcde12edc6577c1200ff | 30 | 18 | 4 | AndroidManifest.xml; iOS Runner/Info.plist |
| feat/complete-app-icons-launcher | 9dba364ad1b51d25223e30e971f8d50ba624b03e | 30 | 18 | 4 | AndroidManifest.xml; iOS Runner/Info.plist |
| feat/universal-reading-modes | a6f41c3ea5c029da54fe699b09f01f69a10e1ab8 | 38 | 23 | 7 | AndroidManifest.xml; iOS Runner/Info.plist |
| fix/flutter-analyzer-camera-speech | 7f3b0192de0454d90d05b366bad3987bbc4dc5e1 | 30 | 18 | 4 | AndroidManifest.xml; iOS Runner/Info.plist |
| fix/flutter-ci-analysis | 36bdd24f3c6a85ac4f6bd90a288904a78cd2fb35 | 22 | 15 | 0 | AndroidManifest.xml; iOS Runner/Info.plist |
| fix/poco-hyperos2-speech-controls | 7aa161ba0e70860c78a8be5b4dac6bcb51b31682 | 30 | 18 | 4 | AndroidManifest.xml; iOS Runner/Info.plist |

**Important interpretation:** finding `AndroidManifest.xml` and `ios/Runner/Info.plist` does not mean the Android Gradle/Xcode native host projects are complete. The checked trees did not contain a complete Android Gradle host or iOS Xcode/Podfile host. Bootstrap scripts generate Android host scaffolding. iOS remains a future platform setup task.

### 9.2 Exact source inventory checked

The following shared source areas exist in main and most feature branches and were part of the source audit:

- App entry and state: `lib/main.dart`, `lib/controllers/reader_session_controller.dart`.
- Models: `lib/models/reader_settings.dart`, `recording_session.dart`, `script_token.dart`.
- Services: `camera_recorder_service.dart`, `local_app_storage.dart` (absent in fix/flutter-ci-analysis), `recording_library_service.dart` (absent in fix/flutter-ci-analysis), `script_loader_service.dart`, `speech_controller_service.dart`, `voice_matcher_service.dart`.
- UI screens: `teleprompter_camera_screen.dart`; `saved_recordings_screen.dart` (absent in fix/flutter-ci-analysis).
- UI widgets: `camera_background_view.dart`, `scrolling_script_view.dart`, `session_control_bar.dart`, `settings_filter_sheet.dart`.
- Text utility: `utils/text_normalizer.dart`.
- Project/configuration: `pubspec.yaml`, `README.md`, `.github/workflows/dart.yml`, Android `AndroidManifest.xml`, iOS `Info.plist`, and `tool/bootstrap_android.sh`.

Additional files unique to `feat/universal-reading-modes`:
- `lib/services/recording_file_store.dart`
- `lib/services/video_filter_export_service.dart`
- `lib/ui/screens/home_screen.dart`
- `lib/ui/screens/simple_reading_screen.dart`
- `lib/ui/screens/voice_reading_screen.dart`
- `test/reader_settings_test.dart`
- `test/recording_file_store_test.dart`
- `test/video_filter_export_service_test.dart`

The old `fix/flutter-ci-analysis` snapshot lacks the local storage service, recording library service, saved-recordings screen and test directory found in the other audited branches. This is a source-tree comparison, not a claim that these features could never be added.

### 9.3 Exact automated test inventory

- **main, feat/complete-app-icons-launcher, fix/flutter-analyzer-camera-speech, fix/poco-hyperos2-speech-controls** each contain:
  - `reader_session_controller_test.dart`
  - `recording_library_service_test.dart`
  - `text_normalizer_test.dart`
  - `voice_matcher_service_test.dart`
- **feat/universal-reading-modes** additionally contains:
  - `reader_settings_test.dart`
  - `recording_file_store_test.dart`
  - `video_filter_export_service_test.dart`
- **fix/flutter-ci-analysis** contains no `test/` files in its tree.

Presence of a test file is not proof that every relevant case is tested. The audit report's missing regression coverage list remains applicable: interim/final correction, skipped words, lifecycle after dispose, permission denial, camera races, path traversal/symlink containment, partial file copy, video playback listener, UI overflow, and actual device recognition/camera/video behavior.

### 9.4 Corrections to first-pass report categorization

1. In Section 3.1, M-001 through M-003 are **platform/iOS readiness findings**, not Android defects. They remain in the report as cross-platform planning findings but must be classified under iOS/Future Platform Readiness when creating the implementation backlog.
2. The report records that main contains four unit-test files. Do not interpret the main baseline as having no tests.
3. The iOS `Info.plist` exists in all six branch trees, but no complete iOS native project was found. Permission-description entries alone do not prove that the iOS app can build or that the permissions work correctly.
4. The Android manifest exists in all six branch trees, but it is not a complete Android project. Android bootstrap generation and a successful generated APK CI run are separate evidence and must be recorded separately.
5. A branch CI success is attached only to its exact tested SHA. The current branch head must be tested again whenever it differs from the tested SHA.

### 9.5 Items deliberately not marked as proven bugs

The following remain open verification tasks, not confirmed defects:
- Whether camera Preview crop is visually unacceptable on target devices.
- Whether the five-control bar actually overflows on every small-screen device; source layout creates a risk, device test decides.
- Whether the audio permission initialization sequence fails on specific Android/HyperOS versions.
- Whether recording path traversal can be exploited in practice; the string-prefix-only validation is insufficient, but canonical path and symlink regression tests must demonstrate containment.
- Whether camera lifecycle races reproduce under rapid user interaction/background-resume.
- Whether speech matching is accurate for real Hindi/English accents, pauses, noisy rooms and provider-specific recognition corrections.
- Whether preview filters should also be rendered into saved video; this is a product requirement decision, not automatically a defect.
- Whether Android backup should be disabled completely or use selective data-extraction rules; choose a policy based on what user data should survive device migration.

### 9.6 Further audit work still required before calling the audit exhaustive

The first six passes were repository source reviews, not full platform QA. To make the eventual release audit exhaustive, a follow-up verification pass must include:
- Read and compare the full `pubspec.yaml`, Android manifest, bootstrap script and CI workflow for every candidate branch, including exact plugin versions and minimum SDK constraints.
- Check every icon reference against actual assets/font glyphs, including launcher adaptive/legacy assets, accessibility labels, tooltip text, theme contrast and localization.
- Inspect all Android generated Gradle files after bootstrap, application ID, signing configuration, min/target SDK, cleartext/network policy, backup/data-extraction rules, exported components and manifest merge output.
- Inspect native camera/speech/media plugin support and minimum OS/device requirements.
- Run current-head Flutter analyze, unit tests and ARM64 APK build for every branch proposed for use.
- Run Android physical-device test matrix, including POCO/HyperOS 2, permission denied/re-enabled, app background/resume, camera switch, recording interruptions, playback seek/share/delete, small display, landscape and large text.
- For iOS later: generate full Xcode/Podfile host, verify plugin support and permission strings, then run macOS/Xcode build, simulator tests and physical iPhone tests.
- Add test evidence (workflow run URL/ID, exact SHA, device model/OS, test case and result) to each issue as it is resolved.

**Audit completeness status:** the six branch trees and primary Dart feature sources have been inventoried and the first-pass findings consolidated. This is a substantially expanded source-audit report, but it is **not yet a complete runtime/security/platform release certification**. Keep all unexecuted tests marked pending.

### 9.7 Issue status vocabulary

Use these exact status meanings in future updates:
- **Confirmed in source:** the inspected code/configuration directly shows the issue or missing safeguard.
- **Reproduced:** the failure was observed in a repeatable test, with steps and environment recorded.
- **Test pending:** plausible risk or required behavior not yet executed.
- **Fixed in branch:** code change committed to a named branch and SHA.
- **Verified fixed:** regression test and relevant CI/device test pass on the exact fix SHA.
- **Accepted limitation:** product decision documented with rationale and owner.
- **Not applicable:** only after the relevant platform/feature scope is confirmed absent.

Never change a status to fixed based only on code appearance or a successful test from a different commit.


---

## 10. Android release audit refresh — current candidate review (2026-11-30)

This refresh revisited the current heads of all six implementation branches, inspected the current three-mode candidate `feat/universal-reading-modes` at `a6f41c3ea5c029da54fe699b09f01f69a10e1ab8`, checked its Android manifest, bootstrap generator, Flutter dependencies, camera/speech/storage/view code, and test inventory, and refreshed PR/CI state. This section is the working Android backlog. It does not authorize a merge or claim that device testing has happened.

### 10.1 Fresh repository and CI status

- Branch heads are unchanged from the previous inventory. Main is `0dd564c05c4c4f35a706bcde12edc6577c1200ff`; universal-reading-modes is `a6f41c3ea5c029da54fe699b09f01f69a10e1ab8`; complete-app-icons-launcher is `9dba364ad1b51d25223e30e971f8d50ba624b03e`; analyzer-camera-speech is `7f3b0192de0454d90d05b366bad3987bbc4dc5e1`; flutter-ci-analysis is `36bdd24f3c6a85ac4f6bd90a288904a78cd2fb35`; poco-hyperos2-speech-controls is `7aa161ba0e70860c78a8be5b4dac6bcb51b31682`.
- PR #3 (icons/launcher) and PR #4 (three reading modes) are still open and unmerged. PR #1 is merged at an older commit; PR #2 is closed and unmerged.
- CI run **46333569679** passed on the exact universal-reading-modes head. Its job completed clean Android project generation, dependency installation, Flutter analyze, unit tests, ARM64 release APK build and artifact upload. CI run **46335884524** also passed all those steps on the exact complete-app-icons-launcher head.
- These CI results prove analysis, the existing unit-test suite and APK compilation for those SHAs. They do not prove Android permission dialogs, actual speech-provider behavior, camera hardware, audio/video synchronization, native Media3 output quality, accessibility, or layout on a physical handset.
- The universal-reading-modes tree has seven test files. The tests are unit/service/model tests; no `integration_test/` or screen-level widget-test suite was found in the inspected tree.
- The root `.gitignore` contains the global pattern `*.lock` at line 3. No `pubspec.lock` is committed. This means the Flutter app's resolved package versions are not locked in the repository.

### 10.2 P0 — release identity and distribution gates

These are release-readiness decisions/gates, not claims that the debug/test APK currently fails to compile.

| ID | Finding | Evidence / status | Required action |
|---|---|---|---|
| AND-001 | Production signing and store-release packaging are not configured in the checked-in workflow. CI builds an ARM64 APK but does not configure a production keystore, signing secrets, or an Android App Bundle. | `.github/workflows/dart.yml:46-54`; no production signing setup is present in the inspected repository tree. **Release gate; not tested.** | Decide distribution target (direct APK or Play Store). For Play Store, add protected signing secrets and a separately gated signed AAB/release workflow. Never commit the keystore or passwords. |
| AND-002 | Final application ID/package identity is generated from the generic `com.voicereader` organization and `voice_reader_camera` project name. Ownership and uniqueness have not been confirmed. | `tool/bootstrap_android.sh:7`. **Release decision required.** | Choose and reserve the final stable package ID before publishing. Do not change it after public release without a migration plan. |
| AND-003 | Target SDK is inherited from the installed Flutter template instead of being explicitly reviewed and pinned by this project. The bootstrap currently edits minSdk and compileSdk only. | `tool/bootstrap_android.sh:45-50`. **Configuration gap; final merged Gradle/manifest not captured in the repository.** | Pin the supported Flutter/Android SDK toolchain and explicitly verify minSdk, targetSdk, compileSdk, AGP, Gradle and generated merged manifest against the release requirements at release time. |

### 10.3 P1 — core function, safety, reliability and performance

| ID | Finding | Evidence / status | Required action |
|---|---|---|---|
| AND-004 | Final voice matching accepts prefix matches in both directions. A spoken longer word can therefore confirm a shorter script word with the same beginning (for example, a distinct word beginning with the script token). Interim partial matching and final confirmed matching use the same matcher. | `lib/services/voice_matcher_service.dart:30-32`. **Confirmed in source; false-positive regression test missing.** | Separate interim preview matching from final confirmation. Final results should use strict/token-boundary rules or a tested confidence policy. Add positive and negative Hindi/English regression tests. |
| AND-005 | Camera lifecycle work has no single foreground-state guard. Camera reinitialization can be triggered by a pending permission/recording operation while a lifecycle callback is disposing the camera; the post-stop silent-preview restore checks `mounted` but not whether the app is foregrounded. | `lib/ui/screens/teleprompter_camera_screen.dart:76-111, 204-265`. **Missing guard confirmed; race reproduction pending.** | Track app foreground state and gate camera initialization, microphone capture, recording start and preview restoration. Serialize both lifecycle and user actions; add lifecycle/permission-race tests. |
| AND-006 | Camera and microphone permission denial is shown as a message only. Permanently denied/restricted states do not provide a direct route to Android App Settings or a clear recovery path. | `teleprompter_camera_screen.dart:51-55, 116-123`; `voice_reading_screen.dart:24`. **Confirmed in source.** | Distinguish denied vs permanently denied; show a permission explanation and an explicit Open App Settings action. Test deny-once, deny-permanently, revoke-in-settings and grant-again. |
| AND-007 | If the requested front/back lens does not exist, camera selection silently chooses `cameras.first` while the stored setting can still say the other lens is selected. | `lib/services/camera_recorder_service.dart:45-56`. **Confirmed in source; uncommon-device behavior needs device test.** | Return the actual selected lens to the UI, update the setting, and show a clear fallback message. Test devices with only one camera. |
| AND-008 | The app passes hard-coded locale IDs to the speech provider without first querying which locales and on-device recognition modes the installed provider actually supports. Status/error text also assumes Google Speech Services. | `speech_controller_service.dart:39-90`; `settings_filter_sheet.dart` locale dropdown; `teleprompter_camera_screen.dart` speech-status messages. **Source observation confirmed; actual provider compatibility is device-test pending.** | Query available locales/provider support where the plugin permits, explain unavailable language packs, keep provider-neutral wording, and test Hindi India, English India and English US with network disabled/enabled. |
| AND-009 | Long scripts are materialized as a token list and normal scrolling builds a widget and GlobalKey for every token inside one Wrap. This can create high memory/layout work for large TXT files. | `script_loader_service.dart:6-8`; `scrolling_script_view.dart:23-33, 240-285`. **Scalability risk confirmed in source; performance reproduction pending.** | Add large-script stress tests, lazy rendering/viewport-based word anchoring, and a documented safe file-size strategy. Test thousands/tens of thousands of words. |
| AND-010 | Whitespace tokenization removes paragraph/newline boundaries. Voice/Camera views rebuild text as space-separated words, and Focus Line wraps by calculated width rather than preserving source paragraph breaks. | `text_normalizer.dart:13-17`; `script_loader_service.dart:6-8`; `scrolling_script_view.dart:82-98, 161-173, 244-247`. **Confirmed in source.** | Preserve paragraph/line-break metadata in the script model and test multi-paragraph Hindi/English TXT files in all three reading modes. |
| AND-011 | Focus Line measurement does not include system text scaling in its cached layout inputs. It uses a manually constructed TextPainter style and then FittedBox scale-down; high Android font scaling may make the displayed line smaller than expected or change line grouping. | `scrolling_script_view.dart:55-58, 66-76, 82-105, 184-189`. **Confirmed in source; accessibility-device test pending.** | Include TextScaler/text direction in measurements/cache keys, avoid silently shrinking accessible text, and test Android display/font scaling and narrow screens. |
| AND-012 | Native filtered-video export has no progress/cancel UI and no cleanup pass for abandoned files under the `.processing` directory after a process kill. Existing recovery only handles top-level `.original.tmp` backups. | `camera_recorder_service.dart:120-173`; `recording_library_service.dart` recovery/listing; generated Kotlin bridge in `tool/bootstrap_android.sh`. **Confirmed in source; interruption behavior pending.** | Expose export progress/cancel state, clean only safely identifiable stale temp files, and test process interruption, low storage and repeat export. |
| AND-013 | Filtered output is accepted after a non-zero file-length check; the Flutter unit test mocks the MethodChannel and does not validate a real Media3 MP4's playability, audio preservation, rotation, duration or metadata. | `camera_recorder_service.dart:137-139`; `test/video_filter_export_service_test.dart`. **Coverage gap confirmed.** | Add Android instrumentation/device tests for Original/Vivid/Warm/Cool/Mono, audio preservation, portrait/landscape orientation, supported codecs, long clips, export failure and playback. |
| AND-014 | Recording stop/save behavior under plugin errors, process death, app backgrounding, low storage and large video files has not been proven on Android. The service catches a stop failure and clears its recording flags, but there is no device-level recovery proof for a plugin output that is incomplete or unavailable. | `camera_recorder_service.dart:100-120, 180-189`; `teleprompter_camera_screen.dart:86-111`. **Test pending; do not call it a reproduced data-loss bug.** | Add service-level error-state tests and physical-device interruption tests. Verify the original file remains available after every filter/export failure. |
| AND-015 | Speech session continuity depends on a particular status string (`done`) to restart recognition. Different Android speech services may report session end/error differently, and long continuous reading is not covered by a provider-independent integration test. | `speech_controller_service.dart:74-95`; `voice_reading_screen.dart:21-22`; `teleprompter_camera_screen.dart:145-176`. **Compatibility risk; device-test pending.** | Normalize provider status handling, avoid restart loops, and test long sessions, pauses, silence, recognition timeouts, Bluetooth/headset routing and screen lock. |
| AND-016 | Permission, screen, camera, speech and native filter flows lack widget/integration/Android instrumentation tests. Current seven test files are unit/service tests. | Current `test/` inventory; `.github/workflows/dart.yml:40-47`. **Coverage gap confirmed.** | Add widget tests for Home, Simple Reading, Voice Reading, Camera controls, Settings and Saved Recordings; add emulator/instrumented tests for permission and native bridge flows. Keep physical-device tests as a separate release gate. |
| AND-017 | The Android host and native Media3 `MainActivity.kt` bridge are generated inside a large shell/Python bootstrap script rather than maintained as ordinary checked-in Android source files. The script is the effective source of truth for that native implementation. | `tool/bootstrap_android.sh:4-7, 94-115, 130-287`; Android host is regenerated in CI. **Architecture confirmed; build succeeds on current CI head.** | Keep generation fully deterministic and add a test that inspects/compiles the generated manifest, Gradle config and Kotlin bridge. Consider moving to a committed Android host if direct Android Studio development/release maintenance is required. |

### 10.4 P2 — user experience, maintainability and privacy review

| ID | Finding | Evidence / status | Required action |
|---|---|---|---|
| AND-018 | The bootstrap script runs `rm -rf android` relative to the caller's current directory and has no guard that confirms the working directory is the Flutter project root. Running it from the wrong directory can delete an unrelated `android/` directory or generate the host in the wrong place. | `tool/bootstrap_android.sh:4-7`. **Confirmed in source.** | Resolve the script directory, change to the known Flutter project root, validate `pubspec.yaml` and expected repository path, and refuse destructive replacement unless the target host is known/generated. |
| AND-019 | The repository ignores every `*.lock` file, including Flutter's app-level `pubspec.lock`. CI uses `flutter pub get` against unlocked dependency ranges and the Flutter action tracks the moving stable channel. | `.gitignore:3`; `pubspec.yaml:12-20`; `.github/workflows/dart.yml:28-38`. **Confirmed in source.** | Stop globally ignoring app dependency lockfiles, commit `voice_reader_camera/pubspec.lock`, pin Flutter/Java/Gradle/Android toolchain versions, and test dependency upgrades deliberately. |
| AND-020 | Local scripts/preferences and saved videos are app-private but are not additionally encrypted by this code. Android backup is disabled; there is no in-app export/restore path for settings/scripts. | `local_app_storage.dart`; `recording_file_store.dart`; manifest `android:allowBackup="false"`. **Privacy/product-policy review required; not automatically a vulnerability.** | Document the threat model and data-retention behavior. Decide whether app-private storage is sufficient or sensitive scripts/recordings need encryption and user-controlled export/restore. |
| AND-021 | Most screens/settings are English while the camera control bar labels are Hindi. The selected Hindi/English setting controls speech locale, not the app's display language. | `settings_filter_sheet.dart`; `session_control_bar.dart`; other screen labels. **Confirmed in source.** | Decide whether UI language is English-only or add consistent Hindi/English localization and persist a separate display-language setting. |
| AND-022 | Camera screen script entry is a single-line TextField and updates session tokens only after the explicit Save action. Pasted long scripts work, but editing/reviewing them in this screen is awkward and unsaved text is not the active teleprompter script. | `teleprompter_camera_screen.dart:438-470`. **Confirmed in source; usability test pending.** | Use a multiline/collapsible script editor and clearly indicate unsaved vs active text; test with the keyboard open and small landscape layouts. |
| AND-023 | Media3 export can require temporary space for the original, filtered output and backup. The UI does not show progress or an estimate while the stop action waits for export. | `camera_recorder_service.dart:120-173`; generated Kotlin bridge in bootstrap. **UX/device test pending.** | Test large recordings and low-storage conditions; provide progress and a clear safe fallback to the original recording. |
| AND-024 | No physical-device verification has yet been recorded for launcher mask/appearance, screen-reader semantics, touch target sizes, color contrast over camera preview, large font scale, landscape and narrow widths. | Icon generation in `tool/bootstrap_android.sh:94-128`; no corresponding widget/device test suite found. **Test pending, not a confirmed visual defect.** | Add accessibility/widget checks and record visual results for target Android devices and launcher variants. |
| AND-025 | Camera capture always requests `ResolutionPreset.high`; supported sensor resolution, frame rate, storage consumption, thermal behavior and audio/video sync are not configurable or yet verified on the target device. | `camera_recorder_service.dart:65-67`. **Device-test pending.** | Test front/back camera, long recording, thermal/storage behavior, playback and A/V synchronization. Add quality settings only after device evidence shows they are needed. |

### 10.5 Improvements already present in the preferred candidate — not open findings

The following older branch findings are improved in `feat/universal-reading-modes`; do not re-open them as if the candidate still has the older defect:

- The old Hindi regex that stripped Devanagari from `fix/flutter-ci-analysis` is not present here. The current normalizer preserves Unicode letters, combining marks and numbers, and Hindi/English normalization tests exist.
- Interim recognition is preview-only; confirmed cursor and match logs advance on final results. Existing controller tests cover interim/final behavior.
- Skipped words are not added to matched-word logs; a controller regression test covers a skipped token.
- Recording persistence uses a `.partial` file and verifies exact byte length before rename; tests cover copy success, collisions, missing and empty source.
- Recording deletion uses no-follow entity type plus resolved parent-path validation; tests cover outside paths, traversal and symbolic links.
- Recording-list stat/sort is asynchronous rather than `statSync`.
- Playback progress listener is present and removed on dispose.
- Camera operations are serialized inside `CameraRecorderService`; this still requires device/race tests.
- Android manifest and bootstrap set `allowBackup=false`; this is a privacy choice that should be documented, not a missing configuration.

### 10.6 Fix order — all Android issues remain open until verified

1. **Release identity decisions:** package ID, APK vs Play Store/AAB target, production signing, target SDK and versioning.
2. **Speech correctness:** false-positive prefix matching, real locale/provider availability, continuous-session/status behavior and provider-neutral errors.
3. **Camera/privacy lifecycle:** foreground guards, permission-denial recovery, camera fallback, microphone sequencing and background/resume race tests.
4. **Recording integrity:** native filter progress/recovery, orphan temp cleanup, interrupted recording/export, low-storage and playback verification.
5. **Script rendering/performance:** preserve paragraphs, large-script scalability, Focus Line text scaling and responsive layouts.
6. **Build reproducibility:** commit pubspec.lock, pin toolchain, harden bootstrap and test generated native Android files.
7. **Release QA:** widget/integration/instrumentation coverage, accessibility checks, physical-device matrix and final signed release artifact.

**Android audit status after this refresh:** source review expanded and backlog consolidated; no code was changed, no branch was merged or deleted, and no Android physical-device test was performed in this pass. Keep every issue above open until the relevant regression test, exact-head CI and required device test are recorded.


### 10.7 Two-tier fix strategy and phased execution

The user has decided that Android findings must be handled in two top-level categories. Do not repeatedly perform a full audit. Reuse this report and its evidence; perform only targeted inspection when a referenced file/line is missing, the branch head has changed, or a test exposes an unresolved behavior.

**Category A — core functionality, correctness, integrity and release gates (fix first)**

| Phase | Findings | Scope | Completion gate |
|---|---|---|---|
| Phase 1 — Voice matching and speech | AND-004, AND-008, AND-015 | Prevent false word matches; verify actual provider locale support; keep long speech sessions alive without restart loops. | Hindi/English regression tests, Analyze, exact-head CI/APK build, then real Android provider/device checks. |
| Phase 2 — Script fidelity and rendering | AND-010, AND-009, AND-011 | Preserve paragraph/newline boundaries; verify long-script performance; verify Focus Line under Android text scaling. | Text-layout and performance tests plus target-device checks. |
| Phase 3 — Camera and permissions | AND-005, AND-006, AND-007 | Lifecycle serialization/foreground guard; permission recovery; correct front/back lens selection. | Camera/permission tests, Android instrumentation and physical-device checks. |
| Phase 4 — Recording and video export | AND-012, AND-013, AND-014 | Export recovery/temp-file cleanup; validate actual filtered media; protect recording integrity on stop/save failures. | Service tests, real MP4 playback validation, interruption/low-storage/device tests. |
| Phase 5 — Build safety and verification | AND-016, AND-017, AND-018, AND-019 | Add missing screen/native coverage; harden generated Kotlin bridge and bootstrap; make dependencies/toolchain reproducible. | Exact-head Analyze, all tests, generated-host validation and clean Android build. |
| Phase 6 — Release gates | AND-001, AND-002, AND-003 | Decide APK vs Play distribution; verify application ID, target SDK and protected production signing. | Release configuration and installable signed artifact verified for the chosen distribution route. |

**Category B — non-blocking experience, privacy-policy and polish improvements (after Category A)**

- AND-020: storage encryption and export/restore product-policy decision.
- AND-021: consistent Hindi/English UI localization.
- AND-022: multiline/collapsible camera script editor and unsaved-state UX.
- AND-023: export progress and storage estimate UX.
- AND-024: launcher/accessibility/contrast/touch-target/responsive-layout verification and polish.
- AND-025: camera quality, thermal, storage and A/V optimization, unless device evidence shows core recording failure; any such failure must be promoted to Category A.

**Phase 1 implementation record — branch `fix/phase-1-voice-speech`**

- AND-004: removed the unsafe reverse-prefix match (a longer spoken word can no longer confirm a shorter script token). Partial-prefix matching is now preview-only for interim results; final results require exact normalized words. Added regression cases for `cat` vs `catalog`, short prefixes, Hindi partial previews and final partial results.
- AND-008: added `SpeechLocaleResolver`; the selected locale is checked against the locales actually exposed by the active speech-recognition provider. A same-language regional variant may be selected when the exact region is unavailable; the app will not silently switch to another language. Provider/locale errors are surfaced without assuming a particular vendor.
- AND-015: centralized terminal-status normalization for `done`, `notListening` and equivalent terminal labels; added a restart cooldown in both Voice Reading and Camera/Teleprompter screens to reduce duplicate restart loops. Explicit user stop clears the status callback before stopping recognition.
- Added `speech_controller_service_test.dart` and expanded voice-matcher/controller regression tests.
- Earlier CI run [46343575902](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46343575902) was superseded by the final exact-head run below.
- Final exact-head CI: [46345240970](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46345240970), tested head `7c6406dc89a0fb4a510fcbd4f1f930074ee63852`. GitHub Actions reports `completed / success`; the job steps confirm Android project generation, dependency install, Flutter Analyze, all unit tests, ARM64 release APK build and artifact upload all passed.
- The user subsequently confirmed that their tests passed. The exact handset/model and the individual Hindi/English/offline/network scenarios were not itemized in that confirmation; preserve this evidence distinction in future reporting rather than inventing a device matrix.
- **Phase 1 is treated as complete for workflow progression** based on the exact-head CI success and the user's test confirmation. Reopen it only if a regression is found. Keep its fixes as the base for subsequent phases.
- No merge to `main`; no branch deletion. The Phase 1 fix branch remains unmerged and is retained as the Phase 2 base.

**Phase completion policy:** A source edit or passing unit test alone does not close a finding. Keep the issue open until its relevant regression tests and exact-head CI pass; where the finding concerns Android provider, camera, permissions or real media behavior, record the required device test separately. Proceed to the next phase only after the current phase's required gates are met. Main merges remain blocked until all Category A and Category B work is complete and the user explicitly authorizes merging.


### 10.8 Phase 1 targeted hardening follow-up

This follow-up reused the existing AND-004, AND-008 and AND-015 findings. It was not a new full-repository audit.

**Additional corrections on `fix/phase-1-voice-speech`:**

- **AND-004 — strict matching by default:** both matcher entry points now default to exact normalized-word matching. Partial-prefix matching must be explicitly enabled and is used only for interim preview results. Final speech results cannot confirm a partial word. Regression tests cover Hindi partial previews, one-character partials, exact final matches, and the false-positive case where spoken `catalog` must not confirm script token `cat`.
- **AND-008 — correct offline/network locale behavior:** Android's locale enumeration represents on-device recognition locales and is not a complete list of online-recognition locales. Offline mode requires a selected or same-language locale advertised by the provider; network-enabled mode may keep the user's selected locale even when it is absent from that on-device list. It never silently switches to another language.
- **AND-015 — completion ordering:** automatic restart now waits for the plugin's `done` status, which follows final-result delivery. `notListening` alone does not trigger restart because it may precede the final transcript. This avoids losing the last spoken phrase.
- **AND-015 — recoverable silence/no-match handling:** Android's `error_no_match` and `error_speech_timeout` are handled as recoverable session warnings; the UI keeps the reading session active and waits for completion before restarting. Permission, unsupported-language and other provider failures remain actionable stopping errors. Network timeout/busy/server-disconnected errors are not blindly retried, avoiding endless retry loops.
- **Cross-screen recognizer coordination:** initialization, request generation, status listener and operation queue are shared because `speech_to_text` exposes a process-wide singleton. This serializes start/stop operations across Voice Reading and Camera/Teleprompter screens.
- **Regression coverage:** `voice_matcher_service_test.dart`, `speech_controller_service_test.dart` and `reader_session_controller_test.dart` include the new edge cases.

**Latest exact-head CI evidence — completed successfully**

- Fix branch head: `7c6406dc89a0fb4a510fcbd4f1f930074ee63852`.
- Workflow run: [46345240970](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46345240970), completed with `success`.
- Flutter Analyze: passed.
- Flutter Unit Tests: passed.
- ARM64 APK build: passed; APK artifact upload: passed.
- The user confirmed that the tests passed. The detailed handset/model and per-scenario matrix were not provided in the confirmation, so do not claim those details as independently recorded.

**Phase 1 status: COMPLETE for workflow progression.** AND-004, AND-008 and AND-015 may be treated as completed based on the exact-head CI and the user's test confirmation. Reopen only if a regression is found. Main remains untouched; no branch was merged or deleted.


### 10.9 Phase 2 start — Script fidelity and rendering (2026-11-30)

Phase 1's final exact-head CI passed and the user confirmed successful testing. Phase 2 has therefore started without a repeat full audit. Reuse AND-009, AND-010 and AND-011 from the existing source audit; perform targeted inspection only where implementation or tests require it.

**Phase 2 work order**

1. **AND-010 — Preserve paragraph and newline boundaries first.** Keep the exact token sequence, normalized words and word indexes used by speech matching; also retain the count of newline sequences before each token. Render a single newline as a new visual line and blank lines as paragraph spacing in both normal and Focus Line modes. Cover LF, CRLF, repeated blank lines, tabs/spaces, leading whitespace, empty scripts, Hindi and English.
2. **AND-009 — Make long scripts scalable.** Reduce eager per-token widget/GlobalKey creation; use lazy/chunked rendering while preserving word tap-to-seek and automatic current-word following. Verify memory/build cost and scrolling behavior for long single-paragraph and multi-paragraph scripts. Do not accept a performance change that breaks token highlighting, jump-to-word, or camera teleprompter rendering.
3. **AND-011 — Make Focus Line layout text-scale aware.** Include MediaQuery text scaling and available constraints in layout measurement/cache invalidation; handle system font scale, app font size, orientation/width changes and resizing without clipping or stale line grouping.

**Phase 2 branch and review record**

- New branch `fix/phase-2-script-rendering` was created from the verified Phase 1 head `7c6406dc89a0fb4a510fcbd4f1f930074ee63852`.
- First AND-010 implementation commit: `baf21442b57d87d46469d264270a5df82d17f74c`.
- Files changed: `voice_reader_camera/lib/models/script_token.dart`, `voice_reader_camera/lib/services/script_loader_service.dart`, `voice_reader_camera/lib/ui/widgets/scrolling_script_view.dart`; added `voice_reader_camera/test/script_loader_service_test.dart`.
- The parser now stores `lineBreaksBefore` on each `ScriptToken`, counts CRLF as one newline, ignores leading whitespace for the first token, and does not alter token indexes/order. Both normal and Focus Line renderers use this metadata for line/paragraph spacing.
- Added parser regression cases for LF, CRLF, blank lines, spaces/tabs, leading whitespace, empty input and backward-compatible `ScriptToken` defaults.
- Draft PR [#5](https://github.com/abhi952817-sudo/Script-reading/pull/5) is open solely to trigger the repository's pull-request CI and review the phase work. It is marked draft and must not be merged.
- Initial AND-010 CI run [46346820186](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46346820186) completed successfully on commit `baf21442b57d87d46469d264270a5df82d17f74c`; Flutter Analyze, unit tests and ARM64 APK build passed. The subsequent font/layout follow-up has its own CI run and must be verified separately.
- AND-009 and AND-011 remain open and not yet implemented. Proceed in small sub-batches after AND-010 tests pass.
- Main has not been changed. No branches have been merged or deleted.


### 10.10 User-approved Focus Content and adaptive font requirement (2026-11-30)

The user clarified that font adjustment must control not only character size but also the amount of text shown together. The required choices are one word, two words, one line, three lines, or a complete paragraph. The automatic option must adapt line grouping to the selected app font size, available screen width and Android system text scaling. Paragraph/newline boundaries must remain intact. This behavior must be consistent anywhere the shared Focus Line view is used: Voice Reading, Camera/Teleprompter and Simple Reading.

**Implementation on `fix/phase-2-script-rendering`**

- Follow-up commit: `0577bb1e3926d0a8149244439cad5dc086ae67cd`.
- Added `FocusContentMode`: `automatic`, `oneWord`, `twoWords`, `oneLine`, `threeLines`, `paragraph`.
- Added a Focus Content dropdown to Reading Settings; the chosen mode is persisted in SharedPreferences and is backward-compatible with existing installs (missing value defaults to Automatic, invalid stored indices are clamped safely).
- Font-size slider now has integer steps from 16 to 42. Settings explain that Android system text scaling is respected.
- Focus line measurement uses the effective TextScaler and current layout width; layout cache also invalidates when scaled font size, text direction, font size, width, or content mode changes.
- Focus content rendering uses lazy list chunks; normal reading view now uses lazy chunks of 40 tokens and focus view uses chunks of 8 blocks. This removes the old eager per-word GlobalKey allocation and builds only visible chunks, while preserving per-word tap-to-seek and current-word highlighting.
- Focus mode supports single-word and two-word blocks, automatically measured one-line blocks, groups of three measured lines, and paragraph blocks. Explicit line/paragraph spacing metadata remains present.
- Added settings model tests for mode persistence through copy semantics and minimum/maximum font sizes, plus widget tests covering each focus mode at small/large font sizes and Android text scales.
- Initial follow-up run [46347974055](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46347974055) was superseded/cancelled by subsequent hardening commits; it is not final verification. The latest CI run is tracked below.
- Android physical-device verification remains required for: 16sp/42sp app font; Android system scale increased; narrow and wide layouts; 1-word, 2-word, 1-line, 3-line and paragraph modes; long single-paragraph text; multi-paragraph Hindi/English; voice-driven cursor movement; camera teleprompter rendering; auto-scroll and tap-to-seek.
- Main remains untouched; PR #5 remains draft and unmerged.


### 10.11 Phase 2 additional hardening commits

- `f06a9056cc4f3c1bd65e889fa2d862753041c4c8`: line/paragraph blank spacing now uses effective Android TextScaler size; word maximum width is derived from the actual available layout width to avoid overflow in narrow containers.
- `65d0fa373d45cf13fdeef1202898e203d34727dd`: moved the widget-test MediaQuery inside MaterialApp so the test applies a real inherited TextScaler to the reading view.
- `14d945d500ae7f4f2f4fb0f684cfeeab67e32f50`: cache Focus Blocks between spoken-word/cursor updates; locate the active block using binary search rather than scanning the full list on every update.
- `2c404cf963ee470e0cf2e731da8943a4c33c128b`: normal reading now groups words into real line rows and paragraph spacers instead of inserting full-width Wrap spacers that could introduce unintended blank runs.
- These are incremental hardening commits on the same Phase 2 branch, not repeat audits.
- Latest branch head: `2c404cf963ee470e0cf2e731da8943a4c33c128b`.
- Latest exact-head CI: [46348421823](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46348421823), running at the time of this report update. Verify Analyze, all tests, APK build and artifact upload on this exact head before closing the automated gate.


---

## Phase 2 update — AND-010 CI result and confirmed Focus Line requirement (2026-11-30)

### AND-010 — paragraph/newline preservation
- Implementation commit: `baf21442b57d87d46469d264270a5df82d17f74c` on `fix/phase-2-script-rendering`.
- CI run: [46346820186](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46346820186).
- Result: **success** — Flutter setup, clean Android project generation, dependency installation, Flutter Analyze, unit tests, ARM64 release APK build, and artifact upload all completed successfully.
- This confirms automated CI for this exact commit. Physical-device visual verification has not been separately documented.
- Keep the branch unmerged; PR #5 remains draft.

### Additional confirmed Focus Line behavior requirement — include in AND-011 design and implementation
The user clarified that Focus Line must provide a **word-count range adjuster**, rather than a choice between fixed word/line/paragraph blocks:
- User can select the number of highlighted words from **1 through 10** (or the maximum that fits the available display width); the selected count is the target number of words shown together in the prominent reading focus.
- The focus must adapt to actual available width, font size, system text scaling, and screen orientation. If the selected number cannot fit safely, wrap/fit without clipping or hiding words; do not force a fixed line-height or change the existing vertical scrolling behavior.
- The existing reading progression remains: the focus advances with the current reading/speech token, prior text fades/hides according to the existing behavior, and the next text enters the focus area. Preserve token indices, tap-to-seek, voice matching, and configured auto-scroll speed.
- Font size and highlighted word count are independent settings. Changing font size must not reset the selected word count.
- **Highlight only the words themselves** using text styling (e.g. color/weight/appropriate text emphasis). Do not render a colored bar, filled background strip, chip, or rectangular background behind the highlighted text.
- Keep the existing adjustable font size and auto-scroll speed controls; do not replace them with the word-count control.
- Inspect and reuse the existing `ReaderSettings`, `SettingsFilterSheet`, and `LocalAppStorage` settings/persistence flow. The current source has `FocusContentMode` presets (one word/two words/line/three lines/paragraph) and a current-word background decoration; these do not yet implement the newly clarified 1–10 word-count-only control and text-only highlight behavior.
- Scope this as a Phase 2 AND-011 enhancement. Do not change voice matching semantics or scoring/other unrelated features.
- Implementation is not yet complete; do not mark AND-011 complete until code review, regression tests, CI on the exact head, and required Android device verification are done.



### Additional confirmed scrolling-mode requirement — Phase 2
The user requires two selectable, independent ways to advance the reading focus. Add a clear mode selector/toggle in the reading controls/settings and persist the selected mode through the existing settings storage:
1. **Voice Matching mode:** the current focus/highlight and reading position advance only after a confirmed speech-to-script match. While speech is unmatched, paused, unavailable, or only an interim/unconfirmed recognition result, do not advance the focus automatically. Preserve the existing voice matcher, token-index semantics, and confirmed/final-result behavior. The user must explicitly enable this mode; request microphone permission only when they start voice matching.
2. **Speed-based Auto-scroll mode:** advance according to the user's configured auto-scroll speed, independently of speech recognition. It must work without microphone permission or speech recognition.
- Switching modes must not reset the selected Focus Word Count (1–10), font size, or auto-scroll speed.
- Keep ordinary Play/Pause behavior clear. Do not run the timer-based auto-scroll concurrently with voice-matched progression; the two advancement mechanisms must be mutually exclusive.
- If voice matching is selected but the user has not started matching or microphone/speech recognition is unavailable, keep the current focus stationary and show a clear status/control to start or resume matching; never silently fall back to speed-based scrolling.
- Include tests for confirmed match advancement, unmatched/interim result not advancing, pause/no-match staying stationary, speed mode advancing without speech, and switching modes without resetting other settings.
- This requirement is part of Phase 2, coordinated with AND-011 and the reading-session controls. It is a requirement only at this point; implementation and verification remain pending.
---

## Matched recording feature branch update — 2026-11-30

### Branch and baseline
- Created `feature/matched-audio-video-recording` from verified Phase 2 head `2c404cf963ee470e0cf2e731da8943a4c33c128b` (`fix/phase-2-script-rendering`).
- Branch remains separate and unmerged. `main` and existing branches were left unchanged.
- Home already provides distinct Simple Reading (speed auto-scroll), Voice Reading (speech matching), and Camera Recording routes. Do not duplicate screens or enable speech/camera services in Simple Reading.

### Implemented on the feature branch
- Added persisted `focusWordCount` constrained to 1–10, with migration from legacy one-word/two-word presets. Font size and auto-scroll speed remain independent.
- Added persisted font weights: Light, Normal, Medium, Bold.
- Replaced the old Focus Content dropdown with a word-count slider and font-weight selector.
- Focus Line groups are constructed by word count over existing measured visual lines; width and system TextScaler measurements remain in use.
- Removed filled current-word decoration; active words use text styling only.
- Added `StrictLineMatcherService`: interim results remain Pending; final full-line equality after punctuation/case/spacing normalization is Accepted; missing, extra, changed, reordered, or cross-line words are Rejected.
- Added a separate `ReaderSessionController.onStrictLineTranscript` path. The existing progressive Voice Reading matcher remains unchanged.
- Added regression tests for strict line matching, settings independence, Focus Line styling and controller behavior.
- Latest feature head at this report snapshot: `175096a92a80a472d633351f6ef163d5e7b53283`.

### Automated verification
- First feature CI run [46358032038](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46358032038) failed at Analyze because a new test called `tester.widgetList` without a `Finder`; the test was corrected.
- Retry [46358301255](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46358301255) on exact head `175096a92a80a472d633351f6ef163d5e7b53283`: Flutter Analyze passed and all unit tests passed; ARM64 release APK build was still in progress at this report snapshot. Re-check before closing the automated gate.
- No physical Android device verification has been performed for these new settings or matched-recording requirements.

### Matched audio/video recording — verified platform route and open requirements
- Existing `speech_to_text` callback exposes transcript plus final/interim state but not Android `RecognitionPart` word timestamps. Existing `CameraRecorderService` records one continuous audio/video file.
- Android documents an injected PCM audio source (`RecognizerIntent.EXTRA_AUDIO_SOURCE`) and segmented recognition from that source. `RecognitionPart` can carry per-word offsets when `EXTRA_REQUEST_WORD_TIMING` is requested; `getTimestampMillis()` is available from API 34. The on-device recognizer factory and availability check are available from API 31.
- Official references: [RecognizerIntent](https://developer.android.com/reference/android/speech/RecognizerIntent), [SpeechRecognizer](https://developer.android.com/reference/android/speech/SpeechRecognizer), [RecognitionPart](https://developer.android.com/reference/android/speech/RecognitionPart), [RecognitionListener](https://developer.android.com/reference/android/speech/RecognitionListener).
- This makes an Android-native bridge viable without adding a new recognition model: capture one PCM source, feed it to the platform recognizer and a local audio file, and record camera video without a second microphone capture.
- Native capture, common audio/video timeline, configurable 0–5 second pre/post-roll, overlap/rejection masking, Media3 composition/export, separate clean-audio output, original-recording retention and temporary-file cleanup are not implemented yet.
- Fail closed when the device/provider does not supply usable timestamps or on-device language support; do not silently use online recognition or inaccurate wall-clock transcript times. Older Android versions may support ordinary reading/video while strict matched-clip export is unavailable unless a reliable timing source exists.
- Device checks remain required for microphone capture concurrency, language-pack availability, camera/video timestamp alignment, export synchronization, low-storage behavior and low-RAM operation.

### Status
- Focus word-count/font-weight/text-only highlight and strict matcher foundation: implemented; latest CI Analyze and unit tests passed; ARM64 APK build pending in run 46358301255 at report snapshot.
- Strict matcher is not yet wired to matched-clip media export.
- Matched audio/video segmentation and export: not complete.
- Do not merge into `main` until native capture/export, exact-head CI, review and Android device tests pass, followed by explicit user approval.


## Unified reader / recording continuation branch — 2026-11-30

### Branch and inherited baseline
- Created a fresh continuation branch `feature/unified-reading-recording-modes` from the existing `feature/matched-audio-video-recording` head `175096a92a80a472d633351f6ef163d5e7b53283`.
- New branch current head at this report update: `4819dea550fe26d80e8ad3ad1d2d4c2624969933`.
- The new branch inherits the earlier Phase 1/2 and matched-recording work. It is separate from `main`; no merge was performed.
- The earlier branch `feature/matched-audio-video-recording` was not overwritten.

### Initial implementation on continuation branch
- Added `MatchedRecordingMode` preference (`normalVideo` default; `strictMatchedClips` selectable by model).
- Added independently persisted pre-roll and post-roll preferences, each clamped to 0–5 seconds and defaulting to 3 seconds.
- Added persisted `retainOriginalRecording` preference, default true.
- Added `MatchedClipPlanner`, which accepts only caller-supplied accepted-line timing records, expands them by pre/post-roll, clamps pre-roll to recording start, sorts chronologically, and merges overlapping windows to avoid duplicate media ranges.
- Added unit tests for buffer clamping, default settings, independence from reading settings, accepted-window expansion, overlap merging, separate windows and invalid timing rejection.
- Added the continuation branch to the Android CI push-branch filter.
- These are foundations only: settings are not yet exposed in the camera UI, the planner is not yet connected to real media timestamps, and no matched audio/video clips are exported yet.

### Verified Android API constraints for the next implementation phase
- Official Android `RecognizerIntent` documentation confirms `EXTRA_AUDIO_SOURCE` accepts a `ParcelFileDescriptor` to an already-open audio source, with channel-count, encoding and sampling-rate metadata.
- `EXTRA_SEGMENTED_SESSION` can request segmented recognition, but Android explicitly says recognizer implementations may ignore it.
- `EXTRA_REQUEST_WORD_TIMING` is available from API 34 and is documented as requesting per-word timestamps in final results.
- `EXTRA_PREFER_OFFLINE` is available from API 23, but the official documentation warns recognizer implementations may ignore it. Strict offline behavior must therefore be verified against the selected on-device recognizer, not assumed from the flag alone.
- Official reference: https://developer.android.com/reference/android/speech/RecognizerIntent
- Next native implementation must use one captured PCM timeline for both local audio retention and platform recognition input, and correlate returned word/segment offsets with camera video timestamps. If the recognizer does not support injected audio or reliable timestamps, strict matched-clip export must fail closed and clearly report unavailability.

### Verification status
- No GitHub Actions run was returned for the new branch at head `4819dea550fe26d80e8ad3ad1d2d4c2624969933` when checked; therefore no test, analyzer or APK-build pass is claimed for these new commits.
- No physical Android device test has been performed for the new matched-clip foundation.
- Continue implementation on `feature/unified-reading-recording-modes`; do not merge into `main` without exact-head CI, Android device verification and explicit user approval.


---

## Unified reading / matched recording implementation update — 2026-11-30

### Branch identity and safety
- The implementation branch is `feature/unified-reading-recording-modes`; the earlier technical audit note remains in this report on `docs/audit-report-2026-11-30`.
- Current implementation head at this update: `4c937c9b1620e8b07195c1f91f00fe6a95e685d9`.
- `main` remains at `0dd564c05c4c4f35a706bcde12edc6577c1200ff`; no merge or main-branch edit was performed.
- The earlier `feature/matched-audio-video-recording` branch remains separate and untouched.

### Implemented on the continuation branch
- Exposed Camera Recording modes: `Normal Video` and `Strict Matched Clips`.
- Added settings UI and persistence for 0–5 second pre-roll and post-roll (3 seconds by default) and original full-recording retention (ON by default).
- Strict capture uses one saved camera+audio source file. It does not run the Flutter speech plugin as a second simultaneous microphone consumer.
- Before strict recording starts, current teleprompter editor text is committed to the shared session so the matcher does not accidentally use stale script text.
- Added Android-native processor under `voice_reader_camera/tool/android/MatchedRecordingProcessor.kt`, installed into the generated Android host by `tool/bootstrap_android.sh`.
- Native path decodes source audio to disk-backed PCM, asks Android's on-device recognizer for timestamped segmented results via injected audio, and returns word timing segments. It does not create/use a new speech model and has no online fallback.
- Added `MatchedLineAlignmentService`, which reuses the existing `StrictLineMatcherService`: complete exact lines are accepted; changed/extra/reordered attempts are rejected; incomplete attempts remain pending.
- Added timestamp ranges for rejected/pending attempts and enhanced `MatchedClipPlanner` to expand accepted lines by pre/post-roll, merge overlapping windows, then subtract rejected/pending ranges even when they fall inside the context buffers.
- Added Media3 Transformer export from the same source and same selected windows into (1) matched MP4 with corresponding audio and (2) a separate clean-audio M4A. The original is preserved by default and is removed only after both output files are checked and finalized when the user opts out.
- Recording Library lists clean audio separately; users can play/seek, share and delete it.
- Added regression tests for exact timed line alignment, pending/rejected word handling, rejected-range exclusion from buffers, and audio-library operations.
- Updated `voice_reader_camera/README.md` with branch status, device/API constraints and verification checklist.

### Important implementation boundary — do not overstate buffering
- This implementation is **disk-backed post-capture processing**, not a live circular/ring buffer. The full source recording is retained on disk while recognition and export run; the final output is cut to accepted-line windows. This reduces video RAM use but uses more temporary storage than a bounded live ring buffer.
- Strict matching and clip generation occur **after the user stops recording**. There is no live accept/reject progress UI during capture.
- Android 14 / API 34+ and an installed on-device recognizer that supports injected PCM, segmented results and word-level timestamps are required. Android/provider capabilities vary; if unavailable, the processor fails closed and keeps the original recording rather than using online or approximate transcript timing.
- Android's word timestamp is a word-start offset, not a guaranteed phoneme/word-end duration. Current code uses a bounded 500 ms tail after the last recognized word start before applying post-roll. Exact zero-post-roll word endings therefore require handset/provider validation or a better end-of-speech boundary source; do not claim sample-accurate cuts from unit tests alone.
- A successful Flutter test/CI build is not proof of real A/V sync, recognizer segment support, clip-boundary quality, storage behavior or camera behavior on the target Android device.

### Latest exact-head automated verification
- CI run: [46365864419](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46365864419), exact head `4c937c9b1620e8b07195c1f91f00fe6a95e685d9`.
- At the time of this report update: Android project generation succeeded; Flutter Analyze succeeded; all unit tests succeeded; ARM64 release APK build was still in progress; APK artifact upload had not yet run.
- Do not mark native APK build as passed until that exact-head run completes successfully.
- Physical Android verification remains outstanding: check Hindi and English on-device language packs, injected local audio/timestamp segment behavior, full-line accept/reject/retry cases, pre/post-roll, rejected-range removal, A/V sync, audio-only playback, low storage, long recordings, and app lifecycle interruptions.

### Current disposition
- Implementation is substantially integrated on `feature/unified-reading-recording-modes`, but **not ready to merge** while the ARM64 build and physical-device checks remain incomplete.
- `main` remains unchanged. Do not merge or delete branches without explicit user approval.


---

## Re-check: real implementation vs placeholders — 2026-11-30

### Branch identity
- Rechecked and continued work on `feature/unified-reading-recording-modes` (not the older feature branch).
- Current implementation head: `d3aeca31651bbf8f4d714abf8daa370d03cbf33a`.
- `main` remains at `0dd564c05c4c4f35a706bcde12edc6577c1200ff`; no merge was performed.
- The prior `feature/matched-audio-video-recording` branch remains untouched.

### Real failure discovered in the earlier implementation
- CI run [46365864419](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46365864419) on head `4c937c9b1620e8b07195c1f91f00fe6a95e685d9` passed Flutter Analyze and unit tests but **failed the ARM64 APK build**.
- Kotlin compiler errors:
  - `RequiresApi` unresolved in `MatchedRecordingProcessor.kt`.
  - `RecognitionPart.text` unresolved; the Android API exposes raw recognized text instead.
- Corrected on the continuation branch in commit `849c602eea4af0578e182cbb02c9cefc6234e070`: use Android `TargetApi(34)` and `RecognitionPart.rawText`.
- Do not describe the previous commit as build-successful.

### Real matching/export logic hardened
- `MatchedLineAlignmentService` previously assumed one Android recognition segment equaled one script line. Android speech providers may return multiple script lines in one segment, or split a single line across segments.
- Reworked the alignment service to consume timestamped words in order, advance only after a complete exact line, and support multiple lines within one recognition segment.
- Added conservative rejection handling: a rejected attempt's exclusion starts at its first word and remains open until a later accepted retry starts. A trailing rejected or pending attempt is excluded through the full source-recording duration. This prevents an unknown long final word of a rejected attempt from leaking into clean output, but may shorten pre-roll around the later accepted retry.
- Added source-duration validation to recognition timestamps.
- Added tests for multiple complete lines in one provider segment, split lines, same-segment retry, missing/changed/reordered/extra words, trailing rejected/pending ranges and out-of-duration timestamps.
- Core changes: `486ae12736376cfb1ad32488bc855a32a84a9266`, `f7656bbecb8349fb4e1c42abfa851757362446fd`, and test commit `b47d5859e2595bbfb19608c95c6666e12c48257d`.

### UI/session race fixed
- After capture stopped, strict processing ran while the UI marked recording as stopped. This allowed the user to attempt another recording or open the recordings library before the previous export finished.
- Added a local finalizing state and guards against overlapping capture, camera switching and opening Saved Recordings until processing completes.
- Commit: `d3aeca31651bbf8f4d714abf8daa370d03cbf33a`.

### Placeholder/demo check
- GitHub code search scoped to `feature/unified-reading-recording-modes` returned zero matches for `TODO`, `FIXME`, `placeholder`, `demo`, `mock` and `UnimplementedError`.
- The checked feature path is connected to real Android `SpeechRecognizer`, Media3 Transformer, local recording files and the recording library; the earlier build failure shows why static code inspection alone was insufficient.
- This search is a source scan, not proof that every physical-device interaction works.

### Exact-head automated verification
- Latest CI run: [46368068974](https://github.com/abhi952817-sudo/Script-reading/actions/runs/46368068974), exact head `d3aeca31651bbf8f4d714abf8daa370d03cbf33a`.
- At this report update: clean Android project generation, dependency installation, Flutter Analyze and all unit tests succeeded; ARM64 release APK build was still running; artifact upload had not yet run.
- Do not close the Android build gate until the exact-head APK build and artifact upload complete successfully.

### Remaining verified limits (do not mislabel as complete)
- This is disk-backed post-capture processing, **not a live circular/ring buffer**. It saves the full source MP4 and extracts matched clips after Stop. This is real file processing, not demo data, but uses more storage than a bounded rolling buffer and does not give live per-line accept/reject feedback during capture.
- Android 14/API 34+ and an installed on-device speech recognizer with injected-audio, segmented and per-word timestamp support are required. Unsupported services fail closed and preserve the original recording.
- RecognitionPart gives word-start timestamps, not guaranteed word-end timestamps. The current accepted-line boundary includes a 500 ms tail before configured post-roll; this is not sample-accurate word-end detection.
- Physical-device verification is still required for Hindi/English installed language packs, injected PCM support, A/V alignment, actual MP4+M4A playback, clip boundary quality, low-storage behavior and lifecycle interruption.
- No merge to `main` and no branch deletion.
