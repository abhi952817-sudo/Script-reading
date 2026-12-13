import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/app_ads_service.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';

class VoiceReadingScreen extends StatefulWidget {
  const VoiceReadingScreen({
    super.key,
    this.session,
    this.pickTxtFile,
  });

  /// Optional session injection for tests; production Audio Only uses the
  /// same controller as Simple Reading and Camera Reading.
  final ReaderSessionController? session;
  final Future<FilePickerResult?> Function()? pickTxtFile;

  @override
  State<VoiceReadingScreen> createState() => _VoiceReadingScreenState();
}

class _VoiceReadingScreenState extends State<VoiceReadingScreen>
    with WidgetsBindingObserver {
  late final ReaderSessionController _session;
  final SpeechControllerService _speech = SpeechControllerService();
  final TextEditingController _editor = TextEditingController();
  bool _restarting = false;
  bool _completionHandled = false;
  bool _appIsActive = true;
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  Timer? _scriptEditDebounce;

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ReaderSessionController.shared;
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_session.isListening) {
        _session.setListeningState(
          false,
          status: 'Voice matching paused while app is in background',
        );
        unawaited(_speech.stopListening());
      }
    }
  }

  Future<void> _restore() async {
    await _session.initialize();
    if (!mounted) return;
    if (_editor.text.trim().isEmpty) {
      _editor.text = _session.lastScriptText;
    }
    setState(() {});
  }

  Future<void> _pick() async {
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Matching before loading a different script.',
      );
      return;
    }
    final FilePickerResult? result;
    try {
      result = await (widget.pickTxtFile?.call() ??
          FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ScriptLoaderService.supportedTextExtensions,
          ));
    } catch (_) {
      if (mounted) {
        _session.setStatusMessage('Could not open the selected text file.');
      }
      return;
    }
    if (!mounted || result == null || result.files.isEmpty) return;
    final path = result.files.first.path;
    if (path == null) {
      _session.setStatusMessage('Could not access the selected text file');
      return;
    }
    await _commitPendingScript();
    if (!mounted) return;
    await _session.loadScriptFromPath(path);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
  }

  Future<void> _formatScriptForSpeaking() async {
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Matching before changing the script text.',
      );
      return;
    }
    await _commitPendingScript();
    if (!mounted) return;
    final localeId = await _session.ensureSpeechLocaleResolved();
    // Formatting is an explicit text action; it does not require listening
    // to be active. Only cancel when this screen has actually been disposed.
    if (!mounted) return;
    if (localeId == null) {
      _session.setStatusMessage(
        'The script language could not be identified confidently. Text formatting for speech was not started.',
      );
      return;
    }
    final formatted = await ScriptFormatDialog.show(
      context,
      sourceText: _editor.text,
      localeId: localeId,
    );
    if (formatted == null || !mounted) return;
    _editor.text = formatted;
    await _session.loadScriptFromText(formatted);
    if (mounted) _session.setStatusMessage('Script formatted for speaking');
  }

  Future<void> _listen() async {
    final localeId = await _session.ensureSpeechLocaleResolved();
    // The user may pause while on-device language identification is pending.
    // A stale start request must never reopen the microphone after that pause.
    if (!mounted || !_appIsActive || !_session.isListening) return;
    if (localeId == null) {
      _session.setListeningState(
        false,
        status: 'Voice Matching paused: the script language was not identified confidently.',
      );
      return;
    }

    _speechRecovery.beginWindow();
    final started = await _speech.startListening(
      localeId: localeId,
      allowNetworkRecognition: _session.settings.allowNetworkRecognition,
      onResult: (text, isFinal) {
        // Ignore late native callbacks after pause, backgrounding or route exit.
        if (!SpeechSessionRecoveryTracker.shouldAcceptCallback(
          mounted: mounted,
          appIsActive: _appIsActive,
          isListening: _session.isListening,
        )) {
          return;
        }
        _speechRecovery.recordResult(text, isFinal: isFinal);
        _session.onSpeechTranscript(text, isFinal: isFinal);
        if (isFinal &&
            !_completionHandled &&
            _session.tokens.isNotEmpty &&
            _session.confirmedIndex >= _session.tokens.length) {
          _completionHandled = true;
          _session.setListeningState(
            false,
            status: 'Script completed.',
          );
          unawaited(
            _speech.stopListening().then<void>((_) {
              // The user may leave Audio Only or background the app while the
              // native recognizer is stopping. Neither event is completion ad intent.
              if (mounted && _appIsActive) {
                unawaited(
                  AppAdsService.instance.showInterstitialAfterCompletedWork(),
                );
              }
            }).catchError((Object _) {
              // If the microphone cannot be stopped cleanly, skip the ad.
            }),
          );
        }
      },
      onStatus: (status) {
        if (!SpeechSessionRecoveryTracker.shouldAcceptCallback(
          mounted: mounted,
          appIsActive: _appIsActive,
          isListening: _session.isListening,
        )) {
          return;
        }
        final decision = _speechRecovery.handleStatus(status);
        if (decision == SpeechRecoveryAction.restart) {
          if (mounted && _session.isListening) unawaited(_restart());
          return;
        }
        if (decision == SpeechRecoveryAction.pause) {
          if (mounted && _appIsActive && _session.isListening) {
            _session.setListeningState(false, status: _speechRecovery.pauseMessage);
            unawaited(_speech.stopListening());
          }
          return;
        }

        if (mounted && status.startsWith('Speech warning:')) {
          _session.setStatusMessage(status);
        }
        if (mounted &&
            (status.startsWith('Speech error:') ||
                status.startsWith('Speech recognition unavailable:') ||
                status.startsWith('Speech recognition could not start') ||
                status.startsWith('On-device recognition unavailable'))) {
          _session.setListeningState(false, status: status);
        }
      },
    );
    if (!mounted || !_appIsActive || !_session.isListening) {
      if (started) await _speech.stopListening();
      return;
    }
    if (!started) {
      final previous = _session.statusMessage;
      _session.setListeningState(
        false,
        status: previous.startsWith('Starting')
            ? 'Voice recognition unavailable. Check microphone permission, installed speech services and selected language support.'
            : previous,
      );
    }
  }

  Future<void> _restart() async {
    if (_restarting || !mounted || !_appIsActive || !_session.isListening) return;
    _restarting = true;
    try {
      await Future<void>.delayed(_speechRecovery.retryDelay);
      if (mounted && _appIsActive && _session.isListening) {
        // End the previous native recognition window before reopening it,
        // including a normal 'done' or recoverable no-match timeout.
        await _speech.stopListening();
        await _listen();
      }
    } finally {
      _restarting = false;
    }
  }

  Future<void> _commitPendingScript() async {
    _scriptEditDebounce?.cancel();
    if (_editor.text != _session.lastScriptText) {
      await _session.loadScriptFromText(_editor.text);
    }
  }

  Future<void> _openMicrophoneSettings() async {
    final opened = await openAppSettings();
    if (!mounted) return;
    _session.setStatusMessage(
      opened
          ? 'Allow microphone access in Android Settings, then return here.'
          : 'Could not open Android Settings. Enable microphone access for Voice Reader manually.',
    );
  }

  Future<void> _toggle() async {
    await _commitPendingScript();
    if (!mounted || !_appIsActive) return;
    if (_session.isListening) {
      _session.setListeningState(false, status: 'Voice matching paused');
      await _speech.stopListening();
      return;
    }
    if (_session.tokens.isEmpty) {
      _session.setStatusMessage('Paste or open a script before starting Voice Matching.');
      return;
    }
    final permission = await Permission.microphone.request();
    if (!mounted || !_appIsActive) return;
    if (!permission.isGranted) {
      final permanentlyBlocked =
          permission.isPermanentlyDenied || permission.isRestricted;
      _session.setStatusMessage(
        permanentlyBlocked
            ? 'Microphone access is blocked. Open Android Settings to allow it.'
            : 'Microphone permission is needed for Voice Matching. Allow access to continue.',
      );
      if (permanentlyBlocked) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Enable microphone access in Android Settings.'),
            action: SnackBarAction(
              label: 'Open Settings',
              onPressed: () => unawaited(_openMicrophoneSettings()),
            ),
          ),
        );
      }
      return;
    }
    if (_session.settings.progressionMode != ReaderProgressionMode.voiceMatching) {
      await _session.updateSettings(
        _session.settings.copyWith(
          progressionMode: ReaderProgressionMode.voiceMatching,
        ),
      );
      if (!mounted || !_appIsActive) return;
    }
    _speechRecovery.reset();
    _completionHandled = false;
    _session.setListeningState(true, status: 'Starting voice matching…');
    await _listen();
  }

  Future<void> _onSettingsChanged(ReaderSettings updated) async {
    final previous = _session.settings;
    final restartSpeech = _session.isListening &&
        (previous.localeId != updated.localeId ||
            previous.allowNetworkRecognition != updated.allowNetworkRecognition);
    if (restartSpeech) {
      _session.setListeningState(
        false,
        status: 'Updating voice recognition settings…',
      );
      await _speech.stopListening();
      if (!mounted || !_appIsActive) return;
    }
    await _session.updateSettings(updated);
    if (restartSpeech && mounted && _appIsActive) {
      _speechRecovery.reset();
      _session.setListeningState(true, status: 'Restarting voice recognition…');
      await _listen();
    }
  }

  void _settings() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => AnimatedBuilder(
          animation: _session,
          builder: (context, _) => SettingsFilterSheet(
            settings: _session.settings,
            onChanged: _onSettingsChanged,
            showCameraSettings: false,
          ),
        ),
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scriptEditDebounce?.cancel();
    final pendingScript = _editor.text;
    if (pendingScript != _session.lastScriptText) {
      // The controller is shared by the other reading modes. Commit after this
      // route's descendants have detached so their AnimatedBuilder listeners
      // are not notified while this screen is being disposed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_session.loadScriptFromText(pendingScript));
      });
    }
    if (_session.isListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_session.isListening) {
          _session.setListeningState(
            false,
            status: 'Voice Matching stopped when Audio Only closed',
          );
        }
      });
    }
    unawaited(_speech.stopListening());
    // ReaderSessionController is shared by all three reading modes. A route
    // leaving must release only its own speech session and editor controller.
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _session,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: const Text('Audio Only'),
            actions: [
              IconButton(
                onPressed: _settings,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _editor,
                        readOnly: _session.isListening,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'Paste your script here',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          _scriptEditDebounce?.cancel();
                          _scriptEditDebounce = Timer(
                            const Duration(milliseconds: 450),
                            () {
                              if (mounted) {
                                _session.loadScriptFromText(value);
                              }
                            },
                          );
                        },
                        onEditingComplete: () {
                          _scriptEditDebounce?.cancel();
                          _session.loadScriptFromText(_editor.text);
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _session.isListening ? null : _pick,
                            icon: const Icon(Icons.file_open),
                            label: const Text('Open text'),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: _toggle,
                            icon: Icon(
                              _session.isListening ? Icons.pause : Icons.mic,
                            ),
                            label: Text(
                              _session.isListening
                                  ? 'Pause voice'
                                  : 'Start voice match',
                            ),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _session.isListening ||
                                  _editor.text.trim().isEmpty
                              ? null
                              : _formatScriptForSpeaking,
                          icon: const Icon(Icons.auto_fix_high),
                          label: const Text('Format for speaking'),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    _session.statusMessage,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_session.liveTranscript.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Heard: ' + _session.liveTranscript,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                        Text(
                          (_session.isLiveMatchPreview ||
                                  _session.confirmedIndex > 0)
                              ? (_session.isLiveMatchPreview
                                  ? 'Live match: '
                                  : 'Matched: ') +
                                  _session.tokens[_session.currentIndex].rawText
                              : 'No script word matched yet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.lightBlueAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ScrollingScriptView(
                    tokens: _session.tokens,
                    currentIndex: _session.currentIndex,
                    settings: _session.settings,
                    onTapWord: _session.jumpToIndex,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
