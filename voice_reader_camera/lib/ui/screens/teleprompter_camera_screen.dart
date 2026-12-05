import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../controllers/reader_session_controller.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/camera_background_view.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/session_control_bar.dart';
import '../widgets/script_loader_toggle.dart';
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
  bool _cameraInitializing = false;
  bool _speechRestarting = false;
  Timer? _recordingTicker;
  int _recordingElapsedSeconds = 0;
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
    _queueCameraLifecycle(_initCamera);
  }

  Future<void> _initCamera() async {
    if (_cameraInitializing || !mounted) return;
    _cameraInitializing = true;
    try {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        _sessionController.setStatusMessage('Camera permission is required for preview and recording');
        return;
      }

      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
      );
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

  void _startRecordingTicker() {
    _recordingTicker?.cancel();
    _recordingElapsedSeconds = 0;
    _recordingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_sessionController.isRecording) {
        _stopRecordingTicker();
        return;
      }
      setState(() => _recordingElapsedSeconds++);
    });
  }

  void _stopRecordingTicker() {
    _recordingTicker?.cancel();
    _recordingTicker = null;
  }

  String get _recordingTimeLabel {
    final hours = _recordingElapsedSeconds ~/ 3600;
    final minutes = (_recordingElapsedSeconds % 3600) ~/ 60;
    final seconds = _recordingElapsedSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:$mm:$ss'
        : '$mm:$ss';
  }

  Future<void> _handleAppBackgrounded() async {
    if (_sessionController.isListening) {
      _sessionController.setListeningState(false, status: 'Voice sync paused while app is in background');
      await _speechService.stopListening();
    }

    if (_cameraService.isRecordingVideo) {
      try {
        final savedPath = await _cameraService.stopVideoRecording();
        _stopRecordingTicker();
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath == null
              ? 'Recording stopped when app went to background'
              : 'Recording saved: $savedPath',
        );
      } catch (error) {
        _stopRecordingTicker();
        _sessionController.setRecordingState(
          false,
          status: 'Recording stopped on background; save error: $error',
        );
      }
    }

    await _cameraService.dispose();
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
    if (result == null || result.files.isEmpty) return;

    final path = result.files.first.path;
    if (path != null) {
      await _sessionController.loadScriptFromPath(path);
    } else if (mounted) {
      _sessionController.setStatusMessage('Could not access the selected file');
    }
  }

  Future<bool> _startSpeechListening() async {
    return _speechService.startListening(
      localeId: _sessionController.settings.localeId,
      onResult: (text, _) => _sessionController.onSpeechTranscript(text),
      onStatus: (status) {
        // Android/iOS speech sessions may end after a pause. Restart only
        // after the plugin reports completion, not from every final result.
        if (status == 'done' && mounted && _sessionController.isListening) {
          unawaited(_restartSpeechListening());
        } else if (mounted &&
            (status.startsWith('Offline speech') || status.startsWith('Speech error:'))) {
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
        _sessionController.setListeningState(
          false,
          status: 'Offline voice recognition stopped. Check the Hindi offline language pack.',
        );
      }
    } finally {
      _speechRestarting = false;
    }
  }

  Future<void> _toggleListen() async {
    if (_sessionController.isListening) {
      _sessionController.setListeningState(false, status: 'Voice paused');
      await _speechService.stopListening();
      return;
    }

    if (!await _requestMicrophonePermission()) return;
    _sessionController.setListeningState(true, status: 'Starting offline voice recognition...');
    final started = await _startSpeechListening();
    if (!started && mounted) {
      _sessionController.setListeningState(
        false,
        status: 'Offline voice recognition is not available. Check the offline Hindi language pack.',
      );
    }
  }

  Future<void> _toggleRecord() async {
    if (_sessionController.isRecording) {
      try {
        final savedPath = await _cameraService.stopVideoRecording();
        _stopRecordingTicker();
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath != null ? 'Saved: $savedPath' : 'Recording stopped',
        );
      } catch (error) {
        _stopRecordingTicker();
        _sessionController.setRecordingState(false, status: 'Could not stop recording: $error');
      }
      return;
    }

    if (!await _requestMicrophonePermission()) return;
    try {
      await _cameraService.startVideoRecording();
      if (_cameraService.isRecordingVideo) {
        _sessionController.setRecordingState(true, status: 'Recording video + audio...');
        _startRecordingTicker();
      } else {
        _sessionController.setStatusMessage('Camera is not ready. Wait for the preview, then try again.');
      }
    } catch (error) {
      _sessionController.setStatusMessage('Could not start recording: $error');
    }
  }

  Future<void> _openRecordings() async {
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
            await _sessionController.updateSettings(updated);
            if (lensChanged) {
              try {
                await _cameraService.initCamera(useFrontCamera: updated.isFrontCamera);
                if (mounted) setState(() {});
              } catch (error) {
                _sessionController.setStatusMessage('Could not switch camera: $error');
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
    _stopRecordingTicker();
    _speechService.stopListening();
    _cameraService.dispose();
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
            title: const Text('Voice Reader & Camera'),
            backgroundColor: Colors.black54,
            foregroundColor: Colors.white,
          ),
          body: Stack(
            children: [
              CameraBackgroundView(
                controller: _cameraService.controller,
                filterPreset: _sessionController.settings.filterPreset,
              ),
              Column(
                children: [
                  Text(
                    _sessionController.statusMessage,
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                  ),
                  if (_sessionController.isRecording)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            _recordingTimeLabel,
                            key: const ValueKey('recording-elapsed-timer'),
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'monospace',
                              shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ScriptLoaderToggle(
                    onPickFile: _pickTxtFile,
                    onLoadText: (text) {
                      unawaited(_sessionController.loadScriptFromText(text));
                    },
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
