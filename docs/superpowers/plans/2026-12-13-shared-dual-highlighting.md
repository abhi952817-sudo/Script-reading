# Shared Dual Highlighting — Voice and Camera Reading Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement both text-only highlighting styles in Simple Reading and Camera Reading through one shared scrolling renderer and one persisted style preference.

**Architecture:** Move the highlight-style enum into the reader settings model and persist it through LocalAppStorage. Reuse the existing ScrollingScriptView and active-line anchoring from PR #29; remove the camera-only gold pill and make both screens pass the same setting. Keep the Simple Reading frame as paint-only decoration so it cannot change layout geometry.

**Tech Stack:** Flutter / Dart, Material widgets, SharedPreferencesAsync, Flutter widget tests.

**Spec:** `docs/superpowers/specs/2026-12-13-shared-dual-highlighting.md`

## Global Constraints

- Android-only target; retain the existing Flutter and CameraX implementation.
- No new package, cloud, AI, OCR, speech provider or recording service.
- Keep the existing ReaderSessionController, SpeechTimingProfileService, focus-lane resolver and PR #29 active-line anchoring.
- Do not merge any PR or create a final APK before the user authorizes it.
- Code inspection, CI, and POCO M6 physical-device verification must be reported as separate evidence.

## Review Focus

- Hindi/English mixed scripts, punctuation, hard paragraph breaks and narrow widths must keep correct visual-line grouping.
- 320dp / 360dp / 393dp widths and 1× / 1.5× / 2× text scaling must not overflow or shift the focus lane.
- First/last token and cursor transitions inside the same 2–3 line block must remain anchored correctly.
- Switching styles while timed scrolling, voice matching or camera recording is active must preserve the cursor and active operation.
- The frame on Simple Reading must not change the viewport constraints compared with Camera Reading; Camera Reading must never draw that frame.

---

### Task 1: Persist one shared highlight-style preference

**Files:**
- Modify: `voice_reader_camera/lib/models/reader_settings.dart`
- Modify: `voice_reader_camera/lib/services/local_app_storage.dart`
- Test: existing LocalAppStorage settings tests (locate the current test file before editing) or add `voice_reader_camera/test/local_app_storage_highlight_style_test.dart`.

**Interfaces:**
- Produce `ScrollingHighlightStyle { fadeLine, wordHighlight }` in the reader-settings model.
- Produce `ReaderSettings.highlightStyle`, defaulting to `fadeLine`, and preserve it through `copyWith` and `sanitized()`.
- Persist the enum index under a dedicated key; clamp invalid stored indexes to the default.

- [ ] Step 1: Add tests for default style, save/load round-trip for both styles, and invalid stored index fallback.
- [ ] Step 2: Run the focused storage test and confirm the new assertions fail for the missing setting.
- [ ] Step 3: Add the model enum/property and LocalAppStorage load/save wiring.
- [ ] Step 4: Run focused storage tests, then the full Flutter test suite.
- [ ] Step 5: Commit Task 1.

### Task 2: Implement the two exact text-only styles in the shared renderer

**Files:**
- Modify: `voice_reader_camera/lib/ui/widgets/scrolling_script_view.dart`
- Modify: `voice_reader_camera/test/scrolling_script_view_test.dart`

**Interfaces:**
- `ScrollingScriptView.highlightStyle` consumes `ReaderSettings.highlightStyle`; remove the independent camera-only `cameraWordHighlightStyle` behavior.
- Style 1 active line: base font size and blue text for every word in the active line. Previously read lines above it progressively shrink by line distance, with a bounded minimum scale; upcoming lines below remain at base size until they reach the focus position. No line decoration, gold background, border or strip.
- Style 2 active word: blue text only. Every token uses the same configured font size and line height. No background, pill, border, strip, fade or scale difference.
- Preserve PR #29's active visual-line anchor, configured focus position, line wrapping and timing behavior.

- [ ] Step 1: Add failing widget tests for line-wide blue text, monotonic shrink of completed lines, unchanged upcoming-line size, and absence of highlight decorations.
- [ ] Step 2: Add failing widget tests for word-only blue text, identical font size/line height across tokens, and absence of highlight decorations.
- [ ] Step 3: Run the focused renderer tests and verify they fail for the current gold decoration / non-shrinking behavior.
- [ ] Step 4: Implement the minimal shared renderer changes.
- [ ] Step 5: Run renderer tests and the complete Flutter test suite.
- [ ] Step 6: Commit Task 2.

### Task 3: Connect both screens to the same style and preserve their distinct frames

**Files:**
- Modify: `voice_reader_camera/lib/ui/screens/simple_reading_screen.dart`
- Modify: `voice_reader_camera/lib/ui/screens/teleprompter_camera_screen.dart`
- Modify: `voice_reader_camera/lib/ui/widgets/quick_reader_controls_sheet.dart`
- Test: `voice_reader_camera/test/simple_reading_screen_test.dart`, `voice_reader_camera/test/quick_reader_controls_sheet_test.dart`, and relevant camera screen/widget tests.

**Interfaces:**
- Simple Reading selector reads/writes `ReaderSettings.highlightStyle`; remove its duplicate local-only style state.
- Camera Quick Controls exposes the same two style choices and updates the shared ReaderSettings value.
- Both screen invocations pass the shared setting to `ScrollingScriptView`.
- Simple Reading wraps the viewport in a paint-only gold frame with no added padding or altered constraints. Camera Reading renders no frame.
- A style change must not reset the cursor or restart/pause the active timing/recording operation.

- [ ] Step 1: Add failing screen/control tests for shared selection, persistence-facing settings updates, Simple Reading frame, Camera frame absence, and cursor continuity.
- [ ] Step 2: Run the focused screen/control tests and verify the expected failures.
- [ ] Step 3: Wire the existing selector and Camera Quick Controls to the shared setting; add the paint-only Simple Reading frame; remove the camera-only gold pill argument.
- [ ] Step 4: Run focused tests and the complete Flutter test suite.
- [ ] Step 5: Commit Task 3.

### Final verification and review

- [ ] Run Flutter Analyze and the full Flutter unit/widget test suite on the exact PR head.
- [ ] Run Android JVM tests, ARM64 release build, merged-manifest permission audit and artifact upload through GitHub Actions.
- [ ] Inspect the exact-head CI run and logs; do not infer success from an earlier commit's run.
- [ ] Review the final diff against the spec and PR #29 dependency; fix Critical/Important findings with tests.
- [ ] Record POCO M6 physical checks as pending until actually performed.
- [ ] Keep this PR DRAFT and unmerged. No final APK until the user explicitly authorizes release testing.
