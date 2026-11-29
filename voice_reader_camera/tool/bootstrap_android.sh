#!/usr/bin/env bash
set -euo pipefail

# Generate the Android host project from the checked-in Flutter source.
# Run from voice_reader_camera/ on a machine with Flutter and Python 3 installed.
rm -rf android
flutter create --platforms=android --org com.voicereader --project-name voice_reader_camera .

# flutter create generates a demo widget test for MyApp, which this app does not use.
rm -f test/widget_test.dart

python3 - <<'PY'
from pathlib import Path

manifest = Path("android/app/src/main/AndroidManifest.xml")
content = manifest.read_text()

permissions = (
    '    <uses-permission android:name="android.permission.CAMERA" />\n'
    '    <uses-permission android:name="android.permission.RECORD_AUDIO" />\n'
)
if "android.permission.CAMERA" not in content:
    content = content.replace("    <application", permissions + "    <application", 1)

queries = """    <queries>
        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
    </queries>
"""
if "android.speech.RecognitionService" not in content:
    content = content.replace("    <application", queries + "    <application", 1)
manifest.write_text(content)

app_gradle = Path("android/app/build.gradle.kts")
if app_gradle.exists():
    text = app_gradle.read_text()
    text = text.replace("minSdk = flutter.minSdkVersion", "minSdk = 24")
    text = text.replace("compileSdk = flutter.compileSdkVersion", "compileSdk = 36")
    app_gradle.write_text(text)

root_gradle = Path("android/build.gradle.kts")
if root_gradle.exists():
    text = root_gradle.read_text()
    plugin_sdk_patch = """
// Some Flutter plugins still set compileSdk 34 in their own Android block.
// Respect Gradle's evaluation order and force API 36 once plugin DSL is ready.
fun Project.forceCompileSdk(version: Int) {
    val android = extensions.findByName("android") ?: return
    val setter = android.javaClass.methods.firstOrNull { method ->
        method.name in listOf("setCompileSdk", "setCompileSdkVersion") &&
            method.parameterCount == 1 &&
            (method.parameterTypes[0] == Int::class.javaPrimitiveType ||
                method.parameterTypes[0] == Integer::class.java)
    }
    setter?.invoke(android, version)
}

fun Project.maybeForceCompileSdk36() {
    if (pluginManager.hasPlugin("com.android.library") ||
        pluginManager.hasPlugin("com.android.application")
    ) {
        forceCompileSdk(36)
    }
}

subprojects {
    if (state.executed) {
        maybeForceCompileSdk36()
    } else {
        afterEvaluate { maybeForceCompileSdk36() }
    }
}

gradle.projectsEvaluated {
    rootProject.subprojects.forEach { it.maybeForceCompileSdk36() }
}
"""
    if "fun Project.forceCompileSdk" not in text:
        root_gradle.write_text(text.rstrip() + "\n\n" + plugin_sdk_patch)
PY
