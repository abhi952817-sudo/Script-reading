# PROJECT_MASTER — Script-reading

## Current scope
Implement and validate POCO-style camera controls and a responsive, accessible teleprompter UI for the Flutter app in this repository only.

## Verified repository state (2026-12-02)
- Default branch: `main` at `0dd564c05c4c4f35a706bcde12edc6577c1200ff`.
- Work branch: `feature/poco-camera-settings` at `6f560b660c6561a0a671311e2f29564c7fb96519`.
- Branch comparison: feature branch is 1 commit ahead of main, 0 behind; the only change so far is this checkpoint file. No camera/UI implementation changes have been made.
- Existing icon work is separate in draft PR #6 from `feat/professional-tabler-icons`; it is not included in the current feature branch. Do not merge it blindly; review its dependency and screen coverage, then test its icons on-device.

## User's UI direction and screenshot observations
- Use the POCO camera app as a usability/layout reference, not as a pixel-for-pixel copy.
- Prioritize compatibility, clear grouping, and ordinary-user usability over maximum feature count.
- Frequently changed controls should stay on the main camera screen: camera switch, zoom, exposure, recording start/stop, and essential mode/quality choice where practical.
- Rarely changed or advanced controls should be grouped inside Settings and use safe Auto defaults where device support varies.
- Separate settings into clear groups: Camera & Lens, Framing (zoom/aspect ratio), Video (quality/frame rate/stabilization), Effects, and Advanced/Device compatibility.
- Provide visible labels with icons, adequate touch targets, responsive portrait/landscape layouts, and no overlapping controls. Test both narrow portrait and landscape/wide layouts.
- Screenshots of the current app show multiple missing-glyph boxes in place of icons, crowded top actions, controls squeezed/overlapping on portrait, and a settings sheet that is too long/dense. Treat these as confirmed UI defects from the supplied screenshots, not merely design preferences.
- User wants the full screen set designed consistently before further UI expansion, then tested for UI compatibility. Use the icon system for one test pass; do not assume icons render correctly until the missing-glyph issue is fixed and verified.
- **Icon minimization requirement (added 2026-12-02):** keep the total number of distinct icons low. Reuse one semantically clear icon for a combined action where appropriate; for example, use a single camera-switch/flip icon to toggle between front and rear cameras rather than separate front-camera and rear-camera icons. Do not add an icon for every label/action. Keep text labels beside important or potentially ambiguous actions, preserve accessible touch targets and semantics, and avoid combining unrelated actions into one confusing icon. Prefer a small consistent icon vocabulary across all screens.
- **Collapsible quick-settings requirement (added 2026-12-02):** follow the familiar native-camera pattern: a small, clearly visible arrow/chevron control opens and closes a compact quick-settings tray/panel. Keep only the most useful, frequently adjusted camera options in this tray; put rarely changed or advanced options in the full Settings screen. The arrow must communicate its state (expand/collapse), remain easy to tap, and not obscure the viewfinder, teleprompter text, or recording controls. Provide a visible label or tooltip/accessibility description, and test the tray in portrait and landscape on narrow screens.

## Screenshot-derived camera reference
- Stock camera UI shows 1x zoom, Photo/Video mode controls and a camera-switch control.
- Camera settings show Picture quality = High, Video encoder = H.265 High Performance, Anti-banding = 60 Hz.
- These screenshots do not prove the physical sensor model used at 1x.
- Do not force H.265 or 60 Hz on every handset. Query supported capabilities and provide safe fallbacks.

## Existing implementation audit
- `CameraRecorderService.initCamera` selects only front or back lens and uses `ResolutionPreset.high`.
- Camera selection uses `availableCameras()`; there is no UI for choosing among multiple rear camera sensors.
- `ReaderSettings` currently stores reader typography, speech locale, preview filter and front/back selection only.
- `SettingsFilterSheet` currently mixes reader and camera controls in one long sheet; it has no aspect-ratio, zoom, video quality, encoder, or anti-banding controls.
- `CameraBackgroundView` uses `BoxFit.cover`; preview may be cropped to fill the screen. Preview geometry must be tested separately from encoded video dimensions.
- Current Dart camera service does not expose a user-selectable H.265 encoder or anti-banding control. Native Android support/capability checks may be required.
- The current camera service records at `ResolutionPreset.high`; it does not currently provide explicit output orientation/aspect-ratio selection or selectable frame rate.

## Implementation and validation rules
- Keep main unchanged while implementing on this feature branch.
- Do not claim physical-device validation until tested on the user's POCO handset.
- Do not merge the camera branch into main until analysis, tests, APK build, and user device review are complete.
- “Build APK from this branch” is a separate step from merging the branch into main. First build a test APK from the feature branch, then decide on main merge after the user tests it.
- Check camera/plugin support before exposing any option; unavailable settings must be hidden or disabled with a clear explanation, not simulated.
- Keep preview aspect ratio separate from recorded-video aspect ratio; validate portrait and landscape output.
- Preserve recording safety: no lens switch during recording; preserve original file if optional post-processing fails.

## Pending work
1. Complete a full screen inventory and responsive UI design for home/reader, camera controls, settings, recording state, saved recordings, and dialogs.
2. Fix missing icon glyphs by checking the icon dependency, icon-font/assets integration and actual icon rendering; apply one consistent icon family with text labels and accessible hit targets.
3. Reorganize frequently used controls on the camera screen and rarely used controls inside grouped Settings; avoid a dense, endless sheet (use sections/sub-pages or expandable groups).
4. Implement hardware-aware camera/lens selection and zoom limits.
5. Implement supported aspect ratio, video quality, frame rate and stabilization options with Auto defaults and capability fallbacks.
6. Investigate and fix portrait/landscape preview cropping and recorded-video orientation/dimensions.
7. Inspect encoder and anti-banding feasibility; only expose H.265/60 Hz if the active device/platform API truly supports them.
8. Add tests for settings persistence, capability fallbacks, layout overflow and orientation behavior where testable.
9. Run Flutter analyze, unit tests and ARM64 release APK workflow; inspect artifact and report exact commit/run.
10. User tests the APK on POCO M6 5G / Android 15 / HyperOS 2; record results before any main merge.


## Full camera UI design proposal (2026-12-02)
- Added visual design board: `design/camera-ui/full-camera-ui-design.svg` (commit `378251a04b0b3108c00dc06008ea284eee800def`).
- Screen inventory in the board: (1) main camera preview, (2) expandable quick-settings tray, (3) settings/filter menu, (4) color-grading adjustments, (5) video recording with active filter, (6) gallery/playback, and (7) landscape/responsive layout. The board also illustrates the close-panel state and optional beauty/effects area.
- Interaction hierarchy: small top chevron opens/closes the compact quick tray; the tray contains frequent controls (Flash, Aspect Ratio, Gridlines, Timer) and a Settings/More entry. The Settings/More entry opens deeper controls, including Color Filters and Color Grading. The reverse chevron closes the tray.
- Color grading is the primary effects feature; Beauty/face-retouch is optional, not required. Provide preset filters (e.g. Original, Vivid, Warm, Cool, B&W, Retro) plus intensity and adjustment controls. Presets must be usable for both Photo and Video, subject to implementation support.
- Advanced settings are grouped separately: resolution, frame rate, aspect ratio, encoder, anti-banding, stabilization, focus and other device-supported options. Never promise an option unless camera/plugin/native APIs expose it on the device.
- Visual board is a design proposal, not implementation. No camera code, filter engine, recording pipeline, or device testing has been changed/performed by this design commit.
- Next: review/refine this screen inventory with the user, then inspect the selected open-source camera architecture and its license before deciding what code can be reused. Implement only after design approval; keep all work on `feature/poco-camera-settings`, not `main`.


## India + Global market research and filter UX decision (2026-12-02)
- India app-category snapshot checked on 2026-12-02 (AppBrain Google Play rankings): Edits, VN, Snapchat, Google Photos, Instagram, Canva, InShot, Picsart, Blackmagic Camera, Lightroom, B612 and others appear in the Photo & Video category. This is category visibility evidence, not proof that every app is a direct camera competitor.
- Global 2025 Photo & Video download analysis (AppTweak, published 2026-01-07): CapCut led with 509.2M estimated downloads; TikTok Studio and Instagram Edits showed strong creator-tool momentum. The report points toward quick, template/preset-led creation rather than requiring users to tune every parameter manually.
- Product pattern comparison: creator/editor apps (CapCut, VN, Edits, InShot) validate fast presets and share-ready workflows; camera/creator tools (Blackmagic Camera, Open Camera) validate direct capture controls and hardware-aware advanced settings; B612/Snapchat-style products represent optional beauty/AR effects. These are reference patterns, not a claim that all competitors provide identical capabilities.
- Design decision: prioritize **color-grading presets**, not beauty retouch. Beauty/face effects remain optional and are not required for the first UI scope.
- Add a **bottom Filter drawer** to the camera screen, controlled by a small upward chevron to open and downward chevron to close (opposite direction from the top quick-settings chevron). It must not cover the shutter/record controls or essential teleprompter text. On small screens it may use a compact bottom sheet with a draggable/chevron handle.
- Filter drawer: category tabs such as Natural, Cinematic, Warm, Cool, Film, Mono; horizontal preview thumbnails; selected state; intensity slider; Before/After compare; Reset/Original. Keep labels readable and do not use an icon for every filter.
- Keep the same filter preset and intensity model for both Photo and Video so the user can choose once and capture either media type. UI may show the active mode and indicate if a particular effect is unsupported for the active camera/recording path.
- Filter presets should be lightweight color transforms/LUT-style grading where feasible. Do not claim a filter is baked into the saved photo/video until the capture/recording pipeline actually applies it; preview-only effects must be clearly distinguished from exported-media effects.
- Proposed screen set now includes: main camera (filter drawer closed), quick settings open, bottom color-filter drawer open, filter library/preset selection, color-grading adjustment, full settings, recording state with active filter, media gallery/playback, and landscape layouts.
- Open Camera is an independent open-source Android project, not a Google camera app. Its official site lists camera controls and color effects, but its license is GPL-3.0-or-later. Before importing/adapting its code, review the FAQ and comply with GPL source/distribution obligations; do not copy files blindly into a differently licensed project. Device-dependent features must be capability-checked.
- Research references: AppBrain India Google Play Photo & Video ranking (checked 2026-12-02); AppTweak global 2025 Photo & Video download report (published 2026-01-07); Open Camera official feature and license page; F-Droid Open Camera package/license metadata. Links: https://www.appbrain.com/stats/appstore-rankings/top_free/photo_and_video/in ; https://www.apptweak.com/en/reports/most-downloaded-photo-video-apps ; https://opencamera.sourceforge.io/ ; https://f-droid.org/en/packages/net.sourceforge.opencamera/
- Status: research/design decisions only. No filter engine or camera implementation has been added or device-tested.


## Smart Voice Follow Engine — technical design (2026-12-03)
- User-approved behavior: Voice Scrolling = **Both** (speech-to-script word matching + voice-activity start/pause); Motion Control = **None**.
- Explicit exclusions for this feature: no accelerometer, gyroscope, shake/tilt gestures, and no proximity-sensor dependency in the first version. Do not add sensor permissions or motion-control UI for this feature.
- Core pipeline: microphone audio -> Voice Activity Detection (VAD) -> speech recognition (ASR) -> normalized token alignment against the current script -> confidence-gated scroll controller. VAD decides whether speech is active; ASR decides which words were spoken; only accepted script matches advance the reading cursor.
- VAD behavior: calibrate ambient noise briefly; use adaptive thresholds/hysteresis to avoid flicker; pause after a configurable silence window initially around 700–900 ms; resume when speech is detected. Treat non-speech noise as silence unless VAD confidence is sufficient.
- Matching: normalize Unicode (including Hindi text), whitespace and punctuation; compare rolling recognized phrases with a bounded look-ahead window; use confidence thresholds and limited fuzzy matching for small recognition errors; never move the cursor backward for repeated words; do not jump far forward on a low-confidence match; preserve cursor position when recognition is uncertain.
- Scroll behavior: move the active reading line/word only after a stable accepted match; smooth-scroll with bounded animation; handle partial/final ASR results without double-advancing; keep the user's current script position as the source of truth.
- Suggested states: Idle -> Listening -> SpeechDetected -> Matching -> Following; Silence -> Paused; uncertain recognition -> WaitingForClearSpeech; end of script -> Completed; permission/service failure -> RecoverableError.
- UI: visible mic/listening state, voice-follow on/off, current matched phrase/word, pause/resume, language selector (Hindi/English/Auto only where supported), and a clear microphone-permission explanation. Motion settings are not shown.
- Recording coexistence constraint: camera recording and speech recognition may compete for the microphone depending on platform/plugin implementation. Use one audio-session coordinator; do not start two independent microphone captures. Before promising simultaneous video recording + word matching, inspect the existing camera/audio plugin path and verify whether recognition can consume the same audio stream or whether a native shared-audio implementation is required. If not supported, clearly separate reader voice-follow mode from video recording mode in the first release rather than silently breaking either.
- Repository context to preserve: prior audit identified `fix/phase-1-voice-speech` as containing Hindi/English speech matching that needs retry/error limiting, and `feat/universal-reading-modes` as containing three reading modes and local recording. Reuse only after comparing those implementations with the current feature branch; do not duplicate the engine or blindly merge either branch.
- Implementation order: (1) audit and compare voice-related files across `feature/poco-camera-settings`, `fix/phase-1-voice-speech`, and `feat/universal-reading-modes`; (2) select the best existing implementation and map file ownership; (3) implement VAD + matching integration without motion controls; (4) add unit tests for normalization, token alignment, pause/resume, repeated/missed words, low confidence, and duplicate partial results; (5) test Hindi and English on real devices, including mic permission denial, backgrounding, noise and recording coexistence; (6) run Flutter analysis/build after feature implementation.
- Status: design decision recorded only. No code, branch merge, sensor integration, or device test was performed in this step.

## Transparent Script Loader UI — implementation checkpoint (2026-12-05)
- Active work branch: `feature/poco-camera-settings`. Main remains unchanged.
- Replaced the always-visible paste text field and Load button in `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` with the new `ScriptLoaderToggle` widget.
- Added `voice_reader_camera/lib/ui/widgets/script_loader_toggle.dart`: a transparent chevron toggle; the collapsed state lays out only the arrow, with no panel/card/empty content. Expanded state uses a short size animation and shows a transparent multiline Paste field, Gallery / Upload action, and Load on Screen action.
- The loader's Gallery / Upload action currently reuses the existing TXT-only `_pickTxtFile` flow. PDF/DOCX support is not included in this UI task.
- Pasted text is passed to the existing `ReaderSessionController.loadScriptFromText` method. The loader is placed directly below the camera status message in the current screen layout.
- Added widget tests in `voice_reader_camera/test/script_loader_toggle_test.dart` for default-collapsed state, open/close removal of controls, pasted-text load callback, and upload callback.
- Verification status: tests have been authored but not executed in this environment. The existing CI workflow only triggers on main pushes, PRs targeting main, or manual dispatch; no CI run or device test is claimed here. Run `flutter analyze` and `flutter test` from `voice_reader_camera`, then build an APK and verify portrait/landscape layout on the target phone.
- Important UI constraint: the current `teleprompter_camera_screen.dart` has no dedicated red recording timer widget. This implementation positions the arrow below the existing status message; adding or relocating a recording timer is separate work.
- Latest code/test commits at checkpoint: `451b2f4208947bfbb8b171b634147d42cf7a6fd7` (screen placement) and `067fafcf9b8f3bc7ccb6f5bf7f35dfc526c4d0d9` (widget tests).
- Pending: run analysis/tests, inspect actual visual spacing/transparency on device, and adjust arrow position if the recording-timer UI is introduced.

## Live recording timer — implementation checkpoint (2026-12-05)
- User approved adding a visible elapsed-time indicator and placing the Script Loader arrow directly below it.
- Updated `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart` on `feature/poco-camera-settings`; main remains untouched.
- Added a red recording dot and elapsed timer in `MM:SS` format (switches to `HH:MM:SS` after one hour). It is rendered only while `ReaderSessionController.isRecording` is true.
- Timer starts after the camera service confirms that video recording has started. It updates once per second and is cancelled after manual stop, stop failure, app background stop, background stop failure, and screen disposal.
- Script Loader remains immediately below the timer; when recording is inactive, the timer row is conditionally removed.
- Verification performed: re-fetched the committed screen file and checked that the timer is conditionally rendered above `ScriptLoaderToggle`, starts after successful recording, and has cancellation paths for manual/background stop. These are source-level checks only.
- Not yet verified: Flutter formatting/analyzer, widget/unit tests, APK build, and actual timer accuracy/layout on a physical device. Do not report these as passed.
- Implementation commit: `156d853f32c90dcf01c35b5dc16d62fb08af63d7`.
- Next: run `dart format`, `flutter analyze`, and `flutter test` from `voice_reader_camera`; fix any failures, then build a test APK and verify recording timer + loader placement in portrait and landscape on the POCO handset.
