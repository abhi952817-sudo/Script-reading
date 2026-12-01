# Icon Audit — Voice Reader & Camera

**Repository:** `abhi952817-sudo/Script-reading`  
**Audited ref:** `main`  
**Audit branch:** `docs/icon-audit`  
**Audit type:** Read-only UI/code audit plus this documentation file. No application source code or existing icon behavior has been changed.

## 1. Audit summary

The repository contains a Flutter app under `voice_reader_camera/`. The recursive tree was checked and the app README, main screen, both screens, all four UI widgets, and `pubspec.yaml` were reviewed. GitHub code search was also used for icon declarations and interactive controls.

The app currently has a small set of Material-style icons, concentrated in the session control bar and saved-recordings/player screen. The main teleprompter screen and settings sheet rely heavily on text-only controls. The goal should be a consistent, meaningful icon system, not an icon beside every label.

**Plan: 56 icon placements across the existing app flows**, using roughly 45 distinct Material icon concepts. Some are conditional states (for example, microphone on/off and play/pause), so they are not all displayed at the same time.

## 2. Existing icon inventory

| Existing icon | Current location | Audit result |
|---|---|---|
| `Icons.file_open` | Session control bar | Keep; use a clear import label |
| `Icons.mic` / `Icons.mic_off` | Voice sync button | Keep; make active state visually distinct |
| `Icons.videocam` / `Icons.stop` | Record button | Keep concept; use a clear recording/stop state |
| `Icons.video_library_outlined` | Session control bar | Keep |
| `Icons.tune` | Session control bar | Keep |
| `Icons.refresh` | Saved recordings app bar | Keep |
| `Icons.play_arrow` | Recording list avatar | Prefer a consistent play-circle treatment |
| `Icons.share_outlined` | Recording list | Keep |
| `Icons.delete_outline` | Recording list | Keep; destructive action must remain clearly identified |
| `Icons.pause_circle` / `Icons.play_circle` | Playback | Keep; ensure state follows actual player state |

## 3. Proposed icon map — 56 placements

The names below are Flutter Material `Icons.*` identifiers. Final availability should be confirmed against the Flutter SDK version used by CI before implementation.

### A. Main teleprompter screen — 10 placements

| # | UI location / action | Proposed icon | Status |
|---:|---|---|---|
| 1 | App identity / teleprompter title | `record_voice_over` | Add |
| 2 | Camera preview ready indicator | `camera_alt` | Add |
| 3 | Camera unavailable state | `videocam_off` | Add |
| 4 | Script input field | `edit_note` | Add |
| 5 | Paste script action | `content_paste` | Add if a separate paste action is exposed |
| 6 | Load script from input | `file_upload` | Add beside Load |
| 7 | Clear script input | `backspace` | Add only if a clear action is implemented |
| 8 | Import TXT file | `description` | Use with existing file picker action |
| 9 | Current reading/progress indicator | `menu_book` | Add |
| 10 | Status/help information | `info_outline` | Add where a status/help affordance exists |

### B. Session controls — 9 placements

| # | UI location / action | Proposed icon | Status |
|---:|---|---|---|
| 11 | Load TXT | `folder_open` | Refine existing file-open icon |
| 12 | Start voice sync | `mic` | Existing |
| 13 | Stop/pause voice sync | `mic_off` | Existing |
| 14 | Voice recognition active indicator | `graphic_eq` | Add as a non-clickable state indicator |
| 15 | Start video recording | `fiber_manual_record` | Refine existing camera icon |
| 16 | Stop video recording | `stop_circle` | Refine existing stop icon |
| 17 | Recording-in-progress indicator | `radio_button_checked` | Add as a status indicator, not a second stop control |
| 18 | Open saved recordings | `video_library` | Existing |
| 19 | Open reader/camera settings | `settings` | Existing tune icon may remain if preferred |

### C. Reader and camera settings — 14 placements

| # | Setting | Proposed icon | Status |
|---:|---|---|---|
| 20 | Settings sheet heading | `settings_suggest` | Add |
| 21 | Font size | `format_size` | Add |
| 22 | Read-word fade opacity | `opacity` | Add |
| 23 | Line spacing | `format_line_spacing` | Add |
| 24 | Voice matching look-ahead | `graphic_eq` | Add |
| 25 | Speech language | `translate` | Add |
| 26 | Hindi language option | `language` | Add |
| 27 | English language option | `language` | Add; same icon family, distinct text labels |
| 28 | Front camera selected | `camera_front` | Add |
| 29 | Back camera selected | `camera_rear` | Add |
| 30 | Camera filter section | `filter_alt` | Add |
| 31 | Vivid filter | `flare` | Add |
| 32 | Warm filter | `wb_sunny` | Add |
| 33 | Cool filter | `ac_unit` | Add |

### D. Saved recordings screen — 10 placements

| # | UI location / action | Proposed icon | Status |
|---:|---|---|---|
| 34 | Saved recordings title | `video_library` | Add |
| 35 | Refresh list | `refresh` | Existing |
| 36 | Recording item thumbnail/play affordance | `play_circle_filled` | Refine existing play arrow |
| 37 | Share recording | `share` | Existing |
| 38 | Delete recording | `delete_outline` | Existing |
| 39 | More actions (only if menu is added) | `more_vert` | Conditional |
| 40 | Recording file type | `movie` | Add as file-type marker |
| 41 | File size/details | `storage` | Add only if the details row is visually grouped |
| 42 | Date/time details | `schedule` | Add only if the details row is visually grouped |
| 43 | Empty recordings state | `video_library_outlined` | Add |

### E. Video playback screen — 8 placements

| # | UI location / action | Proposed icon | Status |
|---:|---|---|---|
| 44 | Playback screen title | `play_circle_outline` | Add |
| 45 | Play | `play_circle` | Existing |
| 46 | Pause | `pause_circle` | Existing |
| 47 | Seek backward (only if control is implemented) | `replay_10` | Conditional |
| 48 | Seek forward (only if control is implemented) | `forward_10` | Conditional |
| 49 | Playback speed (only if speed control is implemented) | `speed` | Conditional |
| 50 | Video loading | `hourglass_top` | Add as a state indicator |
| 51 | Video playback error | `error_outline` | Add beside error text |

### F. Empty, permission and error states — 5 placements

| # | State / action | Proposed icon | Status |
|---:|---|---|---|
| 52 | No script loaded | `article` | Add |
| 53 | Camera permission missing | `no_photography` | Add beside the existing permission message |
| 54 | Microphone permission missing | `mic_off` | Add beside the existing permission message |
| 55 | Offline speech recognition unavailable | `offline_bolt` | Add only when it accurately represents the state |
| 56 | Generic recoverable error | `warning_amber` | Add beside recoverable error/status text |

## 4. Consistency and accessibility requirements

1. Use one icon family throughout: Flutter Material Icons, preferably the rounded/outlined visual treatment where the selected SDK supports it. Do not mix unrelated icon packs.
2. Keep standard action icons around 24 logical pixels; use larger sizes only for prominent playback/recording states.
3. Every icon-only action must have a meaningful tooltip and screen-reader label describing the action (for example, “Share recording”, not merely “Share icon”).
4. Preserve touch targets of at least 48 × 48 logical pixels for icon buttons. Do not shrink the hit area just to make the toolbar look compact.
5. Maintain sufficient contrast against the camera preview. Use a stable dark translucent/solid surface behind controls where the camera image makes the icon hard to see.
6. Use state-aware icons: microphone on/off, record/stop, play/pause, front/back camera. The icon must reflect the real state, not just the last tap.
7. Do not add decorative icons to every slider tick, every word, or every repeated list row. Icons should improve recognition, not create visual noise.
8. Destructive delete actions should remain visually distinct and should retain the confirmation flow.
9. Avoid adding icons for features that do not exist yet. Rows marked Conditional are explicitly not part of the current implementation unless the corresponding feature is added separately.
10. Keep text labels beside important primary controls such as Voice Sync and Record. Do not make the app depend on icon recognition alone.

## 5. Technical checks before implementation

- `pubspec.yaml` currently declares the `material_ui` package and uses Material icon identifiers in source code. It does not visibly declare a Flutter `uses-material-design: true` section in the reviewed file. Verify the package's Flutter configuration and ensure the Material Icons font is bundled; add the standard Flutter setting if required.
- No separate icon-font package is needed if the built-in Material Icons set is sufficient.
- Confirm all proposed icon identifiers exist in the project's actual Flutter SDK before use; replace unsupported names with the closest supported Material icon.
- Keep the icon change scoped to UI files. Do not change camera, speech recognition, recording, file storage, or permission behavior as part of an icon-only task.
- After implementation run `flutter pub get`, `flutter analyze`, `flutter test`, and the existing Android release build workflow.
- Test on the target Android phone: camera background contrast, recording state, voice-sync state, settings sheet, saved recordings, playback, TalkBack labels, and touch target sizes.

## 6. Files reviewed

- `voice_reader_camera/README.md`
- `voice_reader_camera/pubspec.yaml`
- `voice_reader_camera/lib/main.dart`
- `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`
- `voice_reader_camera/lib/ui/screens/saved_recordings_screen.dart`
- `voice_reader_camera/lib/ui/widgets/session_control_bar.dart`
- `voice_reader_camera/lib/ui/widgets/settings_filter_sheet.dart`
- `voice_reader_camera/lib/ui/widgets/camera_background_view.dart`
- `voice_reader_camera/lib/ui/widgets/scrolling_script_view.dart`
- Recursive repository tree and GitHub code search for icon and interactive-control usage.

## 7. Audit boundary

This is a complete icon-focused audit of the UI files present in the current repository tree, not a claim that physical-device UI testing has been completed. No app source files, dependencies, or runtime behavior were modified. The next implementation step should be a separate, reviewable UI change based on this mapping.
