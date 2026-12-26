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

# The app imports text through Android's Storage Access Framework and stores
# recordings in its own app-private directory. It does not need broad shared
# storage access. Remove legacy permissions contributed by transitive plugins.
android_namespace = 'xmlns:android="http://schemas.android.com/apk/res/android"'
tools_namespace = 'xmlns:tools="http://schemas.android.com/tools"'
if tools_namespace not in content:
    content = content.replace(android_namespace, android_namespace + "\n    " + tools_namespace, 1)

storage_permission_removals = (
    '    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" '
    'tools:node="remove" />\n'
    '    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" '
    'tools:node="remove" />\n'
)
if 'tools:node="remove"' not in content:
    content = content.replace(
        "    <application",
        storage_permission_removals + "    <application",
        1,
    )

# Remove the legacy GMA startup ContentProvider so it cannot initialize the
# advertising SDK before the app has completed its UMP consent gate. The app
# still calls MobileAds.initialize() explicitly after UMP says ads are allowed.
ads_provider_removal = """        <provider
            android:name="com.google.android.gms.ads.MobileAdsInitProvider"
            tools:node="remove" />
"""
if "com.google.android.gms.ads.MobileAdsInitProvider" not in content:
    content = content.replace(
        "    </application>",
        ads_provider_removal + "    </application>",
        1,
    )

# WorkManager 2.7 is pulled in transitively by Android SDK dependencies. Its
# automatic App Startup initializer currently crashes before Flutter starts
# on the user's POCO device while creating WorkDatabase. Keep App Startup and
# initialize WorkManager defensively from MainActivity instead.
work_manager_initializer_removal = """        <provider
            android:name="androidx.startup.InitializationProvider"
            android:authorities="${applicationId}.androidx-startup"
            android:exported="false"
            tools:node="merge">
            <meta-data
                android:name="androidx.work.WorkManagerInitializer"
                android:value="androidx.startup"
                tools:node="remove" />
        </provider>
"""
if "androidx.work.WorkManagerInitializer" not in content:
    content = content.replace(
        "    </application>",
        work_manager_initializer_removal + "    </application>",
        1,
    )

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
content = content.replace('android:label="voice_reader_camera"', 'android:label="AK TELEPROMP RECORDER"')
content = content.replace('android:label="Voice Reader Camera"', 'android:label="AK TELEPROMP RECORDER"')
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


# Install the selected Script Reader artwork as the Android launcher icon.
# Use the same transparent WebP as Splash/Home; no extra package or runtime work.
python3 - <<'PY'
from pathlib import Path
from shutil import copy2

logo = Path("assets/images/script_reader_logo.webp")
if not logo.is_file():
    raise SystemExit("Required launcher artwork is missing: " + str(logo))

res = Path("android/app/src/main/res")
for folder in ("drawable-nodpi", "drawable", "mipmap-anydpi-v26", "mipmap-anydpi", "values"):
    (res / folder).mkdir(parents=True, exist_ok=True)

# Android 7+ supports WebP drawables. Keep the original transparent artwork.
copy2(logo, res / "drawable-nodpi/script_reader_logo.webp")

# Adaptive icon safe zone: inset the artwork so launchers can apply circle,
# squircle and rounded-square masks without clipping the logo.
(res / "drawable/ic_launcher_foreground.xml").write_text("""<inset xmlns:android="http://schemas.android.com/apk/res/android"
    android:drawable="@drawable/script_reader_logo"
    android:inset="18dp" />""")

(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text("""<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>""")

# Legacy launchers (Android 7.1 and below) use the same logo as a bitmap.
(res / "mipmap-anydpi/ic_launcher.xml").write_text("""<bitmap xmlns:android="http://schemas.android.com/apk/res/android"
    android:src="@drawable/script_reader_logo"
    android:gravity="center" />""")

colors = res / "values/colors.xml"
existing = colors.read_text() if colors.exists() else "<resources>\n</resources>\n"
if "ic_launcher_background" not in existing:
    existing = existing.replace(
        "</resources>",
        '    <color name="ic_launcher_background">#0B1820</color>\n</resources>'
    )
colors.write_text(existing)

# Remove Flutter's generated generic density PNGs so they cannot override the
# branded anydpi resources on older Android versions.
for folder in res.glob("mipmap-*"):
    if folder.is_dir() and folder.name not in {"mipmap-anydpi", "mipmap-anydpi-v26"}:
        for name in ("ic_launcher.png", "ic_launcher_round.png"):
            candidate = folder / name
            if candidate.exists():
                candidate.unlink()

manifest = Path("android/app/src/main/AndroidManifest.xml")
xml = manifest.read_text()
xml = xml.replace('android:icon="@mipmap/ic_launcher"', 'android:icon="@mipmap/ic_launcher"\n        android:roundIcon="@mipmap/ic_launcher"')
xml = xml.replace('android:label="voice_reader_camera"', 'android:label="AK TELEPROMP RECORDER"')
xml = xml.replace('android:label="Voice Reader Camera"', 'android:label="AK TELEPROMP RECORDER"')
if "com.google.android.gms.ads.APPLICATION_ID" not in xml:
    xml = xml.replace(
        "    </application>",
        '        <meta-data\n'
        '            android:name="com.google.android.gms.ads.APPLICATION_ID"\n'
        '            android:value="ca-app-pub-3940256099942544~3347511713" />\n'
        '    </application>'
    )
manifest.write_text(xml)
PY


# Export camera color effects into saved MP4 files with AndroidX Media3.
# This is an on-demand post-processing step; it does not add frame processing
# overhead while the camera preview/recording is running.
python3 - <<'PY'
from pathlib import Path

app_gradle = Path("android/app/build.gradle.kts")
gradle = app_gradle.read_text()
dependencies = (
    '    implementation("androidx.media3:media3-transformer:1.8.0")\n'
    '    implementation("androidx.media3:media3-effect:1.8.0")\n'
)
if "androidx.media3:media3-transformer" not in gradle:
    if "dependencies {" in gradle:
        gradle = gradle.replace("dependencies {", "dependencies {\n" + dependencies, 1)
    else:
        gradle += "\ndependencies {\n" + dependencies + "}\n"
junit_dependency = '    testImplementation("junit:junit:4.13.2")\n'
if 'testImplementation("junit:junit:4.13.2")' not in gradle:
    if "dependencies {" in gradle:
        gradle = gradle.replace("dependencies {", "dependencies {\n" + junit_dependency, 1)
    else:
        gradle += "\ndependencies {\n" + junit_dependency + "}\n"
# Android Gradle Plugin versions may disable XML reports for unit-test tasks.
# CI relies on those reports to prove that the app's four policy tests actually ran;
# explicitly enable and standardize the report directory for every app Test task.
native_test_report_config = """
// nativeTestXmlReports: keep app JVM test evidence available to CI.
tasks.withType<org.gradle.api.tasks.testing.Test>().configureEach {
    filter {
        isFailOnNoMatchingTests = true
    }
    testLogging {
        events("passed", "skipped", "failed")
    }
    reports.junitXml.required.set(true)
    reports.junitXml.outputLocation.set(
        project.layout.buildDirectory.dir("test-results/${name}")
    )
}
"""
if "nativeTestXmlReports:" not in gradle:
    gradle += "\n" + native_test_report_config
app_gradle.write_text(gradle)

package_name = "com.voicereader.voice_reader_camera"
source_dir = Path("android/app/src/main/kotlin") / Path(*package_name.split("."))
source_dir.mkdir(parents=True, exist_ok=True)
main_activity = source_dir / "MainActivity.kt"
main_activity.write_text(r'''package com.voicereader.voice_reader_camera

import android.net.Uri
import androidx.work.Configuration
import androidx.work.WorkManager
import kotlin.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.common.Effect
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.media.ExifInterface
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import kotlin.math.roundToInt
import kotlin.math.sqrt
import java.util.concurrent.ConcurrentHashMap

class MainActivity : FlutterActivity() {
    private val activeTransformers = ConcurrentHashMap<String, Transformer>()
    companion object {
        private const val CHANNEL = "com.voicereader/video_filter"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // WorkManager is optional to app features. A broken local WorkDatabase
        // must never prevent the Flutter app itself from opening.
        try {
            WorkManager.initialize(applicationContext, Configuration.Builder().build())
        } catch (error: Exception) {
            android.util.Log.w(
                "WorkManagerStartup",
                "WorkManager unavailable; continuing without background work.",
                error
            )
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "applyCaptureProfile" -> {
                        val inputPath = call.argument<String>("inputPath")
                        val outputPath = call.argument<String>("outputPath")
                        val preset = call.argument<String>("preset")
                        val aspectRatio = call.argument<Number>("aspectRatio")?.toFloat()
                        val cropMode = call.argument<String>("cropMode") ?: "fit"
                        if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank() ||
                            preset.isNullOrBlank()
                        ) {
                            result.error("INVALID_ARGUMENT", "Input, output and preset are required", null)
                        } else {
                            exportCaptureProfile(
                                inputPath, outputPath, preset, aspectRatio, cropMode, result
                            )
                        }
                    }
                    "applyPhotoFrame" -> {
                        val inputPath = call.argument<String>("inputPath")
                        val outputPath = call.argument<String>("outputPath")
                        val aspectRatio = call.argument<Number>("aspectRatio")?.toFloat()
                        val cropMode = call.argument<String>("cropMode") ?: "fit"
                        if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank() ||
                            aspectRatio == null || !aspectRatio.isFinite() ||
                            aspectRatio < 0.25f || aspectRatio > 4f ||
                            cropMode !in setOf("fit", "fill")
                        ) {
                            result.error("INVALID_ARGUMENT", "A valid photo frame and Fit/Fill mode are required", null)
                        } else {
                            exportPhotoFrameAsync(
                                inputPath, outputPath, aspectRatio, cropMode, result
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @OptIn(UnstableApi::class)
    private fun exportCaptureProfile(
        inputPath: String,
        outputPath: String,
        preset: String,
        aspectRatio: Float?,
        cropMode: String,
        result: MethodChannel.Result
    ) {
        val input = File(inputPath)
        val output = File(outputPath)
        if (!input.isFile || input.length() <= 0L) {
            result.error("INPUT_NOT_FOUND", "The source recording does not exist or is empty", null)
            return
        }
        if (input.absolutePath == output.absolutePath) {
            result.error("INVALID_OUTPUT_PATH", "The export must not overwrite its source recording", null)
            return
        }
        if (aspectRatio != null && (!aspectRatio.isFinite() || aspectRatio < 0.25f || aspectRatio > 4f)) {
            result.error("INVALID_ASPECT_RATIO", "The requested output aspect ratio is invalid", null)
            return
        }
        if (cropMode !in setOf("fit", "fill")) {
            result.error("INVALID_CROP_MODE", "Crop mode must be fit or fill", null)
            return
        }
        output.parentFile?.mkdirs()
        if (output.exists() && !output.delete()) {
            result.error("OUTPUT_UNAVAILABLE", "Could not prepare the capture-profile output", null)
            return
        }

        val videoEffects = mutableListOf<Effect>()
        if (aspectRatio != null) {
            val layout = if (cropMode == "fill") {
                Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP
            } else {
                Presentation.LAYOUT_SCALE_TO_FIT
            }
            videoEffects.add(Presentation.createForAspectRatio(aspectRatio, layout))
        }
        val colorEffect: Effect? = try {
            CameraEffectFactory.create(preset)
        } catch (_: IllegalArgumentException) {
            result.error("INVALID_PRESET", "Unsupported camera filter: $preset", null)
            return
        }
        if (colorEffect != null) videoEffects.add(colorEffect)
        if (videoEffects.isEmpty()) {
            result.success(inputPath)
            return
        }

        try {
            val mediaItem = MediaItem.fromUri(Uri.fromFile(input))
            val editedItem = EditedMediaItem.Builder(mediaItem)
                .setEffects(Effects(emptyList(), videoEffects))
                .build()
            val transformer = Transformer.Builder(applicationContext)
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(
                        composition: Composition,
                        exportResult: ExportResult
                    ) {
                        activeTransformers.remove(output.absolutePath)
                        runOnUiThread {
                            if (output.isFile && output.length() > 0L) {
                                result.success(output.absolutePath)
                            } else {
                                result.error("EXPORT_EMPTY", "The capture-profile export produced no usable MP4", null)
                            }
                        }
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException
                    ) {
                        activeTransformers.remove(output.absolutePath)
                        output.delete()
                        runOnUiThread {
                            result.error(
                                "EXPORT_FAILED",
                                exportException.message ?: "Capture-profile export failed",
                                null
                            )
                        }
                    }
                })
                .build()
            activeTransformers[output.absolutePath] = transformer
            transformer.start(editedItem, output.absolutePath)
        } catch (error: Exception) {
            activeTransformers.remove(output.absolutePath)
            output.delete()
            result.error("EXPORT_START_FAILED", error.message ?: "Could not start capture-profile export", null)
        }
    }

    private fun exportPhotoFrameAsync(
        inputPath: String,
        outputPath: String,
        aspectRatio: Float,
        cropMode: String,
        result: MethodChannel.Result
    ) {
        Thread({
            try {
                writePhotoFrame(inputPath, outputPath, aspectRatio, cropMode)
                runOnUiThread { result.success(outputPath) }
            } catch (failure: OutOfMemoryError) {
                File(outputPath).delete()
                runOnUiThread {
                    result.error(
                        "PHOTO_FRAME_MEMORY",
                        "There was not enough memory to prepare this photo frame.",
                        null
                    )
                }
            } catch (failure: Exception) {
                File(outputPath).delete()
                runOnUiThread {
                    result.error(
                        "PHOTO_FRAME_FAILED",
                        failure.message ?: "The selected photo frame could not be exported.",
                        null
                    )
                }
            }
        }, "camera-photo-frame").start()
    }

    private fun writePhotoFrame(
        inputPath: String,
        outputPath: String,
        targetAspectRatio: Float,
        cropMode: String
    ) {
        val input = File(inputPath)
        val output = File(outputPath)
        if (!input.isFile || input.length() <= 0L) {
            throw IOException("The captured source photo is missing or empty.")
        }
        if (input.canonicalPath == output.canonicalPath) {
            throw IOException("Photo frame export must not overwrite the source image.")
        }
        val privateRoot = File(applicationInfo.dataDir).canonicalPath + File.separator
        if (!output.canonicalPath.startsWith(privateRoot)) {
            throw IOException("Photo frame output must remain in app-private storage.")
        }
        if (targetAspectRatio < 0.25f || targetAspectRatio > 4f ||
            !targetAspectRatio.isFinite() || cropMode !in setOf("fit", "fill")
        ) {
            throw IOException("The selected photo frame settings are invalid.")
        }
        output.parentFile?.mkdirs()
        if (output.exists() && !output.delete()) {
            throw IOException("The temporary photo output could not be prepared.")
        }

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(input.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw IOException("The captured image dimensions could not be read.")
        }
        val maxPixels = 20_000_000L
        var sampleSize = 1
        while ((bounds.outWidth.toLong() / sampleSize) *
            (bounds.outHeight.toLong() / sampleSize) > maxPixels
        ) {
            sampleSize *= 2
        }
        val decoded = BitmapFactory.decodeFile(
            input.absolutePath,
            BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
        ) ?: throw IOException("The captured JPEG could not be decoded.")

        var oriented: Bitmap? = null
        var outputBitmap: Bitmap? = null
        try {
            oriented = orientPhotoFromExif(input.absolutePath, decoded)
            val source = oriented ?: throw IOException("The captured photo orientation could not be prepared.")
            val sourceRatio = source.width.toFloat() / source.height.toFloat()
            if (cropMode == "fit") {
                val frameWidth: Int
                val frameHeight: Int
                if (sourceRatio > targetAspectRatio) {
                    frameWidth = source.width
                    frameHeight = (frameWidth / targetAspectRatio)
                        .roundToInt().coerceAtLeast(source.height)
                } else {
                    frameHeight = source.height
                    frameWidth = (frameHeight * targetAspectRatio)
                        .roundToInt().coerceAtLeast(source.width)
                }
                val scale = minOf(
                    1.0,
                    sqrt(maxPixels.toDouble() /
                        (frameWidth.toDouble() * frameHeight.toDouble()))
                )
                val outputWidth = (frameWidth * scale).roundToInt().coerceAtLeast(1)
                val outputHeight = (frameHeight * scale).roundToInt().coerceAtLeast(1)
                outputBitmap = Bitmap.createBitmap(
                    outputWidth,
                    outputHeight,
                    Bitmap.Config.ARGB_8888
                )
                val canvas = Canvas(outputBitmap!!)
                canvas.drawColor(Color.BLACK)
                val contentWidth = if (sourceRatio > targetAspectRatio) {
                    outputWidth.toFloat()
                } else {
                    outputHeight * sourceRatio
                }
                val contentHeight = if (sourceRatio > targetAspectRatio) {
                    outputWidth / sourceRatio
                } else {
                    outputHeight.toFloat()
                }
                val left = (outputWidth - contentWidth) / 2f
                val top = (outputHeight - contentHeight) / 2f
                val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                canvas.drawBitmap(
                    source,
                    null,
                    RectF(left, top, left + contentWidth, top + contentHeight),
                    paint
                )
            } else {
                val cropWidth = if (sourceRatio > targetAspectRatio) {
                    (source.height * targetAspectRatio)
                        .roundToInt().coerceIn(1, source.width)
                } else {
                    source.width
                }
                val cropHeight = if (sourceRatio > targetAspectRatio) {
                    source.height
                } else {
                    (source.width / targetAspectRatio)
                        .roundToInt().coerceIn(1, source.height)
                }
                val cropLeft = (source.width - cropWidth) / 2
                val cropTop = (source.height - cropHeight) / 2
                outputBitmap = Bitmap.createBitmap(
                    source, cropLeft, cropTop, cropWidth, cropHeight
                )
            }

            FileOutputStream(output).use { stream ->
                if (!outputBitmap!!.compress(Bitmap.CompressFormat.JPEG, 95, stream)) {
                    throw IOException("The processed photo could not be written as JPEG.")
                }
            }
            if (!output.isFile || output.length() <= 0L) {
                throw IOException("The processed photo output is empty.")
            }
        } catch (failure: Exception) {
            output.delete()
            throw failure
        } finally {
            if (outputBitmap != null &&
                outputBitmap !== oriented &&
                outputBitmap !== decoded
            ) {
                outputBitmap!!.recycle()
            }
            if (oriented != null && oriented !== decoded) oriented!!.recycle()
            decoded.recycle()
        }
    }

    private fun orientPhotoFromExif(inputPath: String, source: Bitmap): Bitmap {
        val orientation = try {
            ExifInterface(inputPath).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL
            )
        } catch (_: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.setRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.setRotate(-90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.setRotate(270f)
            else -> return source
        }
        return Bitmap.createBitmap(
            source, 0, 0, source.width, source.height, matrix, true
        )
    }




}
''')
PY


# Install the checked-in strict matched-recording Android implementation after
# flutter create regenerates the platform project.
native_dir="android/app/src/main/kotlin/com/voicereader/voice_reader_camera"
mkdir -p "$native_dir"
cp "tool/android/MatchedRecordingProcessor.kt" "$native_dir/MatchedRecordingProcessor.kt"
cp "tool/android/CameraEffectFactory.kt" "$native_dir/CameraEffectFactory.kt"
cp "tool/android/LiveMatchedAudioEngine.kt" "$native_dir/LiveMatchedAudioEngine.kt"
cp "tool/android/StrictLiveSpeechErrorPolicy.kt" "$native_dir/StrictLiveSpeechErrorPolicy.kt"
cp "tool/android/LiveCamera2SegmentEngine.kt" "$native_dir/LiveCamera2SegmentEngine.kt"

native_test_dir="android/app/src/test/kotlin/com/voicereader/voice_reader_camera"
mkdir -p "$native_test_dir"
cp "tool/android/StrictLiveSpeechErrorPolicyTest.kt" "$native_test_dir/StrictLiveSpeechErrorPolicyTest.kt"
cp "tool/android/MediaSafetyPoliciesTest.kt" "$native_test_dir/MediaSafetyPoliciesTest.kt"
cp "tool/android/NativeThreadShutdownGuard.kt" "$native_dir/NativeThreadShutdownGuard.kt"
cp "tool/android/NativeThreadShutdownGuardTest.kt" "$native_test_dir/NativeThreadShutdownGuardTest.kt"
cp "tool/android/ConcurrentCameraCapabilityProbe.kt" "$native_dir/ConcurrentCameraCapabilityProbe.kt"
cp "tool/android/ConcurrentDualCameraRecordingEngine.kt" "$native_dir/ConcurrentDualCameraRecordingEngine.kt"
cp "tool/android/MediaSafetyPolicies.kt" "$native_dir/MediaSafetyPolicies.kt"

python3 - <<'PY'
from pathlib import Path

main_activity = Path(
    "android/app/src/main/kotlin/com/voicereader/voice_reader_camera/MainActivity.kt"
)
content = main_activity.read_text()

property_anchor = "    private val activeTransformers = ConcurrentHashMap<String, Transformer>()"
if property_anchor not in content:
    raise SystemExit("Matched recording bootstrap could not find MainActivity transformer property.")
if "MatchedRecordingProcessor(applicationContext)" not in content:
    content = content.replace(
        property_anchor,
        property_anchor
        + "\n    private val matchedRecordingProcessor by lazy { MatchedRecordingProcessor(applicationContext) }"
        + "\n    private var liveAudioEventSink: io.flutter.plugin.common.EventChannel.EventSink? = null"
        + "\n    private val liveAudioEngineDelegate = lazy { LiveMatchedAudioEngine(applicationContext) { event -> runOnUiThread { liveAudioEventSink?.success(event) } } }"
        + "\n    private val liveAudioEngine by liveAudioEngineDelegate"
        + "\n    private val nativeEngineCleanupLock = Any()"
        + "\n    private var liveCamera2EventSink: io.flutter.plugin.common.EventChannel.EventSink? = null"
        + "\n    private var liveCamera2Engine: LiveCamera2SegmentEngine? = null"
        + "\n    private var dualCameraEventSink: io.flutter.plugin.common.EventChannel.EventSink? = null"
        + "\n    private var dualCameraRecordingEngine: ConcurrentDualCameraRecordingEngine? = null",
        1,
    )

channel_anchor = """                exportCaptureProfile(inputPath, outputPath, preset, aspectRatio, cropMode, result)
            }
    }

    @OptIn(UnstableApi::class)
"""
channel_replacement = """                exportCaptureProfile(inputPath, outputPath, preset, aspectRatio, cropMode, result)
            }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/matched_recording"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "exportMatchedClips" -> {
                    val inputPath = call.argument<String>("inputPath")
                    val windows = call.argument<List<Map<String, Any>>>("windows")
                    val filterPreset = call.argument<String>("filterPreset") ?: "none"
                    val retainOriginal = call.argument<Boolean>("retainOriginalRecording") ?: true
                    val aspectRatio = call.argument<Number>("aspectRatio")?.toFloat()
                    val cropMode = call.argument<String>("cropMode") ?: "fit"
                    if (inputPath.isNullOrBlank() || windows.isNullOrEmpty()) {
                        result.error("INVALID_ARGUMENT", "Source path and accepted clip windows are required", null)
                    } else {
                        matchedRecordingProcessor.exportMatchedClips(
                            inputPath, windows, filterPreset, retainOriginal,
                            aspectRatio, cropMode, result
                        )
                    }
                }
                "mergeSilentVideoWithAudio" -> {
                    val videoPath = call.argument<String>("videoPath")
                    val audioPath = call.argument<String>("audioPath")
                    val outputPath = call.argument<String>("outputPath")
                    val audioOffsetUs = call.argument<Number>("audioOffsetUs")?.toLong()
                    if (videoPath.isNullOrBlank() || audioPath.isNullOrBlank() ||
                        outputPath.isNullOrBlank() || audioOffsetUs == null
                    ) {
                        result.error("INVALID_ARGUMENT", "Video, audio, output paths and audio offset are required", null)
                    } else {
                        matchedRecordingProcessor.mergeSilentVideoWithAudio(
                            videoPath, audioPath, outputPath, audioOffsetUs, result
                        )
                    }
                }
                "mergeVideoSegmentsWithAudio" -> {
                    val segments = call.argument<List<Map<String, Any>>>("segments")
                    val audioPath = call.argument<String>("audioPath")
                    val outputPath = call.argument<String>("outputPath")
                    val audioOffsetUs = call.argument<Number>("audioOffsetUs")?.toLong()
                    if (segments.isNullOrEmpty() || audioPath.isNullOrBlank() ||
                        outputPath.isNullOrBlank() || audioOffsetUs == null
                    ) {
                        result.error("INVALID_ARGUMENT", "Video segments, audio, output path and audio offset are required", null)
                    } else {
                        matchedRecordingProcessor.mergeVideoSegmentsWithAudio(
                            segments, audioPath, outputPath, audioOffsetUs, result
                        )
                    }
                }
                "mergeCameraXSegments" -> {
                    val segmentPaths = call.argument<List<String>>("segmentPaths")
                    val outputPath = call.argument<String>("outputPath")
                    if (segmentPaths.isNullOrEmpty() || outputPath.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "CameraX segment paths and output path are required", null)
                    } else {
                        matchedRecordingProcessor.mergeCameraXSegments(segmentPaths, outputPath, result)
                    }
                }
                else -> result.notImplemented()
            }
        }

        io.flutter.plugin.common.EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/live_matched_audio_events"
        ).setStreamHandler(object : io.flutter.plugin.common.EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: io.flutter.plugin.common.EventChannel.EventSink?) {
                liveAudioEventSink = events
            }

            override fun onCancel(arguments: Any?) {
                liveAudioEventSink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/live_matched_audio"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getElapsedRealtimeNanos" -> result.success(android.os.SystemClock.elapsedRealtimeNanos())
                "startCapture" -> {
                    val audioPath = call.argument<String>("audioPath")
                    val localeId = call.argument<String>("localeId")
                    if (audioPath.isNullOrBlank() || localeId.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "Audio path and language are required", null)
                    } else {
                        liveAudioEngine.start(audioPath, localeId, result)
                    }
                }
                "stopCapture" -> liveAudioEngine.stop(result)
                else -> result.notImplemented()
            }
        }

        liveCamera2Engine = LiveCamera2SegmentEngine(
            this,
            flutterEngine.renderer,
        ) { event ->
            runOnUiThread { liveCamera2EventSink?.success(event) }
        }

        io.flutter.plugin.common.EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/live_camera2_events"
        ).setStreamHandler(object : io.flutter.plugin.common.EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: io.flutter.plugin.common.EventChannel.EventSink?) {
                liveCamera2EventSink = events
            }
            override fun onCancel(arguments: Any?) {
                liveCamera2EventSink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/live_camera2"
        ).setMethodCallHandler { call, result ->
            val engine = liveCamera2Engine
            when (call.method) {
                "startRecording" -> {
                    val front = call.argument<Boolean>("useFrontCamera") ?: false
                    val directory = call.argument<String>("segmentsDirectory")
                    val retain = call.argument<Boolean>("retainOriginal") ?: true
                    val ring = call.argument<Number>("ringBufferMs")?.toInt() ?: 20000
                    if (directory.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "A private segment directory is required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.startRecording(front, directory, retain, ring, result)
                    }
                }
                "switchCameraLens" -> {
                    val front = call.argument<Boolean>("useFrontCamera")
                    if (front == null) {
                        result.error("INVALID_ARGUMENT", "The requested camera lens is required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.switchCameraLens(front, result)
                    }
                }
                "pinPendingWindow" -> {
                    val id = call.argument<String>("id")
                    val start = call.argument<Number>("startMs")?.toLong()
                    val end = call.argument<Number>("endMs")?.toLong()
                    if (id.isNullOrBlank() || start == null || end == null) {
                        result.error("INVALID_ARGUMENT", "Pending window identity and timing are required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.pinPendingWindow(id, start, end, result)
                    }
                }
                "acceptWindow" -> {
                    val id = call.argument<String>("id")
                    val start = call.argument<Number>("startMs")?.toLong()
                    val end = call.argument<Number>("endMs")?.toLong()
                    if (id.isNullOrBlank() || start == null || end == null) {
                        result.error("INVALID_ARGUMENT", "Accepted window identity and timing are required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.acceptWindow(id, start, end, result)
                    }
                }
                "releasePendingWindow" -> {
                    val id = call.argument<String>("id")
                    if (id.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "Pending window identity is required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.releasePendingWindow(id, result)
                    }
                }
                "commitWindow" -> {
                    val start = call.argument<Number>("startMs")?.toLong()
                    val end = call.argument<Number>("endMs")?.toLong()
                    if (start == null || end == null) {
                        result.error("INVALID_ARGUMENT", "Accepted clip window start and end are required.", null)
                    } else if (engine == null) {
                        result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    } else {
                        engine.commitWindow(start, end, result)
                    }
                }
                "setZoomLevel" -> {
                    val level = call.argument<Number>("level")?.toDouble()
                    if (level == null) result.error("INVALID_ARGUMENT", "Zoom level is required.", null)
                    else if (engine == null) result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    else engine.setZoomLevel(level, result)
                }
                "setExposureOffset" -> {
                    val ev = call.argument<Number>("ev")?.toDouble()
                    if (ev == null) result.error("INVALID_ARGUMENT", "Exposure EV is required.", null)
                    else if (engine == null) result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    else engine.setExposureOffset(ev, result)
                }
                "focusAndExposeAt" -> {
                    val x = call.argument<Number>("x")?.toDouble()
                    val y = call.argument<Number>("y")?.toDouble()
                    if (x == null || y == null) result.error("INVALID_ARGUMENT", "Focus coordinates are required.", null)
                    else if (engine == null) result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    else engine.focusAndExposeAt(x, y, result)
                }
                "setTorchEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (engine == null) result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    else engine.setTorchEnabled(enabled, result)
                }
                "stopRecording" -> {
                    if (engine == null) result.error("CAMERA2_UNAVAILABLE", "Camera2 engine is not initialized.", null)
                    else engine.stopRecording(result)
                }
                "abortRecording" -> {
                    val engineToAbort = engine
                    Thread({
                        try {
                            synchronized(nativeEngineCleanupLock) {
                                engineToAbort?.close()
                            }
                            runOnUiThread { result.success(null) }
                        } catch (failure: Exception) {
                            runOnUiThread {
                                result.error(
                                    "CAMERA2_ABORT_FAILED",
                                    failure.message ?: "Camera2 recording cleanup failed.",
                                    null,
                                )
                            }
                        }
                    }, "strict-camera2-abort").start()
                }
                else -> result.notImplemented()
            }
        }
    }

    @OptIn(UnstableApi::class)
"""
if channel_anchor not in content:
    raise SystemExit("Matched recording bootstrap could not find MainActivity channel insertion point.")
content = content.replace(channel_anchor, channel_replacement, 1)
if "override fun onDestroy()" not in content:
    content = content.replace(
        "    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {",
        "    override fun onDestroy() {\n        val audioToClose = if (liveAudioEngineDelegate.isInitialized()) liveAudioEngine else null\n        val cameraToClose = liveCamera2Engine\n        val dualCameraToClose = dualCameraRecordingEngine\n        liveAudioEventSink = null\n        liveCamera2EventSink = null\n        dualCameraEventSink = null\n        liveCamera2Engine = null\n        dualCameraRecordingEngine = null\n        Thread({\n            synchronized(nativeEngineCleanupLock) {\n                try { audioToClose?.close() } catch (_: Exception) {}\n                try { cameraToClose?.close() } catch (_: Exception) {}\n                try { dualCameraToClose?.close() } catch (_: Exception) {}\n            }\n        }, \"teleprompter-native-cleanup\").start()\n        super.onDestroy()\n    }\n\n    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {",
        1,
    )
    main_activity.write_text(content)

main_activity.write_text(content)
PY


# Add a read-only Camera2 concurrent front/rear capability probe. The probe
# does not open cameras or claim dual capture is implemented.
python3 - <<'PY'
from pathlib import Path

main_activity = Path(
    "android/app/src/main/kotlin/com/voicereader/voice_reader_camera/MainActivity.kt"
)
content = main_activity.read_text()
anchor = "        super.configureFlutterEngine(flutterEngine)\n"
registration = '''        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/camera_capabilities"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "inspectConcurrentCameras" -> result.success(
                    ConcurrentCameraCapabilityProbe.probe(applicationContext)
                )
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/camera_recording_capabilities"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "inspectCameraRecording" -> {
                    val cameraId = call.argument<String>("cameraId")
                    if (cameraId.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "A camera ID is required.", null)
                    } else {
                        result.success(CameraRecordingCapabilityProbe.inspect(applicationContext, cameraId))
                    }
                }
                else -> result.notImplemented()
            }
        }
'''
if "com.voicereader/camera_capabilities" not in content:
    if anchor not in content:
        raise SystemExit("Camera capability bootstrap could not find configureFlutterEngine anchor.")
    content = content.replace(anchor, anchor + registration, 1)
    main_activity.write_text(content)
PY

# Register one shared native owner for dual-camera capture and GPU composition.
python3 - <<'PY'
from pathlib import Path

main_activity = Path(
    "android/app/src/main/kotlin/com/voicereader/voice_reader_camera/MainActivity.kt"
)
content = main_activity.read_text()
anchor = '        liveCamera2Engine = LiveCamera2SegmentEngine(\n'
if "ConcurrentDualCameraRecordingEngine(" not in content:
    start = content.find(anchor)
    if start < 0:
        raise SystemExit("Dual-camera bootstrap could not find the existing Camera2 engine initialization.")
    end_marker = '''        }

        io.flutter.plugin.common.EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/live_camera2_events"
'''
    end = content.find(end_marker, start)
    if end < 0:
        raise SystemExit("Dual-camera bootstrap could not find the Camera2 event channel boundary.")
    registration = '''        dualCameraRecordingEngine = ConcurrentDualCameraRecordingEngine(
            this,
            flutterEngine.renderer,
        ) { event ->
            runOnUiThread { dualCameraEventSink?.success(event) }
        }

        io.flutter.plugin.common.EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/dual_camera_events"
        ).setStreamHandler(object : io.flutter.plugin.common.EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: io.flutter.plugin.common.EventChannel.EventSink?) {
                dualCameraEventSink = events
            }
            override fun onCancel(arguments: Any?) {
                dualCameraEventSink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.voicereader/dual_camera"
        ).setMethodCallHandler { call, result ->
            val engine = dualCameraRecordingEngine
            when (call.method) {
                "startRecording" -> {
                    val outputPath = call.argument<String>("outputPath")
                    val layout = call.argument<String>("layout") ?: "split"
                    val aspectRatio = call.argument<Double>("aspectRatio")?.toFloat() ?: (16f / 9f)
                    val cropMode = call.argument<String>("cropMode") ?: "fit"
                    val pipScale = call.argument<Double>("pipScale")?.toFloat() ?: 0.34f
                    val pipX = call.argument<Double>("pipX")?.toFloat() ?: 0.98f
                    val pipY = call.argument<Double>("pipY")?.toFloat() ?: 0.98f
                    if (outputPath.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "A private output path is required.", null)
                    } else if (engine == null) {
                        result.error("DUAL_CAMERA_UNAVAILABLE", "The dual-camera engine is not initialized.", null)
                    } else {
                        engine.startRecording(
                            outputPath, layout, aspectRatio, cropMode,
                            pipScale, pipX, pipY, result
                        )
                    }
                }
                "pauseRecording" -> {
                    if (engine == null) result.error("DUAL_CAMERA_UNAVAILABLE", "The dual-camera engine is not initialized.", null)
                    else engine.pauseRecording(result)
                }
                "resumeRecording" -> {
                    if (engine == null) result.error("DUAL_CAMERA_UNAVAILABLE", "The dual-camera engine is not initialized.", null)
                    else engine.resumeRecording(result)
                }
                "stopRecording" -> {
                    if (engine == null) result.error("DUAL_CAMERA_UNAVAILABLE", "The dual-camera engine is not initialized.", null)
                    else engine.stopRecording(result)
                }
                "close" -> {
                    engine?.close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

'''
    insertion_point = end + len("        }")
    content = content[:insertion_point] + "\n\n" + registration + content[insertion_point:]
    main_activity.write_text(content)
PY

# Install the selected transparent Script Reader artwork in Android's native splash resources.
python3 - <<'PY'
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET

asset = Path("assets/images/script_reader_logo.webp")
if not asset.is_file():
    raise SystemExit(f"Required Script Reader logo is missing: {asset}")
image_bytes = asset.read_bytes()
if len(image_bytes) < 16 or image_bytes[:4] != b"RIFF" or image_bytes[8:12] != b"WEBP":
    raise SystemExit("Script Reader logo asset is not a valid WebP image.")

android_ns = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", android_ns)
res = Path("android/app/src/main/res")
background = "#07091F"

colors_path = res / "values/colors.xml"
colors_path.parent.mkdir(parents=True, exist_ok=True)
colors_root = ET.parse(colors_path).getroot() if colors_path.exists() else ET.Element("resources")
splash_color = next((item for item in colors_root.findall("color") if item.get("name") == "script_reader_splash_background"), None)
if splash_color is None:
    splash_color = ET.SubElement(colors_root, "color", {"name": "script_reader_splash_background"})
splash_color.text = background
ET.indent(colors_root, space="    ")
ET.ElementTree(colors_root).write(colors_path, encoding="utf-8", xml_declaration=True)

logo_drawable = res / "drawable-nodpi/script_reader_logo.webp"
logo_drawable.parent.mkdir(parents=True, exist_ok=True)
shutil.copy2(asset, logo_drawable)

launch_background = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    f'<layer-list xmlns:android="{android_ns}">\n'
    '    <item android:drawable="@color/script_reader_splash_background" />\n'
    '    <item android:gravity="center">\n'
    '        <bitmap android:src="@drawable/script_reader_logo" android:gravity="center" android:tileMode="disabled" />\n'
    '    </item>\n'
    '</layer-list>\n'
)
for folder in ("drawable", "drawable-v21"):
    destination = res / folder / "launch_background.xml"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(launch_background, encoding="utf-8")

def ensure_style(path: Path, launch_items: dict[str, str], normal_items: dict[str, str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    root = ET.parse(path).getroot() if path.exists() else ET.Element("resources")
    def get_style(name: str) -> ET.Element:
        style = next((node for node in root.findall("style") if node.get("name") == name), None)
        if style is None:
            style = ET.SubElement(root, "style", {"name": name, "parent": "@android:style/Theme.Light.NoTitleBar"})
        return style
    def set_items(style: ET.Element, values: dict[str, str]) -> None:
        for name, value in values.items():
            item = next((child for child in style.findall("item") if child.get("name") == name), None)
            if item is None:
                item = ET.SubElement(style, "item", {"name": name})
            item.text = value
    set_items(get_style("LaunchTheme"), launch_items)
    set_items(get_style("NormalTheme"), normal_items)
    ET.indent(root, space="    ")
    ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)

ensure_style(
    res / "values/styles.xml",
    {
        "android:windowBackground": "@drawable/launch_background",
        "android:statusBarColor": "@color/script_reader_splash_background",
        "android:navigationBarColor": "@color/script_reader_splash_background",
        "android:windowLightStatusBar": "false",
    },
    {"android:windowBackground": "@color/script_reader_splash_background"},
)
ensure_style(
    res / "values-v31/styles.xml",
    {
        "android:windowSplashScreenBackground": "@color/script_reader_splash_background",
        "android:windowSplashScreenAnimatedIcon": "@drawable/script_reader_logo",
        "android:windowSplashScreenIconBackgroundColor": "@color/script_reader_splash_background",
        "android:windowBackground": "@color/script_reader_splash_background",
    },
    {"android:windowBackground": "@color/script_reader_splash_background"},
)

manifest = Path("android/app/src/main/AndroidManifest.xml")
manifest_text = manifest.read_text(encoding="utf-8")
if "io.flutter.embedding.android.NormalTheme" not in manifest_text:
    activity = re.search(r"<activity\b[^>]*>", manifest_text, flags=re.DOTALL)
    if activity is None:
        raise SystemExit("Could not find MainActivity in the generated Android manifest.")
    metadata = (
        '\n            <meta-data '
        'android:name="io.flutter.embedding.android.NormalTheme" '
        'android:resource="@style/NormalTheme" />'
    )
    manifest_text = manifest_text[:activity.end()] + metadata + manifest_text[activity.end():]
    manifest.write_text(manifest_text, encoding="utf-8")
PY

 
# Install and register the fail-closed Android speech capability bridge.
# Keep the generated MainActivity patch idempotent so bootstrap can be rerun.
native_dir="android/app/src/main/kotlin/com/voicereader/voice_reader_camera"
cp "tool/android/SpeechRecognitionCapabilityHandler.kt" "$native_dir/SpeechRecognitionCapabilityHandler.kt"

python3 - <<'PY'
from pathlib import Path

main_activity = Path(
    "android/app/src/main/kotlin/com/voicereader/voice_reader_camera/MainActivity.kt"
)
content = main_activity.read_text()
registration = """        SpeechRecognitionCapabilityHandler.register(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger
        )
"""
if "SpeechRecognitionCapabilityHandler.register(" not in content:
    anchor = "super.configureFlutterEngine(flutterEngine)"
    anchor_start = content.find(anchor)
    if anchor_start < 0:
        raise SystemExit("Speech capability bootstrap could not find configureFlutterEngine.")
    line_end = content.find("\n", anchor_start)
    if line_end < 0:
        raise SystemExit("Speech capability bootstrap found a truncated configureFlutterEngine line.")
    content = content[:line_end + 1] + registration + content[line_end + 1:]
    main_activity.write_text(content)

# A rerun must leave exactly one registered capability channel.
registration_count = content.count("SpeechRecognitionCapabilityHandler.register(")
if registration_count != 1:
    raise SystemExit(
        "Speech capability bootstrap expected exactly one MainActivity registration; "
        f"found {registration_count}."
    )
PY
