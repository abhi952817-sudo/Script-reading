import 'dart:async';
import 'dart:io';
import 'dart:ui' show Offset;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import '../../utils/app_foreground_state.dart';
import '../../utils/permission_access_state.dart';
import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/camera_filter_preset_queue.dart';
import '../../services/matched_recording_processor_service.dart';
import '../../services/live_matched_recording_service.dart';
import '../../services/live_camera2_recording_service.dart';
import '../../services/dual_camera_recording_service.dart';
import '../../services/dual_camera_capability_service.dart';
import '../../services/recording_file_store.dart';
import '../../services/recording_countdown_controller.dart';
import '../widgets/recording_countdown_overlay.dart';
import '../../services/video_filter_export_service.dart';
import '../../services/speech_controller_service.dart';
import '../../services/speech_recognition_capability_service.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/camera_background_view.dart';
import '../widgets/camera_zoom_dial.dart';
import '../widgets/camera_filter_quick_sheet.dart';
import '../widgets/audio_level_meter.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/session_control_bar.dart';
import '../widgets/compact_camera_settings_sheet.dart';
import '../widgets/quick_reader_controls_sheet.dart';
import '../widgets/script_format_dialog.dart';
import 'saved_recordings_screen.dart';

class TeleprompterCameraScreen extends StatefulWidget {
  const TeleprompterCameraScreen({super.key});

  @override
  State<TeleprompterCameraScreen> createState() => _TeleprompterCameraScreenState();
}

class _TeleprompterCameraScreenState extends State<TeleprompterCameraScreen>
    with WidgetsBindingObserver {
  final ReaderSessionController _sessionController = ReaderSessionController.shared;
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
  final List<CameraFilterPreset> _cameraXSegmentFilterPresets = [];
  bool _cameraXHasSwitched = false;
  bool _isCameraSwitching = false;
  bool _isFilterSwitching = false;
  final CameraFilterPresetQueue _filterPresetQueue = CameraFilterPresetQueue();
  Completer<void>? _cameraSwitchCompletion;
  int? _lastPinnedPendingId;
  int _lastPinnedPendingEndMs = 0;
  Future<void> _liveCameraWindowQueue = Future<void>.value();
  final TextEditingController _pasteController = TextEditingController();
  bool _isScriptLoaderExpanded = false;
  bool _cameraInitializing = false;
  bool _torchEnabled = false;
  bool _photoModeSelected = false;
  bool _isTakingPhoto = false;
  bool _isDpadExpanded = false;
  bool _isZoomDialOpen = false;
  Timer? _zoomApplyTimer;
  double _zoomLevel = 1.0;
  double _exposureOffset = 0;
  Offset? _focusIndicator;
  Timer? _focusIndicatorTimer;
  bool _speechRestarting = false;
  final ValueNotifier<double> _speechSoundLevel = ValueNotifier<double>(0);
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  bool _isFinalizingRecording = false;
  bool _isStartingRecording = false;
  final RecordingCountdownController _recordingCountdown =
      RecordingCountdownController();

  int? get _recordingCountdownValue => _recordingCountdown.remainingSeconds;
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
  int _lastRemoteCommandRevision = 0;

  bool get _isCaptureActive =>
      _sessionController.isRecording ||
      _isStartingRecording ||
      _isFinalizingRecording ||
      _liveCamera2Service.isActive ||
      _dualCameraService.isActive ||
      _cameraService.isRecordingVideo;

  @override
  void initState() {
    super.initState();
    _foregroundState = AppForegroundState(
      initialState: WidgetsBinding.instance.lifecycleState,
    );
    WidgetsBinding.instance.addObserver(this);
    _lastRemoteCommandRevision = _sessionController.remoteCommandRevision;
    _sessionController.addListener(_handleRemoteCommand);
    _initializeApp();
  }

  void _handleRemoteCommand() {
    if (!mounted) return;
    final revision = _sessionController.remoteCommandRevision;
    if (revision == _lastRemoteCommandRevision) return;
    _lastRemoteCommandRevision = revision;

    switch (_sessionController.lastRemoteCommand) {
      case ReaderRemoteCommand.togglePlayback:
        if (_sessionController.isListening) {
          unawaited(_toggleListen());
        } else if (_sessionController.settings.progressionMode ==
            ReaderProgressionMode.voiceMatching) {
          unawaited(_toggleListen());
        } else {
          unawaited(_toggleTimingScroll());
        }
        break;
      case ReaderRemoteCommand.play:
        if (!_timingScrollRunning && !_sessionController.isListening) {
          if (_sessionController.settings.progressionMode ==
              ReaderProgressionMode.voiceMatching) {
            unawaited(_toggleListen());
          } else {
            unawaited(_toggleTimingScroll());
          }
        }
        break;
      case ReaderRemoteCommand.pause:
        if (_sessionController.isListening) {
          unawaited(_toggleListen());
        } else {
          _pauseTimingScroll();
        }
        break;
      case ReaderRemoteCommand.scrollUp:
      case ReaderRemoteCommand.scrollDown:
        _jumpToTimingWord(_sessionController.currentIndex);
        break;
      case null:
        break;
    }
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



  Future<void> _loadScriptOnScreen() async {
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching and stop all recording before loading a different script.',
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

  Future<void> _clearScript() async {
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Stop all recording and pause Voice Matching before clearing the script.',
      );
      return;
    }
    _pauseTimingScroll(clearRemaining: true);
    _pasteController.clear();
    await _sessionController.clearScript();
    if (!mounted) return;
    setState(() => _isScriptLoaderExpanded = true);
    FocusScope.of(context).unfocus();
  }

  bool get _isScriptMutationBlocked =>
      _sessionController.isListening ||
      _sessionController.isRecording ||
      _isStartingRecording ||
      _isFinalizingRecording ||
      _cameraService.isRecordingVideo ||
      _liveCamera2Service.isActive ||
      _dualCameraService.isActive;

  Future<void> _pickTxtFile() async {
    if (_sessionController.isListening) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching before loading a different script.',
      );
      return;
    }
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Stop recording and finish saving the current video before loading another script.',
      );
      return;
    }

    final result = await ScriptLoaderService.pickWithMutationGuard(
      pick: () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ScriptLoaderService.supportedTextExtensions,
      ),
      isMutationBlocked: () => !mounted || _isScriptMutationBlocked,
      onMutationBlocked: () {
        if (!mounted) return;
        _sessionController.setStatusMessage(
          'The script was not changed because a recording or Voice Matching session started while the file picker was open.',
        );
      },
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final path = result.files.first.path;
    if (path != null) {
      _pauseTimingScroll(clearRemaining: true);
      final loaded = await _sessionController.loadScriptFromPath(
        path,
        canMutate: () => mounted && !_isScriptMutationBlocked,
        mutationBlockedMessage:
            'The script was not changed because a recording or Voice Matching session started while the file was being read.',
      );
      if (!mounted || !loaded) return;
      _pasteController.text = _sessionController.lastScriptText;
    } else {
      _sessionController.setStatusMessage('Could not access the selected text file');
    }
  }

  Future<void> _formatCurrentScriptForSpeaking() async {
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Pause Voice Matching and stop all recording before changing the script text.',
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
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Formatting was cancelled because a recording or Voice Matching session started.',
      );
      return;
    }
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
    if (_isScriptMutationBlocked) {
      _sessionController.setStatusMessage(
        'Formatting was cancelled because a recording or Voice Matching session started.',
      );
      return;
    }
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
      onSoundLevelChange: (level) {
        if (mounted && level.isFinite) _speechSoundLevel.value = level;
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
            _speechSoundLevel.value = 0;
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
          _speechSoundLevel.value = 0;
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
    if (_sessionController.tokens.isEmpty) {
      _sessionController.setStatusMessage(
        'Paste or load a script before starting Auto Scroll.',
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
    final currentSettings = _sessionController.settings;
    if (currentSettings.progressionMode !=
            ReaderProgressionMode.speedAutoScroll ||
        !currentSettings.autoScrollEnabled) {
      // Timing progression is independent of the selected Word/Line highlight.
      // Preserve that preference when the user starts Auto Scroll.
      await _sessionController.updateSettings(
        currentSettings.copyWith(
          progressionMode: ReaderProgressionMode.speedAutoScroll,
          autoScrollEnabled: true,
        ),
      );
      if (!mounted) return;
    }
    _startTimingScroll();
  }

  Future<void> _adjustAutoScrollSpeed(double delta) async {
    final settings = _sessionController.settings;
    final nextSpeed =
        (settings.autoScrollSpeed + delta).clamp(5.0, 100.0).toDouble();
    if (nextSpeed == settings.autoScrollSpeed) return;

    final wasRunning = _timingScrollRunning;
    if (wasRunning) {
      final activeDuration = _timingActiveWordDuration;
      final stopwatch = _timingWordStopwatch;
      if (activeDuration != null &&
          stopwatch != null &&
          activeDuration.inMicroseconds > 0) {
        final progress = (stopwatch.elapsed.inMicroseconds /
                activeDuration.inMicroseconds)
            .clamp(0.0, 1.0);
        final updatedDuration = SpeechTimingProfileService.durationForWord(
          tokens: _sessionController.tokens,
          index: _sessionController.currentIndex,
          profileId: settings.timingProfileId,
          fallbackSpeed: nextSpeed,
        );
        _timingRemainingWordDuration = Duration(
          microseconds:
              (updatedDuration.inMicroseconds * (1 - progress)).round(),
        );
      } else {
        _timingRemainingWordDuration = null;
      }
      _timingWordTimer?.cancel();
      _timingWordStopwatch?.stop();
      _timingWordTimer = null;
      _timingWordStopwatch = null;
      _timingActiveWordDuration = null;
    }

    await _sessionController.updateSettings(
      settings.copyWith(autoScrollSpeed: nextSpeed),
    );
    if (!mounted) return;
    if (wasRunning) _scheduleCameraTimingWord();
  }

  void _startTimingScroll() {
    if (!mounted ||
        !_foregroundState.isForeground ||
        _timingScrollRunning ||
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
      _speechSoundLevel.value = 0;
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
              if (currentSegment != null) {
                _cameraXSegmentPaths.add(currentSegment);
                _cameraXSegmentFilterPresets.add(settings.filterPreset);
              }
            }
            final savedPath = await _matchedRecordingProcessor.mergeCameraXSegments(
              segmentPaths: List<String>.unmodifiable(_cameraXSegmentPaths),
              segmentFilterPresets: List<CameraFilterPreset>.unmodifiable(_cameraXSegmentFilterPresets),
              segmentDirectoryPath: directory,
              filterPreset: settings.filterPreset,
              aspectRatio: settings.cameraAspectRatio,
              cropMode: settings.cameraCropMode,
            );
            _cameraXSegmentPaths.clear();
            _cameraXSegmentFilterPresets.clear();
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

  Future<bool> _runRecordingCountdown() {
    if (!mounted || !_foregroundState.isForeground) {
      return Future<bool>.value(false);
    }
    return _recordingCountdown.start(
      seconds: _sessionController.settings.recordingCountdownSeconds,
      isForeground: () => mounted && _foregroundState.isForeground,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _cancelRecordingCountdown() {
    _recordingCountdown.cancel(
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _openRecordingTimerSettings() {
    if (_isCaptureActive) {
      _sessionController.setStatusMessage(
        'Stop recording before changing the capture countdown.',
      );
      return;
    }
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
    if (!mounted || ! _foregroundState.isForeground) return;
    if (_isTakingPhoto) return;
    if (_sessionController.isRecording ||
        _isStartingRecording ||
        _isFinalizingRecording ||
        _cameraService.isRecordingVideo ||
        _liveCamera2Service.isActive ||
        _dualCameraService.isActive) {
      _sessionController.setStatusMessage(
        'Stop recording and return to the standard camera preview before taking a photo.',
      );
      return;
    }
    if (!_cameraService.canTakePhoto) {
      _sessionController.setStatusMessage(
        'Photo capture is unavailable in the current camera mode. Reopen the standard camera preview and try again.',
      );
      return;
    }
    if (_recordingCountdown.isActive) return;

    // The PDF Self Timer applies to both still photos and video capture.
    final countdownCompleted = await _runRecordingCountdown();
    if (!countdownCompleted || !mounted || !_foregroundState.isForeground) {
      return;
    }
    if (!_cameraService.canTakePhoto ||
        _sessionController.isRecording ||
        _liveCamera2Service.isActive ||
        _dualCameraService.isActive) {
      _sessionController.setStatusMessage(
        'Photo capture is no longer available in the active camera mode.',
      );
      return;
    }

    setState(() => _isTakingPhoto = true);
    _sessionController.setStatusMessage('Capturing photo…');
    try {
      final settings = _sessionController.settings;
      final savedPath = await _cameraService.takePhoto(
        aspectRatio: settings.cameraAspectRatio,
        cropMode: settings.cameraCropMode,
      );
      if (!mounted) return;
      final savedMessage =
          'Photo saved to Saved Recordings: ${savedPath.split(Platform.pathSeparator).last}';
      final processingWarning = _cameraService.lastPhotoProcessingWarning;
      _sessionController.setStatusMessage(
        processingWarning == null
            ? savedMessage
            : '$savedMessage. $processingWarning',
      );
    } catch (error) {
      if (!mounted) return;
      _sessionController.setStatusMessage('Photo could not be saved: $error');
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
    if (_recordingCountdown.isActive) return;
    final countdownCompleted = await _runRecordingCountdown();
    if (!countdownCompleted || !mounted || !_foregroundState.isForeground) return;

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
        if (!_cameraService.isRecordingVideo) {
          throw StateError(
            'The camera did not enter recording state. No video was started; check the camera preview and try again.',
          );
        }
        _sessionController.setRecordingState(
          true,
          status: 'Recording video + audio…',
        );
        _beginRecordingDurationLimit();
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

  // ignore: unused_element -- retained for the Script Loader's future local-save action.
  Future<void> _saveCurrentScript() async {
    if (_isScriptMutationBlocked) {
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

  // ignore: unused_element -- retained for the Script Loader's future share action.
  Future<void> _shareCurrentScript() async {
    final script = _pasteController.text.trim();
    if (script.isEmpty) {
      _sessionController.setStatusMessage('Add a script before sharing');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(text: script, subject: 'AK TELEPROMP RECORDER script', title: 'Share script'),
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

  Future<void> _toggleCameraDpadPlayback() async {
    final current = _sessionController.settings;
    if (current.progressionMode != ReaderProgressionMode.speedAutoScroll ||
        !current.autoScrollEnabled) {
      await _sessionController.updateSettings(
        current.copyWith(
          progressionMode: ReaderProgressionMode.speedAutoScroll,
          autoScrollEnabled: true,
        ),
      );
      if (!mounted) return;
    }
    await _toggleTimingScroll();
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
      _sessionController.setStatusMessage('Zoom is unavailable while Dual Camera is active.');
      return;
    }
    if (_zoomDialMaximum <= _zoomDialMinimum) {
      _sessionController.setStatusMessage('Zoom adjustment is not supported by the active camera.');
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
      _cameraXSegmentFilterPresets.clear();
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
        segmentFilterPresets: List<CameraFilterPreset>.unmodifiable(_cameraXSegmentFilterPresets),
        segmentDirectoryPath: directory,
        filterPreset: _sessionController.settings.filterPreset,
        aspectRatio: _sessionController.settings.cameraAspectRatio,
        cropMode: _sessionController.settings.cameraCropMode,
      );
      _cameraXSegmentPaths.clear();
      _cameraXSegmentFilterPresets.clear();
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
    if (_isCaptureActive) {
      _sessionController.setStatusMessage(
        'Stop recording and wait for the video to save before opening recordings.',
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SavedRecordingsScreen(),
      ),
    );
  }

  Future<void> _applyQuickReaderSettings(ReaderSettings updated) async {
    final previous = _sessionController.settings;
    final recordingActive = _sessionController.isRecording ||
        _isStartingRecording || _isFinalizingRecording ||
        _liveCamera2Service.isActive ||
        _dualCameraService.isActive ||
        _cameraService.isRecordingVideo;
    final speechConfigurationChanged =
        previous.localeId != updated.localeId ||
        previous.allowNetworkRecognition != updated.allowNetworkRecognition;
    if (recordingActive && speechConfigurationChanged) {
      _sessionController.setStatusMessage(
        'Stop recording before changing speech language or network recognition.',
      );
      return;
    }

    final restartSpeech = _sessionController.isListening &&
        speechConfigurationChanged;
    if (restartSpeech) {
      _sessionController.setListeningState(
        false,
        status: 'Updating voice recognition settings…',
      );
      await _speechService.stopListening();
    }
    await _sessionController.updateSettings(updated);

    if (restartSpeech && mounted) {
      _speechRecovery.reset();
      _sessionController.setListeningState(
        true,
        status: 'Restarting voice recognition…',
      );
      final started = await _startSpeechListening();
      if (!started && mounted) {
        _sessionController.setListeningState(
          false,
          status: 'Voice recognition could not restart. Check the selected speech service and language.',
        );
      }
    }
  }

  bool get _isSegmentedCameraXRecording =>
      _sessionController.isRecording &&
      _cameraService.isRecordingVideo &&
      !_liveCamera2Service.isActive &&
      !_dualCameraService.isActive;

  void _showCameraFeatureNotice(String feature) {
    _sessionController.setStatusMessage(
      '$feature is unavailable in this build; its processing pipeline is not implemented.',
    );
  }

  Future<void> _selectCameraHighlightStyle(ReaderHighlightStyle style) async {
    if (!mounted || style == _sessionController.settings.highlightStyle) return;
    await _sessionController.updateSettings(
      _sessionController.settings.copyWith(highlightStyle: style),
    );
    if (mounted) setState(() {});
  }

  void _queueCameraFilterPreset(CameraFilterPreset preset) {
    unawaited(_filterPresetQueue.enqueue(() async {
      if (!mounted) return;
      final updated = _sessionController.settings.copyWith(filterPreset: preset);
      await _applyCameraFilterPreset(updated);
    }).catchError((Object error) {
      if (mounted) {
        _sessionController.setStatusMessage('Filter change failed: $error');
      }
    }));
  }

  Future<void> _applyCameraFilterPreset(ReaderSettings updated) async {
    if (_isFilterSwitching) return;
    _isFilterSwitching = true;
    try {
    final previous = _sessionController.settings;
    if (previous.filterPreset == updated.filterPreset) return;

    final cameraXRecording = _isSegmentedCameraXRecording;

    if (!cameraXRecording) {
      // In matched/dual-camera modes the current capture pipeline applies its
      // selected preset during final export; preview still updates immediately.
      await _applyQuickReaderSettings(updated);
      return;
    }

    try {
      final switchCompletion = _cameraSwitchCompletion;
      if (switchCompletion != null) await switchCompletion.future;
      if (!_cameraService.isRecordingVideo) {
        await _applyQuickReaderSettings(updated);
        return;
      }

      final directory = _cameraXSegmentDirectory ??
          await _recordingFileStore.createProcessingDirectoryPath(
            prefix: 'camera_filter',
          );
      final previousSegment = await _cameraService.stopVideoRecordingSegment(
        segmentDirectoryPath: directory,
      );
      if (previousSegment == null) {
        throw StateError('The current video segment could not be finalized for the filter change.');
      }

      _cameraXSegmentDirectory = directory;
      _cameraXSegmentPaths.add(previousSegment);
      _cameraXSegmentFilterPresets.add(previous.filterPreset);
      _cameraXHasSwitched = true;

      await _sessionController.updateSettings(updated);
      await _cameraService.startVideoRecording();
      if (!_cameraService.isRecordingVideo) {
        throw StateError('Recording could not resume after applying the new filter.');
      }
      _sessionController.setStatusMessage(
        'Filter changed to ${updated.filterPreset.name}. Recording continues with the new look.',
      );
    } catch (error) {
      if (_cameraService.isRecordingVideo) {
        _sessionController.setStatusMessage(
          'Filter could not be changed; the current recording is still active. $error',
        );
      } else if (_cameraXSegmentPaths.isNotEmpty) {
        await _finalizeCameraXSegmentsAfterSwitchFailure(
          error,
          StateError('Recording could not resume after the filter change.'),
        );
      } else {
        _sessionController.setStatusMessage('Filter change failed: $error');
      }
    }
    } finally {
      _isFilterSwitching = false;
    }
  }

  void _openQuickControls() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => QuickReaderControlsSheet(
          settings: _sessionController.settings,
          isRecording: _sessionController.isRecording ||
              _isStartingRecording || _isFinalizingRecording ||
              _liveCamera2Service.isActive ||
              _dualCameraService.isActive ||
              _cameraService.isRecordingVideo,
          onChanged: _applyQuickReaderSettings,
        ),
      ),
    );
  }

  void _openFilterQuickSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) {
          final recordingActive = _sessionController.isRecording ||
              _isStartingRecording ||
              _isFinalizingRecording ||
              _liveCamera2Service.isActive ||
              _dualCameraService.isActive ||
              _cameraService.isRecordingVideo;
          return CameraFilterQuickSheet(
            settings: _sessionController.settings,
            isRecording: recordingActive,
            isSegmentedRecording: _isSegmentedCameraXRecording,
            onChanged: (updated) {
              _queueCameraFilterPreset(updated.filterPreset);
            },
          );
        },
      ),
    );
  }

  void _openSettingsSheet({bool cameraSettings = false}) {
    if (!cameraSettings) {
      _openQuickControls();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xEE191A1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => CompactCameraSettingsSheet(
          settings: _sessionController.settings,
          supportedFrameRates: _cameraService.supportedFrameRates,
          supportedStabilizationModes: _cameraService.supportedStabilizationModes,
          dualCameraAvailable:
              _dualCameraCapability?.canOfferDualCameraCapture == true,
          dualCameraModeEnabled: _dualCameraModeEnabled,
          isRecording: _sessionController.isRecording ||
              _isStartingRecording ||
              _isFinalizingRecording ||
              _liveCamera2Service.isActive ||
              _dualCameraService.isActive ||
              _cameraService.isRecordingVideo,
          onDualCameraModeChanged: (enabled) {
            if (!mounted) return;
            setState(() => _dualCameraModeEnabled = enabled);
            _sessionController.setStatusMessage(
              enabled
                  ? 'Dual Camera enabled. The next recording will use front + rear cameras.'
                  : 'Dual Camera disabled. The next recording will use the selected camera.',
            );
          },
          onChanged: (updated) async {
            final previous = _sessionController.settings;
            final recordingActive = _sessionController.isRecording ||
                _isStartingRecording ||
                _isFinalizingRecording ||
                _liveCamera2Service.isActive ||
                _dualCameraService.isActive ||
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
    _sessionController.removeListener(_handleRemoteCommand);
    _focusIndicatorTimer?.cancel();
    _zoomApplyTimer?.cancel();
    _recordingCountdown.dispose();
    _timingWordTimer?.cancel();
    _timingWordStopwatch?.stop();
    unawaited(_liveMatchedRecordingService.dispose());
    unawaited(_liveCamera2Service.dispose());
    unawaited(_dualCameraEventSubscription?.cancel());
    unawaited(_dualCameraService.close());
    if (_sessionController.isListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_sessionController.isListening) {
          _sessionController.setListeningState(
            false,
            status: 'Voice Matching stopped when Camera Reading closed',
          );
        }
      });
    }
    unawaited(_speechService.stopListening());
    unawaited(_cameraService.dispose(
      filterPreset: _sessionController.settings.filterPreset,
    ));
    _pasteController.dispose();
    _speechSoundLevel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !_sessionController.isRecording &&
          !_isStartingRecording &&
          !_isFinalizingRecording &&
          !_liveCamera2Service.isActive &&
          !_dualCameraService.isActive &&
          !_cameraService.isRecordingVideo,
      onPopInvokedWithResult: (didPop, result) {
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
        final camera2 = _liveCamera2Capabilities;
        final minimumZoom = camera2?.minimumZoom ?? _cameraService.minimumZoomLevel;
        final maximumZoom = camera2?.maximumZoom ?? _cameraService.maximumZoomLevel;
        final minimumExposure = camera2?.minimumExposure ?? _cameraService.exposureRange.min;
        final maximumExposure = camera2?.maximumExposure ?? _cameraService.exposureRange.max;
        final exposureStep = camera2?.exposureStep ?? _cameraService.exposureRange.step;
        final hasZoom = _dualCameraPreview == null && maximumZoom > minimumZoom;
        final hasExposure = _dualCameraPreview == null && maximumExposure > minimumExposure && exposureStep > 0;
        final exposureDivisions = hasExposure
            ? ((maximumExposure - minimumExposure) / exposureStep).round()
            : null;
        final elapsed = _recordingDurationStopwatch.elapsed;
        final recordingTimeLabel =
            '${elapsed.inMinutes.toString().padLeft(2, '0')}:'
            '${elapsed.inSeconds.remainder(60).toString().padLeft(2, '0')}';
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: null,
          body: Stack(
            children: [
              if (_dualCameraPreview != null)
                Positioned.fill(
                  child: CameraPreviewFrame(
                    child: Texture(textureId: _dualCameraPreview!.textureId),
                    sourceAspectRatio: _dualCameraPreview!.width /
                        _dualCameraPreview!.height,
                    frameAspectRatio:
                        _sessionController.settings.cameraAspectRatio.ratio ??
                            (_dualCameraPreview!.width /
                                _dualCameraPreview!.height),
                    cropMode: _sessionController.settings.cameraCropMode,
                    filterPreset: _sessionController.settings.filterPreset,
                    overlay: _sessionController.settings.cameraGridEnabled
                        ? CustomPaint(
                            key: const ValueKey('camera-grid-overlay'),
                            painter: _CameraGridPainter(),
                          )
                        : null,
                  ),
                )
              else if (_liveCamera2Capabilities != null)
                Positioned.fill(
                  child: CameraPreviewFrame(
                    child: RotatedBox(
                      quarterTurns:
                          switch (_liveCamera2Capabilities!.rotationDegrees) {
                        90 => 1,
                        180 => 2,
                        270 => 3,
                        _ => 0,
                      },
                      child: Texture(
                        textureId: _liveCamera2Capabilities!.textureId,
                      ),
                    ),
                    sourceAspectRatio: _liveCamera2Capabilities!.aspectRatio,
                    frameAspectRatio:
                        _sessionController.settings.cameraAspectRatio.ratio ??
                            _liveCamera2Capabilities!.aspectRatio,
                    cropMode: _sessionController.settings.cameraCropMode,
                    filterPreset: _sessionController.settings.filterPreset,
                    onTapFocus: _focusCameraAt,
                    focusIndicator: _focusIndicator,
                    overlay: _sessionController.settings.cameraGridEnabled
                        ? CustomPaint(
                            key: const ValueKey('camera-grid-overlay'),
                            painter: _CameraGridPainter(),
                          )
                        : null,
                  ),
                )
              else
                CameraBackgroundView(
                  controller: _cameraService.controller,
                  filterPreset: _sessionController.settings.filterPreset,
                  aspectRatio: _sessionController.settings.cameraAspectRatio,
                  cropMode: _sessionController.settings.cameraCropMode,
                  onTapFocus: _focusCameraAt,
                  focusIndicator: _focusIndicator,
                  overlay: _sessionController.settings.cameraGridEnabled
                      ? CustomPaint(
                          key: const ValueKey('camera-grid-overlay'),
                          painter: _CameraGridPainter(),
                        )
                      : null,
                ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final safeInsets = MediaQuery.paddingOf(context);
                  final availableHeight = (constraints.maxHeight - safeInsets.bottom)
                      .clamp(0.0, constraints.maxHeight)
                      .toDouble();
                  final topSpacerHeight =
                      CameraScreenLayoutMetrics.topSpacerForHeight(
                    availableHeight,
                  );
                  final loaderMaxHeight =
                      CameraScreenLayoutMetrics.loaderMaxHeightForHeight(
                    availableHeight,
                  );
                  return SafeArea(
                    top: false,
                    child: Column(
                children: [
                  if (_recordingCountdownValue != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Center(
                        child: RecordingCountdownOverlay(
                          secondsRemaining: _recordingCountdownValue!,
                          onCancel: _cancelRecordingCountdown,
                        ),
                      ),
                    ),
                  SizedBox(height: topSpacerHeight),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: IconButton(
                          tooltip: _isScriptLoaderExpanded
                              ? 'Close Script Loader'
                              : 'Open Script Loader',
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            setState(() {
                              _isScriptLoaderExpanded = !_isScriptLoaderExpanded;
                            });
                          },
                          style: IconButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.transparent,
                            overlayColor: Colors.white12,
                            padding: const EdgeInsets.all(4),
                            minimumSize: const Size(40, 36),
                          ),
                          icon: AnimatedRotation(
                            turns: _isScriptLoaderExpanded ? 0.5 : 0,
                            duration: const Duration(milliseconds: 220),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 34,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 6),
                              ],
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
                                  maxHeight: loaderMaxHeight,
                                ),
                                child: SingleChildScrollView(
                                  child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 12),
                                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
                                      child: Text(
                                        'PASTE TEXT',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                          letterSpacing: 1.2,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.transparent,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.08),
                                        ),
                                      ),
                                      child: TextField(
                                      controller: _pasteController,
                                      minLines: 4,
                                      maxLines: 4,
                                      readOnly: _isScriptMutationBlocked || _timingScrollRunning,
                                      style: TextStyle(
                                        fontFamily: 'sans-serif',
                                        fontSize: _sessionController.settings.fontSize,
                                        height: _sessionController.settings.lineHeight,
                                        fontWeight: switch (_sessionController.settings.fontWeight) {
                                          ReaderFontWeight.light => FontWeight.w300,
                                          ReaderFontWeight.normal => FontWeight.w400,
                                          ReaderFontWeight.medium => FontWeight.w500,
                                          ReaderFontWeight.bold => FontWeight.w700,
                                        },
                                        color: Colors.white,
                                        shadows: const [
                                          Shadow(color: Colors.black87, blurRadius: 5),
                                        ],
                                      ),
                                      cursorColor: Colors.white,
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 10,
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 54),
                                              foregroundColor: Colors.white,
                                              backgroundColor: const Color(0xFF303034),
                                              side: BorderSide(
                                                color: Colors.white.withValues(alpha: 0.12),
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                            ),
                                            onPressed: (_isScriptMutationBlocked || _pasteController.text.trim().isEmpty)
                                                ? null
                                                : _formatCurrentScriptForSpeaking,
                                            child: const Text('Ag Format'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 54),
                                              foregroundColor: const Color(0xFFE2B84F),
                                              backgroundColor: const Color(0xFF303034),
                                              side: const BorderSide(
                                                color: Color(0xFFE2B84F),
                                                width: 1.5,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                            ),
                                            onPressed: _isScriptMutationBlocked ? null : _loadScriptOnScreen,
                                            child: const Text(
                                              'Load',
                                              style: TextStyle(fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 54),
                                              foregroundColor: Colors.white,
                                              backgroundColor: const Color(0xFF303034),
                                              side: BorderSide(
                                                color: Colors.white.withValues(alpha: 0.12),
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                            ),
                                            onPressed: _isScriptMutationBlocked ? null : _pickTxtFile,
                                            child: const Text('Import TXT'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  GestureDetector(
                                    onTap: _isScriptMutationBlocked ||
                                            (_pasteController.text.isEmpty &&
                                                _sessionController.tokens.isEmpty)
                                        ? null
                                        : _clearScript,
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.delete_outline, size: 16),
                                          SizedBox(width: 6),
                                          Text('Clear script'),
                                        ],
                                      ),
                                    ),
                                  ),
                                  ],
                                ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  Text(
                    _sessionController.statusMessage,
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                  ),
                  if (_cameraPermissionDenied || _microphonePermissionDenied)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (_cameraPermissionDenied)
                            TextButton.icon(
                              onPressed: _cameraPermissionNeedsSettings
                                  ? () => _openPermissionSettings('camera')
                                  : () => _initCamera(),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: Text(
                                _cameraPermissionNeedsSettings
                                    ? 'Open camera settings'
                                    : 'Grant camera access',
                              ),
                            ),
                          if (_microphonePermissionDenied)
                            TextButton.icon(
                              onPressed: _microphonePermissionNeedsSettings
                                  ? () => _openPermissionSettings('microphone')
                                  : () => _requestMicrophonePermission(),
                              icon: const Icon(Icons.mic_none_rounded),
                              label: Text(
                                _microphonePermissionNeedsSettings
                                    ? 'Open microphone settings'
                                    : 'Grant microphone access',
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (hasZoom)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Center(
                        child: InkWell(
                          onTap: _openZoomDial,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 52, minHeight: 30),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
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
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ScrollingScriptView(
                      tokens: _sessionController.tokens,
                      currentIndex: _sessionController.currentIndex,
                      settings: _sessionController.settings,
                      showEmptyPlaceholder: false,
                      onTapWord: _jumpToTimingWord,
                      cameraWordHighlightStyle:
                          _sessionController.settings.highlightStyle ==
                              ReaderHighlightStyle.word,
                      // Keep the established camera renderer for Word
                      // mode; Line mode opts into the shared focus-line renderer.
                      highlightStyle:
                          _sessionController.settings.highlightStyle ==
                                  ReaderHighlightStyle.line
                              ? ScrollingHighlightStyle.fadeLine
                              : ScrollingHighlightStyle.standard,
                    ),
                  ),
                  if (_sessionController.tokens.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: CameraFeatureControls(
                        lineMode: _sessionController.settings.highlightStyle ==
                            ReaderHighlightStyle.line,
                        onHighlightModeChanged: (lineMode) => unawaited(
                          _selectCameraHighlightStyle(
                            lineMode
                                ? ReaderHighlightStyle.line
                                : ReaderHighlightStyle.word,
                          ),
                        ),
                        onUnavailableFeatureTap: (feature) =>
                            _showCameraFeatureNotice(feature),
                      ),
                    ),
                  AudioLevelMeter(
                    level: _speechSoundLevel,
                    isActive: _sessionController.isListening &&
                        !_sessionController.isRecording &&
                        !_isStartingRecording &&
                        !_isFinalizingRecording,
                  ),
                  SessionControlBar(
                    isRecording: _isCaptureActive,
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
                    onOpenCameraQuickSettings: () => _openSettingsSheet(cameraSettings: true),
                    onToggleCameraLens: _toggleCameraLens,
                    onOpenFilters: _openFilterQuickSheet,
                    onToggleDpad: () => setState(
                      () => _isDpadExpanded = !_isDpadExpanded,
                    ),
                    onToggleTimingScroll: _toggleCameraDpadPlayback,
                    onMovePrevious: () => _moveCameraScriptCursor(-1),
                    onMoveNext: () => _moveCameraScriptCursor(1),
                    onIncreaseSpeed: () => _adjustAutoScrollSpeed(5),
                    onDecreaseSpeed: () => _adjustAutoScrollSpeed(-5),
                    isPhotoMode: _photoModeSelected,
                    canTakePhoto: _cameraService.canTakePhoto &&
                        !_isTakingPhoto &&
                        !_recordingCountdown.isActive &&
                        !_sessionController.isRecording &&
                        !_isStartingRecording &&
                        !_isFinalizingRecording &&
                        !_liveCamera2Service.isActive &&
                        !_dualCameraService.isActive,
                    onCaptureModeChanged: (photoMode) {
                      if (mounted) {
                        final countdownWasActive =
                            _recordingCountdown.isActive;
                        if (countdownWasActive) _cancelRecordingCountdown();
                        setState(() => _photoModeSelected = photoMode);
                        if (countdownWasActive) {
                          _sessionController.setStatusMessage(
                            'Self Timer cancelled because the capture mode changed.',
                          );
                        } else if (photoMode) {
                          _sessionController.setStatusMessage(
                            _cameraService.canTakePhoto
                                ? 'Photo mode · Tap the shutter to capture a still image.'
                                : 'Photo is not available in this active camera mode.',
                          );
                        } else {
                          _sessionController.setStatusMessage('Video mode');
                        }
                      }
                    },
                    onTakePhoto: _takePhoto,
                  ),
                ],
                    ),
                  );
                },
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10,
                left: MediaQuery.paddingOf(context).left + 14,
                right: MediaQuery.paddingOf(context).right + 14,
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  // Floating controls follow the approved full-screen camera
                  // reference: keep the controls, spacing and hit targets, but
                  // remove the dark capsule behind the top toolbar.
                  decoration: const BoxDecoration(
                    color: Colors.transparent,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compactWidth = constraints.maxWidth < 340;
                      final actionSize =
                          CameraToolbarMetrics.actionExtentForWidth(constraints.maxWidth);
                      return Row(
                        children: [
                          IconButton(
                            tooltip: _torchEnabled ? 'Turn flash off' : 'Turn flash on',
                            onPressed: (_sessionController.settings.isFrontCamera ||
                                    _dualCameraService.isActive)
                                ? null
                                : _toggleTorch,
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints.tightFor(
                              width: actionSize,
                              height: actionSize,
                            ),
                            color: _torchEnabled ? Colors.amberAccent : Colors.white,
                            icon: Icon(
                              _torchEnabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                              size: 22,
                            ),
                          ),
                          IconButton(
                            tooltip: _sessionController.isListening
                                ? 'Stop Voice Match'
                                : 'Start Voice Match',
                            onPressed: _toggleListen,
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints.tightFor(
                              width: actionSize,
                              height: actionSize,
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
                          Expanded(
                            child: Center(
                              child: Tooltip(
                                message: 'Capture countdown',
                                child: TextButton(
                                  onPressed: _isCaptureActive
                                      ? null
                                      : _openRecordingTimerSettings,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    minimumSize: Size(48, actionSize),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    _isFinalizingRecording
                                        ? 'SAVING'
                                        : recordingTimeLabel,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: compactWidth ? 15 : 18,
                                      fontWeight: FontWeight.w700,
                                      shadows: const [
                                        Shadow(color: Colors.black87, blurRadius: 6),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tooltip(
                                message: 'HDR unavailable on the current camera pipeline',
                                child: Opacity(
                                  opacity: 0.62,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Text(
                                      'HDR',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: compactWidth ? 11 : 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                            tooltip: 'Teleprompter Settings',
                            onPressed: _openSettingsSheet,
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints.tightFor(
                              width: actionSize,
                              height: actionSize,
                            ),
                            color: Colors.white,
                            icon: const Icon(Icons.settings_outlined, size: 22),
                          ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (hasExposure)
                Positioned(
                  left: MediaQuery.paddingOf(context).left + 10,
                  top: MediaQuery.paddingOf(context).top,
                  bottom: MediaQuery.paddingOf(context).bottom + 126,
                  child: Center(
                    child: SizedBox(
                      width: 220,
                      height: 42,
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Slider(
                          min: minimumExposure,
                          max: maximumExposure,
                          divisions: exposureDivisions != null &&
                                  exposureDivisions > 0 &&
                                  exposureDivisions <= 1000
                              ? exposureDivisions
                              : null,
                          value: _exposureOffset
                              .clamp(minimumExposure, maximumExposure)
                              .toDouble(),
                          onChanged: (value) =>
                              setState(() => _exposureOffset = value),
                          onChangeEnd: _applyExposureOffset,
                        ),
                      ),
                    ),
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
            ],
          ),
        );
      },
    ),
  );
}
}

/// Low-cost rule-of-thirds guide. It never intercepts taps or focus gestures.
class _CameraGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.38)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (var division = 1; division <= 2; division++) {
      final x = size.width * division / 3;
      final y = size.height * division / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), guide);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }
  }

  @override
  bool shouldRepaint(covariant _CameraGridPainter oldDelegate) => false;
}
