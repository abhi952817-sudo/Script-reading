# UI Reference Gallery

Upload approved UI screenshots, mockups and visual references for the Script-reading app here.

## Upload from GitHub mobile or web

1. Open this folder on the \`docs/ui-reference-gallery-2026-12-10\` branch.
2. Select **Add file → Upload files**.
3. Select the UI screenshots from your phone.
4. Keep the filenames descriptive and commit the upload to this branch.
5. Do not upload APKs, private photos, credentials, or unrelated files.

## Recommended file naming

Use one screen/feature and one state per image:

- \`01-home-reference.png\`
- \`02-simple-reading-style-1-fade.png\`
- \`03-simple-reading-style-2-word-highlight.png\`
- \`04-camera-teleprompter-style-1.png\`
- \`05-camera-teleprompter-style-2.png\`
- \`06-script-library.png\`
- \`07-settings-remote.png\`

Keep the original resolution. PNG, JPG/JPEG and WEBP are suitable. If multiple images belong to one screen, add a short suffix such as \`-expanded\`, \`-collapsed\`, \`-portrait\` or \`-landscape\`.

## Review rules

- Treat the uploaded images as visual references, not as proof that a feature already exists.
- Add a short description in the commit message (screen name + what differs).
- Do not replace or delete existing references without review.
- The implementation developer records the image filename, target screen, relevant behavior, and acceptance criteria in \`PROJECT_MASTER.md\` before changing application code.
- Images uploaded on this branch are proposed references until the documentation PR is reviewed and merged. No application source code is changed by this gallery task.
