# Voice-Synced Reader & Camera Recorder

A Flutter source project for a teleprompter that loads pasted text or .txt files, follows spoken words, scrolls the script, and provides a camera preview with visual filters and video recording controls.

## Features in this source snapshot

- Paste script text or import a .txt file.
- Tokenize the script and highlight words matched from speech recognition.
- Hindi and other Unicode-script text normalization.
- Configurable text size, read-word fade, and camera color filters.
- Front/back camera selection and video recording with audio.
- Recordings copied into persistent app-private documents storage.
- Runtime camera and microphone permission requests.\n- Local-only persistence for the last script and reader/camera settings.\n- Speech recognition explicitly requests Android on-device mode; it does not intentionally fall back to cloud recognition. The phone must have a compatible offline recognition service and the Hindi offline language pack installed.

## Project layout

- lib/: app entry point, screen, widgets, models, controllers and services.
- pubspec.yaml: Flutter and plugin dependencies.
- android/app/src/main/AndroidManifest.xml and ios/Runner/Info.plist: permission entries to merge into generated platform projects.
- .github/workflows/dart.yml: dependency, analyzer and unit-test checks.

## Important: platform scaffolding

This repository snapshot does NOT yet contain a complete generated Flutter platform project. The Android Gradle project, Gradle wrapper, iOS Xcode project/workspace, and generated plugin registrants are missing. The Android manifest and iOS plist currently contain only app/permission configuration and are not sufficient by themselves to build an installable app.

To create a runnable local project safely:

1. Install the Flutter stable SDK and verify flutter doctor.
2. Create a clean project in a separate directory: flutter create --platforms=android,ios voice_reader_camera_app.
3. Copy this repository's lib/ directory and pubspec.yaml into the generated project.
4. Merge the camera and microphone permission entries from this repository's Android manifest and iOS plist into the generated platform files. Do not replace the generated files wholesale.
5. From the generated project directory, run flutter pub get, flutter analyze --no-fatal-infos, flutter test, and flutter run.

Use a physical Android/iOS device to validate camera, microphone, speech recognition locale availability, and video recording. Emulator or static CI checks cannot prove those hardware-dependent features.

## Android APK build\n\nGitHub Actions generates a clean Android platform scaffold, runs analysis and unit tests, and builds an ARM64 release APK. The APK is uploaded as a workflow artifact. The app itself runs on the phone; GitHub Actions is used only as the build machine.\n\nThe app stores the last script and settings locally. Voice recognition requests on-device mode; availability requires Android 12 (API 31) or newer, a compatible on-device speech recognition provider, and the downloaded Hindi offline language pack. If those are missing, voice sync reports an error rather than switching to network recognition. No app backend or Internet permission is configured.\n\n## Validation status

GitHub Actions runs dependency resolution, static analysis, and unit tests for the source project. A passing CI run does not replace a full Android/iOS platform build or physical-device testing.
