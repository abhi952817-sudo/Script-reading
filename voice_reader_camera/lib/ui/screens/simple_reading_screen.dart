import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controllers/reader_session_controller.dart';
import '../../services/app_ads_service.dart';
import '../../services/simple_voice_recording_service.dart';
import '../../services/speech_controller_service.dart';
import '../../models/reader_settings.dart';
import '../../models/script_token.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/settings_filter_sheet.dart';

enum _SimpleReadingHighlightStyle { line, word }

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({
    super.key,
    this.session,
    this.voiceRecorder,
    this.speechService,
    this.showBannerAd = true,
    this.microphonePermissionRequest,
  });

  final ReaderSessionController? session;
  final SimpleVoiceRecordingService? voiceRecorder;
  final SpeechControllerService? speechService;
  final bool showBannerAd;
  final Future<bool> Function()? microphonePermissionRequest;

  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver {
  late final ReaderSessionController _session;
  late final SimpleVoiceRecordingService _voiceRecorder;
  late final SpeechControllerService _speechService;
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  final TextEditingController _editor = TextEditingController();
  bool _loaderExpanded = true;
  bool _voiceMatchStarting = false;
  bool _speechRestarting = false;
  _SimpleReadingHighlightStyle _highlightStyle =
      _SimpleReadingHighlightStyle.word;
  Timer? _timer;
  Stopwatch? _wordStopwatch;
  Duration? _activeWordDuration;
  Duration? _remainingWordDuration;
  bool _running = false;
  bool _resumeAfterBackground = false;
  bool _hasStartedCurrentScript = false;
  bool _voiceRecording = false;
  bool _voiceStarting = false;
  bool _voiceStopping = false;
  bool _appIsActive = true;
  Timer? _voiceTicker;
  Stopwatch? _voiceStopwatch;
  Duration _voiceElapsed = Duration.zero;
  Completer<void>? _voiceStartCompleter;
  Future<bool>? _voiceStopFuture;

  FontWeight _fontWeightFor(ReaderFontWeight weight) => switch (weight) {
    ReaderFontWeight.light => FontWeight.w300,
    ReaderFontWeight.normal => FontWeight.w400,
    ReaderFontWeight.medium => FontWeight.w500,
    ReaderFontWeight.bold => FontWeight.w700,
  };

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ReaderSessionController();
    _voiceRecorder = widget.voiceRecorder ?? SimpleVoiceRecordingService();
    _speechService = widget.speechService ?? SpeechControllerService();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  Future<PermissionStatus> _requestMicrophonePermission() async {
    final override = widget.microphonePermissionRequest;
    if (override != null) {
      return await override()
          ? PermissionStatus.granted
          : PermissionStatus.denied;
    }
    return Permission.microphone.request();
  }

  bool get _usesTimedFocus => true;

  void _selectHighlightStyle(_SimpleReadingHighlightStyle style) {
    if (_highlightStyle == style || !mounted) return;
    final resume = _running;
    if (resume) _pause();
    setState(() => _highlightStyle = style);
    if (resume) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_session.isListening) _start();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _resumeAfterBackground = _running;
      _pause();
      if (_session.isListening) {
        _session.setListeningState(
          false,
          status: 'Voice Match paused while app is in background',
        );
        unawaited(_speechService.stopListening());
      }
      if (_voiceRecording) {
        unawaited(_stopVoiceRecording(showSavedMessage: false));
      }
    } else if (state == AppLifecycleState.resumed && _resumeAfterBackground) {
      _resumeAfterBackground = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
  }

  Future<void> _restore() async {
    await _session.initialize();
    if (!mounted) return;
    final userDraftExists = _editor.text.trim().isNotEmpty;
    if (!userDraftExists) _editor.text = _session.lastScriptText;
    setState(() {});
    if (!userDraftExists &&
        _session.settings.autoScrollEnabled &&
        _session.tokens.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ScriptLoaderService.supportedTextExtensions,
    );
    if (!mounted || result == null || result.files.isEmpty) return;
    _pause();
    _remainingWordDuration = null;
    final path = result.files.first.path;
    if (path == null) {
      _session.setStatusMessage('Could not access the selected text file');
      return;
    }
    await _session.loadScriptFromPath(path);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    setState(() {
      _hasStartedCurrentScript = false;
      _loaderExpanded = false;
    });
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _formatScriptForSpeaking() async {
    final formatted = await ScriptFormatDialog.show(
      context,
      sourceText: _editor.text,
      localeId: _session.settings.localeId,
    );
    if (formatted == null || !mounted) return;
    _editor.text = formatted;
    await _load();
    if (mounted) _session.setStatusMessage('Script formatted for speaking');
  }

  Future<void> _load() async {
    _pause();
    _remainingWordDuration = null;
    await _session.loadScriptFromText(_editor.text);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    setState(() {
      _hasStartedCurrentScript = false;
      _loaderExpanded = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _start() {
    if (_session.tokens.isEmpty || _running || _session.isListening) return;
    setState(() {
      _running = true;
      _hasStartedCurrentScript = true;
    });
    _scheduleFocusWord();
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    final stopwatch = _wordStopwatch;
    final activeDuration = _activeWordDuration;
    if (_usesTimedFocus && stopwatch != null && activeDuration != null) {
      final remaining = activeDuration - stopwatch.elapsed;
      _remainingWordDuration =
          remaining.isNegative ? Duration.zero : remaining;
    }
    stopwatch?.stop();
    _wordStopwatch = null;
    _activeWordDuration = null;
    if (mounted && _running) setState(() => _running = false);
  }

  void _scheduleFocusWord() {
    if (!mounted || !_running || _session.tokens.isEmpty) return;
    _timer?.cancel();

    final duration = _remainingWordDuration ??
        SpeechTimingProfileService.durationForWord(
          tokens: _session.tokens,
          index: _session.currentIndex,
          profileId: _session.settings.timingProfileId,
          fallbackSpeed: _session.settings.autoScrollSpeed,
        );
    _remainingWordDuration = null;
    _activeWordDuration = duration;
    final stopwatch = Stopwatch()..start();
    _wordStopwatch = stopwatch;

    _timer = Timer(duration, () {
      if (!mounted || !_running) return;
      stopwatch.stop();
      _wordStopwatch = null;
      _activeWordDuration = null;
      _remainingWordDuration = null;

      if (_session.currentIndex >= _session.tokens.length - 1) {
        _finishReadingNaturally();
        return;
      }
      // Simple Reading is always speed-driven; the shared progression setting
      // may still be Voice Matching for the Camera/Voice Reading screens.
      _session.jumpToIndex(_session.currentIndex + 1);
      _scheduleFocusWord();
    });
  }

  void _jumpToWord(int index) {
    final resume = _running && _usesTimedFocus;
    _timer?.cancel();
    _wordStopwatch?.stop();
    _timer = null;
    _wordStopwatch = null;
    _activeWordDuration = null;
    _remainingWordDuration = null;
    _session.jumpToIndex(index);
    if (resume) _scheduleFocusWord();
  }

  void _finishReadingNaturally() {
    _timer?.cancel();
    _timer = null;
    _wordStopwatch?.stop();
    _wordStopwatch = null;
    _activeWordDuration = null;
    _remainingWordDuration = null;
    if (mounted) {
      setState(() {
        _running = false;
        // Keep _hasStartedCurrentScript true: no banner after reading begins.
      });
    }
    if (_voiceRecording) {
      unawaited(
        _stopVoiceRecording(showSavedMessage: false).then<void>((saved) async {
          if (saved) {
            await AppAdsService.instance.showInterstitialAfterNaturalCompletion();
          }
        }),
      );
    } else {
      unawaited(AppAdsService.instance.showInterstitialAfterNaturalCompletion());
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


  Future<bool> _startVoiceMatchListening() async {
    final localeId = await _session.ensureSpeechLocaleResolved();
    if (!mounted || !_session.isListening) return false;
    if (localeId == null) {
      _session.setListeningState(
        false,
        status: 'Voice Match paused: the script language was not identified confidently.',
      );
      return false;
    }

    _speechRecovery.beginWindow();
    final started = await _speechService.startListening(
      localeId: localeId,
      allowNetworkRecognition: _session.settings.allowNetworkRecognition,
      onResult: (text, isFinal) {
        if (!mounted || !_session.isListening) return;
        _speechRecovery.recordResult(text, isFinal: isFinal);
        _session.onSpeechTranscript(text, isFinal: isFinal);
      },
      onStatus: (status) {
        if (!mounted || !_session.isListening) return;
        final decision = _speechRecovery.handleStatus(status);
        if (decision == SpeechRecoveryAction.restart) {
          unawaited(_restartVoiceMatch());
          return;
        }
        if (decision == SpeechRecoveryAction.pause) {
          _session.setListeningState(
            false,
            status: _speechRecovery.pauseMessage,
          );
          unawaited(_speechService.stopListening());
          return;
        }
        if (status.startsWith('Speech warning:')) {
          _session.setStatusMessage(status);
        } else if (status.startsWith('Speech error:') ||
            status.startsWith('Speech recognition unavailable:') ||
            status.startsWith('Speech recognition could not start') ||
            status.startsWith('On-device recognition unavailable')) {
          _session.setListeningState(false, status: status);
        }
      },
    );

    if (!started && mounted && _session.isListening) {
      final previousStatus = _session.statusMessage;
      _session.setListeningState(
        false,
        status: previousStatus.startsWith('Starting')
            ? 'Voice Match is unavailable. Check the speech service and the installed language pack.'
            : previousStatus,
      );
    }
    return started;
  }

  Future<void> _toggleVoiceMatch() async {
    if (!mounted || !_appIsActive || _voiceMatchStarting) return;
    if (_session.isListening) {
      _session.setListeningState(false, status: 'Voice Match paused');
      await _speechService.stopListening();
      return;
    }
    if (_voiceRecording || _voiceStarting || _voiceStopping) {
      _session.setStatusMessage(
        'Stop the separate voice recording before starting Voice Match.',
      );
      return;
    }

    _pause();
    if (_editor.text != _session.lastScriptText) {
      await _session.loadScriptFromText(_editor.text);
    }
    if (!mounted) return;
    if (_session.tokens.isEmpty) {
      _session.setStatusMessage('Paste or load a script before starting Voice Match.');
      return;
    }

    setState(() => _voiceMatchStarting = true);
    try {
      final permission = await _requestMicrophonePermission();
      if (!mounted) return;
      if (!permission.isGranted) {
        final permanentlyBlocked =
            permission.isPermanentlyDenied || permission.isRestricted;
        _session.setStatusMessage(
          permanentlyBlocked
              ? 'Microphone access is blocked. Open Android Settings to allow it.'
              : 'Microphone permission is required for Voice Match.',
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

      if (_session.settings.progressionMode !=
          ReaderProgressionMode.voiceMatching) {
        await _session.updateSettings(
          _session.settings.copyWith(
            progressionMode: ReaderProgressionMode.voiceMatching,
          ),
        );
        if (!mounted) return;
      }
      _speechRecovery.reset();
      _session.setListeningState(
        true,
        status: _session.settings.allowNetworkRecognition
            ? 'Starting Voice Match (network recognition allowed)…'
            : 'Starting on-device Voice Match…',
      );
      await _startVoiceMatchListening();
    } finally {
      if (mounted) setState(() => _voiceMatchStarting = false);
    }
  }

  Future<void> _restartVoiceMatch() async {
    if (_speechRestarting || !mounted || !_session.isListening) return;
    _speechRestarting = true;
    try {
      await Future<void>.delayed(_speechRecovery.retryDelay);
      if (!mounted || !_session.isListening) return;
      await _speechService.stopListening();
      await _startVoiceMatchListening();
    } finally {
      _speechRestarting = false;
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_voiceRecording ||
        _voiceStarting ||
        _voiceStopping ||
        _session.isListening ||
        _voiceMatchStarting ||
        _session.tokens.isEmpty) return;
    setState(() => _voiceStarting = true);
    final startCompleter = Completer<void>();
    _voiceStartCompleter = startCompleter;
    try {
      final permission = await _requestMicrophonePermission();
      if (!mounted) return;
      if (!permission.isGranted) {
        final permanentlyBlocked =
            permission.isPermanentlyDenied || permission.isRestricted;
        _session.setStatusMessage(
          permanentlyBlocked
              ? 'Microphone access is blocked. Open Android Settings to allow it.'
              : 'Microphone permission is needed to record your voice. Allow access to continue.',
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
      await _voiceRecorder.start();
      if (!mounted) return;
      _voiceStopwatch = Stopwatch()..start();
      _voiceElapsed = Duration.zero;
      _voiceTicker?.cancel();
      _voiceTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _voiceElapsed = _voiceStopwatch?.elapsed ?? Duration.zero);
      });
      setState(() {
        _voiceRecording = true;
        _hasStartedCurrentScript = true;
      });
      if (!_appIsActive) {
        await _stopVoiceRecording(showSavedMessage: false);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Microphone recording could not start: ${error.message ?? error.code}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start voice recording: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _voiceStarting = false);
      if (!startCompleter.isCompleted) startCompleter.complete();
      if (identical(_voiceStartCompleter, startCompleter)) {
        _voiceStartCompleter = null;
      }
    }
  }

  Future<bool> _stopVoiceRecording({bool showSavedMessage = true}) {
    final existingStop = _voiceStopFuture;
    if (existingStop != null) return existingStop;
    if (!_voiceRecording) return Future<bool>.value(true);
    final operation = _stopVoiceRecordingInternal(
      showSavedMessage: showSavedMessage,
    );
    late final Future<bool> trackedOperation;
    trackedOperation = operation.whenComplete(() {
      if (identical(_voiceStopFuture, trackedOperation)) {
        _voiceStopFuture = null;
      }
    });
    _voiceStopFuture = trackedOperation;
    return trackedOperation;
  }

  Future<bool> _stopVoiceRecordingInternal({
    required bool showSavedMessage,
  }) async {
    if (!_voiceRecording || _voiceStopping) return !_voiceRecording;
    setState(() => _voiceStopping = true);
    _voiceTicker?.cancel();
    _voiceStopwatch?.stop();
    try {
      final file = await _voiceRecorder.stopAndSave();
      if (mounted) {
        setState(() {
          _voiceRecording = false;
          _voiceStopping = false;
        });
        if (showSavedMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Voice recording saved: ${file.uri.pathSegments.last}')),
          );
        }
      }
      return true;
    } catch (error) {
      if (mounted) {
        final elapsedBeforeRetry = _voiceElapsed;
        _voiceStopwatch = Stopwatch()..start();
        _voiceTicker?.cancel();
        _voiceTicker = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() => _voiceElapsed =
              elapsedBeforeRetry + (_voiceStopwatch?.elapsed ?? Duration.zero));
        });
        setState(() => _voiceStopping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save voice recording: $error')),
        );
      }
      return false;
    } finally {
      if (!_voiceRecording) {
        _voiceStopwatch = null;
        _voiceElapsed = Duration.zero;
      }
    }
  }

  String _formatVoiceDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  Future<void> _disposeVoiceRecorder() async {
    final start = _voiceStartCompleter;
    if (start != null) await start.future;
    final stop = _voiceStopFuture;
    if (stop != null) await stop;
    await _voiceRecorder.dispose();
  }

  Future<void> _onSettingsChanged(ReaderSettings nextSettings) async {
    final previous = _session.settings;
    final speechConfigurationChanged =
        previous.localeId != nextSettings.localeId ||
        previous.allowNetworkRecognition != nextSettings.allowNetworkRecognition;
    final stopSpeechForSettings = _session.isListening &&
        (speechConfigurationChanged ||
            previous.progressionMode != nextSettings.progressionMode);
    if (stopSpeechForSettings) {
      _session.setListeningState(false, status: 'Updating Voice Match settings…');
      await _speechService.stopListening();
      if (!mounted) return;
    }
    final restart = _running &&
        (previous.focusLineMode != nextSettings.focusLineMode ||
            previous.progressionMode != nextSettings.progressionMode ||
            previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
            previous.timingProfileId != nextSettings.timingProfileId ||
            previous.autoScrollEnabled != nextSettings.autoScrollEnabled);
    if (restart) {
      _pause();
      if (previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
          previous.timingProfileId != nextSettings.timingProfileId ||
          previous.focusLineMode != nextSettings.focusLineMode) {
        _remainingWordDuration = null;
      }
    }
    await _session.updateSettings(nextSettings);
    if (!mounted) return;
    if (stopSpeechForSettings &&
        nextSettings.progressionMode == ReaderProgressionMode.voiceMatching) {
      _speechRecovery.reset();
      _session.setListeningState(true, status: 'Restarting Voice Match…');
      await _startVoiceMatchListening();
    }
    if (restart && nextSettings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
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
        showVoiceSettings: false,
      ),
    ),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _wordStopwatch?.stop();
    _voiceTicker?.cancel();
    if (_session.isListening) {
      _session.setListeningState(
        false,
        status: 'Voice Match stopped when Simple Reading closed',
      );
    }
    unawaited(_speechService.stopListening());
    unawaited(_disposeVoiceRecorder());
    _session.dispose();
    _editor.dispose();
    super.dispose();
  }

  Widget _buildLoader() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: _loaderExpanded
          ? Container(
              key: const ValueKey('simple-reading-loader-panel'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF19191B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF38383D)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Script Editor / स्क्रिप्ट करें',
                    style: TextStyle(
                      color: Color(0xFFBDBDC3),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    key: const ValueKey('simple-reading-script-editor'),
                    readOnly: _voiceRecording ||
                        _voiceStarting ||
                        _session.isListening ||
                        _voiceMatchStarting,
                    controller: _editor,
                    minLines: 2,
                    maxLines: 3,
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'sans-serif',
                      fontSize: _session.settings.fontSize,
                      height: _session.settings.lineHeight,
                      fontWeight: _fontWeightFor(_session.settings.fontWeight),
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Paste book text or script',
                      hintStyle: TextStyle(color: Color(0xFF77777D)),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _LoaderAction(
                          label: 'Gallery Text',
                          icon: Icons.description_outlined,
                          onPressed: _voiceRecording ||
                                  _voiceStarting ||
                                  _session.isListening
                              ? null
                              : _pick,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _LoaderAction(
                          label: 'Ag Format',
                          icon: Icons.auto_fix_high_rounded,
                          onPressed: _editor.text.trim().isEmpty ||
                                  _voiceRecording ||
                                  _voiceStarting ||
                                  _session.isListening
                              ? null
                              : _formatScriptForSpeaking,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _LoaderAction(
                          label: 'Load to Screen',
                          icon: Icons.menu_book_rounded,
                          isPrimary: true,
                          onPressed: _voiceRecording ||
                                  _voiceStarting ||
                                  _session.isListening
                              ? null
                              : _load,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          : const SizedBox(key: ValueKey('simple-reading-loader-collapsed')),
    );
  }

  Widget _buildStyleSelector() {
    final lineSelected =
        _highlightStyle == _SimpleReadingHighlightStyle.line;
    final wordSelected =
        _highlightStyle == _SimpleReadingHighlightStyle.word;
    return GestureDetector(
      key: const ValueKey('simple-reading-style-selector'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -80) {
          _selectHighlightStyle(_SimpleReadingHighlightStyle.word);
        } else if (velocity > 80) {
          _selectHighlightStyle(_SimpleReadingHighlightStyle.line);
        }
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181A),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF38383D)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '← Swipe to Switch →',
              style: TextStyle(color: Color(0xFFAAAAB0), fontSize: 11),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('simple-reading-style-line'),
                    onPressed: () => _selectHighlightStyle(
                      _SimpleReadingHighlightStyle.line,
                    ),
                    style: _styleButtonStyle(lineSelected),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Style 1 (Line)', maxLines: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('simple-reading-style-word'),
                    onPressed: () => _selectHighlightStyle(
                      _SimpleReadingHighlightStyle.word,
                    ),
                    style: _styleButtonStyle(wordSelected),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Style 2 (Word Highlight)',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _styleButtonStyle(bool selected) => ButtonStyle(
        minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 42)),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
        foregroundColor: WidgetStatePropertyAll<Color>(
          selected ? const Color(0xFFFFD779) : const Color(0xFFD0D0D4),
        ),
        backgroundColor: WidgetStatePropertyAll<Color?>(
          selected ? const Color(0x553B321C) : Colors.transparent,
        ),
        side: WidgetStatePropertyAll<BorderSide>(
          BorderSide(
            color: selected
                ? const Color(0xFFE9C04D)
                : const Color(0xFF4A4A50),
            width: selected ? 1.4 : 1,
          ),
        ),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      );

  Widget _buildSpeedControls() => SizedBox(
        key: const ValueKey('simple-reading-speed-controls'),
        width: 56,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SpeedArrow(
              key: const ValueKey('simple-reading-speed-up'),
              tooltip: 'Increase reading speed',
              icon: Icons.keyboard_arrow_up_rounded,
              onPressed: () => _onSettingsChanged(
                _session.settings.copyWith(
                  autoScrollSpeed:
                      (_session.settings.autoScrollSpeed + 2).clamp(5, 100).toDouble(),
                ),
              ),
            ),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Speed ${_session.settings.autoScrollSpeed.toStringAsFixed(0)}',
                style: const TextStyle(color: Color(0xFFD0D0D4), fontSize: 12),
              ),
            ),
            const SizedBox(height: 1),
            _SpeedArrow(
              key: const ValueKey('simple-reading-speed-down'),
              tooltip: 'Decrease reading speed',
              icon: Icons.keyboard_arrow_down_rounded,
              onPressed: () => _onSettingsChanged(
                _session.settings.copyWith(
                  autoScrollSpeed:
                      (_session.settings.autoScrollSpeed - 2).clamp(5, 100).toDouble(),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildRecordAction() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            key: const ValueKey('simple-reading-record-button'),
            width: 68,
            height: 68,
            child: Semantics(
              button: true,
              label: _voiceRecording
                  ? 'Stop and save voice recording'
                  : 'Start voice recording',
              child: Material(
                color: const Color(0xFFE83F43),
                shape: const CircleBorder(),
                elevation: 7,
                shadowColor: const Color(0x88FF4A4A),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _session.tokens.isEmpty ||
                          _voiceStarting ||
                          _voiceStopping ||
                          _session.isListening ||
                          _voiceMatchStarting
                      ? null
                      : _voiceRecording
                          ? () => _stopVoiceRecording()
                          : _startVoiceRecording,
                  child: Center(
                    child: _voiceRecording
                        ? Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          )
                        : Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          const _CompactActionLabel('Recording'),
        ],
      );

  Widget _buildVoiceMatchAction() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            key: const ValueKey('simple-reading-voice-match'),
            width: 60,
            height: 60,
            child: Semantics(
              button: true,
              label: _session.isListening ? 'Pause Voice Match' : 'Start Voice Match',
              child: Material(
                color: const Color(0xFF222226),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _voiceRecording ||
                          _voiceStarting ||
                          _voiceStopping ||
                          _voiceMatchStarting ||
                          _session.tokens.isEmpty
                      ? null
                      : _toggleVoiceMatch,
                  child: Icon(
                    _session.isListening
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    color: _session.isListening
                        ? const Color(0xFFFF6B6B)
                        : Colors.white,
                    size: 27,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          const _CompactActionLabel('Voice Match'),
        ],
      );

  Widget _buildAutoPlayAction() => SizedBox(
        key: const ValueKey('simple-reading-auto-play'),
        width: 100,
        height: 48,
        child: Material(
          color: const Color(0xFF302819),
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: _session.tokens.isEmpty ||
                    _session.isListening ||
                    _voiceMatchStarting
                ? null
                : _running
                    ? _pause
                    : _start,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _running ? Icons.pause_rounded : Icons.check_rounded,
                      color: const Color(0xFFE9C04D),
                      size: 17,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _running ? 'Pause' : 'Auto Play',
                      maxLines: 1,
                      style: const TextStyle(
                        color: Color(0xFFFFD779),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildFooter() => LayoutBuilder(
        builder: (context, constraints) {
          final actions = [
            _buildSpeedControls(),
            _buildRecordAction(),
            _buildVoiceMatchAction(),
            _buildAutoPlayAction(),
          ];
          if (constraints.maxWidth >= 300) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: actions,
            );
          }
          return Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: actions,
          );
        },
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) => Scaffold(
      backgroundColor: const Color(0xFF0D0D0F),
      appBar: AppBar(
        toolbarHeight: 68,
        backgroundColor: const Color(0xFF0D0D0F),
        foregroundColor: Colors.white,
        title: const Text(
          'Teleprompter\nRecorder',
          maxLines: 2,
          style: TextStyle(fontSize: 17, height: 1.05, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: _settings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, bottom: 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      key: const ValueKey('simple-reading-recording-timer'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF4A4A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatVoiceDuration(_voiceElapsed),
                          style: const TextStyle(
                            color: Color(0xFFF2F2F4),
                            fontSize: 26,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 34,
                      child: IconButton(
                        key: const ValueKey('simple-reading-loader-toggle'),
                        tooltip: _loaderExpanded
                            ? 'Collapse script loader'
                            : 'Expand script loader',
                        onPressed: () => setState(
                          () => _loaderExpanded = !_loaderExpanded,
                        ),
                        icon: Icon(
                          _loaderExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: const Color(0xFFBDBDC3),
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _buildLoader(),
              if (_session.tokens.isNotEmpty) _buildStyleSelector(),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  key: const ValueKey('simple-reading-script-surface'),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF151517),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFF38383D)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: _session.tokens.isEmpty
                        ? const Center(
                            child: Text(
                              'Paste text or open a supported text file to begin',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Color(0xFF9C9CA3)),
                            ),
                          )
                        : _SimpleReadingScriptView(
                            tokens: _session.tokens,
                            currentIndex: _session.currentIndex,
                            settings: _session.settings,
                            highlightStyle: _highlightStyle,
                            onTapWord: _jumpToWord,
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 2, right: 2),
                child: _buildFooter(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _hasStartedCurrentScript || !widget.showBannerAd
          ? null
          : const ConsentedBannerAd(),
    ),
  );
}

class _LoaderAction extends StatelessWidget {
  const _LoaderAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isPrimary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            foregroundColor: isPrimary
                ? const Color(0xFFFFD779)
                : const Color(0xFFD3D3D7),
            backgroundColor: isPrimary ? const Color(0x223C3119) : const Color(0xFF202023),
            side: BorderSide(
              color: isPrimary ? const Color(0xFFE9C04D) : const Color(0xFF3C3C42),
              width: isPrimary ? 1.4 : 1,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14),
                const SizedBox(width: 3),
                Text(label, maxLines: 1, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ),
      );
}

class _SpeedArrow extends StatelessWidget {
  const _SpeedArrow({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: SizedBox(
          width: 44,
          height: 27,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onPressed,
              child: Icon(icon, color: Colors.white, size: 23),
            ),
          ),
        ),
      );
}

class _CompactActionLabel extends StatelessWidget {
  const _CompactActionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(color: Color(0xFFE6E6E8), fontSize: 12),
        ),
      );
}

class _SimpleReadingLine {
  const _SimpleReadingLine({
    required this.tokens,
    this.blankRowsBefore = 0,
  });

  final List<ScriptToken> tokens;
  final int blankRowsBefore;
}

class _SimpleReadingScriptView extends StatefulWidget {
  const _SimpleReadingScriptView({
    required this.tokens,
    required this.currentIndex,
    required this.settings,
    required this.highlightStyle,
    required this.onTapWord,
  });

  final List<ScriptToken> tokens;
  final int currentIndex;
  final ReaderSettings settings;
  final _SimpleReadingHighlightStyle highlightStyle;
  final ValueChanged<int> onTapWord;

  @override
  State<_SimpleReadingScriptView> createState() =>
      _SimpleReadingScriptViewState();
}

class _SimpleReadingScriptViewState extends State<_SimpleReadingScriptView> {
  final ScrollController _controller = ScrollController();
  List<_SimpleReadingLine> _lines = const [];
  List<GlobalKey> _lineKeys = const [];
  int? _lastVisibleLine;

  @override
  void initState() {
    super.initState();
    _rebuildLines();
  }

  @override
  void didUpdateWidget(covariant _SimpleReadingScriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tokens, widget.tokens)) {
      _rebuildLines();
      _lastVisibleLine = null;
    }
  }

  void _rebuildLines() {
    final lines = <_SimpleReadingLine>[];
    for (final token in widget.tokens) {
      if (lines.isEmpty || token.lineBreaksBefore > 0) {
        lines.add(
          _SimpleReadingLine(
            tokens: [],
            blankRowsBefore: lines.isEmpty
                ? 0
                : (token.lineBreaksBefore - 1).clamp(0, 8).toInt(),
          ),
        );
      }
      lines.last.tokens.add(token);
    }
    _lines = lines;
    _lineKeys = List<GlobalKey>.generate(lines.length, (_) => GlobalKey());
  }

  int _activeLineIndex() {
    for (var i = 0; i < _lines.length; i++) {
      if (_lines[i].tokens.any((token) => token.index == widget.currentIndex)) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    if (_lines.isEmpty) return const SizedBox.shrink();
    final activeLine = _activeLineIndex();
    if (_lastVisibleLine != activeLine) {
      _lastVisibleLine = activeLine;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || activeLine >= _lineKeys.length) return;
        final target = _lineKeys[activeLine].currentContext;
        if (target == null) return;
        Scrollable.ensureVisible(
          target,
          alignment: 0.43,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeInOutCubic,
        );
      });
    }

    final scaledFontSize = MediaQuery.textScalerOf(context)
        .scale(widget.settings.fontSize);
    return LayoutBuilder(
      builder: (context, constraints) => ListView.builder(
        controller: _controller,
        padding: EdgeInsets.only(
          left: 14,
          right: 14,
          top: constraints.maxHeight * 0.40,
          bottom: constraints.maxHeight * 0.40,
        ),
        itemCount: _lines.length,
        itemBuilder: (context, index) {
          final line = _lines[index];
          final isActive = index == activeLine;
          final lineContent = Wrap(
            spacing: 7,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final token in line.tokens)
                _buildWord(
                  token,
                  isActive: isActive,
                  maxWidth: constraints.maxWidth - 42,
                ),
            ],
          );

          return Padding(
            key: _lineKeys[index],
            padding: EdgeInsets.only(
              top: 7 + line.blankRowsBefore * scaledFontSize *
                  widget.settings.lineHeight,
              bottom: 7,
            ),
            child: widget.highlightStyle == _SimpleReadingHighlightStyle.line
                ? AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: isActive ? 1 : 0.3,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: isActive ? 8 : 2,
                        vertical: isActive ? 8 : 2,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0x24D5A94F)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: isActive
                            ? const Border.symmetric(
                                vertical: BorderSide(
                                  color: Color(0xCCF3D27C),
                                  width: 2,
                                ),
                              )
                            : null,
                      ),
                      child: lineContent,
                    ),
                  )
                : lineContent,
          );
        },
      ),
    );
  }

  Widget _buildWord(
    ScriptToken token, {
    required bool isActive,
    required double maxWidth,
  }) {
    final current = token.index == widget.currentIndex;
    final isLineStyle =
        widget.highlightStyle == _SimpleReadingHighlightStyle.line;
    final read = token.index < widget.currentIndex;
    Widget text = Text(
      token.rawText,
      softWrap: true,
      style: TextStyle(
        color: isLineStyle
            ? (isActive ? const Color(0xFFFFD779) : Colors.white70)
            : current
                ? const Color(0xFF171717)
                : Colors.white,
        fontSize: widget.settings.fontSize,
        height: widget.settings.lineHeight,
        fontWeight: current || isActive
            ? FontWeight.w700
            : _fontWeight(widget.settings.fontWeight),
      ),
    );

    if (!isLineStyle && current) {
      text = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFE8BD4F),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFFFD979), width: 1),
        ),
        child: text,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onTapWord(token.index),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: isLineStyle
            ? (isActive ? 1 : 0.32)
            : read
                ? widget.settings.readFadeOpacity.clamp(0.25, 0.9).toDouble()
                : 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: text,
        ),
      ),
    );
  }

  FontWeight _fontWeight(ReaderFontWeight weight) => switch (weight) {
        ReaderFontWeight.light => FontWeight.w300,
        ReaderFontWeight.normal => FontWeight.w400,
        ReaderFontWeight.medium => FontWeight.w500,
        ReaderFontWeight.bold => FontWeight.w700,
      };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}


      appBar: AppBar(
        title: const Text('Simple Reading'),
        actions: [
          IconButton(onPressed: _settings, icon: const Icon(Icons.tune)),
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
                    readOnly: _voiceRecording || _voiceStarting,
                    controller: _editor,
                    style: TextStyle(
                      fontFamily: 'sans-serif',
                      fontSize: _session.settings.fontSize,
                      height: _session.settings.lineHeight,
                      fontWeight: _fontWeightFor(_session.settings.fontWeight),
                    ),
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Paste book text or script',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _voiceRecording || _voiceStarting ? null : _pick,
                          icon: const Icon(Icons.file_open),
                          label: const Text('Open text'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _voiceRecording || _voiceStarting ? null : _load,
                          icon: const Icon(Icons.menu_book),
                          label: const Text('Load text'),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _editor.text.trim().isEmpty ||
                              _voiceRecording ||
                              _voiceStarting
                          ? null
                          : _formatScriptForSpeaking,
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Format for speaking'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _session.tokens.isEmpty
                  ? const Center(child: Text('Paste text or open a supported text file to begin'))
                  : _session.settings.focusLineMode
                      ? ScrollingScriptView(
                          tokens: _session.tokens,
                          currentIndex: _session.currentIndex,
                          settings: _session.settings,
                          onTapWord: _jumpToWord,
                        )
                      : SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.all(22),
                          child: SelectableText(
                            _session.lastScriptText,
                            style: TextStyle(
                              fontFamily: 'sans-serif',
                              fontSize: _session.settings.fontSize,
                              height: _session.settings.lineHeight,
                              fontWeight: _fontWeightFor(_session.settings.fontWeight),
                            ),
                          ),
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Speed: ${_session.settings.autoScrollSpeed.toStringAsFixed(0)}',
                        ),
                      ),
                      IconButton(
                        onPressed: () => _onSettingsChanged(
                          _session.settings.copyWith(
                            autoScrollSpeed: (_session.settings.autoScrollSpeed - 5)
                                .clamp(5, 100).toDouble(),
                          ),
                        ),
                        icon: const Icon(Icons.remove),
                      ),
                      IconButton(
                        onPressed: () => _onSettingsChanged(
                          _session.settings.copyWith(
                            autoScrollSpeed: (_session.settings.autoScrollSpeed + 5)
                                .clamp(5, 100).toDouble(),
                          ),
                        ),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _running ? _pause : _start,
                          icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                          label: Text(_running ? 'Pause' : 'Auto-scroll'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _session.tokens.isEmpty || _voiceStarting || _voiceStopping
                              ? null
                              : _voiceRecording
                                  ? () => _stopVoiceRecording()
                                  : _startVoiceRecording,
                          icon: Icon(
                            _voiceRecording ? Icons.stop_circle : Icons.mic,
                            color: _voiceRecording ? Colors.red : null,
                          ),
                          label: Text(
                            _voiceStarting
                                ? 'Starting...'
                                : _voiceStopping
                                    ? 'Saving...'
                                    : _voiceRecording
                                        ? 'Stop & Save'
                                        : 'Record Voice',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_session.tokens.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Voice is saved on this device • No voice matching',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (_voiceRecording)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.fiber_manual_record, color: Colors.red, size: 12),
                          const SizedBox(width: 6),
                          Text('Recording • ${_formatVoiceDuration(_voiceElapsed)}'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _hasStartedCurrentScript || !widget.showBannerAd
          ? null
          : const ConsentedBannerAd(),
    ),
  );
}
