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
        'Strict Matched Clips uses the recorded audio after stop. Live speech matching is disabled during this recording.',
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
      try {
        savedPath = await _cameraService.stopVideoRecording(
          // Strict-mode effects apply only to accepted clips, not the source.
          filterPreset: strictMode ? CameraFilterPreset.none : settings.filterPreset,
        );
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath == null
              ? 'Recording stopped'
              : (strictMode
                  ? 'Source saved. Finalizing strict matches and clean audio…'
                  : (_cameraService.lastFilterWarning ?? 'Saved: $savedPath')),
        );
      } catch (error) {
        _sessionController.setRecordingState(
          false,
          status: 'Could not stop recording safely: $error',
        );
        return;
      }

      if (!strictMode || savedPath == null) return;
      try {
        final matched = await _matchedRecordingProcessor.process(
          inputPath: savedPath,
          scriptText: _sessionController.lastScriptText,
          localeId: settings.localeId,
          preRollMs: settings.preRollSeconds * 1000,
          postRollMs: settings.postRollSeconds * 1000,
          retainOriginalRecording: settings.retainOriginalRecording,
          filterPreset: settings.filterPreset,
        );
        if (!mounted) return;
        if (matched == null) {
          _sessionController.setStatusMessage(
            'No safe complete-line clip was created. The original recording was kept: $savedPath',
          );
          return;
        }
        _sessionController.setRecordingState(
          false,
          mediaPath: matched.videoPath,
          status: 'Matched video saved (${matched.acceptedLineCount} accepted lines). '
              '${matched.rejectedAttemptCount} rejected attempts and '
              '${matched.pendingWordCount} pending words excluded. '
              'Clean audio saved: ${matched.audioPath}. '
              '${matched.originalRetained ? 'Original kept.' : 'Original removed after both output files were checked.'}',
        );
      } catch (error) {
        if (mounted) {
          _sessionController.setStatusMessage(
            'Matched export could not be verified; the original was preserved at $savedPath. $error',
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
      // Always match against the exact text visible in the editor, even when
      // the user starts recording without manually pressing the Save button.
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
        status: 'Preparing the single recorded audio source for strict matching…',
      );
      await _speechService.stopListening();
    }
    if (!await _requestMicrophonePermission() || !mounted) return;
    try {
      // The camera records one file-backed audio/video source. On stop, the
      // same source is decoded for on-device recognition and clipped for both
      // outputs. This avoids two simultaneous microphone consumers.
      await _cameraService.initCamera(
        useFrontCamera: settings.isFrontCamera,
        enableAudio: true,
      );
      _zoomLevel = _cameraService.zoomLevel;
      _exposureOffset = _cameraService.exposureOffset;
      if (!mounted) {
        await _cameraService.dispose();
        return;
      }
      await _cameraService.startVideoRecording();
      if (_cameraService.isRecordingVideo) {
        _sessionController.setRecordingState(
          true,
          status: strictMode
              ? 'Strict Matched Clips: recording source audio/video to local storage. Matching and trimming run after stop.'
              : 'Recording video + audio…',
        );
      } else {
        _sessionController.setStatusMessage(
          'Camera is not ready. Wait for the preview, then try again.',
        );
      }
    } catch (error) {
      _sessionController.setStatusMessage('Could not start recording: $error');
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
