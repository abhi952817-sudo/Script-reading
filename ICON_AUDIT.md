# Icon Audit — Voice Reader & Camera

> **Design/audit reference only (2026-12-06):** This is an earlier icon inventory, not an implementation checklist for the current consolidation. The current task explicitly makes no UI/icon source changes. Preserve this document for the later UI pass; use `BRANCH_CONSOLIDATION.md` for current scope and branch status.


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


---

## 8. Second-pass audit — additional findings (2026-12-01)

A second pass re-read every Dart source file in the recursive `main` tree, the complete README, `pubspec.yaml`, the Android/iOS platform metadata, the CI workflow, and the existing audit. A repository-wide code search was also run for icon declarations and common interactive widgets. The code search confirms that the UI controls are concentrated in the two screens and four UI widgets; the remaining Dart files are controllers, models, services, and utilities rather than additional screens.

### Additional icon placements to include in the implementation plan

| # | UI location / state | Proposed icon | Decision |
|---:|---|---|---|
| 57 | Mono camera filter chip | `contrast` | Add; this preset was missing from the first map |
| 58 | Camera initialization / preview loading | `progress_activity` | Add as a temporary state indicator, not an action |
| 59 | Camera switch action/state, if exposed as a dedicated control | `flip_camera_android` | Conditional; currently the camera is switched through a settings toggle |
| 60 | Script successfully loaded/restored | `check_circle_outline` | Add beside a concise success status only if the status UI is redesigned to show state icons |
| 61 | TXT file read/import failure | `error_outline` | Add beside the existing error status |
| 62 | Local script/settings save failure | `save` plus error state | Conditional; do not imply saving succeeded when persistence failed |
| 63 | Recording automatically stopped on app background | `pause_circle_outline` | Add as a status indicator if this lifecycle message is surfaced with a visual state |
| 64 | Speech service error / offline language pack unavailable | `record_voice_over` with error treatment | Add beside the existing speech error status; do not use a generic cloud/offline icon that misrepresents on-device recognition |
| 65 | Script input field clear action | `clear` | Conditional; there is no clear button in current source |
| 66 | Script input paste shortcut | `content_paste` | Conditional; Android text-field context-menu paste already exists, so do not add a redundant button unless a visible dedicated action is intentionally designed |
| 67 | Filter preset group heading | `filter_alt` | Existing proposal; apply once to the group rather than repeating on every chip |
| 68 | Current script word / tap-to-seek affordance | `my_location` or `vertical_align_center` | Conditional; current word is highlighted in text and tappable, but no separate jump button exists |

**Revised planning total: 68 placements**, including conditional placements and mutually exclusive states. This is a placement count, not 68 icons to display simultaneously. The first-pass count of 56 omitted the mono filter and several camera, import, speech, lifecycle, and status-state opportunities.

### Complete interactive-control inventory verified in source

- `teleprompter_camera_screen.dart`: app bar; script `TextField`; Load button; camera preview; status text; tappable script words; session control bar; camera and microphone permission requests; speech start/stop; recording start/stop; navigation to recordings; settings bottom sheet; camera front/back selection; lifecycle pause/resume handling.
- `session_control_bar.dart`: file picker icon button; voice-sync elevated button with dynamic mic icon; record elevated button with dynamic camera/stop icon; recordings icon button; settings icon button.
- `settings_filter_sheet.dart`: four sliders (font size, read fade, line spacing, voice look-ahead); speech-language dropdown; front-camera switch; five filter choice chips (none, vivid, warm, cool, mono). The first map missed the mono chip.
- `saved_recordings_screen.dart`: refresh icon button; loading spinner; error state; empty state; recording list rows; play row affordance; share and delete icon buttons; delete confirmation dialog; playback loading/error state; video player; play/pause icon button; seek slider and elapsed/total time.
- `scrolling_script_view.dart`: empty-script prompt; each word is tappable; current word is highlighted; scroll position follows the matched word. These are text/navigation affordances, not a reason to put an icon on every word.
- Other Dart files implement data, speech, camera, storage, matching, and controller logic; they do not add another visual screen or icon-bearing control in the current tree.

### Items deliberately excluded (avoid inventing UI)

- No separate paste button exists; use the platform text selection menu unless a dedicated paste control is intentionally added.
- No clear-script button exists; a clear icon is conditional on adding that action.
- No dedicated camera-flip button exists; front/back selection currently lives in the settings switch.
- No playback speed, skip-10-second, or overflow menu exists. Keep those icons conditional and do not implement the feature as part of an icon-only change.
- No network/cloud icon should imply uploads: the README states that scripts, preferences, and recordings remain local and are not uploaded.
- Do not put icons on every word, every slider tick, or every recording metadata fragment. Use section labels and status states sparingly.

### Documentation and platform checks

- The recursive `main` tree contains one app README (`voice_reader_camera/README.md`), the project `pubspec.yaml`, the CI workflow, platform manifests, Dart source, and tests. No additional product/feature Markdown guide was present in that tree. The audit report itself is on `docs/icon-audit`, not `main`.
- `pubspec.yaml` imports `material_ui` and declares no `flutter: uses-material-design: true` block. This needs a build-level verification before implementation; do not assume that a package named `material_ui` guarantees the standard Material Icons font is bundled.
- The README says filters affect camera preview only, not the encoded recording. Iconography must not suggest that filters are applied to saved video.
- The README and code show no backend or upload flow. Avoid upload/cloud iconography for local file import or local recordings.
- The README explicitly identifies physical-device checks still needed for camera preview, microphone permission, recording, camera switching, background/resume, and offline Hindi recognition. An icon audit cannot certify those runtime flows.

### Final scope statement

This remains a read-only icon audit. The only repository change is this Markdown report on `docs/icon-audit`; no Dart source, dependency, Android/iOS manifest, workflow, or `main` branch file has been changed. The icon implementation, SDK identifier validation, accessibility review, CI run, and physical-device QA remain pending.


---

## 9. Continuation checkpoint — 2026-12-01

**Work resumed from:** icon implementation and remaining branch comparison.  
**Repository default branch:** `main` (currently unchanged by this checkpoint).  
**No merge, force-push, branch deletion, or application-source write was performed.**

### 9.1 Current branch comparison evidence

All comparisons below were made against the current `main` head `0dd564c05c4c4f35a706bcde12edc6577c1200ff`.

| Branch | Current comparison | Finding |
|---|---|---|
| `feat/professional-tabler-icons` | 28 ahead, 0 behind; 9 changed files | Contains shared Tabler icon wrapper and changes across the primary UI screens/widgets plus pubspec |
| `feat/complete-app-icons-launcher` | 13 ahead, 0 behind; 10 changed files | Separate implementation line; also changes speech, storage, workflow and Android bootstrap behavior, so it is not a pure icon-only branch |
| `feat/universal-reading-modes` | 144 ahead, 0 behind; 28 changed files | Larger feature baseline with additional reading modes, services and tests; shares several UI files with icon branch |
| `feature/unified-reading-recording-modes` | 376 ahead, 0 behind; extensive shared UI/service changes | Much larger recording/reading implementation; must be audited separately before selecting it as a base |
| `docs/audit-report-2026-11-30` | 15 ahead, 0 behind; adds `AUDIT_REPORT.md` | Documentation-only audit branch |

The icon branch and the complete-app-icons branch have diverged from their common main baseline. The unified-reading branch and universal-reading branch also contain overlapping UI paths but substantially different feature scopes. Do not merge either branch wholesale based on commit count.

### 9.2 Icon implementation source review

Reviewed on `feat/professional-tabler-icons`:
- `lib/ui/widgets/app_icon.dart`
- `lib/ui/widgets/session_control_bar.dart`
- `lib/ui/widgets/settings_filter_sheet.dart`
- `lib/ui/screens/teleprompter_camera_screen.dart`
- `lib/ui/screens/saved_recordings_screen.dart`
- `pubspec.yaml`
- `lib/main.dart`
- `README.md`

Confirmed in source:
- A central `AppIcons` mapping uses `tabler_icons_plus`.
- `AppIconButton` sets tooltip text and a minimum 48x48 logical-pixel target.
- The settings filter mapping covers all five presets, including mono.
- The icon branch declares `tabler_icons_plus: ^3.53.0` and `uses-material-design: true`.
- The icon branch also changes app behavior beyond iconography (camera initialization/loading state, script-field synchronization after TXT import, camera-switch error recovery, and scroll-controlled settings sheet). These behavioral changes must be reviewed independently rather than treated as icon-only work.
- The current main screen still uses the earlier text-only / basic control implementation; icon work has not been merged into main.

Not yet verified:
- Whether every referenced Tabler glyph exists in the exact resolved package version.
- Current-head `flutter analyze`, `flutter test`, Android release build and rendered UI.
- Accessibility/TalkBack behavior and real 48x48 effective hit targets after layout.
- Physical-device camera, speech, recording, lifecycle and narrow-screen behavior.

### 9.3 Unverified commit status

The GitHub connector's commit-fetch response did not expose the signature-verification payload for the inspected commit. Therefore the exact reason GitHub displays `Unverified` is **not established** by this source check. Do not label the commits invalid, unsigned, or compromised without checking GitHub's signature verification details for the exact commit(s).

### 9.4 Next actions

1. Continue comparing the icon branch against the larger reading-mode/recording branches at file and behavior level.
2. Validate all Tabler icon identifiers against the resolved package source/version.
3. Review every remaining UI screen/widget and search for old Material icons, missing tooltips, inconsistent sizing, and unaddressed audit placements.
4. Identify behavior changes mixed into the icon branch and decide whether they belong in the icon work or a separate fix branch.
5. Run current-head Flutter analysis, tests and Android build only after the source review is complete; CI remains deferred per the current work order.
6. Inspect GitHub's exact signature verification result for representative `Unverified` commits before proposing any signing/history action.
7. Update this report with each verified result. Keep `main` unchanged until the user explicitly approves a reviewed merge.

**Checkpoint conclusion:** icon implementation is present on `feat/professional-tabler-icons`, but it is not yet validated for build/runtime correctness and is not ready to merge. The competing icon branch is divergent and contains non-icon changes.

### 9.5 Tabler identifier documentation check — 2026-12-01

The `AppIcons` constants in `app_icon.dart` were checked against the public `tabler_icons_plus` Dart API reference. All identifiers present in the file were found in the published API reference inspected (3.52.0 documentation), including the player, camera, file, language, settings, status, filter and typography glyphs. The package metadata also advertises 3.53.0, matching the branch's `^3.53.0` dependency constraint. This is a documentation-level symbol check, **not** a local compiler/analyzer result; the exact lockfile-resolved package and current branch build still need verification.

Source: https://pub.dev/documentation/tabler_icons_plus/latest/tabler_icons_plus/TablerIcons-class.html



### 9.6 Newly added priority — fix icon-change regressions/failures

**User instruction added on 2026-12-01:** In addition to completing the icon audit, identify and fix every failure/regression that occurred while adding or replacing icons.

Required workflow:
1. Compare the icon implementation branch with its exact merge-base / pre-icon baseline and isolate failures introduced by icon-related commits. Do not mix pre-existing failures into this regression list.
2. Inspect the current GitHub failure reports and relevant logs for the icon branch/current icon commits. Record the failing file, symbol, error message, commit and reproducible cause.
3. Check common icon-related causes: invalid or unavailable Tabler identifiers, missing/wrong package dependency or import, incompatible icon types, theme/color errors, layout overflow, missing tooltip/semantics, and tap-target regressions.
4. Fix failures one at a time on the appropriate working branch. Keep unrelated behavior changes separate from icon-only fixes.
5. After each fix, verify the affected source and run the narrowest relevant test; once the source review is complete, run full Flutter analysis, unit tests and Android release build on the exact updated branch head. CI remains deferred until the user reopens that stage.
6. Record each failure as **introduced by icon change / pre-existing / not yet established**, with its fix commit and verification evidence. Do not mark a failure fixed until the relevant check passes.
7. Do not merge to `main`, rewrite history, or delete branches as part of this task without explicit approval.

**Priority:** This regression-fix work is now part of the active icon task and must be completed before the icon branch is considered ready for merge.
