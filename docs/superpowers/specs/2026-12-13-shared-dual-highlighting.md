# Shared Dual Highlighting — Voice and Camera Reading

**Date:** 13 December 2026  
**Repository:** `abhi952817-sudo/Script-reading`  
**Depends on:** Draft PR #29 — active-line anchoring

## Goal

Make the two user-selected reading highlight styles behave identically in Simple Reading / Audio Only and Camera Reading. The shared scrolling engine must keep the active reading position stable; only the outer frame differs by screen.

## Style 1 — Line Highlight

- The currently active visual line is highlighted by changing the text colour to blue; no yellow/gold strip, bar, pill, border or background is drawn around the text.
- Once a line has passed the reading position and moves upward, its text gradually becomes smaller (and may fade progressively) as it moves away. The next line enters from below at the normal text size and becomes the active blue line at the same fixed reading position.
- All words on the active line receive the line highlight. Font size changes apply to the whole previous line consistently, not individual words.
- Text wrapping and the active line's base font size are measured using the same settings in both screens.

## Style 2 — Word Highlight

- Exactly the current word changes to blue text.
- No yellow/gold background, pill, outline, border, strip or text-size change.
- Every word and line keeps the same configured font size and line height, before, during and after highlighting.
- The next line enters the same fixed reading position and word highlighting continues there.

## Shared screen behavior

- Both styles are available in Simple Reading / Audio Only and Camera Reading.
- Both screens use the same saved highlight-style setting, token cursor, line wrapping rules, focus-lane calculation and progression/timing controller.
- Changing style must not reset the current word, pause/restart recording, or alter the timing profile.
- Simple Reading has a thin yellow/gold frame around the complete script viewport. The frame is decoration only and must not change the child's constraints, text width, line wrapping or focus position.
- Camera Reading has no surrounding frame and no highlight frame/line. Its script remains open over the camera preview.
- The same normalized focus position is used in both screens. Camera Reading must not use a separate gold-pill renderer.

## Out of scope

- No new scrolling engine, speech-recognition provider, camera service, cloud service, AI feature, package or recording workflow.
- No change to the user's chosen font size, line height, reading speed, focus position, or existing 1–3 line / 1–10 word settings beyond what the two styles require.
- No PR merge, release APK or claim of physical-device acceptance as part of code-only work.

## Acceptance

1. Style 1: active line text is blue; previous lines shrink progressively as they move upward; no decorative highlight container is rendered.
2. Style 2: current word text is blue; every token retains equal font size and line height; no decorative highlight container is rendered.
3. Both styles render the same way in Simple Reading and Camera Reading.
4. The style choice persists across screen changes and app restarts.
5. Simple Reading's outer frame does not change script viewport constraints; Camera Reading has no frame.
6. Cursor, playback/recording state, timing and focus position remain stable when switching styles.
7. Automated tests and CI pass; physical POCO M6 verification is recorded separately.
