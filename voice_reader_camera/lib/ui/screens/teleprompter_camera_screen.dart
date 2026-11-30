import 'dart:async';
import 'dart:ui' show Offset;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/matched_recording_processor_service.dart';
import '../../services/live_matched_recording_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/camera_background_view.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/session_control_bar.dart';
import '../widgets/settings_filter_sheet.dart';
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
  final TextEditingController _pasteController = TextEditingController();
  bool _cameraInitializing = false;
  bool _torchEnabled = false;
  double _zoomLevel = 1.0;
  double _exposureOffset = 0;
  Offset? _focusIndicator;
  Timer? _focusIndicatorTimer;
  bool _speechRestarting = false;
  bool _isFinalizingRecording = false;
  Future<void> _cameraLifecycleQueue = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _sessionController.initialize();
    if (!mounted) return;
    _pasteController.text = _sessionController.lastScriptText;
    _queueCameraLifecycle(_initCamera);
  }

  Future<void> _initCamera() async {
    if (_cameraInitializing || !mounted) return;
    _cameraInitializing = true;
    try {
      final permission = await Permission.camera.request();
      if (!mounted) return;
      if (!permission.isGranted) {
        _sessionController.setStatusMessage('Camera permission is required for preview and recording');
        return;
      }

      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
      );
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) _sessionController.setStatusMessage('Camera unavailable: $error');
    } finally {
      _cameraInitializing = false;
    }
  }

  void _queueCameraLifecycle(Future<void> Function() operation) {
    _cameraLifecycleQueue = _cameraLifecycleQueue.then((_) => operation()).catchError((Object error) {
      if (mounted) _sessionController.setStatusMessage('Camera lifecycle error: $error');
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _queueCameraLifecycle(_handleAppBackgrounded);
    } else if (state == AppLifecycleState.resumed) {
      _queueCameraLifecycle(_initCamera);
    }
  }

  Future<void> _handleAppBackgrounded() async {
    if (_sessionController.isListening) {
      _sessionController.setListeningState(false, status: 'Voice sync paused while app is in background');
      await _speechService.stopListening();
    }

    if (_cameraService.isRecordingVideo) {
      await _stopAndFinalizeRecording(backgrounded: true);
    }

    await _cameraService.dispose(filterPreset: _sessionController.settings.filterPreset);
  }

  Future<bool> _requestMicrophonePermission() async {
    final permission = await Permission.microphone.request();
    if (!permission.isGranted && mounted) {
      _sessionController.setStatusMessage('Microphone permission is required for voice sync and recording audio');
    }
    return permission.isGranted;
  }

  Future<void> _pickTxtFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt'],
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final path = result.files.first.path;
    if (path != null) {
      await _sessionController.loadScriptFromPath(path);
      if (!mounted) return;
      _pasteController.text = _sessionController.lastScriptText;
    } else if (mounted) {
      _sessionController.setStatusMessage('Could not access the selected file');
    }
  }

  Future<bool> _startSpeechListening() async {
    return _speechService.startListening(
      localeId: _sessionController.settings.localeId,
      allowNetworkRecognition:
          _sessionController.settings.allowNetworkRecognition,
      onResult: (text, isFinal) =>
          _sessionController.onSpeechTranscript(text, isFinal: isFinal),
      onStatus: (status) {
        // Android/iOS speech sessions may end after a pause. Restart only
        // after the plugin reports completion, not from every final result.
        if (SpeechControllerService.isSessionCompletedStatus(status) &&
            mounted &&
            _sessionController.isListening) {
          unawaited(_restartSpeechListening());
        } else if (mounted && status.startsWith('Speech warning:')) {
          // A transient no-match/timeout ends only the current recognition
          // window. Keep the user's session active; the plugin's final 'done'
          // callback will trigger a serialized restart after results settle.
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
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted || !_sessionController.isListening) return;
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

  Future<void> _toggleListen() async {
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

    if (!await _requestMicrophonePermission() || !mounted) return;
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
    if (!mounted || _cameraService.isRecordingVideo) return;
    try {
      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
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


  Future<void> _stopAndFinalizeRecording({required bool backgrounded}) async {
    if (_isFinalizingRecording) return;
    _isFinalizingRecording = true;
    if (mounted) setState(() {});

    try {
      final settings = _sessionController.settings;
      final strictMode =
          settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips;
      String? savedPath;
      LiveMatchedAudioCaptureResult? liveAudio;
      Future<LiveMatchedAudioCaptureResult>? stopAudioFuture;

      if (strictMode && _liveMatchedRecordingService.isActive) {
        stopAudioFuture = _liveMatchedRecordingService.stop();
      }

      try {
        savedPath = await _cameraService.stopVideoRecording(
          filterPreset: strictMode ? CameraFilterPreset.none : settings.filterPreset,
        );
        if (stopAudioFuture != null) {
          liveAudio = await stopAudioFuture;
        }
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath == null
              ? 'Recording stopped'
              : (strictMode
                  ? 'Live capture stopped. Synchronizing camera and microphone tracks…'
                  : (_cameraService.lastFilterWarning ?? 'Saved: ' + savedPath)),
        );
      } catch (error) {
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: 'Could not safely finalize both recording sources: ' + error.toString(),
        );
        return;
      }

      if (!strictMode || savedPath == null) return;
      if (liveAudio == null) {
        _sessionController.setStatusMessage(
          'Live microphone capture was not available. The camera source was preserved at ' +
              savedPath +
              '; no matched clips were created.',
        );
        return;
      }

      try {
        final matched = await _matchedRecordingProcessor.processLive(
          inputVideoPath: savedPath,
          audioPath: liveAudio.audioPath,
          audioOffsetUs: _liveMatchedRecordingService.audioOffsetUs,
          liveSession: _liveMatchedRecordingService,
          preRollMs: settings.preRollSeconds * 1000,
          postRollMs: settings.postRollSeconds * 1000,
          retainOriginalRecording: settings.retainOriginalRecording,
          filterPreset: settings.filterPreset,
        );
        if (!mounted) return;
        if (matched.videoPath == null || matched.audioPath == null) {
          _sessionController.setRecordingState(
            false,
            mediaPath: matched.originalSourcePath,
            status: 'No safe complete-line matched clips were exported. The synchronized full original is preserved at ' +
                (matched.originalSourcePath ?? 'the recordings folder') +
                '. ' +
                matched.rejectedAttemptCount.toString() +
                ' rejected attempts and ' +
                matched.pendingWordCount.toString() +
                ' pending words were excluded.',
          );
          return;
        }
        _sessionController.setRecordingState(
          false,
          mediaPath: matched.videoPath,
          status: 'Live matched video saved (' +
              matched.acceptedLineCount.toString() +
              ' accepted lines). ' +
              matched.rejectedAttemptCount.toString() +
              ' rejected attempts and ' +
              matched.pendingWordCount.toString() +
              ' pending words excluded. Clean audio saved: ' +
              matched.audioPath! +
              '. ' +
              (matched.originalRetained
                  ? 'Full original kept at ' + (matched.originalSourcePath ?? 'the recordings folder') + '.'
                  : 'Full original removed only after both matched outputs were verified.'),
        );
      } catch (error) {
        if (mounted) {
          _sessionController.setStatusMessage(
            'Live matched export could not be verified. Source files were retained where possible. ' +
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
  }

  Future<void> _toggleRecord() async {
    if (_isFinalizingRecording) {
      _sessionController.setStatusMessage(
        'Please wait for the current recording to finish processing before starting another.',
      );
      return;
    }
    if (_sessionController.isRecording) {
      await _stopAndFinalizeRecording(backgrounded: false);
      await _restoreSilentPreview();
      return;
    }

    final settings = _sessionController.settings;
    final strictMode =
        settings.matchedRecordingMode == MatchedRecordingMode.strictMatchedClips;
    if (strictMode) {
      await _sessionController.loadScriptFromText(_pasteController.text);
      if (!mounted) return;
      if (_sessionController.tokens.isEmpty) {
        _sessionController.setStatusMessage(
          'Load a non-empty script before starting Strict Matched Clips recording.',
        );
        return;
      }
    }
    if (strictMode && _sessionController.isListening) {
      _sessionController.setListeningState(
        false,
        status: 'Strict mode uses its own single live microphone source.',
      );
      await _speechService.stopListening();
    }
    if (!await _requestMicrophonePermission() || !mounted) return;

    String? liveAudioPath;
    try {
      // Normal Video uses CameraX's built-in mic path. Strict mode disables
      // CameraX audio and gives AudioRecord exclusive microphone ownership.
      await _cameraService.initCamera(
        useFrontCamera: settings.isFrontCamera,
        enableAudio: !strictMode,
      );
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (!mounted) {
        await _cameraService.dispose();
        return;
      }

      if (!strictMode) {
        await _cameraService.startVideoRecording();
        if (_cameraService.isRecordingVideo) {
          _sessionController.setRecordingState(true, status: 'Recording video + audio…');
        }
        return;
      }

      final cameraStartBefore =
          await _liveMatchedRecordingService.getMonotonicTimeNanos();
      await _cameraService.startVideoRecording(requireAudio: false);
      final cameraStartAfter =
          await _liveMatchedRecordingService.getMonotonicTimeNanos();
      if (!_cameraService.isRecordingVideo) {
        throw StateError('The camera did not start video-only capture.');
      }

      final audioPath = await _cameraService.createProcessingFilePath(
        prefix: 'live_audio',
        extension: 'm4a',
      );
      liveAudioPath = audioPath;
      final videoStartEstimate =
          cameraStartBefore + ((cameraStartAfter - cameraStartBefore) ~/ 2);
      await _liveMatchedRecordingService.start(
        scriptTokens: _sessionController.tokens,
        localeId: settings.localeId,
        audioPath: audioPath,
        estimatedVideoStartElapsedRealtimeNanos: videoStartEstimate,
        onUpdate: (alignmentUpdate) {
          if (!mounted) return;
          if (alignmentUpdate.acceptedLine != null) {
            _sessionController.setStatusMessage(
              'Live matching: ${alignmentUpdate.acceptedLineCount} complete script lines accepted.',
            );
          } else if (alignmentUpdate.rejectedAttempt) {
            _sessionController.setStatusMessage(
              'A spoken line did not match exactly and was excluded. Retry from the line start.',
            );
          }
        },
        onError: (message) {
          if (mounted) {
            _sessionController.setStatusMessage(
              'Live matching stopped safely: $message. The full recording will be preserved.',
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
      _sessionController.setRecordingState(
        true,
        status: 'Strict Live Matched Clips: high-quality video and one local microphone source. Exact script lines are matched during recording; synchronized clip export runs after stop.',
      );
    } catch (error) {
      LiveMatchedAudioCaptureResult? stoppedAudio;
      if (_liveMatchedRecordingService.isActive) {
        try {
          stoppedAudio = await _liveMatchedRecordingService.stop();
        } catch (_) {
          // Keep the temporary audio source for recovery rather than deleting it.
        }
      }

      if (_cameraService.isRecordingVideo) {
        try {
          final preserved = await _cameraService.stopVideoRecording(
            filterPreset: CameraFilterPreset.none,
          );
          if (preserved == null) {
            _sessionController.setRecordingState(
              false,
              status: 'Strict live capture stopped, but the camera did not return a finalized video file. ' +
                  error.toString(),
            );
          } else if (stoppedAudio != null && liveAudioPath != null) {
            try {
              // If recognition failed after capture began, still mux and retain
              // the complete original A/V file; processLive fails closed.
              final recovered = await _matchedRecordingProcessor.processLive(
                inputVideoPath: preserved,
                audioPath: stoppedAudio.audioPath,
                audioOffsetUs: _liveMatchedRecordingService.audioOffsetUs,
                liveSession: _liveMatchedRecordingService,
                preRollMs: settings.preRollSeconds * 1000,
                postRollMs: settings.postRollSeconds * 1000,
                retainOriginalRecording: true,
                filterPreset: CameraFilterPreset.none,
              );
              final recoveryPath = recovered.originalSourcePath ?? preserved;
              _sessionController.setRecordingState(
                false,
                mediaPath: recoveryPath,
                status: 'Strict live start failed: ' +
                    error.toString() +
                    '. The available full original was preserved at ' +
                    recoveryPath +
                    '. Normal Video mode remains available.',
              );
            } catch (recoveryError) {
              _sessionController.setRecordingState(
                false,
                mediaPath: preserved,
                status: 'Strict live start failed: ' +
                    error.toString() +
                    '. Camera source preserved at ' +
                    preserved +
                    '; separate audio recovery failed: ' +
                    recoveryError.toString(),
              );
            }
          } else {
            _sessionController.setRecordingState(
              false,
              mediaPath: preserved,
              status: 'Strict live capture could not start: ' +
                  error.toString() +
                  '. Available camera source preserved at ' +
                  preserved +
                  '. Normal Video mode remains available.',
            );
          }
        } catch (stopError) {
          _sessionController.setRecordingState(
            false,
            status: 'Strict live capture failed: ' +
                error.toString() +
                '. Camera cleanup also failed: ' +
                stopError.toString(),
          );
        }
      } else {
        _sessionController.setStatusMessage('Could not start recording: ' + error.toString());
      }
      await _restoreSilentPreview();
    }
  }

  Future<void> _saveCurrentScript() async {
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
      await _cameraService.setZoomLevel(value);
      if (!mounted) return;
      setState(() => _zoomLevel = _cameraService.zoomLevel);
    } catch (error) {
      if (!mounted) return;
      setState(() => _zoomLevel = _cameraService.zoomLevel);
      _sessionController.setStatusMessage('Zoom could not be changed: $error');
    }
  }

  Future<void> _applyExposureOffset(double value) async {
    try {
      await _cameraService.setExposureOffset(value);
      if (!mounted) return;
      setState(() => _exposureOffset = _cameraService.exposureOffset);
    } catch (error) {
      if (!mounted) return;
      setState(() => _exposureOffset = _cameraService.exposureOffset);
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
    if (_sessionController.settings.isFrontCamera) {
      _sessionController.setStatusMessage('Torch is available only when the selected camera supports a flash.');
      return;
    }
    final nextEnabled = !_torchEnabled;
    try {
      await _cameraService.setTorchEnabled(nextEnabled);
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
    if (_isFinalizingRecording) {
      _sessionController.setStatusMessage('Wait until recording processing is complete before switching cameras.');
      return;
    }
    if (_cameraService.isRecordingVideo) {
      _sessionController.setStatusMessage('Stop recording before switching cameras');
      return;
    }
    final updated = _sessionController.settings.copyWith(
      isFrontCamera: !_sessionController.settings.isFrontCamera,
    );
    await _sessionController.updateSettings(updated);
    if (!mounted) return;
    if (updated.isFrontCamera && _torchEnabled) {
      try { await _cameraService.setTorchEnabled(false); } catch (_) {}
      _torchEnabled = false;
    }
    try {
      await _cameraService.initCamera(useFrontCamera: updated.isFrontCamera);
      _torchEnabled = false;
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (mounted) setState(() {});
    } catch (error) {
      _sessionController.setStatusMessage('Could not switch camera: $error');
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

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => SettingsFilterSheet(
          settings: _sessionController.settings,
          onChanged: (updated) async {
            final lensChanged =
                updated.isFrontCamera != _sessionController.settings.isFrontCamera;
            if (lensChanged && _cameraService.isRecordingVideo) {
              _sessionController.setStatusMessage('Stop recording before switching cameras');
              return;
            }
            final previous = _sessionController.settings;
            final recordingConfigurationChanged =
                previous.matchedRecordingMode != updated.matchedRecordingMode ||
                previous.preRollSeconds != updated.preRollSeconds ||
                previous.postRollSeconds != updated.postRollSeconds ||
                previous.retainOriginalRecording != updated.retainOriginalRecording;
            if (_cameraService.isRecordingVideo && recordingConfigurationChanged) {
              _sessionController.setStatusMessage(
                'Stop recording before changing matched-recording options.',
              );
              return;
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
            await _sessionController.updateSettings(updated);
            if (!mounted) return;
            if (lensChanged) {
              try {
                await _cameraService.initCamera(useFrontCamera: updated.isFrontCamera);
                _torchEnabled = false;
                _zoomLevel = _cameraService.zoomLevel;
                _exposureOffset = _cameraService.exposureOffset;
                if (mounted) setState(() {});
              } catch (error) {
                _sessionController.setStatusMessage('Could not switch camera: $error');
              }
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
    unawaited(_liveMatchedRecordingService.dispose());
    _speechService.stopListening();
    unawaited(_cameraService.dispose(
      filterPreset: _sessionController.settings.filterPreset,
    ));
    _pasteController.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _sessionController,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.teal.shade700,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.record_voice_over_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Voice Reader'),
              ],
            ),
            backgroundColor: Colors.black54,
            foregroundColor: Colors.white,
            actions: [
              if (!_sessionController.settings.isFrontCamera)
                IconButton(
                  onPressed: _toggleTorch,
                  icon: Icon(_torchEnabled ? Icons.flash_on : Icons.flash_off),
                  tooltip: _torchEnabled ? 'Turn torch off' : 'Turn torch on',
                ),
              IconButton(
                onPressed: _toggleCameraLens,
                icon: const Icon(Icons.cameraswitch_outlined),
                tooltip: 'Switch front / back camera',
              ),
              IconButton(
                onPressed: _shareCurrentScript,
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share script',
              ),
              IconButton(
                onPressed: _openSettingsSheet,
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
              ),
            ],
          ),
          body: Stack(
            children: [
              CameraBackgroundView(
                controller: _cameraService.controller,
                filterPreset: _sessionController.settings.filterPreset,
                onTapFocus: _focusCameraAt,
                focusIndicator: _focusIndicator,
              ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pasteController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Paste text here...',
                              hintStyle: const TextStyle(color: Colors.white60),
                              filled: true,
                              fillColor: Colors.black54,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: _saveCurrentScript,
                          icon: const Icon(Icons.save_outlined),
                          tooltip: 'Save script',
                        ),
                        IconButton(
                          onPressed: () {
                            _pasteController.clear();
                            _sessionController.loadScriptFromText('');
                          },
                          icon: const Icon(Icons.clear_rounded),
                          color: Colors.white,
                          tooltip: 'Clear script',
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _sessionController.statusMessage,
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                  ),
                  if (_cameraService.maximumZoomLevel >
                      _cameraService.minimumZoomLevel)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.zoom_in,
                            color: Colors.white,
                            size: 18,
                          ),
                          Expanded(
                            child: Slider(
                              value: _zoomLevel.clamp(
                                _cameraService.minimumZoomLevel,
                                _cameraService.maximumZoomLevel,
                              ).toDouble(),
                              min: _cameraService.minimumZoomLevel,
                              max: _cameraService.maximumZoomLevel,
                              onChanged: (value) =>
                                  setState(() => _zoomLevel = value),
                              onChangeEnd: _applyZoomLevel,
                            ),
                          ),
                          SizedBox(
                            width: 42,
                            child: Text(
                              '${_zoomLevel.toStringAsFixed(1)}×',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_cameraService.exposureRange.isAdjustable)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.exposure,
                            color: Colors.white,
                            size: 18,
                          ),
                          Expanded(
                            child: Slider(
                              min: _cameraService.exposureRange.min,
                              max: _cameraService.exposureRange.max,
                              divisions: _cameraService.exposureRange.divisions,
                              value: _exposureOffset.clamp(
                                _cameraService.exposureRange.min,
                                _cameraService.exposureRange.max,
                              ).toDouble(),
                              onChanged: (value) =>
                                  setState(() => _exposureOffset = value),
                              onChangeEnd: _applyExposureOffset,
                            ),
                          ),
                          SizedBox(
                            width: 54,
                            child: Text(
                              '${_exposureOffset >= 0 ? '+' : ''}${_exposureOffset.toStringAsFixed(1)} EV',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ScrollingScriptView(
                      tokens: _sessionController.tokens,
                      currentIndex: _sessionController.currentIndex,
                      settings: _sessionController.settings,
                      onTapWord: _sessionController.jumpToIndex,
                    ),
                  ),
                  SessionControlBar(
                    isListening: _sessionController.isListening,
                    isRecording: _sessionController.isRecording,
                    onPickFile: _pickTxtFile,
                    onToggleListen: _toggleListen,
                    onToggleRecord: _toggleRecord,
                    onOpenSettings: _openSettingsSheet,
                    onOpenRecordings: _openRecordings,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
