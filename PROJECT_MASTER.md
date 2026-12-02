# PROJECT_MASTER — Script-reading

## Current scope
Implement and validate POCO-style camera controls for the Flutter app in this repository only.

## Verified repository state (2026-12-02)
- Default branch: `main`.
- Work branch created: `feature/poco-camera-settings` (branched from current `main`).
- No camera-settings code changes have been made yet.
- `PROJECT_MASTER.md` did not exist on `main`; this file is the central checkpoint on the feature branch.

## Screenshot-derived reference
- Stock camera UI shows 1x zoom, Photo/Video mode controls and a camera-switch control.
- Camera settings show Picture quality = High.
- Video encoder = H.265 High Performance.
- Anti-banding = 60 Hz.
- These screenshots do not prove the physical sensor model used at 1x.

## Existing implementation audit
- `CameraRecorderService.initCamera` selects only front or back lens and uses `ResolutionPreset.high`.
- Camera selection uses `availableCameras()`; there is no UI for choosing among multiple rear camera sensors.
- `ReaderSettings` currently stores reader typography, speech locale, preview filter and front/back selection only.
- `SettingsFilterSheet` has no aspect-ratio, zoom, video quality, encoder, or anti-banding controls.
- `CameraBackgroundView` uses `BoxFit.cover`; preview may be cropped to fill the screen.
- The current Flutter `camera` package API usage does not expose a user-selectable H.265 encoder or anti-banding control in the inspected Dart service. Native Android support/capability checks may be required.

## Implementation rules
- Do not force H.265 or 60 Hz on every handset. Query supported capabilities and provide safe fallbacks.
- Expose Auto/available options where hardware or OS support varies.
- Keep preview aspect ratio separate from recorded-video aspect ratio; validate portrait and landscape output.
- Keep current main unchanged; implement on this feature branch and verify before proposing a merge.
- Do not claim physical-device validation until tested on the user's POCO handset.

## Pending
1. Design a camera settings screen matching the reference camera app while fitting the teleprompter workflow.
2. Inspect the installed Flutter camera plugin's actual capabilities and Android implementation before choosing native changes.
3. Add supported camera/lens and zoom selection, aspect ratio/quality options, and safe encoder/anti-banding handling where technically supported.
4. Fix and test landscape recording dimensions/orientation and preview cropping.
5. Run Flutter analyze/tests/build; then request POCO device validation.
