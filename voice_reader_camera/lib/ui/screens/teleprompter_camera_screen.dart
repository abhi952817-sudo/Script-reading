import 'dart:async';
import 'dart:io';
import 'dart:ui' show Offset;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show Clipboard, SystemChrome, SystemUiMode;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import '../../utils/app_foreground_state.dart';
import '../../utils/permission_access_state.dart';
import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/matched_recording_processor_service.dart';
import '../../services/live_matched_recording_service.dart';
import '../../services/live_camera2_recording_service.dart';
import '../../services/dual_camera_recording_service.dart';
import '../../services/dual_camera_capability_service.dart';
import '../../services/recording_file_store.dart';
import '../../services/video_filter_export_service.dart';
import '../../services/speech_controller_service.dart';
import '../../services/speech_recognition_capability_service.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/camera_background_view.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/session_control_bar.dart';
import '../widgets/settings_filter_sheet.dart';
import '../widgets/camera_zoom_dial.dart';
import '../widgets/script_format_dialog.dart';
import 'saved_recordings_screen.dart';

class TeleprompterCameraScreen extends StatefulWidget {
  const TeleprompterCameraScreen({super.key});

  @override
  State<TeleprompterCameraScreen> createState() => _TeleprompterCameraScreenState();
}

class _TeleprompterCameraScreenState extends State<TeleprompterCameraScreen>
    with WidgetsBindingObserver {
  final ReaderSessionController _sessionController = ReaderSessionController();
  final SpeechControllerService _speechService = SpeechControllerService();
  final CameraRecorderService _cameraService = CameraRecorderService();
  final MatchedRecordingProcessorService _matchedRecordingProcessor =
      MatchedRecordingProcessorService();
  final LiveMatchedRecordingService _liveMatchedRecordingService =
      LiveMatchedRecordingService();
  final LiveCamera2RecordingService _liveCamera2Service =
      LiveCamera2RecordingService();
  final DualCameraRecordingService _dualCameraService =
      DualCameraRecordingService();
  final RecordingFileStore _recordingFileStore = RecordingFileStore();
  final VideoFilterExportService _videoFilterExportService = VideoFilterExportService();
  LiveCamera2Capabilities? _liveCamera2Capabilities;
  DualCameraPreview? _dualCameraPreview;
  DualCameraCapability? _dualCameraCapability;
  String? _dualCameraOutputPath;
  StreamSubscription<Map<Object?, Object?>>? _dualCameraEventSubscription;
  bool _dualCameraModeEnabled = false;
  bool _dualCameraPaused = false;
  late final Future<DualCameraCapability> _dualCameraCapabilityFuture =
      DualCameraCapabilityService().inspect();
  String? _liveCameraSegmentDirectory;
  String? _cameraXSegmentDirectory;
  final List<String> _cameraXSegmentPaths = [];
  bool _cameraXHasSwitched = false;
  bool _isCameraSwitching = false;
  Completer<void>? _cameraSwitchCompletion;
  int? _lastPinnedPendingId;
  int _lastPinnedPendingEndMs = 0;
  Future<void> _liveCameraWindowQueue = Future<void>.value();
  final TextEditingController _pasteController = TextEditingController();
  bool _isScriptLoaderExpanded = false;
  bool _photoModeSelected = false;
  bool _isTakingPhoto = false;
  bool _isDpadExpanded = false;
  bool _isZoomDialOpen = false;
  Timer? _zoomApplyTimer;
  bool _gridEnabled = false;
  bool _immersiveCamera = false;
  Timer? _recordingCountdownTimer;
  Completer<bool>? _recordingCountdownCompleter;
  int? _recordingCountdownValue;
  bool _cameraInitializing = false;
  bool _torchEnabled = false;
  double _zoomLevel = 1.0;
  double _exposureOffset = 0;
  Offset? _focusIndicator;
  Timer? _focusIndicatorTimer;
  bool _speechRestarting = false;
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  bool _isFinalizingRecording = false;
  bool _isStartingRecording = false;
  Future<void> _cameraLifecycleQueue = Future<void>.value();
  late final AppForegroundState _foregroundState;
  bool _cameraPermissionDenied = false;
  bool _cameraPermissionNeedsSettings = false;
  bool _microphonePermissionDenied = false;
  bool _microphonePermissionNeedsSettings = false;
  bool _microphonePermissionWasRequested = false;
  final Stopwatch _recordingDurationStopwatch = Stopwatch();
  Timer? _recordingDurationTimer;
  Timer? _timingWordTimer;
  Stopwatch? _timingWordStopwatch;
  Duration? _timingActiveWordDuration;
  Duration? _timingRemainingWordDuration;
  bool _timingScrollRunning = false;
  bool _resumeTimingOnForeground = false;
  double _highlightSwipeDistance = 0;

  @override
  void initState() {
    super.initState();
    _foregroundState = AppForegroundState(
      initialState: WidgetsBinding.instance.lifecycleState,
    );
    WidgetsBinding.instance.addObserver(this);
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _sessionController.initialize();
    if (!mounted) return;
    if (_pasteController.text.trim().isEmpty) {
      _pasteController.text = _sessionController.lastScriptText;
    }
    final capability = await _dualCameraCapabilityFuture;
    if (!mounted) return;
    setState(() => _dualCameraCapability = capability);
    if (_foregroundState.isForeground) _queueCameraLifecycle(_initCamera);
  }

  Future<void> _initCamera({bool requestIfDenied = true}) async {
    if (_cameraInitializing || !mounted || !_foregroundState.isForeground ||
        _liveCamera2Service.isActive || _sessionController.isRecording) return;
    _cameraInitializing = true;
    try {
      if (!await _requestCameraPermission(requestIfDenied: requestIfDenied) ||
          !mounted || !_foregroundState.isForeground) {
        return;
      }

      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
      settings: _sessionController.settings,
      );
      if (!mounted || !_foregroundState.isForeground) {
        await _cameraService.dispose();
        return;
      }
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (_cameraService.lastConfigurationWarning != null) {
        _sessionController.setStatusMessage(_cameraService.lastConfigurationWarning!);
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) _sessionController.setStatusMessage('Camera unavailable: $error');
    } finally {
      _cameraInitializing = false;
    }
  }

  Future<bool> _requestCameraPermission({bool requestIfDenied = true}) {
    return _ensurePermission(
      Permission.camera,
      permissionName: 'Camera',
      requestIfDenied: requestIfDenied,
      isCamera: true,
    );
  }

  Future<bool> _requestMicrophonePermission({bool requestIfDenied = true}) {
    if (requestIfDenied) _microphonePermissionWasRequested = true;
    return _ensurePermission(
      Permission.microphone,
      permissionName: 'Microphone',
      requestIfDenied: requestIfDenied,
      isCamera: false,
    );
  }

  Future<bool> _ensurePermission(
    Permission permission, {
    required String permissionName,
    required bool requestIfDenied,
    required bool isCamera,
  }) async {
    if (!mounted || !_foregroundState.isForeground) return false;

    var status = await permission.status;
    if (!mounted || !_foregroundState.isForeground) return false;
    var access = permissionAccessState(status);

    if (access == PermissionAccessState.denied && requestIfDenied) {
      status = await permission.request();
      if (!mounted || !_foregroundState.isForeground) return false;
      access = permissionAccessState(status);
    }

    final denied = access != PermissionAccessState.granted;
    final needsSettings = access == PermissionAccessState.permanentlyDenied ||
        access == PermissionAccessState.restricted;

    if (mounted) {
      setState(() {
        if (isCamera) {
          _cameraPermissionDenied = denied;
          _cameraPermissionNeedsSettings = needsSettings;
        } else {
          _microphonePermissionDenied = denied;
          _microphonePermissionNeedsSettings = needsSettings;
        }
      });
    }

    if (!denied) return true;

    if (needsSettings) {
      _sessionController.setStatusMessage(
        '$permissionName permission is blocked. Open this app\'s Settings and allow access.',
      );
    } else {
      _sessionController.setStatusMessage(
        '$permissionName permission was not granted. Allow it to use this feature.',
      );
    }
    return false;
  }

  Future<void> _openPermissionSettings(String permissionName) async {
    final opened = await openAppSettings();
    if (!mounted) return;
    _sessionController.setStatusMessage(
      opened
          ? 'App Settings opened. Allow $permissionName access, then return to the app.'
          : 'Could not open App Settings. Open this app\'s permissions from Android Settings.',
    );
  }

  Future<void> _handleAppResumed() async {
    if (!mounted || !_foregroundState.isForeground) return;
    // Re-check both permissions after returning from Android App Settings.
    // Do not automatically show another system prompt on resume.
    if (_microphonePermissionWasRequested) {
      await _requestMicrophonePermission(requestIfDenied: false);
    }
    if (!mounted || !_foregroundState.isForeground) return;
    await _initCamera(requestIfDenied: false);
    if (mounted && _resumeTimingOnForeground) {
      _resumeTimingOnForeground = false;
      _startTimingScroll();
    }
  }

  void _queueCameraLifecycle(Future<void> Function() operation) {
    _cameraLifecycleQueue = _cameraLifecycleQueue.then((_) => operation()).catchError((Object error) {
      if (mounted) _sessionController.setStatusMessage('Camera lifecycle error: $error');
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Update synchronously: permission dialogs and in-flight camera starts may
    // complete before the serialized lifecycle queue gets its turn.
    _foregroundState.update(state);
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _queueCameraLifecycle(_handleAppBackgrounded);
    } else if (state == AppLifecycleState.resumed) {
      _queueCameraLifecycle(_handleAppResumed);
    }
  }

  Future<void> _handleAppBackgrounded() async {
    _cancelRecordingCountdown();
    _resumeTimingOnForeground = _timingScrollRunning;
    _pauseTimingScroll();
    if (_sessionController.isListening) {
      _sessionController.setListeningState(false, status: 'Voice sync paused while app is in background');
      await _speechService.stopListening();
    }

    if (_sessionController.isRecording ||
        _cameraService.isRecordingVideo ||
        _liveCamera2Service.isActive ||
        _dualCameraService.isActive) {
      await _stopAndFinalizeRecording(backgrounded: true);
    }

    await _liveCamera2Service.dispose();
    await _cameraService.dispose(filterPreset: _sessionController.settings.filterPreset);
  }



  Future<void> _pasteFromClipboard() async {
    if (_sessionController.isListening || _sessionController.isRecording ||
        _isStartingRecording || _isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching and stop recording before changing the script text.',
      );
      return;
    }
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = clipboard?.text;
    if (text == null || text.trim().isEmpty) {
      _sessionController.setStatusMessage('No text found in the clipboard.');
      return;
    }
    _pasteController.text = text;
    setState(() {});
    _sessionController.setStatusMessage('Text pasted. Tap Load on Screen to display it.');
  }

  Future<void> _loadScriptOnScreen() async {
    if (_sessionController.isListening || _sessionController.isRecording ||
        _isStartingRecording || _isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching and stop recording before loading a different script.',
      );
      return;
    }
    final text = _pasteController.text;
    if (text.trim().isEmpty) {
      _sessionController.setStatusMessage('Paste or type a script before loading it.');
      return;
    }
    _pauseTimingScroll(clearRemaining: true);
    await _sessionController.loadScriptFromText(text);
    if (!mounted) return;
    _pasteController.text = _sessionController.lastScriptText;
    setState(() => _isScriptLoaderExpanded = false);
    _sessionController.setStatusMessage('Script loaded on screen');
    FocusScope.of(context).unfocus();
  }

  Future<void> _pickTxtFile() async {
    if (_sessionController.isListening) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching before loading a different script.',
      );
      return;
    }
    if (_sessionController.isRecording || _isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Stop recording and finish saving the matched clips before loading another script.',
      );
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ScriptLoaderService.supportedTextExtensions,
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final path = result.files.first.path;
    if (path != null) {
      _pauseTimingScroll(clearRemaining: true);
      await _sessionController.loadScriptFromPath(path);
      if (!mounted) return;
      _pasteController.text = _sessionController.lastScriptText;
    } else if (mounted) {
      _sessionController.setStatusMessage('Could not access the selected text file');
    }
  }

  Future<void> _formatCurrentScriptForSpeaking() async {
    if (_sessionController.isListening || _sessionController.isRecording ||
        _isStartingRecording || _isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching and stop recording before changing the script text.',
      );
      return;
    }
    if (_pasteController.text.trim().isEmpty) {
      _sessionController.setStatusMessage('Paste or load a script first.');
      return;
    }
    _pauseTimingScroll(clearRemaining: true);
    await _sessionController.loadScriptFromText(_pasteController.text);
    final localeId = await _sessionController.ensureSpeechLocaleResolved();
    if (!mounted) return;
    if (localeId == null) {
      _sessionController.setStatusMessage(
        'The script language could not be identified confidently. Text formatting for speech was not started.',
      );
      return;
    }
    final formatted = await ScriptFormatDialog.show(
      context,
      sourceText: _pasteController.text,
      localeId: localeId,
    );
    if (formatted == null || !mounted) return;
    _pasteController.text = formatted;
    await _sessionController.loadScriptFromText(formatted);
    if (mounted) {
      _sessionController.setStatusMessage('Script formatted for speaking');
    }
  }

  Future<bool> _startSpeechListening() async {
    final localeId = await _sessionController.ensureSpeechLocaleResolved();
    // Pause/dispose may happen while the on-device language model is resolving.
    if (!mounted || !_sessionController.isListening) return false;
    if (localeId == null) {
      _sessionController.setListeningState(
        false,
        status: 'Voice Matching paused: the script language was not identified confidently.',
      );
      return false;
    }

    _speechRecovery.beginWindow();
    return _speechService.startListening(
      localeId: localeId,
      allowNetworkRecognition:
          _sessionController.settings.allowNetworkRecognition,
      onResult: (text, isFinal) {
        _speechRecovery.recordResult(text, isFinal: isFinal);
        _sessionController.onSpeechTranscript(text, isFinal: isFinal);
      },
      onStatus: (status) {
        final decision = _speechRecovery.handleStatus(status);
        if (decision == SpeechRecoveryAction.restart) {
          if (mounted && _sessionController.isListening) {
            unawaited(_restartSpeechListening());
          }
          return;
        }
        if (decision == SpeechRecoveryAction.pause) {
          if (mounted && _sessionController.isListening) {
            _sessionController.setListeningState(
              false,
              status: _speechRecovery.pauseMessage,
            );
            unawaited(_speechService.stopListening());
          }
          return;
        }

        if (mounted && status.startsWith('Speech warning:')) {
          _sessionController.setStatusMessage(status);
        } else if (mounted &&
            (status.startsWith('Speech error:') ||
                status.startsWith('Speech recognition unavailable:') ||
                status.startsWith('Speech recognition could not start') ||
                status.startsWith('On-device recognition unavailable'))) {
          _sessionController.setListeningState(false, status: status);
        }
      },
    );
  }

  Future<void> _restartSpeechListening() async {
    if (_speechRestarting || !mounted || !_sessionController.isListening) return;
    _speechRestarting = true;
    try {
      await Future<void>.delayed(_speechRecovery.retryDelay);
      if (!mounted || !_sessionController.isListening) {
        return;
      }
      // Always close the previous native session before opening another.
      // This avoids overlapping listen requests after 'done', timeout or error.
      await _speechService.stopListening();
      final started = await _startSpeechListening();
      if (!started && mounted) {
        final previousStatus = _sessionController.statusMessage;
        _sessionController.setListeningState(
          false,
          status: previousStatus.startsWith('Restarting')
              ? 'Voice recognition stopped. Check installed speech services and the selected language.'
              : previousStatus,
        );
      }
    } finally {
      _speechRestarting = false;
    }
  }

  Future<void> _toggleTimingScroll() async {
    if (_timingScrollRunning) {
      _pauseTimingScroll();
      return;
    }
    if (!mounted || !_foregroundState.isForeground) return;
    if (!_sessionController.settings.focusLineMode ||
        _sessionController.tokens.isEmpty) {
      _sessionController.setStatusMessage(
        'Enable Fixed Highlight Scroll and load a script first.',
      );
      return;
    }
    if (_sessionController.isRecording &&
        _sessionController.settings.matchedRecordingMode ==
            MatchedRecordingMode.strictMatchedClips) {
      _sessionController.setStatusMessage(
        'Stop Strict Live Matched Clips before starting independent timing scroll.',
      );
      return;
    }
    if (_sessionController.isListening) {
      _sessionController.setListeningState(
        false,
        status: 'Switching from Voice Matching to analyzed timing scroll…',
      );
      await _speechService.stopListening();
      if (!mounted) return;
    }
    if (_sessionController.settings.progressionMode !=
        ReaderProgressionMode.speedAutoScroll) {
      await _sessionController.updateSettings(
        _sessionController.settings.copyWith(
          progressionMode: ReaderProgressionMode.speedAutoScroll,
        ),
      );
      if (!mounted) return;
    }
    _startTimingScroll();
  }

  void _startTimingScroll() {
    if (!mounted ||
        !_foregroundState.isForeground ||
        _timingScrollRunning ||
        !_sessionController.settings.focusLineMode ||
        _sessionController.tokens.isEmpty ||
        _sessionController.settings.progressionMode !=
            ReaderProgressionMode.speedAutoScroll ||
        (_sessionController.isRecording &&
            _sessionController.settings.matchedRecordingMode ==
                MatchedRecordingMode.strictMatchedClips)) {
      return;
    }
    setState(() => _timingScrollRunning = true);
    _scheduleCameraTimingWord();
  }

  void _pauseTimingScroll({bool clearRemaining = false}) {
    _timingWordTimer?.cancel();
    _timingWordTimer = null;
    final stopwatch = _timingWordStopwatch;
    final activeDuration = _timingActiveWordDuration;
    if (!clearRemaining && stopwatch != null && activeDuration != null) {
      final remaining = activeDuration - stopwatch.elapsed;
      _timingRemainingWordDuration =
          remaining.isNegative ? Duration.zero : remaining;
    } else if (clearRemaining) {
      _timingRemainingWordDuration = null;
    }
    stopwatch?.stop();
    _timingWordStopwatch = null;
    _timingActiveWordDuration = null;
    if (mounted && _timingScrollRunning) {
      setState(() => _timingScrollRunning = false);
    }
  }

  void _scheduleCameraTimingWord() {
    if (!mounted ||
        !_timingScrollRunning ||
        !_foregroundState.isForeground ||
        _sessionController.tokens.isEmpty) {
      return;
    }
    _timingWordTimer?.cancel();
    final duration = _timingRemainingWordDuration ??
        SpeechTimingProfileService.durationForWord(
          tokens: _sessionController.tokens,
          index: _sessionController.currentIndex,
          profileId: _sessionController.settings.timingProfileId,
          fallbackSpeed: _sessionController.settings.autoScrollSpeed,
        );
    _timingRemainingWordDuration = null;
    _timingActiveWordDuration = duration;
    final stopwatch = Stopwatch()..start();
    _timingWordStopwatch = stopwatch;
    _timingWordTimer = Timer(duration, () {
      if (!mounted || !_timingScrollRunning) return;
      stopwatch.stop();
      _timingWordStopwatch = null;
      _timingActiveWordDuration = null;
      _timingRemainingWordDuration = null;
      if (_sessionController.currentIndex >=
          _sessionController.tokens.length - 1) {
        _pauseTimingScroll(clearRemaining: true);
        _sessionController.setStatusMessage('Analyzed timing scroll completed.');
        return;
      }
      if (!_sessionController.advanceByAutoScroll()) {
        _pauseTimingScroll(clearRemaining: true);
        return;
      }
      _scheduleCameraTimingWord();
    });
  }

  void _jumpToTimingWord(int index) {
    final resume = _timingScrollRunning;
    if (resume) {
      _timingWordTimer?.cancel();
      _timingWordStopwatch?.stop();
      _timingWordTimer = null;
      _timingWordStopwatch = null;
      _timingActiveWordDuration = null;
      _timingRemainingWordDuration = null;
    }
    _sessionController.jumpToIndex(index);
    if (resume) _scheduleCameraTimingWord();
  }

  Future<void> _toggleListen() async {
    if (!mounted || !_foregroundState.isForeground) return;
    _pauseTimingScroll(clearRemaining: true);
    if (_sessionController.isRecording &&
        _sessionController.settings.matchedRecordingMode ==
            MatchedRecordingMode.strictMatchedClips) {
      _sessionController.setStatusMessage(
        'Strict Live Matched Clips is already using its own microphone for script matching. Stop recording before starting separate voice reading.',
      );
      return;
    }
    if (_sessionController.isListening) {
      _sessionController.setListeningState(false, status: 'Voice paused');
      await _speechService.stopListening();
      return;
    }

    // Commit the editor before language identification so pasted text and the
    // recognizer locale always refer to the same script revision.
    await _sessionController.loadScriptFromText(_pasteController.text);
    if (!mounted) return;
    if (_sessionController.tokens.isEmpty) {
      _sessionController.setStatusMessage('Paste or load a script before starting Voice Matching.');
      return;
    }

    if (!await _requestMicrophonePermission() || !mounted) return;
    if (_sessionController.settings.progressionMode !=
        ReaderProgressionMode.voiceMatching) {
      await _sessionController.updateSettings(
        _sessionController.settings.copyWith(
          progressionMode: ReaderProgressionMode.voiceMatching,
        ),
      );
      if (!mounted) return;
    }
    _speechRecovery.reset();
    _sessionController.setListeningState(
      true,
      status: _sessionController.settings.allowNetworkRecognition
          ? 'Starting voice recognition (network allowed)...'
          : 'Starting on-device voice recognition...',
    );
    final started = await _startSpeechListening();
    if (!started && mounted) {
      final previousStatus = _sessionController.statusMessage;
      _sessionController.setListeningState(
        false,
        status: previousStatus.startsWith('Starting ')
            ? 'Voice recognition is unavailable. Check microphone permission, installed speech services and selected language support.'
            : previousStatus,
      );
    }
  }

  Future<void> _restoreSilentPreview() async {
    if (!mounted || !_foregroundState.isForeground || _cameraService.isRecordingVideo ||
        _liveCamera2Service.isActive || _dualCameraService.isActive) return;
    if (!await _requestCameraPermission(requestIfDenied: false) ||
        !mounted || !_foregroundState.isForeground) return;
    _liveCamera2Capabilities = null;
    _liveCameraSegmentDirectory = null;
    _lastPinnedPendingId = null;
    _lastPinnedPendingEndMs = 0;
    try {
      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
        settings: _sessionController.settings,
        enableAudio: false,
      );
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        _sessionController.setStatusMessage(
          'Recording has stopped, but camera preview could not restart: $error',
        );
      }
    }
  }


  void _queueLiveCameraWindow(Future<void> Function() operation) {
    _liveCameraWindowQueue = _liveCameraWindowQueue.then((_) => operation()).catchError(
      (Object error) {
        if (mounted) {
          _sessionController.setStatusMessage(
            'A rolling video window could not be updated safely: ' + error.toString(),
          );
        }
      },
    );
  }

  Future<void> _pinLiveMatchedWindow({
    required int id,
    required int startMs,
    required int endMs,
  }) async {
    if (!_liveCamera2Service.isActive) return;
    final safeStart = startMs < 0 ? 0 : startMs;
    final safeEnd = endMs > safeStart ? endMs : safeStart + 1;
    final samePendingLine = _lastPinnedPendingId == id;
    if (samePendingLine && safeEnd < _lastPinnedPendingEndMs + 1500) return;
    await _liveCamera2Service.pinPendingWindow(
      id: id.toString(),
      startMs: safeStart,
      endMs: safeEnd,
    );
    _lastPinnedPendingId = id;
    if (!samePendingLine || safeEnd > _lastPinnedPendingEndMs) {
      _lastPinnedPendingEndMs = safeEnd;
    }
  }

  Future<void> _acceptLiveMatchedWindow({
    required int id,
    required int startMs,
    required int endMs,
  }) async {
    if (!_liveCamera2Service.isActive) return;
    final safeStart = startMs < 0 ? 0 : startMs;
    final safeEnd = endMs > safeStart ? endMs : safeStart + 1;
    await _liveCamera2Service.acceptWindow(
      id: id.toString(),
      startMs: safeStart,
      endMs: safeEnd,
    );
    if (_lastPinnedPendingId == id) {
      _lastPinnedPendingId = null;
      _lastPinnedPendingEndMs = 0;
    }
  }

  Future<void> _releaseLiveMatchedWindow({required int id}) async {
    if (!_liveCamera2Service.isActive) return;
    await _liveCamera2Service.releasePendingWindow(id: id.toString());
    if (_lastPinnedPendingId == id) {
      _lastPinnedPendingId = null;
      _lastPinnedPendingEndMs = 0;
    }
  }

  Future<void> _stopAndFinalizeRecording({required bool backgrounded}) async {
    if (_isFinalizingRecording) return;
    _isFinalizingRecording = true;
    _clearRecordingDurationLimit();
    if (mounted) setState(() {});

    try {
      final switchCompletion = _cameraSwitchCompletion;
      if (switchCompletion != null) await switchCompletion.future;
      if (!_sessionController.isRecording) return;
      final settings = _sessionController.settings;
      final strictMode =
          settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips;

      if (_dualCameraOutputPath != null) {
        if (_dualCameraService.isActive) {
          await _finalizeDualCameraRecording();
        } else {
          // Native "stopped" and a user Stop tap can race. Recover the dual
          // output instead of entering the unrelated CameraX stop path.
          await _recoverUnexpectedDualCameraStop(
            _dualCameraService.lastStopEvent ??
                const <Object?, Object?>{
                  'type': 'stopped',
                  'outputValid': false,
                  'error': 'Native dual-camera session is no longer active.',
                },
            alreadyFinalizing: true,
            restorePreview: false,
          );
        }
        return;
      }

      if (!strictMode) {
        if (_cameraXHasSwitched || _cameraXSegmentPaths.isNotEmpty) {
          try {
            final directory = _cameraXSegmentDirectory;
            if (directory == null || directory.isEmpty) {
              throw StateError('The private camera segment folder is unavailable.');
            }
            if (_cameraService.isRecordingVideo) {
              final currentSegment = await _cameraService.stopVideoRecordingSegment(
                segmentDirectoryPath: directory,
              );
              if (currentSegment != null) _cameraXSegmentPaths.add(currentSegment);
            }
            final savedPath = await _matchedRecordingProcessor.mergeCameraXSegments(
              segmentPaths: List<String>.unmodifiable(_cameraXSegmentPaths),
              segmentDirectoryPath: directory,
              filterPreset: settings.filterPreset,
              aspectRatio: settings.cameraAspectRatio,
              cropMode: settings.cameraCropMode,
            );
            _cameraXSegmentPaths.clear();
            _cameraXSegmentDirectory = null;
            _cameraXHasSwitched = false;
            _sessionController.setRecordingState(
              false,
              mediaPath: savedPath,
              status: 'Camera-switch recording joined and saved: $savedPath',
            );
          } catch (error) {
            _sessionController.setRecordingState(
              false,
              status: 'Camera-switch recording could not be finalized. Source segments were preserved in ' +
                  (_cameraXSegmentDirectory ?? 'the private processing folder') +
                  '. Error: ' + error.toString(),
            );
          }
        } else {
          try {
            final savedPath = await _cameraService.stopVideoRecording(
              filterPreset: settings.filterPreset,
              aspectRatio: settings.cameraAspectRatio,
              cropMode: settings.cameraCropMode,
            );
            _sessionController.setRecordingState(
              false,
              mediaPath: savedPath,
              status: savedPath == null
                  ? 'Recording stopped'
                  : (_cameraService.lastFilterWarning ?? 'Saved: ' + savedPath),
            );
          } catch (error) {
            _sessionController.setRecordingState(
              false,
              status: 'Could not stop recording safely: ' + error.toString(),
            );
          }
        }
        return;
      }

      LiveCamera2RecordingResult? cameraResult;
      LiveMatchedAudioCaptureResult? audioResult;
      try {
        // Stop speech/microphone first so finalized recognition events can
        // complete pending/accepted window updates before the video encoder closes.
        if (_liveMatchedRecordingService.isActive) {
          audioResult = await _liveMatchedRecordingService.stop();
        }
        await _liveCameraWindowQueue;
        if (_liveCamera2Service.isActive) {
          cameraResult = await _liveCamera2Service.stopRecording();
        }
      } catch (error) {
        try {
          await _liveCamera2Service.dispose();
        } catch (_) {}
        try {
          await _liveMatchedRecordingService.dispose();
        } catch (_) {}
        _liveCamera2Capabilities = null;
        if (mounted) setState(() {});
        _sessionController.setRecordingState(
          false,
          status: 'Strict Live capture could not finalize both camera and audio sources: ' +
              error.toString() +
              '. Any files already written remain in the private processing folder.',
        );
        return;
      }

      final segmentDirectory = _liveCameraSegmentDirectory;
      _liveCamera2Capabilities = null;
      if (mounted) setState(() {});
      if (cameraResult == null || audioResult == null ||
          segmentDirectory == null || segmentDirectory.isEmpty) {
        _sessionController.setRecordingState(
          false,
          status: 'Strict Live capture stopped without both finalized sources. '
              'The available segment/audio files were left in the private recovery folder.',
        );
        return;
      }

      _sessionController.setRecordingState(
        false,
        status: cameraResult.recordingError == null
            ? 'Live capture stopped. Joining pinned Camera2 segments with synchronized microphone audio…'
            : 'Camera capture ended early: ' +
                cameraResult.recordingError! +
                ' Recovering and exporting available pinned segments…',
      );

      try {
        final matched = await _matchedRecordingProcessor.processLive(
          videoSegments: cameraResult.segments,
          segmentDirectoryPath: segmentDirectory,
          audioPath: audioResult.audioPath,
          audioOffsetUs: _liveMatchedRecordingService.audioOffsetUs,
          liveSession: _liveMatchedRecordingService,
          preRollMs: settings.preRollSeconds * 1000,
          postRollMs: settings.postRollSeconds * 1000,
          retainOriginalRecording: settings.retainOriginalRecording,
          filterPreset: settings.filterPreset,
          aspectRatio: settings.cameraAspectRatio,
          cropMode: settings.cameraCropMode,
        );
        if (!mounted) return;

        if (matched.videoPath == null || matched.audioPath == null) {
          final recoveryPath = matched.originalSourcePath;
          final recoveryMessage = settings.retainOriginalRecording
              ? 'The complete original recording is preserved at ' +
                  (recoveryPath ?? 'the recordings folder') +
                  '.'
              : 'Only retained/pinned ring-buffer segments are preserved at ' +
                  (recoveryPath ?? segmentDirectory) +
                  '; older uncommitted sections may have rolled off.';
          _sessionController.setRecordingState(
            false,
            mediaPath: recoveryPath,
            status: 'No safe complete-line matched clip was exported. ' +
                (matched.matchingComplete
                    ? ''
                    : 'Live recognition stopped; incomplete/failing words were excluded. ' +
                        (matched.matchingError ?? '') +
                        ' ') +
                recoveryMessage +
                ' Rejected attempts: ' +
                matched.rejectedAttemptCount.toString() +
                '; pending words: ' +
                matched.pendingWordCount.toString() +
                '.',
          );
          return;
        }

        _sessionController.setRecordingState(
          false,
          mediaPath: matched.videoPath,
          status: 'Live matched video saved (' +
              matched.acceptedLineCount.toString() +
              ' accepted lines). ' +
              (matched.matchingComplete
                  ? ''
                  : 'Live speech matching stopped later; only previously exact accepted lines were exported. ' +
                      (matched.matchingError ?? '') +
                      ' ') +
              'Clean audio saved: ' +
              matched.audioPath! +
              '. Rejected attempts: ' +
              matched.rejectedAttemptCount.toString() +
              '; pending words: ' +
              matched.pendingWordCount.toString() +
              '. ' +
              (matched.originalRetained
                  ? 'Full original recording retained at ' +
                      (matched.originalSourcePath ?? 'the recordings folder') +
                      '.'
                  : 'The full original was removed only after both matched outputs were verified.'),
        );
      } catch (error) {
        if (mounted) {
          _sessionController.setStatusMessage(
            'Matched export could not be verified. Camera segments and audio were kept where possible: ' +
                error.toString(),
          );
        }
      }

      if (backgrounded && mounted) {
        _sessionController.setStatusMessage(_sessionController.statusMessage);
      }
    } finally {
      _isFinalizingRecording = false;
      if (mounted) setState(() {});
    }

    // Manual Stop, camera disconnect, and low-storage auto-stop all return
    // to the in-app preview when the screen remains foregrounded.
    if (!backgrounded && mounted) {
      await _restoreSilentPreview();
    }
  }


  void _beginRecordingDurationLimit() {
    _recordingDurationTimer?.cancel();
    _recordingDurationStopwatch..reset()..start();
    final limitMinutes = _sessionController.settings.maximumRecordingDurationMinutes;
    _recordingDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_sessionController.isRecording) {
        timer.cancel();
        return;
      }
      setState(() {});
      if (limitMinutes > 0 &&
          _recordingDurationStopwatch.elapsed >= Duration(minutes: limitMinutes)) {
        timer.cancel();
        _sessionController.setStatusMessage('The configured $limitMinutes-minute recording limit was reached. Saving the recording…');
        unawaited(_stopAndFinalizeRecording(backgrounded: false));
      }
    });
  }

  void _setRecordingDurationPaused(bool paused) {
    if (paused) {
      _recordingDurationStopwatch.stop();
    } else if (_sessionController.isRecording) {
      _recordingDurationStopwatch.start();
    }
  }

  void _clearRecordingDurationLimit() {
    _recordingDurationTimer?.cancel();
    _recordingDurationTimer = null;
    _recordingDurationStopwatch..stop()..reset();
  }

  Future<bool> _runRecordingCountdown() async {
    if (!mounted || !_foregroundState.isForeground) return false;
    final seconds = _sessionController.settings.recordingCountdownSeconds;
    if (seconds == 0) return true;
    final completer = Completer<bool>();
    _recordingCountdownCompleter = completer;
    setState(() => _recordingCountdownValue = seconds);
    _recordingCountdownTimer?.cancel();
    _recordingCountdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted || !_foregroundState.isForeground) {
          timer.cancel();
          _recordingCountdownTimer = null;
          _recordingCountdownValue = null;
          _recordingCountdownCompleter = null;
          if (!completer.isCompleted) completer.complete(false);
          return;
        }
        final next = (_recordingCountdownValue ?? 1) - 1;
        if (next <= 0) {
          timer.cancel();
          _recordingCountdownTimer = null;
          _recordingCountdownValue = null;
          _recordingCountdownCompleter = null;
          if (mounted) setState(() {});
          if (!completer.isCompleted) completer.complete(true);
        } else {
          setState(() => _recordingCountdownValue = next);
        }
      },
    );
    return completer.future;
  }

  void _cancelRecordingCountdown() {
    _recordingCountdownTimer?.cancel();
    _recordingCountdownTimer = null;
    _recordingCountdownValue = null;
    final completer = _recordingCountdownCompleter;
    _recordingCountdownCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(false);
    }
    if (mounted) setState(() {});
  }

  void _openRecordingTimerSettings() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Capture Countdown',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Set a short delay before photo capture or video recording starts.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [0, 3, 5, 10].map((seconds) {
                  final selected = _sessionController
                          .settings.recordingCountdownSeconds ==
                      seconds;
                  return ChoiceChip(
                    label: Text(seconds == 0 ? 'Off' : '${seconds}s'),
                    selected: selected,
                    onSelected: (_) async {
                      await _sessionController.updateSettings(
                        _sessionController.settings.copyWith(
                          recordingCountdownSeconds: seconds,
                        ),
                      );
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _takePhoto() async {
    if (!mounted || !_foregroundState.isForeground || _isTakingPhoto) return;
    if (_sessionController.isRecording || _isStartingRecording ||
        _isFinalizingRecording || _cameraService.isRecordingVideo ||
        _liveCamera2Service.isActive || _dualCameraService.isActive) {
      _sessionController.setStatusMessage('Stop recording and return to the standard camera preview before taking a photo.');
      return;
    }
    if (!_cameraService.canTakePhoto || _recordingCountdownCompleter != null) {
      _sessionController.setStatusMessage('Photo capture is not available in the active camera state.');
      return;
    }
    final countdownCompleted = await _runRecordingCountdown();
    if (!countdownCompleted || !mounted || !_foregroundState.isForeground ||
        !_cameraService.canTakePhoto || _liveCamera2Service.isActive ||
        _dualCameraService.isActive) return;
    setState(() => _isTakingPhoto = true);
    _sessionController.setStatusMessage('Capturing photo…');
    try {
      final savedPath = await _cameraService.takePhoto();
      if (mounted) _sessionController.setStatusMessage(
        'Photo saved to Final Library: ${savedPath.split(Platform.pathSeparator).last}',
      );
    } catch (error) {
      if (mounted) _sessionController.setStatusMessage('Photo could not be saved: $error');
    } finally {
      if (mounted) setState(() => _isTakingPhoto = false);
    }
  }

  Future<void> _toggleRecord() async {
    if (_isCameraSwitching) {
      _sessionController.setStatusMessage('Wait for the camera switch to finish before stopping or restarting recording.');
      return;
    }
    if (!mounted || !_foregroundState.isForeground) {
      _sessionController.setStatusMessage('Bring the app to the foreground before starting or stopping a recording.');
      return;
    }
    if (_isStartingRecording) {
      _sessionController.setStatusMessage('Camera and microphone are still starting. Please wait before tapping Record again.');
      return;
    }
    if (_isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Please wait for the current recording to finish processing before starting another.',
      );
      return;
    }
    if (_sessionController.isRecording) {
      await _stopAndFinalizeRecording(backgrounded: false);
      return;
    }

    if (_recordingCountdownCompleter != null) return;
    final countdownCompleted = await _runRecordingCountdown();
    if (!countdownCompleted || !mounted || !_foregroundState.isForeground) {
      return;
    }

    _isStartingRecording = true;
    if (mounted) setState(() {});
    try {
      await _startRecordingSession();
    } finally {
      _isStartingRecording = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _startRecordingSession() async {
    if (!mounted || !_foregroundState.isForeground) return;
    final settings = _sessionController.settings;
    final strictMode =
        settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips;
    if (strictMode) _pauseTimingScroll(clearRemaining: true);
    String? strictSpeechLocaleId;
    if (strictMode && _sessionController.isListening) {
      _sessionController.setListeningState(
        false,
        status: 'Strict mode uses one native microphone source for recording and matching.',
      );
      await _speechService.stopListening();
    }
    if (strictMode) {
      await _sessionController.loadScriptFromText(_pasteController.text);
      if (!mounted) return;
      if (_sessionController.tokens.isEmpty) {
        _sessionController.setStatusMessage(
          'Load a non-empty script before starting Strict Live Matched Clips.',
        );
        return;
      }
      strictSpeechLocaleId =
          await _sessionController.ensureSpeechLocaleResolved();
      if (!mounted) return;
      if (strictSpeechLocaleId == null) {
        _sessionController.setStatusMessage(
          'Strict Live Matched Clips was not started because the script language could not be identified confidently.',
        );
        return;
      }

      // Strict Live allocates camera, microphone, AAC encoder and native
      // recognizer together. Verify OS support, language pack and current
      // memory pressure before asking for permissions or starting capture.
      final strictCapabilities =
          await SpeechRecognitionCapabilityService().inspect(
        localeId: strictSpeechLocaleId,
      );
      if (!mounted) return;
      if (strictCapabilities == null) {
        _sessionController.setStatusMessage(
          'Strict Live is unavailable because this phone could not verify its on-device speech capability. Normal Video and Voice Matching are separate options.',
        );
        return;
      }
      if (strictCapabilities.apiLevel < 34) {
        _sessionController.setStatusMessage(
          'Strict Live needs Android 14 or newer for live word timing. Normal Video and Voice Matching remain available.',
        );
        return;
      }
      final strictBlock =
          strictCapabilities.offlineBlockReason(strictSpeechLocaleId);
      if (strictBlock != null) {
        _sessionController.setStatusMessage(
          'Strict Live was not started: $strictBlock',
        );
        return;
      }
      if (!strictCapabilities.segmentedApiAvailable ||
          !strictCapabilities.wordTimingApiAvailable) {
        _sessionController.setStatusMessage(
          'This Android version does not expose the required live word-timing APIs. Normal Video remains available.',
        );
        return;
      }
      if (strictCapabilities.resourceWarning != null) {
        _sessionController.setStatusMessage(strictCapabilities.resourceWarning!);
      }
    }
    if (!strictMode &&
        _pasteController.text != _sessionController.lastScriptText) {
      await _sessionController.loadScriptFromText(_pasteController.text);
      if (!mounted) return;
    }
    if (!await _requestCameraPermission() ||
        !mounted || !_foregroundState.isForeground) return;
    if (!await _requestMicrophonePermission() || !mounted) return;

    if (!strictMode) {
      if (_dualCameraModeEnabled) {
        await _startDualCameraRecording();
        return;
      }
      if (_cameraXSegmentPaths.isNotEmpty || _cameraXSegmentDirectory != null) {
        _sessionController.setStatusMessage(
          'A previous camera-switch recording still needs finalization or recovery. Its source segments are preserved at ${_cameraXSegmentDirectory ?? "the private processing folder"}.',
        );
        return;
      }
      _cameraXHasSwitched = false;
      try {
        await _cameraService.initCamera(
          useFrontCamera: settings.isFrontCamera,
          settings: _sessionController.settings,
          enableAudio: true,
        );
        if (!mounted || !_foregroundState.isForeground) {
          await _cameraService.dispose();
          return;
        }
        _zoomLevel = _cameraService.zoomLevel;
        _exposureOffset = _cameraService.exposureOffset;
        await _cameraService.startVideoRecording();
        if (_cameraService.isRecordingVideo) {
          _sessionController.setRecordingState(true, status: 'Recording video + audio…');
          _beginRecordingDurationLimit();
        }
      } catch (error) {
        _sessionController.setStatusMessage('Could not start recording: ' + error.toString());
        await _restoreSilentPreview();
      }
      return;
    }

    String? segmentDirectory;
    String? audioPath;
    _liveCamera2Service.onStorageEvent = (message, critical) {
      if (!mounted) return;
      _sessionController.setStatusMessage(message);
      if (critical && _sessionController.isRecording && !_isFinalizingRecording) {
        unawaited(_stopAndFinalizeRecording(backgrounded: false));
      }
    };
    try {
      // Free CameraX before native Camera2 claims the same camera device.
      await _cameraService.dispose();
      if (!mounted || !_foregroundState.isForeground) return;
      segmentDirectory =
          await _recordingFileStore.createProcessingDirectoryPath(prefix: 'live_camera');
      _liveCameraSegmentDirectory = segmentDirectory;
      _lastPinnedPendingId = null;
      _lastPinnedPendingEndMs = 0;

      final capabilities = await _liveCamera2Service.startRecording(
        useFrontCamera: settings.isFrontCamera,
        segmentsDirectory: segmentDirectory,
        retainOriginal: settings.retainOriginalRecording,
        ringBufferMs: 60000,
      );
      _liveCamera2Capabilities = capabilities;
      if (!mounted || !_foregroundState.isForeground) return;
      _zoomLevel = capabilities.minimumZoom;
      _exposureOffset = 0.0
          .clamp(capabilities.minimumExposure, capabilities.maximumExposure)
          .toDouble();
      _torchEnabled = false;
      if (mounted) setState(() {});

      audioPath = await _recordingFileStore.createProcessingFilePath(
        prefix: 'live_audio',
        extension: 'm4a',
      );
      await _liveMatchedRecordingService.start(
        scriptTokens: _sessionController.tokens,
        localeId: strictSpeechLocaleId!,
        audioPath: audioPath,
        estimatedVideoStartElapsedRealtimeNanos:
            capabilities.videoStartElapsedRealtimeNanos,
        onUpdate: (alignmentUpdate) {
          final preRollMs = settings.preRollSeconds * 1000;
          final postRollMs = settings.postRollSeconds * 1000;

          final pendingStart = alignmentUpdate.pendingStartMs;
          final latestPending = alignmentUpdate.latestPendingTimestampMs;
          if (pendingStart != null && latestPending != null) {
            final pinStart = pendingStart > preRollMs
                ? pendingStart - preRollMs
                : 0;
            var pinEnd = latestPending + postRollMs;
            if (pinEnd <= pinStart) pinEnd = pinStart + 1;
            _queueLiveCameraWindow(() => _pinLiveMatchedWindow(
              id: pendingStart,
              startMs: pinStart,
              endMs: pinEnd,
            ));
          }

          final accepted = alignmentUpdate.acceptedLine;
          if (accepted != null) {
            final pinStart = accepted.startMs > preRollMs
                ? accepted.startMs - preRollMs
                : 0;
            var pinEnd = accepted.endMs + postRollMs;
            if (pinEnd <= pinStart) pinEnd = pinStart + 1;
            _queueLiveCameraWindow(() => _acceptLiveMatchedWindow(
              id: accepted.startMs,
              startMs: pinStart,
              endMs: pinEnd,
            ));
          } else if (alignmentUpdate.rejectedAttempt &&
              alignmentUpdate.resolvedPendingStartMs != null) {
            _queueLiveCameraWindow(() => _releaseLiveMatchedWindow(
              id: alignmentUpdate.resolvedPendingStartMs!,
            ));
          }

          if (!mounted) return;
          if (accepted != null) {
            _sessionController.setStatusMessage(
              'Live matching: ' +
                  alignmentUpdate.acceptedLineCount.toString() +
                  ' complete script lines accepted; their video segments are pinned.',
            );
          } else if (alignmentUpdate.rejectedAttempt) {
            _sessionController.setStatusMessage(
              'A spoken line did not match exactly. It is excluded; retry from the line start.',
            );
          }
        },
        onError: (message) {
          if (mounted) {
            _sessionController.setStatusMessage(
              'Live matching stopped safely: ' +
                  message +
                  '. Camera recording continues; the retained original/segments will be preserved.',
            );
          }
        },
      );

      if (_liveMatchedRecordingService.hasFailed) {
        throw StateError(
          _liveMatchedRecordingService.failureMessage ??
              'The on-device recognizer did not provide reliable live word timing.',
        );
      }
      if (!mounted) return;
      _sessionController.setRecordingState(
        true,
        status: 'Strict Live Matched Clips: native Camera2 is recording short disk-backed video segments. Exact complete lines are matched live and accepted windows are pinned.',
      );
      _beginRecordingDurationLimit();
      if (_liveCamera2Service.storageCritical && !_isFinalizingRecording) {
        unawaited(_stopAndFinalizeRecording(backgrounded: false));
      }
    } catch (error) {
      LiveMatchedAudioCaptureResult? stoppedAudio;
      LiveCamera2RecordingResult? stoppedVideo;
      if (_liveMatchedRecordingService.isActive) {
        try {
          stoppedAudio = await _liveMatchedRecordingService.stop();
        } catch (_) {
          // Leave any native audio file available for recovery.
        }
      }
      if (_liveCamera2Service.isActive) {
        try {
          stoppedVideo = await _liveCamera2Service.stopRecording();
        } catch (_) {
          try { await _liveCamera2Service.dispose(); } catch (_) {}
        }
      }
      _liveCamera2Capabilities = null;
      if (mounted) setState(() {});

      if (stoppedAudio != null && stoppedVideo != null && segmentDirectory != null) {
        try {
          final recovered = await _matchedRecordingProcessor.processLive(
            videoSegments: stoppedVideo.segments,
            segmentDirectoryPath: segmentDirectory,
            audioPath: stoppedAudio.audioPath,
            audioOffsetUs: _liveMatchedRecordingService.audioOffsetUs,
            liveSession: _liveMatchedRecordingService,
            preRollMs: settings.preRollSeconds * 1000,
            postRollMs: settings.postRollSeconds * 1000,
            retainOriginalRecording: true,
            filterPreset: CameraFilterPreset.none,
            aspectRatio: settings.cameraAspectRatio,
            cropMode: settings.cameraCropMode,
          );
          final path = recovered.originalSourcePath;
          _sessionController.setRecordingState(
            false,
            mediaPath: path,
            status: 'Strict Live startup stopped: ' +
                error.toString() +
                '. Available recovery media was saved at ' +
                (path ?? segmentDirectory) +
                '.',
          );
        } catch (recoveryError) {
          _sessionController.setRecordingState(
            false,
            status: 'Strict Live startup failed: ' +
                error.toString() +
                '. Segment folder retained at ' +
                segmentDirectory +
                '. Recovery merge failed: ' +
                recoveryError.toString(),
          );
        }
      } else {
        _sessionController.setRecordingState(
          false,
          status: 'Strict Live could not start: ' +
              error.toString() +
              '. Any available segment/audio files remain in ' +
              (segmentDirectory ?? 'the private processing folder') +
              '. Normal Video mode is still available.',
        );
      }
      await _restoreSilentPreview();
    }
  }

  Future<void> _startDualCameraRecording() async {
    if (!mounted || !_foregroundState.isForeground) return;
    final capability = _dualCameraCapability ?? await _dualCameraCapabilityFuture;
    if (!capability.canOfferDualCameraCapture) {
      _sessionController.setStatusMessage(
        'Dual Camera is unavailable on this device: ${capability.reason} Normal Video remains available.',
      );
      setState(() => _dualCameraModeEnabled = false);
      return;
    }
    String? outputPath;
    try {
      // The dual engine owns both physical cameras and the microphone. Release
      // CameraX first so two independent camera owners never contend.
      await _cameraService.dispose();
      await _liveCamera2Service.dispose();
      if (!mounted || !_foregroundState.isForeground) return;

      outputPath = await _recordingFileStore.createProcessingFilePath(
        prefix: 'dual_camera',
        extension: 'mp4',
      );
      _dualCameraOutputPath = outputPath;
      await _dualCameraEventSubscription?.cancel();
      _dualCameraEventSubscription = _dualCameraService.events.listen(
        (event) {
          if (event['type'] == 'stopped' &&
              (event['error'] != null || event['outputValid'] != true) &&
              !_isFinalizingRecording) {
            unawaited(_recoverUnexpectedDualCameraStop(event));
          }
        },
        onError: (Object error) {
          if (!_isFinalizingRecording) {
            unawaited(_recoverUnexpectedDualCameraStop({
              'type': 'stopped',
              'error': error.toString(),
              'outputValid': false,
            }));
          }
        },
      );

      final settings = _sessionController.settings;
      final preview = await _dualCameraService.startRecording(
        outputPath: outputPath,
        layout: settings.dualCameraLayout == DualCameraLayoutPreference.pictureInPicture
            ? DualCameraLayout.pictureInPicture
            : DualCameraLayout.split,
        aspectRatio: settings.cameraAspectRatio.ratio ?? (16 / 9),
        cropMode: settings.cameraCropMode.name,
        pipScale: settings.pipScale,
        pipHorizontalPosition: settings.pipHorizontalPosition,
        pipVerticalPosition: settings.pipVerticalPosition,
      );
      if (!mounted || !_foregroundState.isForeground) {
        await _dualCameraService.stopRecording();
        return;
      }
      setState(() {
        _dualCameraPreview = preview;
        _dualCameraPaused = false;
      });
      _sessionController.setRecordingState(
        true,
        status: 'Dual Camera recording: front + rear cameras are composed into one video with synchronized microphone audio.',
      );
      _beginRecordingDurationLimit();
    } catch (error) {
      await _dualCameraService.close();
      await _dualCameraEventSubscription?.cancel();
      _dualCameraEventSubscription = null;
      _dualCameraPreview = null;
      _dualCameraPaused = false;
      final failedPath = outputPath;
      var preservedPartialPath = false;
      if (failedPath != null) {
        final partial = File(failedPath);
        if (await partial.exists()) {
          try {
            if (await partial.length() <= 1024) {
              await partial.delete();
            } else {
              preservedPartialPath = true;
            }
          } catch (_) {
            preservedPartialPath = true;
          }
        }
      }
      _dualCameraOutputPath = null;
      if (!mounted || !_foregroundState.isForeground) return;

      // Preserve non-trivial partial files for diagnosis/recovery.
      final recoveryNote = preservedPartialPath
          ? ' Partial source retained privately at $failedPath.'
          : '';
      _sessionController.setStatusMessage(
        'Dual Camera could not start on this device/session. Falling back to Normal Video: $error.$recoveryNote',
      );
      try {
        await _cameraService.initCamera(
          useFrontCamera: _sessionController.settings.isFrontCamera,
          settings: _sessionController.settings,
          enableAudio: true,
        );
        await _cameraService.startVideoRecording();
        if (_cameraService.isRecordingVideo) {
          _sessionController.setRecordingState(
            true,
            status: 'Normal Video is recording. Dual Camera was unavailable; single-camera fallback is active.$recoveryNote',
          );
          _beginRecordingDurationLimit();
        }
      } catch (fallbackError) {
        _sessionController.setRecordingState(
          false,
          status: 'Dual Camera and Normal Video could not start. $fallbackError',
        );
        await _restoreSilentPreview();
      }
    }
  }

  Future<void> _toggleRecordingPause() async {
    try {
      if (_dualCameraService.isActive) {
        if (_dualCameraService.isPaused) {
          await _dualCameraService.resumeRecording();
        } else {
          await _dualCameraService.pauseRecording();
        }
        if (!mounted) return;
        setState(() => _dualCameraPaused = _dualCameraService.isPaused);
        _setRecordingDurationPaused(_dualCameraService.isPaused);
        _sessionController.setStatusMessage(
          _dualCameraService.isPaused
              ? 'Dual Camera paused. Both video streams and microphone capture are paused.'
              : 'Dual Camera resumed. Audio and video continue on the same MP4 timeline.',
        );
        return;
      }

      if (!_cameraService.isRecordingVideo) return;
      if (_cameraService.isRecordingPaused) {
        await _cameraService.resumeVideoRecording();
      } else {
        await _cameraService.pauseVideoRecording();
      }
      if (!mounted) return;
      setState(() {});
      _setRecordingDurationPaused(_cameraService.isRecordingPaused);
      _sessionController.setStatusMessage(
        _cameraService.isRecordingPaused
            ? 'Recording paused. Press Resume to continue the same video.'
            : 'Recording resumed. Audio and video continue in the same video.',
      );
    } catch (error) {
      if (mounted) {
        _sessionController.setStatusMessage('Recording pause/resume failed: $error');
      }
    }
  }

  Future<({File file, String? warning})> _persistDualCameraOutput(String path) async {
    final source = File(path);
    if (!await source.exists() || await source.length() <= 1024) {
      throw FileSystemException('The dual-camera MP4 is missing or incomplete.', path);
    }

    File fileToSave = source;
    String? warning;
    final preset = _sessionController.settings.filterPreset;
    if (preset != CameraFilterPreset.none) {
      final filteredPath = await _recordingFileStore.createProcessingFilePath(
        prefix: 'dual_camera_filtered',
        extension: 'mp4',
      );
      try {
        // Aspect ratio and Fit/Fill were already composed into the native
        // dual-camera frame. This export applies only the selected color effect.
        await _videoFilterExportService.applyCaptureProfile(
          inputPath: source.path,
          outputPath: filteredPath,
          preset: preset,
          aspectRatio: CameraAspectRatio.source,
          cropMode: CameraCropMode.fit,
        );
        final filtered = File(filteredPath);
        if (!await filtered.exists() || await filtered.length() <= 1024) {
          throw StateError('The dual-camera filter export did not produce a usable MP4.');
        }
        fileToSave = filtered;
      } catch (error) {
        warning = 'The selected camera effect could not be exported; the original dual-camera video was saved instead. $error';
        final incomplete = File(filteredPath);
        if (await incomplete.exists()) {
          try { await incomplete.delete(); } catch (_) {}
        }
      }
    }

    final saved = await _recordingFileStore.persistRecording(fileToSave);
    if (!identical(fileToSave, source) && await source.exists()) {
      try { await source.delete(); } catch (_) {}
    }
    return (file: saved, warning: warning);
  }

  Future<void> _finalizeDualCameraRecording() async {
    final outputPath = _dualCameraOutputPath;
    try {
      final result = await _dualCameraService.stopRecording();
      final persisted = await _persistDualCameraOutput(result.path);
      _sessionController.setRecordingState(
        false,
        mediaPath: persisted.file.path,
        status: 'Dual Camera video saved: ${persisted.file.path} (${result.width}×${result.height}, ${result.durationMs ~/ 1000}s, audio included).' +
            (persisted.warning == null ? '' : ' ${persisted.warning}'),
      );
    } catch (error) {
      try {
        await _dualCameraService.close();
      } catch (_) {}
      _sessionController.setRecordingState(
        false,
        status: 'Dual Camera could not finalize a verified MP4: $error. Any source file remains in the private recovery folder ${outputPath ?? ""}.',
      );
    } finally {
      _clearRecordingDurationLimit();
      _dualCameraPreview = null;
      _dualCameraPaused = false;
      _dualCameraOutputPath = null;
      await _dualCameraEventSubscription?.cancel();
      _dualCameraEventSubscription = null;
      if (mounted) setState(() {});
      await _restoreSilentPreview();
    }
  }

  Future<void> _recoverUnexpectedDualCameraStop(
    Map<Object?, Object?> event, {
    bool alreadyFinalizing = false,
    bool restorePreview = true,
  }) async {
    if ((!alreadyFinalizing && _isFinalizingRecording) || !mounted) return;
    if (!alreadyFinalizing) {
      _isFinalizingRecording = true;
      setState(() {});
    }
    final outputPath = _dualCameraOutputPath;
    try {
      // Event-channel errors may arrive before native camera ownership ends.
      if (_dualCameraService.isActive) {
        try {
          await _dualCameraService.close();
        } catch (_) {}
      }
      File? savedFile;
      if (event['outputValid'] == true && outputPath != null) {
        final source = File(outputPath);
        if (await source.exists() && await source.length() > 1024) {
          final persisted = await _persistDualCameraOutput(source.path);
          savedFile = persisted.file;
          if (persisted.warning != null) {
            _sessionController.setStatusMessage(persisted.warning!);
          }
        }
      }
      _sessionController.setRecordingState(
        false,
        mediaPath: savedFile?.path,
        status: savedFile != null
            ? 'Dual Camera stopped unexpectedly but the verified recording was recovered: ${savedFile.path}. ${event['error'] ?? ""}'
            : 'Dual Camera stopped unexpectedly and no verified MP4 was produced. Check the private recovery file: ${outputPath ?? "not available"}. ${event['error'] ?? ""}',
      );
    } catch (error) {
      _sessionController.setRecordingState(
        false,
        status: 'Dual Camera stopped unexpectedly; recovery could not complete: $error. Source: ${outputPath ?? "not available"}',
      );
    } finally {
      _dualCameraPreview = null;
      _dualCameraPaused = false;
      _dualCameraOutputPath = null;
      await _dualCameraEventSubscription?.cancel();
      _dualCameraEventSubscription = null;
      _isFinalizingRecording = false;
      if (mounted) setState(() {});
      if (restorePreview) await _restoreSilentPreview();
    }
  }

  Future<void> _saveCurrentScript() async {
    if (_sessionController.isRecording || _isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'The script is locked while recording so live matching stays on the original script.',
      );
      return;
    }
    await _sessionController.loadScriptFromText(_pasteController.text);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Script saved on this device')),
      );
    }
  }

  Future<void> _shareCurrentScript() async {
    final script = _pasteController.text.trim();
    if (script.isEmpty) {
      _sessionController.setStatusMessage('Add a script before sharing');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(text: script, subject: 'Voice Reader script', title: 'Share script'),
    );
  }

  Future<void> _applyZoomLevel(double value) async {
    try {
      if (_liveCamera2Service.isActive) {
        await _liveCamera2Service.setZoomLevel(value);
      } else {
        await _cameraService.setZoomLevel(value);
      }
      if (!mounted) return;
      setState(() => _zoomLevel = value);
    } catch (error) {
      if (!mounted) return;
      _sessionController.setStatusMessage('Zoom could not be changed: $error');
    }
  }

  double get _zoomDialMinimum {
    final minimum = _liveCamera2Service.isActive
        ? (_liveCamera2Capabilities?.minimumZoom ?? 1.0)
        : _cameraService.minimumZoomLevel;
    return minimum < 1.0 ? 1.0 : minimum;
  }

  double get _zoomDialMaximum {
    final maximum = _liveCamera2Service.isActive
        ? (_liveCamera2Capabilities?.maximumZoom ?? 1.0)
        : _cameraService.maximumZoomLevel;
    return maximum > 10.0 ? 10.0 : maximum;
  }

  void _openZoomDial() {
    if (_dualCameraPreview != null || _dualCameraService.isActive) {
      _showCameraFeatureNotice('Zoom is unavailable while Dual Camera is active.');
      return;
    }
    if (_zoomDialMaximum <= _zoomDialMinimum) {
      _showCameraFeatureNotice('Zoom adjustment is not supported by the active camera.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isZoomDialOpen = true);
  }

  void _onZoomDialChanged(double value) {
    if (!mounted) return;
    final bounded = value.clamp(_zoomDialMinimum, _zoomDialMaximum).toDouble();
    setState(() => _zoomLevel = bounded);
    _zoomApplyTimer?.cancel();
    _zoomApplyTimer = Timer(
      const Duration(milliseconds: 55),
      () => unawaited(_applyZoomLevel(bounded)),
    );
  }

  void _finishZoomDialChange(double value) {
    _zoomApplyTimer?.cancel();
    if (!mounted) return;
    final bounded = value.clamp(_zoomDialMinimum, _zoomDialMaximum).toDouble();
    unawaited(_applyZoomLevel(bounded));
  }

  void _closeZoomDial() {
    if (!_isZoomDialOpen) return;
    _zoomApplyTimer?.cancel();
    unawaited(_applyZoomLevel(_zoomLevel));
    setState(() => _isZoomDialOpen = false);
  }

  Future<void> _applyExposureOffset(double value) async {
    try {
      if (_liveCamera2Service.isActive) {
        await _liveCamera2Service.setExposureOffset(value);
      } else {
        await _cameraService.setExposureOffset(value);
      }
      if (!mounted) return;
      setState(() => _exposureOffset = value);
    } catch (error) {
      if (!mounted) return;
      _sessionController.setStatusMessage('Exposure adjustment is unavailable: $error');
    }
  }

  Future<void> _focusCameraAt(Offset normalizedPoint) async {
    _focusIndicatorTimer?.cancel();
    if (mounted) {
      setState(() => _focusIndicator = normalizedPoint);
    }
    _focusIndicatorTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _focusIndicator = null);
    });

    try {
      if (_liveCamera2Service.isActive) {
        await _liveCamera2Service.focusAndExposeAt(normalizedPoint);
        if (mounted) _sessionController.setStatusMessage('Camera2 focus/exposure metering updated where supported.');
        return;
      }
      final result = await _cameraService.focusAndExposeAt(normalizedPoint);
      if (!mounted) return;
      if (!result.focusApplied && !result.exposureApplied) {
        _sessionController.setStatusMessage(
          'This camera does not support tap-to-focus or exposure metering.',
        );
      } else if (result.focusApplied != result.exposureApplied) {
        _sessionController.setStatusMessage(
          result.focusApplied
              ? 'Focus adjusted; exposure metering is unavailable.'
              : 'Exposure adjusted; focus metering is unavailable.',
        );
      } else {
        _sessionController.setStatusMessage('Focus and exposure updated');
      }
    } catch (error) {
      if (mounted) {
        _sessionController.setStatusMessage('Camera focus could not be adjusted: $error');
      }
    }
  }

  Future<void> _toggleTorch() async {
    if (_dualCameraService.isActive) {
      _sessionController.setStatusMessage('Torch control is not exposed while both cameras are recording.');
      return;
    }
    if (_sessionController.settings.isFrontCamera) {
      _sessionController.setStatusMessage('Torch is available only when the selected camera supports a flash.');
      return;
    }
    final nextEnabled = !_torchEnabled;
    try {
      if (_liveCamera2Service.isActive) {
        await _liveCamera2Service.setTorchEnabled(nextEnabled);
      } else {
        await _cameraService.setTorchEnabled(nextEnabled);
      }
      if (!mounted) return;
      setState(() => _torchEnabled = nextEnabled);
      _sessionController.setStatusMessage(nextEnabled ? 'Torch on' : 'Torch off');
    } catch (error) {
      if (!mounted) return;
      setState(() => _torchEnabled = false);
      _sessionController.setStatusMessage('Torch is not supported by this camera: $error');
    }
  }

  Future<void> _toggleCameraLens() async {
    if (_dualCameraService.isActive) {
      _sessionController.setStatusMessage('Both front and rear cameras are active in Dual Camera mode.');
      return;
    }
    if (_isCameraSwitching) return;
    if (!mounted || !_foregroundState.isForeground) return;
    if (_isFinalizingRecording) {
      _sessionController.setStatusMessage('Wait until recording processing is complete before switching cameras.');
      return;
    }
    if (_sessionController.isRecording && _liveCamera2Service.isActive) {
      await _switchLiveCamera2Lens();
      return;
    }
    if (_sessionController.isRecording && _cameraService.isRecordingVideo &&
        !_liveCamera2Service.isActive) {
      await _switchCameraXDuringRecording();
      return;
    }
    if (_cameraService.isRecordingVideo || _liveCamera2Service.isActive ||
        _sessionController.isRecording) {
      _sessionController.setStatusMessage('This recording mode is not ready for an in-recording camera switch yet.');
      return;
    }
    await _switchCameraLens(
      useFrontCamera: !_sessionController.settings.isFrontCamera,
    );
  }

  Future<void> _switchLiveCamera2Lens() async {
    if (_isCameraSwitching) return;
    if (!mounted || !_foregroundState.isForeground ||
        !_sessionController.isRecording || !_liveCamera2Service.isActive) {
      return;
    }
    final requestedIsFront = !_sessionController.settings.isFrontCamera;
    final switchCompletion = Completer<void>();
    _cameraSwitchCompletion = switchCompletion;
    _isCameraSwitching = true;
    try {
      final capabilities = await _liveCamera2Service.switchCameraLens(
        useFrontCamera: requestedIsFront,
      );
      if (!mounted) return;
      await _sessionController.updateSettings(
        _sessionController.settings.copyWith(isFrontCamera: requestedIsFront),
      );
      _liveCamera2Capabilities = capabilities;
      _zoomLevel = capabilities.minimumZoom;
      _exposureOffset = 0.0
          .clamp(capabilities.minimumExposure, capabilities.maximumExposure)
          .toDouble();
      _torchEnabled = false;
      setState(() {});
      _sessionController.setStatusMessage(
        requestedIsFront
            ? 'Front Camera2 lens active. Strict Live recording and its timeline continued.'
            : 'Rear Camera2 lens active. Strict Live recording and its timeline continued.',
      );
    } catch (error) {
      if (!mounted) return;
      _sessionController.setStatusMessage(
        'Strict Live camera switch could not be completed safely: $error',
      );
    } finally {
      _isCameraSwitching = false;
      if (!switchCompletion.isCompleted) switchCompletion.complete();
      if (identical(_cameraSwitchCompletion, switchCompletion)) {
        _cameraSwitchCompletion = null;
      }
    }
  }

  /// CameraX cannot replace its camera device while a VideoRecording is open.
  /// Close one short AV segment, switch the lens, and immediately start the
  /// next segment. Media3 joins the clips after Stop into one final MP4.
  Future<void> _switchCameraXDuringRecording() async {
    if (_isCameraSwitching) return;
    if (!mounted || !_foregroundState.isForeground ||
        !_sessionController.isRecording || !_cameraService.isRecordingVideo) {
      return;
    }
    final previousIsFront = _sessionController.settings.isFrontCamera;
    final requestedIsFront = !previousIsFront;
    final switchCompletion = Completer<void>();
    _cameraSwitchCompletion = switchCompletion;
    _isCameraSwitching = true;
    try {
      final directory = _cameraXSegmentDirectory ??
          await _recordingFileStore.createProcessingDirectoryPath(
            prefix: 'camera_switch',
          );
      final previousSegment = await _cameraService.stopVideoRecordingSegment(
        segmentDirectoryPath: directory,
      );
      if (previousSegment == null) {
        throw StateError('The current CameraX video segment could not be finalized.');
      }
      _cameraXSegmentDirectory = directory;
      _cameraXSegmentPaths.add(previousSegment);
      _cameraXHasSwitched = true;

      await _cameraService.initCamera(
        useFrontCamera: requestedIsFront,
        settings: _sessionController.settings,
        enableAudio: true,
      );
      await _cameraService.startVideoRecording();
      if (!_cameraService.isRecordingVideo) {
        throw StateError('The new camera did not start the next video segment.');
      }
      await _sessionController.updateSettings(
        _sessionController.settings.copyWith(isFrontCamera: requestedIsFront),
      );
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (mounted) setState(() {});
      _sessionController.setStatusMessage(
        requestedIsFront
            ? 'Front camera active. Recording continued in the next segment.'
            : 'Rear camera active. Recording continued in the next segment.',
      );
    } catch (error) {
      if (_cameraService.isRecordingVideo &&
          _cameraService.activeLensIsFront != previousIsFront) {
        final directory = _cameraXSegmentDirectory;
        if (directory != null) {
          try {
            final failedSwitchSegment = await _cameraService.stopVideoRecordingSegment(
              segmentDirectoryPath: directory,
            );
            if (failedSwitchSegment != null) _cameraXSegmentPaths.add(failedSwitchSegment);
          } catch (_) {}
        }
      }
      if (_cameraService.isRecordingVideo &&
          _cameraService.activeLensIsFront == previousIsFront) {
        _sessionController.setStatusMessage(
          'Camera switch was not applied; the previous camera is still recording. $error',
        );
        return;
      }
      try {
        await _cameraService.initCamera(
          useFrontCamera: previousIsFront,
          settings: _sessionController.settings,
          enableAudio: true,
        );
        await _cameraService.startVideoRecording();
        if (!_cameraService.isRecordingVideo) {
          throw StateError('The previous camera could not resume recording.');
        }
        _sessionController.setStatusMessage(
          'Camera switch failed; the previous camera was restored and recording continued. $error',
        );
      } catch (restoreError) {
        await _finalizeCameraXSegmentsAfterSwitchFailure(error, restoreError);
      }
    } finally {
      _isCameraSwitching = false;
      if (!switchCompletion.isCompleted) switchCompletion.complete();
      if (identical(_cameraSwitchCompletion, switchCompletion)) {
        _cameraSwitchCompletion = null;
      }
    }
  }

  Future<void> _finalizeCameraXSegmentsAfterSwitchFailure(
    Object switchError,
    Object restoreError,
  ) async {
    final directory = _cameraXSegmentDirectory;
    if (directory == null || _cameraXSegmentPaths.isEmpty) {
      _cameraXSegmentPaths.clear();
      _cameraXSegmentDirectory = null;
      _cameraXHasSwitched = false;
      _sessionController.setRecordingState(
        false,
        status: 'Camera switching failed and recording could not resume. Switch error: $switchError; restore error: $restoreError',
      );
      return;
    }
    try {
      if (_cameraService.isRecordingVideo) {
        final current = await _cameraService.stopVideoRecordingSegment(
          segmentDirectoryPath: directory,
        );
        if (current != null) _cameraXSegmentPaths.add(current);
      }
      final savedPath = await _matchedRecordingProcessor.mergeCameraXSegments(
        segmentPaths: List<String>.unmodifiable(_cameraXSegmentPaths),
        segmentDirectoryPath: directory,
        filterPreset: _sessionController.settings.filterPreset,
        aspectRatio: _sessionController.settings.cameraAspectRatio,
        cropMode: _sessionController.settings.cameraCropMode,
      );
      _cameraXSegmentPaths.clear();
      _cameraXSegmentDirectory = null;
      _cameraXHasSwitched = false;
      _sessionController.setRecordingState(
        false,
        mediaPath: savedPath,
        status: 'Recording was safely finalized after camera recovery failed. Saved: $savedPath',
      );
    } catch (finalizeError) {
      _sessionController.setRecordingState(
        false,
        status: 'Camera switching and recovery failed. Source segments remain in $directory. Switch: $switchError; restore: $restoreError; finalize: $finalizeError',
      );
    }
    await _restoreSilentPreview();
  }

  /// Changes the active CameraX lens first and persists the preference only
  /// after the requested lens has initialized successfully. If initialization
  /// fails after the old controller was released, restore the previous lens.
  Future<bool> _switchCameraLens({required bool useFrontCamera}) async {
    if (!mounted || !_foregroundState.isForeground) return false;
    final previousIsFrontCamera = _sessionController.settings.isFrontCamera;
    if (previousIsFrontCamera == useFrontCamera) return true;
    try {
      await _cameraService.initCamera(useFrontCamera: useFrontCamera, settings: _sessionController.settings);
      if (!mounted) return false;
      await _sessionController.updateSettings(
        _sessionController.settings.copyWith(isFrontCamera: useFrontCamera),
      );
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (mounted) setState(() {});
      _sessionController.setStatusMessage(
        useFrontCamera ? 'Front camera selected' : 'Rear camera selected',
      );
      return true;
    } catch (error) {
      var restoreError;
      // An unavailable lens is detected before releasing the old controller.
      // If a hardware initialization failed after release, re-open the prior lens.
      if (_cameraService.activeLensIsFront != previousIsFrontCamera &&
          mounted && _foregroundState.isForeground) {
        try {
          await _cameraService.initCamera(
            useFrontCamera: previousIsFrontCamera,
          settings: _sessionController.settings,
          );
          _zoomLevel = _cameraService.zoomLevel;
          _exposureOffset = _cameraService.exposureOffset;
        } catch (failure) {
          restoreError = failure;
        }
      }
      if (!mounted) return false;
      _sessionController.setStatusMessage(
        restoreError == null
            ? 'Could not switch camera. The previous camera preference was kept. $error'
            : 'Camera switch failed and the previous camera could not be restored. '
                'Reopen the camera preview. Switch error: $error; restore error: $restoreError',
      );
      if (restoreError != null) {
        setState(() => _torchEnabled = false);
      }
      return false;
    }
  }

  Future<void> _openRecordings() async {
    if (_isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Wait until the matched video and clean audio have finished saving before opening recordings.',
      );
      return;
    }
    if (_sessionController.isRecording) {
      _sessionController.setStatusMessage(
        'Stop recording and wait for the video to save before opening recordings',
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SavedRecordingsScreen(),
      ),
    );
  }

  Future<void> _setCameraHighlightMode(bool lineMode) async {
    final current = _sessionController.settings;
    if (current.focusLineMode == lineMode) return;
    if (!lineMode && _timingScrollRunning) {
      _pauseTimingScroll(clearRemaining: true);
    }
    await _sessionController.updateSettings(
      current.copyWith(focusLineMode: lineMode),
    );
  }

  void _moveCameraScriptCursor(int offset) {
    final count = _sessionController.tokens.length;
    if (count == 0) return;
    if (_timingScrollRunning) _pauseTimingScroll(clearRemaining: true);
    final next = (_sessionController.currentIndex + offset)
        .clamp(0, count - 1)
        .toInt();
    _sessionController.jumpToIndex(next);
  }

  Future<void> _adjustCameraReadingSpeed(double offset) async {
    final current = _sessionController.settings;
    final nextSpeed =
        (current.autoScrollSpeed + offset).clamp(5.0, 100.0).toDouble();
    await _sessionController.updateSettings(
      current.copyWith(
        autoScrollSpeed: nextSpeed,
        autoScrollEnabled: true,
      ),
    );
  }

  Future<void> _toggleCameraDpadPlayback() async {
    final current = _sessionController.settings;
    if (!current.focusLineMode ||
        current.progressionMode != ReaderProgressionMode.speedAutoScroll) {
      await _sessionController.updateSettings(
        current.copyWith(
          focusLineMode: true,
          progressionMode: ReaderProgressionMode.speedAutoScroll,
          autoScrollEnabled: true,
        ),
      );
      if (!mounted) return;
    }
    await _toggleTimingScroll();
  }

  void _showCameraFeatureNotice(String message) {
    _sessionController.setStatusMessage(message);
  }

  void _openCameraFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Camera Filters',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: CameraFilterPreset.values.map((preset) {
                  return ChoiceChip(
                    label: Text(preset.name.toUpperCase()),
                    selected:
                        _sessionController.settings.filterPreset == preset,
                    onSelected: (_) async {
                      final recordingActive = _sessionController.isRecording ||
                          _isStartingRecording ||
                          _isFinalizingRecording ||
                          _liveCamera2Service.isActive ||
                          _cameraService.isRecordingVideo;
                      if (recordingActive) {
                        _showCameraFeatureNotice(
                          'Stop recording before changing the camera filter.',
                        );
                        return;
                      }
                      await _sessionController.updateSettings(
                        _sessionController.settings.copyWith(
                          filterPreset: preset,
                        ),
                      );
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              const Text(
                'The selected preset is applied to the live preview and processed recording.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setImmersiveCamera(bool enabled) async {
    try {
      await SystemChrome.setEnabledSystemUIMode(
        enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
      if (mounted) setState(() => _immersiveCamera = enabled);
    } catch (error) {
      if (mounted) {
        _showCameraFeatureNotice('Full-screen mode could not be changed: $error');
      }
    }
  }

  void _openCameraQuickSettings() {
    final camera2 = _liveCamera2Capabilities;
    final minimumZoom = camera2?.minimumZoom ?? _cameraService.minimumZoomLevel;
    final maximumZoom = camera2?.maximumZoom ?? _cameraService.maximumZoomLevel;
    final minimumExposure =
        camera2?.minimumExposure ?? _cameraService.exposureRange.min;
    final maximumExposure =
        camera2?.maximumExposure ?? _cameraService.exposureRange.max;
    final hasZoom = _dualCameraPreview == null && maximumZoom > minimumZoom;
    final hasExposure = _dualCameraPreview == null &&
        maximumExposure > minimumExposure;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                MediaQuery.of(context).viewInsets.bottom + 22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Camera Quick Settings',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  if (hasZoom) ...[
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 27,
                          backgroundColor:
                              Theme.of(context).colorScheme.surfaceContainerHighest,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.zoom_in_rounded, size: 19),
                              Text(
                                _zoomLevel.toStringAsFixed(1) + '×',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Zoom',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      min: minimumZoom,
                      max: maximumZoom,
                      value: _zoomLevel
                          .clamp(minimumZoom, maximumZoom)
                          .toDouble(),
                      onChanged: (value) =>
                          setSheetState(() => _zoomLevel = value),
                      onChangeEnd: _applyZoomLevel,
                    ),
                  ],
                  if (hasExposure) ...[
                    Row(
                      children: [
                        const Icon(Icons.exposure_rounded, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Exposure · ' +
                                (_exposureOffset >= 0 ? '+' : '') +
                                _exposureOffset.toStringAsFixed(1) +
                                ' EV',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      min: minimumExposure,
                      max: maximumExposure,
                      value: _exposureOffset
                          .clamp(minimumExposure, maximumExposure)
                          .toDouble(),
                      onChanged: (value) =>
                          setSheetState(() => _exposureOffset = value),
                      onChangeEnd: _applyExposureOffset,
                    ),
                  ],
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.center_focus_strong),
                    title: const Text('Focus'),
                    subtitle: const Text(
                      'Tap the preview to focus at a point, or tap here to focus at the centre.',
                    ),
                    onTap: () => _focusCameraAt(const Offset(0.5, 0.5)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.grid_3x3_rounded),
                    title: const Text('Composition grid'),
                    value: _gridEnabled,
                    onChanged: (value) {
                      setState(() => _gridEnabled = value);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.fullscreen_rounded),
                    title: const Text('Full-screen preview'),
                    value: _immersiveCamera,
                    onChanged: (value) async {
                      await _setImmersiveCamera(value);
                      setSheetState(() {});
                    },
                  ),
                  const Divider(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.tune_rounded),
                    title: const Text('More Camera Settings'),
                    subtitle: const Text(
                      'Quality, resolution, aspect ratio, FPS and stabilization',
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _openSettingsSheet(cameraSettings: true);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSettingsSheet({bool cameraSettings = false}) {
    showModalBottomSheet(
      context: context,
      builder: (context) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => SettingsFilterSheet(
          settings: _sessionController.settings,
          showReadingSettings: !cameraSettings,
          showCameraSettings: cameraSettings,
          showVoiceSettings: !cameraSettings,
          dualCameraCapabilityFuture: _dualCameraCapabilityFuture,
          supportedFrameRates: _cameraService.supportedFrameRates,
          supportedStabilizationModes: _cameraService.supportedStabilizationModes,
          previewStreamSizeLabel: _cameraService.previewStreamSizeLabel,
          onChanged: (updated) async {
            final previous = _sessionController.settings;
            final recordingActive = _sessionController.isRecording ||
                _isStartingRecording ||
                _liveCamera2Service.isActive ||
                _cameraService.isRecordingVideo;
            final lensChanged = updated.isFrontCamera != previous.isFrontCamera;
            final cameraConfigurationChanged =
                previous.videoQuality != updated.videoQuality ||
                previous.frameRate != updated.frameRate ||
                previous.stabilizationMode != updated.stabilizationMode;
            final recordingConfigurationChanged =
                cameraConfigurationChanged ||
                previous.matchedRecordingMode != updated.matchedRecordingMode ||
                previous.preRollSeconds != updated.preRollSeconds ||
                previous.postRollSeconds != updated.postRollSeconds ||
                previous.retainOriginalRecording != updated.retainOriginalRecording ||
                previous.filterPreset != updated.filterPreset ||
                previous.cameraAspectRatio != updated.cameraAspectRatio ||
                previous.cameraCropMode != updated.cameraCropMode ||
                previous.dualCameraLayout != updated.dualCameraLayout ||
                previous.pipScale != updated.pipScale ||
                previous.pipHorizontalPosition != updated.pipHorizontalPosition ||
                previous.pipVerticalPosition != updated.pipVerticalPosition ||
                previous.maximumRecordingDurationMinutes != updated.maximumRecordingDurationMinutes;
            final recognitionConfigurationChanged = previous.localeId != updated.localeId;
            if (recordingActive &&
                (lensChanged || recordingConfigurationChanged || recognitionConfigurationChanged)) {
              _sessionController.setStatusMessage(
                'Stop recording before changing camera, language, effect, or matched-clip settings. Reading display and scroll settings may still be adjusted.',
              );
              return;
            }
            final restartTimingScroll = _timingScrollRunning &&
                (previous.timingProfileId != updated.timingProfileId ||
                    previous.focusLineMode != updated.focusLineMode ||
                    updated.progressionMode != ReaderProgressionMode.speedAutoScroll);
            if (restartTimingScroll) {
              _pauseTimingScroll(clearRemaining: true);
            }
            final restartSpeech = _sessionController.isListening &&
                (previous.localeId != updated.localeId ||
                    previous.allowNetworkRecognition != updated.allowNetworkRecognition);
            if (restartSpeech) {
              _sessionController.setListeningState(
                false,
                status: 'Updating voice recognition settings…',
              );
              await _speechService.stopListening();
            }
            // Persist unrelated settings immediately, but do not save a
            // requested lens until its camera controller initializes.
            final settingsBeforeLensSwitch = lensChanged
                ? updated.copyWith(isFrontCamera: previous.isFrontCamera)
                : updated;
            await _sessionController.updateSettings(settingsBeforeLensSwitch);
            if (!mounted) return;
            if (restartTimingScroll &&
                updated.focusLineMode &&
                updated.progressionMode == ReaderProgressionMode.speedAutoScroll) {
              _startTimingScroll();
            }
            if (lensChanged && _foregroundState.isForeground) {
              await _switchCameraLens(useFrontCamera: updated.isFrontCamera);
            } else if (cameraConfigurationChanged &&
                _foregroundState.isForeground) {
              await _initCamera();
            }
            if (restartSpeech && mounted) {
              _sessionController.setListeningState(
                true,
                status: 'Restarting voice recognition…',
              );
              final started = await _startSpeechListening();
              if (!started && mounted) {
                final previousStatus = _sessionController.statusMessage;
                _sessionController.setListeningState(
                  false,
                  status: previousStatus.startsWith('Restarting')
                      ? 'Voice recognition could not restart with the selected settings.'
                      : previousStatus,
                );
              }
            }
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusIndicatorTimer?.cancel();
    _zoomApplyTimer?.cancel();
    _recordingCountdownTimer?.cancel();
    final countdownCompleter = _recordingCountdownCompleter;
    _recordingCountdownCompleter = null;
    if (countdownCompleter != null && !countdownCompleter.isCompleted) {
      countdownCompleter.complete(false);
    }
    _timingWordTimer?.cancel();
    _timingWordStopwatch?.stop();
    unawaited(_liveMatchedRecordingService.dispose());
    unawaited(_liveCamera2Service.dispose());
    unawaited(_dualCameraEventSubscription?.cancel());
    unawaited(_dualCameraService.close());
    _speechService.stopListening();
    unawaited(_cameraService.dispose(
      filterPreset: _sessionController.settings.filterPreset,
    ));
    if (_immersiveCamera) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    _pasteController.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  Widget _highlightDot({
    required bool selected,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          containedInkWell: true,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: selected ? 10 : 8,
                height: selected ? 10 : 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Colors.white : Colors.white24,
                  border: Border.all(color: Colors.white, width: 0.8),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !_isZoomDialOpen &&
          !_sessionController.isRecording &&
          !_isStartingRecording &&
          !_isFinalizingRecording &&
          !_liveCamera2Service.isActive &&
          !_dualCameraService.isActive &&
          !_cameraService.isRecordingVideo,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _isZoomDialOpen) {
          _closeZoomDial();
          return;
        }
        if (!didPop &&
            (_sessionController.isRecording ||
                _isStartingRecording ||
                _isFinalizingRecording ||
                _liveCamera2Service.isActive ||
                _dualCameraService.isActive ||
                _cameraService.isRecordingVideo)) {
          _sessionController.setStatusMessage(
            'Recording is starting, active, or saving. Stop recording and wait for finalization before leaving this screen.',
          );
        }
      },
      child: AnimatedBuilder(
        animation: _sessionController,
      builder: (context, _) {
        final elapsed = _recordingDurationStopwatch.elapsed;
        final recordingTimeLabel =
            '${elapsed.inMinutes.toString().padLeft(2, '0')}:'
            '${elapsed.inSeconds.remainder(60).toString().padLeft(2, '0')}';
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (_dualCameraPreview != null)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: _dualCameraPreview!.width / _dualCameraPreview!.height,
                        child: CameraBackgroundView.applyFilter(
                          Texture(textureId: _dualCameraPreview!.textureId),
                          _sessionController.settings.filterPreset,
                        ),
                      ),
                    ),
                  ),
                )
              else if (_liveCamera2Capabilities != null)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: switch (_liveCamera2Capabilities!.rotationDegrees) {
                          90 => 1,
                          180 => 2,
                          270 => 3,
                          _ => 0,
                        },
                        child: AspectRatio(
                          aspectRatio: _liveCamera2Capabilities!.width /
                              _liveCamera2Capabilities!.height,
                          child: LayoutBuilder(
                            builder: (context, constraints) => GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (details) {
                                final width = constraints.maxWidth;
                                final height = constraints.maxHeight;
                                if (width <= 0 || height <= 0) return;
                                _focusCameraAt(Offset(
                                  (details.localPosition.dx / width).clamp(0.0, 1.0),
                                  (details.localPosition.dy / height).clamp(0.0, 1.0),
                                ));
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CameraBackgroundView.applyFilter(
                                    Texture(textureId: _liveCamera2Capabilities!.textureId),
                                    _sessionController.settings.filterPreset,
                                  ),
                                  if (_focusIndicator != null)
                                    Align(
                                      alignment: Alignment(
                                        _focusIndicator!.dx * 2 - 1,
                                        _focusIndicator!.dy * 2 - 1,
                                      ),
                                      child: IgnorePointer(
                                        child: Container(
                                          width: 46,
                                          height: 46,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.amberAccent,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                CameraBackgroundView(
                  controller: _cameraService.controller,
                  filterPreset: _sessionController.settings.filterPreset,
                  onTapFocus: _focusCameraAt,
                  focusIndicator: _focusIndicator,
                ),
              if (_gridEnabled)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: CameraGridPainter()),
                  ),
                ),
              if (!_isZoomDialOpen)
                SafeArea(
                minimum: const EdgeInsets.symmetric(horizontal: 12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 620;
                    final busy = _sessionController.isListening ||
                        _timingScrollRunning ||
                        _sessionController.isRecording ||
                        _isStartingRecording ||
                        _isFinalizingRecording;
                    final qualityLabel =
                        _sessionController.settings.videoQuality ==
                                CameraVideoQuality.p480
                            ? 'SD'
                            : _sessionController.settings.videoQuality ==
                                    CameraVideoQuality.p720
                                ? 'HD'
                                : _sessionController.settings.videoQuality ==
                                        CameraVideoQuality.p1080
                                    ? 'FHD'
                                    : _sessionController.settings.videoQuality ==
                                            CameraVideoQuality.p2160
                                        ? '4K'
                                        : 'MAX';
                    return Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: compact ? 0 : 4),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: _torchEnabled
                                    ? 'Turn flash off'
                                    : 'Turn flash on',
                                onPressed: _sessionController.settings.isFrontCamera ||
                                        _dualCameraPreview != null
                                    ? null
                                    : _toggleTorch,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 42,
                                  height: 42,
                                ),
                                color: _torchEnabled
                                    ? Colors.amberAccent
                                    : Colors.white,
                                icon: Icon(
                                  _torchEnabled
                                      ? Icons.flash_on_rounded
                                      : Icons.flash_off_rounded,
                                  size: 22,
                                ),
                              ),
                              IconButton(
                                tooltip: _sessionController.isListening
                                    ? 'Stop Voice Match'
                                    : 'Start Voice Match',
                                onPressed: _toggleListen,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 42,
                                  height: 42,
                                ),
                                color: _sessionController.isListening
                                    ? Colors.amberAccent
                                    : Colors.white,
                                icon: Icon(
                                  _sessionController.isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 22,
                                ),
                              ),
                              const Spacer(),
                              InkWell(
                                onTap: _openRecordingTimerSettings,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  child: Text(
                                    recordingTimeLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () =>
                                    _openSettingsSheet(cameraSettings: true),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  minimumSize: const Size(34, 40),
                                ),
                                child: Text(
                                  qualityLabel,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Teleprompter Settings',
                                onPressed: _openSettingsSheet,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 40,
                                  height: 42,
                                ),
                                color: Colors.white,
                                icon: const Icon(Icons.settings_outlined,
                                    size: 22),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 32,
                          child: Center(
                            child: IconButton(
                              tooltip: _isScriptLoaderExpanded
                                  ? 'Close Script Loader'
                                  : 'Open Script Loader',
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                setState(() {
                                  _isScriptLoaderExpanded =
                                      !_isScriptLoaderExpanded;
                                });
                              },
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 42,
                                height: 32,
                              ),
                              color: Colors.white,
                              icon: AnimatedRotation(
                                turns: _isScriptLoaderExpanded ? 0.5 : 0,
                                duration: const Duration(milliseconds: 200),
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 28,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black87,
                                      blurRadius: 5,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeInOut,
                          alignment: Alignment.topCenter,
                          child: _isScriptLoaderExpanded
                              ? ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: constraints.maxHeight * 0.30,
                                  ),
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextField(
                                          controller: _pasteController,
                                          minLines: 1,
                                          maxLines: 4,
                                          readOnly: busy,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: _sessionController
                                                .settings.fontSize,
                                            height: _sessionController
                                                .settings.lineHeight,
                                          ),
                                          cursorColor: Colors.white,
                                          decoration: const InputDecoration(
                                            hintText: 'Paste or type your script…',
                                            hintStyle: TextStyle(
                                              color: Colors.white70,
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 8,
                                            ),
                                          ),
                                          onChanged: (_) => setState(() {}),
                                        ),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          spacing: 6,
                                          runSpacing: 0,
                                          children: [
                                            TextButton.icon(
                                              onPressed: _pasteFromClipboard,
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                Icons.content_paste_rounded,
                                                size: 17,
                                              ),
                                              label: const Text('Paste'),
                                            ),
                                            TextButton.icon(
                                              onPressed: _pickTxtFile,
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                Icons.description_outlined,
                                                size: 17,
                                              ),
                                              label: const Text('Import TXT'),
                                            ),
                                            TextButton.icon(
                                              onPressed: _loadScriptOnScreen,
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.white,
                                              ),
                                              icon: const Icon(
                                                Icons.check_rounded,
                                                size: 17,
                                              ),
                                              label: const Text('Load'),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            IconButton(
                                              tooltip: 'Save script',
                                              onPressed: busy
                                                  ? null
                                                  : _saveCurrentScript,
                                              color: Colors.white,
                                              icon: const Icon(
                                                Icons.save_outlined,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Share script',
                                              onPressed: busy
                                                  ? null
                                                  : _shareCurrentScript,
                                              color: Colors.white,
                                              icon: const Icon(
                                                Icons.share_outlined,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Format for speaking',
                                              onPressed: busy ||
                                                      _pasteController.text
                                                          .trim()
                                                          .isEmpty
                                                  ? null
                                                  : _formatCurrentScriptForSpeaking,
                                              color: Colors.white,
                                              icon: const Icon(
                                                Icons.auto_fix_high,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Clear script',
                                              onPressed: busy
                                                  ? null
                                                  : () {
                                                      _pauseTimingScroll(
                                                        clearRemaining: true,
                                                      );
                                                      _pasteController.clear();
                                                      _sessionController
                                                          .loadScriptFromText('');
                                                      setState(() {});
                                                    },
                                              color: Colors.white,
                                              icon: const Icon(
                                                Icons.clear_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        if (_cameraPermissionDenied ||
                            _microphonePermissionDenied)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 0,
                              children: [
                                if (_cameraPermissionDenied)
                                  TextButton.icon(
                                    onPressed: _cameraPermissionNeedsSettings
                                        ? () => _openPermissionSettings('camera')
                                        : () => _initCamera(),
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _cameraPermissionNeedsSettings
                                          ? 'Camera settings'
                                          : 'Allow camera',
                                    ),
                                  ),
                                if (_microphonePermissionDenied)
                                  TextButton.icon(
                                    onPressed: _microphonePermissionNeedsSettings
                                        ? () => _openPermissionSettings(
                                              'microphone',
                                            )
                                        : () => _requestMicrophonePermission(),
                                    icon: const Icon(
                                      Icons.mic_none_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _microphonePermissionNeedsSettings
                                          ? 'Microphone settings'
                                          : 'Allow microphone',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 2 : 8,
                            ),
                            child: ScrollingScriptView(
                              tokens: _sessionController.tokens,
                              currentIndex: _sessionController.currentIndex,
                              settings: _sessionController.settings,
                              onTapWord: _jumpToTimingWord,
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: compact ? 1 : 5,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragStart: (_) {
                                  _highlightSwipeDistance = 0;
                                },
                                onHorizontalDragUpdate: (details) {
                                  _highlightSwipeDistance += details.delta.dx;
                                },
                                onHorizontalDragEnd: (_) {
                                  final distance = _highlightSwipeDistance;
                                  _highlightSwipeDistance = 0;
                                  if (distance < -28) {
                                    unawaited(_setCameraHighlightMode(false));
                                  } else if (distance > 28) {
                                    unawaited(_setCameraHighlightMode(true));
                                  }
                                },
                                onHorizontalDragCancel: () {
                                  _highlightSwipeDistance = 0;
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          _highlightDot(
                                            selected: !_sessionController
                                                .settings.focusLineMode,
                                            tooltip: 'Word highlight',
                                            onTap: () => unawaited(
                                              _setCameraHighlightMode(false),
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          _highlightDot(
                                            selected: _sessionController
                                                .settings.focusLineMode,
                                            tooltip: 'Line highlight',
                                            onTap: () => unawaited(
                                              _setCameraHighlightMode(true),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Word / Line Highlight',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black87,
                                              blurRadius: 5,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Background Blur unavailable',
                                    onPressed: () => _showCameraFeatureNotice(
                                      'Background Blur requires a person-segmentation camera pipeline, which is not implemented in this build yet.',
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 42,
                                      height: 36,
                                    ),
                                    color: Colors.white70,
                                    icon: const Icon(Icons.blur_on_rounded, size: 21),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: InkWell(
                                        onTap: () => _showCameraFeatureNotice(
                                          'Background Blur is unavailable until person segmentation is implemented.',
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 6),
                                          child: Text(
                                            'Background Blur',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 13,
                                              shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Color Grading unavailable',
                                    onPressed: () => _showCameraFeatureNotice(
                                      'Real-time Auto/Manual Color Grading is not implemented in this Android build yet.',
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 42,
                                      height: 36,
                                    ),
                                    color: Colors.white70,
                                    icon: const Icon(
                                      Icons.tune_rounded,
                                      size: 21,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(
                                height: compact ? 1 : 4,
                              ),
                            ],
                          ),
                        ),
                        if (_sessionController.statusMessage.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              _sessionController.statusMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 10,
                                shadows: [
                                  Shadow(
                                    color: Colors.black87,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Center(
                            child: InkWell(
                              onTap: _openZoomDial,
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 28),
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.24),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: Colors.white70, width: 0.8),
                                ),
                                child: Text(
                                  '${_zoomLevel.toStringAsFixed(1)}×',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SessionControlBar(
                          isPhotoMode: _photoModeSelected,
                          canTakePhoto: _cameraService.canTakePhoto && !_isTakingPhoto &&
                              _recordingCountdownCompleter == null &&
                              !_sessionController.isRecording && !_isStartingRecording &&
                              !_isFinalizingRecording && !_liveCamera2Service.isActive &&
                              !_dualCameraService.isActive,
                          onCaptureModeChanged: (photoMode) {
                            if (_sessionController.isRecording || _isStartingRecording ||
                                _isFinalizingRecording || _isTakingPhoto) return;
                            setState(() => _photoModeSelected = photoMode);
                            _sessionController.setStatusMessage(photoMode ? 'Photo mode' : 'Video mode');
                          },
                          onTakePhoto: _takePhoto,
                          isRecording: _sessionController.isRecording ||
                              _dualCameraService.isActive ||
                              _cameraService.isRecordingVideo,
                          recordButtonEnabled: !_isStartingRecording &&
                              !_isFinalizingRecording &&
                              !_isCameraSwitching,
                          canPause: _dualCameraService.isActive ||
                              _cameraService.isRecordingVideo,
                          isPaused: _dualCameraService.isActive
                              ? _dualCameraPaused
                              : _cameraService.isRecordingPaused,
                          isDpadExpanded: _isDpadExpanded,
                          isTimingScrollRunning: _timingScrollRunning,
                          onToggleRecord: _toggleRecord,
                          onTogglePause: _toggleRecordingPause,
                          onOpenRecordings: _openRecordings,
                          onOpenQuickControls: _openCameraQuickSettings,
                          onToggleCameraLens: _toggleCameraLens,
                          onOpenFilters: _openCameraFilterSheet,
                          onToggleDpad: () => setState(
                            () => _isDpadExpanded = !_isDpadExpanded,
                          ),
                          onToggleTimingScroll: _toggleCameraDpadPlayback,
                          onMovePrevious: () => _moveCameraScriptCursor(-1),
                          onMoveNext: () => _moveCameraScriptCursor(1),
                          onIncreaseSpeed: () =>
                              _adjustCameraReadingSpeed(5),
                          onDecreaseSpeed: () =>
                              _adjustCameraReadingSpeed(-5),
                          onPhotoUnavailable: _takePhoto,
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (_isZoomDialOpen)
                Positioned.fill(
                  child: CameraZoomOverlay(
                    bottomPadding: MediaQuery.of(context).padding.bottom + 12,
                    onDismiss: _closeZoomDial,
                    dial: CameraZoomDial(
                      value: _zoomLevel,
                      minimumZoom: _zoomDialMinimum,
                      supportedMaximumZoom: _zoomDialMaximum,
                      onChanged: _onZoomDialChanged,
                      onChangeEnd: _finishZoomDialChange,
                    ),
                  ),
                ),
              if (_recordingCountdownValue != null)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.42),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'RECORDING STARTS IN',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$_recordingCountdownValue',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 78,
                              height: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: _cancelRecordingCountdown,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              overlayColor: Colors.white12,
                            ),
                            child: const Text('CANCEL'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
}
