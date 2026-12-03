import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../controllers/reader_session_controller.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/app_icon.dart';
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
  final TextEditingController _pasteController = TextEditingController();
  bool _cameraInitializing = false;
  bool _speechRestarting = false;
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
    setState(() {});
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
      if (mounted) setState(() {});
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
      try {
        final savedPath = await _cameraService.stopVideoRecording();
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath == null
              ? 'Recording stopped when app went to background'
              : 'Recording saved: $savedPath',
        );
      } catch (error) {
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
      if (mounted) {
        _pasteController.value = TextEditingValue(
          text: _sessionController.lastScriptText,
          selection: TextSelection.collapsed(offset: _sessionController.lastScriptText.length),
        );
      }
    } else if (mounted) {
      _sessionController.setStatusMessage('Could not access the selected file');
    }
  }

  Future<bool> _startSpeechListening() async {
    return _speechService.startListening(
      localeId: _sessionController.settings.localeId,
      onResult: (text, _) => _sessionController.onSpeechTranscript(text),
      onStatus: (status) {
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
        _sessionController.setRecordingState(
          false,
          mediaPath: savedPath,
          status: savedPath != null ? 'Saved: $savedPath' : 'Recording stopped',
        );
      } catch (error) {
        _sessionController.setRecordingState(false, status: 'Could not stop recording: $error');
      }
      return;
    }

    if (!await _requestMicrophonePermission()) return;
    try {
      await _cameraService.startVideoRecording();
      if (_cameraService.isRecordingVideo) {
        _sessionController.setRecordingState(true, status: 'Recording video + audio...');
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
      isScrollControlled: true,
      builder: (context) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => SettingsFilterSheet(
          settings: _sessionController.settings,
          onChanged: (updated) async {
            final previous = _sessionController.settings;
            final lensChanged = updated.isFrontCamera != previous.isFrontCamera;
            if (lensChanged && _cameraService.isRecordingVideo) {
              _sessionController.setStatusMessage('Stop recording before switching cameras');
              return;
            }

            if (lensChanged) {
              try {
                await _cameraService.initCamera(useFrontCamera: updated.isFrontCamera);
              } catch (error) {
                try {
                  await _cameraService.initCamera(useFrontCamera: previous.isFrontCamera);
                } catch (_) {
                  // Keep the original switch error visible; camera retry can be done by resuming the app.
                }
                _sessionController.setStatusMessage('Could not switch camera: $error');
                if (mounted) setState(() {});
                return;
              }
            }

            await _sessionController.updateSettings(updated);
            if (lensChanged && mounted) setState(() {});
          },
        ),
      ),
    );
  }

  IconData _statusIcon(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('error') || lower.contains('could not') ||
        lower.contains('unavailable') || lower.contains('required') || lower.contains('stop recording before')) {
      return AppIcons.error;
    }
    if (lower.contains('not ready')) return AppIcons.error;
    if (lower.contains('paused') || lower.contains('stopped')) return AppIcons.pause;
    if (lower.contains('saved') || lower.contains('loaded') || lower == 'ready') {
      return AppIcons.success;
    }
    if (lower.contains('recording')) return AppIcons.record;
    if (lower.contains('voice') || lower.contains('speech')) return AppIcons.microphone;
    if (lower.contains('camera')) return AppIcons.camera;
    return AppIcons.info;
  }

  Color _statusColor(ColorScheme scheme, String message) {
    final lower = message.toLowerCase();
    if (lower.contains('error') || lower.contains('could not') ||
        lower.contains('unavailable') || lower.contains('required') || lower.contains('stop recording before')) {
      return scheme.error;
    }
    if (lower.contains('not ready')) return scheme.error;
    if (lower.contains('saved') || lower.contains('loaded') || lower == 'ready') {
      return scheme.primary;
    }
    if (lower.contains('recording')) return scheme.error;
    return scheme.onSurface;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _speechService.stopListening();
    _cameraService.dispose();
    _pasteController.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _sessionController,
      builder: (context, _) {
        final status = _sessionController.statusMessage;
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Row(
              children: [
                AppIcon(AppIcons.microphone, size: 22, color: scheme.primary),
                const SizedBox(width: 10),
                const Flexible(child: Text('Voice Reader & Camera')),
              ],
            ),
            backgroundColor: scheme.surface,
            foregroundColor: scheme.onSurface,
          ),
          body: Stack(
            children: [
              CameraBackgroundView(
                controller: _cameraService.controller,
                filterPreset: _sessionController.settings.filterPreset,
                isLoading: _cameraInitializing,
              ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            label: 'Script text input',
                            textField: true,
                            child: TextField(
                              controller: _pasteController,
                              style: TextStyle(color: scheme.onSurface),
                              decoration: InputDecoration(
                                hintText: 'Paste text here...',
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: AppIcon(AppIcons.edit, color: scheme.onSurfaceVariant),
                                ),
                                hintStyle: TextStyle(color: scheme.onSurfaceVariant),
                                filled: true,
                                fillColor: scheme.surface.withValues(alpha: 0.94),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Load text from the script field',
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              await _sessionController.loadScriptFromText(_pasteController.text);
                            },
                            icon: const AppIcon(AppIcons.fileText),
                            label: const Text('Load'),
                            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (status.isNotEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Row(
                          children: [
                            AppIcon(_statusIcon(status), size: 22, color: _statusColor(scheme, status)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                status,
                                style: TextStyle(color: _statusColor(scheme, status), fontSize: 12),
                              ),
                            ),
                          ],
                        ),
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
