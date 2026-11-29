import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../controllers/reader_session_controller.dart';
import '../../services/camera_recorder_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/camera_background_view.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/session_control_bar.dart';
import '../widgets/settings_filter_sheet.dart';

class TeleprompterCameraScreen extends StatefulWidget {
  const TeleprompterCameraScreen({super.key});

  @override
  State<TeleprompterCameraScreen> createState() => _TeleprompterCameraScreenState();
}

class _TeleprompterCameraScreenState extends State<TeleprompterCameraScreen> {
  final ReaderSessionController _sessionController = ReaderSessionController();
  final SpeechControllerService _speechService = SpeechControllerService();
  final CameraRecorderService _cameraService = CameraRecorderService();
  final TextEditingController _pasteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initPermissionsAndCamera();
  }

  Future<void> _initPermissionsAndCamera() async {
    final statuses = await [
      Permission.camera,
      Permission.microphone,
      Permission.speech,
    ].request();

    if (statuses[Permission.camera]?.isGranted == true) {
      await _cameraService.initCamera(
        useFrontCamera: _sessionController.settings.isFrontCamera,
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> _pickTxtFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt'],
    );
    final path = res?.files.single.path;
    if (path != null) {
      await _sessionController.loadScriptFromPath(path);
    }
  }

  Future<void> _toggleListen() async {
    if (_sessionController.isListening) {
      await _speechService.stopListening();
      _sessionController.setListeningState(false, status: 'Voice paused');
    } else {
      _sessionController.setListeningState(true, status: 'Listening...');
      await _speechService.startListening(
        localeId: _sessionController.settings.localeId,
        onResult: (text, isFinal) {
          _sessionController.onSpeechTranscript(text);
          if (isFinal && _sessionController.isListening) {
            _speechService.startListening(
              localeId: _sessionController.settings.localeId,
              onResult: (t, _) => _sessionController.onSpeechTranscript(t),
            );
          }
        },
      );
    }
  }

  Future<void> _toggleRecord() async {
    if (_sessionController.isRecording) {
      final savedPath = await _cameraService.stopVideoRecording();
      _sessionController.setRecordingState(
        false,
        mediaPath: savedPath,
        status: savedPath != null ? 'Saved: $savedPath' : 'Recording stopped',
      );
    } else {
      await _cameraService.startVideoRecording();
      _sessionController.setRecordingState(true, status: 'Recording video + audio...');
    }
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => AnimatedBuilder(
        animation: _sessionController,
        builder: (context, _) => SettingsFilterSheet(
          settings: _sessionController.settings,
          onChanged: (updated) async {
            final lensChanged = updated.isFrontCamera != _sessionController.settings.isFrontCamera;
            _sessionController.updateSettings(updated);
            if (lensChanged) {
              await _cameraService.initCamera(useFrontCamera: updated.isFrontCamera);
              if (mounted) setState(() {});
            }
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _speechService.stopListening();
    _cameraService.dispose();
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
                        ElevatedButton(
                          onPressed: () {
                            _sessionController.loadScriptFromText(_pasteController.text);
                          },
                          child: const Text('Load'),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _sessionController.statusMessage,
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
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
