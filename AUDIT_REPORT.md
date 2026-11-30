# Script-reading — Master Branch Audit Report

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
