# Camera Features — Implementation Export

This document describes camera behavior retained in the approved 11-page AK Teleprompter V3 Glass Concept UI. The PDF is the sole visual baseline; Gallery and legacy screens are comparison sources only. Keep the shared capture services, session ownership and settings model independent from presentation. Do not expose unsupported controls as working features.

## 1. Retained feature set

| Feature | Implementation |
|---|---|
| Front / rear camera selection | Existing CameraX camera service |
| Camera preview | Existing CameraX preview widget |
| Zoom | Active-lens min/max zoom queried from CameraX |
| Tap to focus / expose | Normalized metering point through CameraX |
| Exposure compensation | Active-lens EV range and step queried from CameraX |
| Rear torch | CameraX torch control, only shown for rear lens |
| Video quality | CameraX resolution target; actual supported output may be lower |
| FPS | Only rates advertised by the active camera are offered |
| Stabilization | Only modes reported by the active camera are offered |
| Device capability checks | Existing CameraX / Camera2 capability services |
| Saved preferences | New capture settings are persisted locally |
| Single-camera pause / resume | Camera plugin pause/resume API, Android API 24+ |
| Video aspect ratio | Media3 post-processing for Normal Video, camera-switch merged output, and Strict Matched Clips |
| Fit / Fill | Fit preserves the complete frame with padding; Fill crops to the selected frame for single-camera and strict matched exports; dual capture composes directly into the selected frame |
| Speech-input audio-level meter | Active recognizer level callback feeds the Camera UI meter; it reuses the existing speech input and opens no second microphone. | Matches PDF P10; retained and wired. |
| Dual-camera Split / PiP | Existing native Camera2 + EGL compositor, now selectable; selected color effect is exported after capture |
| PiP size / position | Persisted settings passed into the EGL compositor at recording start |
| Maximum duration | Recording-time stopwatch; paused intervals are excluded |

## 2. Aspect-ratio pipeline

The camera sensor's natural preview stream is not forced into a different shape while recording. Normal Video is recorded first, verified and copied into app-private storage. If a target aspect ratio or filter is selected, Media3 Transformer exports a second MP4 using the selected Presentation layout. The original is retained until the transformed MP4 is verified and swapped into the library destination.

Supported output profiles:
- Original camera ratio
- 16:9 landscape
- 9:16 portrait
- 1:1 square

Fit uses Media3's scale-to-fit presentation, preserving the complete source frame. Fill uses scale-to-fit-with-crop. A failed export keeps the original recording rather than deleting or replacing it with an incomplete file.

Camera-switch recordings use the same capture-profile export after their CameraX segments are merged. Strict Matched Clips applies the selected ratio and Fit/Fill mode to the matched video sequence only; clean audio remains unchanged.

## 3. Dual-camera pipeline

The native concurrent-camera engine remains the only owner of both physical cameras. It composes both streams through EGL into one H.264 video track and muxes synchronized microphone audio into one MP4.

The start request now carries:
- Split or PiP layout
- Target output aspect ratio
- Fit or Fill behavior for each composition cell
- PiP size
- PiP horizontal and vertical placement

PiP position is normalized against the available video canvas. The native layer validates all values before opening the camera session. Output dimensions use a 720p-class long side to avoid unnecessarily increasing memory and encoder load on lower-memory phones.

Dual Camera remains optional. If concurrent capture is unavailable or the actual camera session fails, the app falls back to Normal Video.

## 4. Pause / resume and duration limit

Normal Video pause/resume calls the camera plugin's recording pause/resume APIs. Dual Camera continues to use the native engine's synchronized pause/resume implementation.

The optional maximum-duration stopwatch starts only after a recording has successfully started. It pauses when the active recording is paused, so a paused interval does not consume the configured limit. Reaching the limit requests the same safe stop/finalization path as a manual stop. A value of zero means no limit.

## 5. Compatibility and failure behavior

- Unsupported zoom, exposure, torch, stabilization, frame rates or concurrent-camera combinations must not be presented as available controls.
- Camera and microphone permissions remain separately checked.
- Normal Video remains available when concurrent front/rear capture is unavailable.
- Aspect-ratio export is performed after capture; it does not add continuous frame-processing work to the live CameraX preview.
- Export failure preserves the original MP4.
- Existing script reading, voice matching, and strict matched-clip ownership are not replaced by the camera changes.

## 6. Deliberately excluded

These are not part of the retained scope:
- HDR / 10-bit HDR and Ultra HDR photo capture
- Low-light boost
- Screen flash
- Calibrated SPL/dB measurement (the in-app arc is a relative recognizer-input level, not a calibrated sound-pressure meter)
- Independent zoom/focus controls for each camera in Dual Camera
- Sensor-based gestures, tilt controls or motion shortcuts
- Custom freeform crop editor
- Rebuilding or copying the Google JCA application

The PiP size/position controls are simple functional settings, not the final UI design. Color effects are applied to the Flutter preview texture in all camera modes and exported to the saved MP4 after Stop; preview filtering does not add a CPU frame-copy or encoder pipeline.

## 7. Verification status

The code changes are committed to the feature branch. GitHub Actions must pass before treating the source build as verified. A successful CI build does not replace physical-device testing.

Required device checks:
1. Normal Video start, pause, resume, stop and playback.
2. 16:9, 9:16, 1:1 and Original output metadata/playback.
3. Fit and Fill framing without stretching.
4. Camera-switch recording merge with the selected output profile.
5. Split and PiP Dual Camera on hardware that advertises concurrent cameras.
6. PiP size and all four screen-corner placements.
7. Maximum duration with and without pause.
8. Camera/microphone denial, low storage, app backgrounding and camera disconnect recovery.
9. Memory, heat and recording stability on the Poco M6 5G.

Until the device checks pass, hardware-specific behavior remains unverified.
