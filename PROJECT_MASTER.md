# PROJECT MASTER — Script Reading

Last updated: 2026-12-03

## Repository guardrails
- Repository: `abhi952817-sudo/Script-reading`.
- Active development branch: `feature/unified-reading-recording-modes`.
- Do not modify or merge into `main` unless the user explicitly approves.
- Keep work on the active feature branch; do not mix files from other branches without a file-level comparison.
- Treat CI success, automated tests, and physical-device verification as separate evidence.

## Product decisions
- Android baseline: features should remain practical on 4GB RAM devices; avoid always-on heavy processing and cloud dependencies.
- Cloud AI / external AI APIs are not part of the Android first-version camera plan.
- Custom hand-gesture training/control and AI/ML object tracking are **PENDING** for a future iOS / higher-capability-platform evaluation. Do not implement them in the Android 4GB baseline. No ML Kit or MediaPipe dependency is approved for the Android first version.
- Auto exposure/lighting, autofocus, white balance and Bluetooth remote remain separate lightweight candidate features; they are not cancelled by the gesture/tracking deferral and must be capability-checked before implementation.
- Previously approved Smart Voice Follow design on `feature/poco-camera-settings` is design-only; do not copy it into this branch without a separate implementation plan and compatibility check.

## Current verified development state
- Active branch head: `e283702c2558099f136a13107f2df2f5aa2d0f80` (2026-12-03).
- Latest feature: three-line Quick Focus control, implemented in `voice_reader_camera/lib/ui/widgets/quick_reader_controls_sheet.dart`.
- Related coverage: three-line focus rendering/layout, settings bounds/persistence, scaled-screen behavior, and UI selection test in `voice_reader_camera/test/quick_reader_controls_sheet_test.dart` and related focus tests.
- Latest exact-head Android APK CI run: [47055879929](https://github.com/abhi952817-sudo/Script-reading/actions/runs/47055879929) — completed successfully on `e283702`.
- Earlier rapid CI runs were cancelled by newer pushes; the latest exact-head run is the relevant successful result.
- CI success confirms the workflow passed; it does not establish physical-device camera, microphone, layout, performance or recording compatibility.
- No merge to `main` is recorded here.

## Next development target
- Resume the previously identified landscape recording aspect-ratio issue on this same branch. First inspect the current camera preview/recording orientation and export paths, then reproduce the issue with tests before changing implementation.
- After the landscape issue, continue the remaining ordered feature/audit backlog; inspect the icon branch separately and do not merge it blindly.

## Open verification
- Physical-device verification on the target POCO M6 5G / Android 15 / HyperOS 2 remains pending unless the user supplies new test results.
- Verify all three reading routes, quick-focus 1/2/3-line behavior, long Hindi/English scripts, scaling and orientation changes.
- Verify camera preview aspect ratio, landscape recording/export orientation, front/rear switching, recording audio, playback/share/delete and lifecycle recovery.
- Do not mark any physical-device check complete based only on CI.

## Change log
- 2026-12-03: Recorded Android 4GB compatibility boundary and deferred custom hand gestures / AI object tracking to future iOS or higher-capability evaluation; recorded exact branch head and successful CI for three-line Quick Focus; set landscape recording aspect-ratio as next implementation target.
