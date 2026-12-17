import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_controller_service.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/reading_highlight_style_selector.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';

class VoiceReadingScreen extends StatefulWidget {
  const VoiceReadingScreen({
    super.key,
    this.session,
    this.speech,
  });

  /// Optional session injection for tests; production Audio Only uses the
  /// same controller as Simple Reading and Camera Reading.
  final ReaderSessionController? session;
  final SpeechControllerService? speech;

  @override
  State<VoiceReadingScreen> createState() => _VoiceReadingScreenState();
}

class _VoiceReadingScreenState extends State<VoiceReadingScreen>
    with WidgetsBindingObserver {
  late final ReaderSessionController _session;
  late final SpeechControllerService _speech;
  final TextEditingController _editor = TextEditingController();
  bool _restarting = false;
  bool _isForeground = true;
  int _speechAttemptGeneration = 0;
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  Timer? _scriptEditDebounce;

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ReaderSessionController.shared;
    _speech = widget.speech ?? SpeechControllerService();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isForeground = true;
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _isForeground = false;
      // Invalidate pending locale/start work even when the recognizer has not
      // reported itself as listening yet.
      _speechAttemptGeneration++;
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
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ScriptLoaderService.supportedTextExtensions,
    );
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
    final attempt = ++_speechAttemptGeneration;
    final localeId = await _session.ensureSpeechLocaleResolved();
    // Pause, background or a newer start invalidates this request. A stale
    // completion must never change the current session's UI state.
    if (attempt != _speechAttemptGeneration ||
        !mounted ||
        !_isForeground ||
        !_session.isListening) {
      return;
    }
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
        if (attempt != _speechAttemptGeneration ||
            !mounted ||
            !_session.isListening) {
          return;
        }
        _speechRecovery.recordResult(text, isFinal: isFinal);
        _session.onSpeechTranscript(text, isFinal: isFinal);
      },
      onStatus: (status) {
        if (attempt != _speechAttemptGeneration || !mounted) return;
        final decision = _speechRecovery.handleStatus(status);
        if (decision == SpeechRecoveryAction.restart) {
          if (_session.isListening && _isForeground) unawaited(_restart());
          return;
        }
        if (decision == SpeechRecoveryAction.pause) {
          if (_session.isListening) {
            _speechAttemptGeneration++;
            _session.setListeningState(false, status: _speechRecovery.pauseMessage);
            unawaited(_speech.stopListening());
          }
          return;
        }

        if (status.startsWith('Speech warning:')) {
          _session.setStatusMessage(status);
        }
        if (status.startsWith('Speech error:') ||
            status.startsWith('Speech recognition unavailable:') ||
            status.startsWith('Speech recognition could not start') ||
            status.startsWith('On-device recognition unavailable')) {
          if (_session.isListening) {
            _speechAttemptGeneration++;
            _session.setListeningState(false, status: status);
          }
        }
      },
    );

    if (attempt != _speechAttemptGeneration || !mounted) return;
    if (!started && _session.isListening) {
      final previous = _session.statusMessage;
      _speechAttemptGeneration++;
      _session.setListeningState(
        false,
        status: previous.startsWith('Starting')
            ? 'Voice recognition unavailable. Check microphone permission, installed speech services and selected language support.'
            : previous,
      );
    }
  }

  Future<void> _restart() async {
    if (_restarting || !mounted || !_isForeground || !_session.isListening) return;
    _restarting = true;
    try {
      await Future<void>.delayed(_speechRecovery.retryDelay);
      if (mounted && _session.isListening) {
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
    if (!mounted) return;
    if (_session.isListening) {
      _speechAttemptGeneration++;
      _session.setListeningState(false, status: 'Voice matching paused');
      await _speech.stopListening();
      return;
    }
    if (_session.tokens.isEmpty) {
      _session.setStatusMessage('Paste or open a script before starting Voice Matching.');
      return;
    }
    final permission = await Permission.microphone.request();
    if (!mounted) return;
    if (!_isForeground) {
      _session.setStatusMessage(
        'Voice Matching did not start because the app moved to the background.',
      );
      return;
    }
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
      if (!mounted) return;
    }
    _speechRecovery.reset();
    _session.setListeningState(true, status: 'Starting voice matching…');
    await _listen();
  }

  Future<void> _onSettingsChanged(ReaderSettings updated) async {
    final previous = _session.settings;
    final restartSpeech = _session.isListening &&
        (previous.localeId != updated.localeId ||
            previous.allowNetworkRecognition != updated.allowNetworkRecognition);
    if (restartSpeech) {
      _speechAttemptGeneration++;
      _session.setListeningState(
        false,
        status: 'Updating voice recognition settings…',
      );
      await _speech.stopListening();
      if (!mounted) return;
    }
    await _session.updateSettings(updated);
    if (restartSpeech && mounted && _isForeground) {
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
    _speechAttemptGeneration++;
    _isForeground = false;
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Align(
                    alignment: Alignment.center,
                    child: ReadingHighlightStyleSelector(
                      selectedStyle: _session.settings.highlightStyle,
                      onChanged: (style) => unawaited(
                        _session.updateSettings(
                          _session.settings.copyWith(highlightStyle: style),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ScrollingScriptView(
                    tokens: _session.tokens,
                    currentIndex: _session.currentIndex,
                    settings: _session.settings,
                    highlightStyle:
                        _session.settings.highlightStyle.scrollingStyle,
                    onTapWord: _session.jumpToIndex,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
