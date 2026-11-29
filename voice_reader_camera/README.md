# Voice-Synced Reader & Camera Recorder

A Flutter teleprompter app for reading pasted text or imported .txt files while matching spoken words, scrolling the script, previewing the camera, and recording video with audio.

## Features

- Paste text or import a .txt script.
- Follow spoken words with live matching and automatic script progress.
- Hindi and other Unicode-script text normalization.
- Adjustable text size, line spacing, read-word fade, and camera filters.
- Front/back camera selection and video recording with audio.
- Store recordings in app-private documents storage, browse saved videos, play them locally, delete unwanted recordings, and share a recording through Android's native share sheet.
- Save the last script and reader settings locally on the phone.
- Request Android on-device speech recognition without intentionally falling back to network recognition.

## Android requirements

- Flutter 3.44 or newer (the current CameraX dependency requires it).
- Android 7.0 / API 24 or newer for the app.
- Android 12 / API 31 or newer for the on-device speech-recognition path.
- A compatible Android speech-recognition provider and the Hindi offline language pack must be installed on the phone. Availability varies by device and provider.

The app requests camera and microphone permissions. The Android manifest also declares the speech-recognition service query required by Android 11 and newer. The app does not include an application backend or request the Android Internet permission.

## Local data and privacy

Scripts and reader preferences are kept in app-local preferences. Recordings are written to the app's private documents directory. These files are not uploaded by this app. Uninstalling the app or clearing its app data may remove locally stored scripts, settings, and recordings.

## Build and validation

The `.github/workflows/dart.yml` workflow uses the same `tool/bootstrap_android.sh` script as a local build, installs Flutter dependencies, runs `flutter analyze` and unit tests, builds an ARM64 release APK, and uploads it as a GitHub Actions artifact. GitHub Actions is used only as the build machine; the app is intended to run on the Android phone.

### Build locally

From this `voice_reader_camera/` directory, with Flutter 3.44+ and Python 3 installed:

```bash
flutter pub get
bash tool/bootstrap_android.sh
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The bootstrap script regenerates the Android host project. Run it when you need a clean Android scaffold; it intentionally replaces the generated `android/` directory.

A successful CI build confirms dependency resolution, static analysis, unit tests, and release APK compilation. It does not prove camera, microphone, video recording, or offline Hindi recognition works on every physical handset. Those features still need to be checked on the target Redmi phone, including verifying that the Hindi offline speech pack is available.


## Current testing scope and known gaps

- Automated CI covers static analysis and unit tests for text normalization, voice matching, and local session persistence.
- Physical-device verification is still required for camera preview, microphone permission, video/audio recording, camera switching, app background/resume, and Hindi offline recognition.
- Camera colour filters currently affect the preview only; they are not encoded into the recorded video.
- Recordings are stored in the app-private `Documents/recordings` directory and can be browsed, played, and deleted inside the app. Recordings can be shared to apps supported by Android's share sheet.
- Script import currently supports plain-text `.txt` files only.
