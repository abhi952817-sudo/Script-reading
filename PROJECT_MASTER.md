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
