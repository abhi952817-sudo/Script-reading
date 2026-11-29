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
# Optional hardware keeps Simple Reading installable without camera/microphone.
if "android.hardware.camera" not in content:
    content = content.replace("    <application", '    <uses-feature android:name="android.hardware.camera" android:required="false" />\n    <uses-feature android:name="android.hardware.microphone" android:required="false" />\n    <application', 1)
content = content.replace('android:label="voice_reader_camera"', 'android:label="Voice Reader"')
content = content.replace('android:label="Voice Reader Camera"', 'android:label="Voice Reader"')
if 'android:allowBackup=' not in content:
    content = content.replace('<application', '<application\n        android:allowBackup="false"', 1)
else:
    import re
    content = re.sub(r'android:allowBackup="[^"]+"', 'android:allowBackup="false"', content, count=1)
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


# Install a branded, dependency-free Android launcher icon (adaptive + legacy).
python3 - <<'PY'
from pathlib import Path
res = Path("android/app/src/main/res")
for folder in ("drawable", "mipmap-anydpi-v26", "mipmap-anydpi", "values"):
    (res / folder).mkdir(parents=True, exist_ok=True)

foreground = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#FFFFFF"
        android:pathData="M30,20 L68,20 Q74,20 74,26 L74,82 Q74,88 68,88 L30,88 Q24,88 24,82 L24,26 Q24,20 30,20 Z"/>
    <path android:fillColor="#0F766E"
        android:pathData="M34,32 L64,32 L64,36 L34,36 Z M34,43 L64,43 L64,47 L34,47 Z M34,54 L52,54 L52,58 L34,58 Z"/>
    <path android:fillColor="#0F766E"
        android:pathData="M78,38 C78,34 81,31 85,31 C89,31 92,34 92,38 L92,56 C92,63 87,68 80,69 L80,77 L74,77 L74,69 C67,68 62,63 62,56 L62,52 L68,52 L68,56 C68,61 72,65 78,65 C84,65 88,61 88,56 L88,38 C88,36 87,35 85,35 C83,35 82,36 82,38 L82,54 L78,54 Z"/>
</vector>"""
(res / "drawable/ic_launcher_foreground.xml").write_text(foreground)
(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text("""<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>""")
(res / "mipmap-anydpi/ic_launcher.xml").write_text(foreground)

colors = res / "values/colors.xml"
existing = colors.read_text() if colors.exists() else "<resources>\n</resources>\n"
if "ic_launcher_background" not in existing:
    existing = existing.replace("</resources>", '    <color name="ic_launcher_background">#0B1820</color>\n</resources>')
colors.write_text(existing)

manifest = Path("android/app/src/main/AndroidManifest.xml")
xml = manifest.read_text().replace('android:label="voice_reader_camera"', 'android:label="Voice Reader"')
manifest.write_text(xml)
PY
