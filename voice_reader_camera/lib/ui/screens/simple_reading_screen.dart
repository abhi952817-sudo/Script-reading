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
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({
    super.key,
    this.session,
    this.showBannerAd = false,
    this.voiceRecorder,
  });

  /// Optional shared session injection for deterministic widget tests.
  /// Production navigation continues to use ReaderSessionController.shared.
  final ReaderSessionController? session;
  final bool showBannerAd;
  final SimpleVoiceRecordingClient? voiceRecorder;

  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver {
  late final ReaderSessionController _session;
  final TextEditingController _editor = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _timer;
  Stopwatch? _wordStopwatch;
  Duration? _activeWordDuration;
  Duration? _remainingWordDuration;
  bool _running = false;
  bool _resumeAfterBackground = false;
  bool _hasStartedCurrentScript = false;
  bool _isScriptEditorExpanded = true;
  late final SimpleVoiceRecordingClient _voiceRecorder;
  final SpeechControllerService _speechService = SpeechControllerService();
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  bool _speechRestarting = false;
  bool _voiceMatchStarting = false;
  bool _voiceRecording = false;
  bool _voiceStarting = false;
  bool _voiceStopping = false;
  bool _appIsActive = true;
  bool _backHandling = false;
  bool _allowPop = false;
  int _lastRemoteCommandRevision = 0;
  Timer? _voiceTicker;
  Stopwatch? _voiceStopwatch;
  Duration _voiceElapsed = Duration.zero;
  Completer<void>? _voiceStartCompleter;
  Future<bool>? _voiceStopFuture;
  bool get _usesTimedFocus =>
      _session.settings.focusLineMode ||
      _session.settings.highlightStyle != ScrollingHighlightStyle.standard;

  Future<void> _selectHighlightStyle(ScrollingHighlightStyle style) async {
    if (_session.settings.highlightStyle == style || !mounted) return;
    // This is a visual-only preference. Persist it without pausing the reader,
    // changing the cursor, or resetting the active word timer.
    final save = _session.updateSettings(
      _session.settings.copyWith(highlightStyle: style),
    );
    // updateSettings publishes the new value synchronously, before its first
    // storage await. Rebuild now so the selected button responds immediately;
    // persistence continues without pausing playback or resetting the cursor.
    if (mounted) setState(() {});
    await save;
  }

  FontWeight _fontWeightFor(ReaderFontWeight weight) => switch (weight) {
    ReaderFontWeight.light => FontWeight.w300,
    ReaderFontWeight.normal => FontWeight.w400,
    ReaderFontWeight.medium => FontWeight.w500,
    ReaderFontWeight.bold => FontWeight.w700,
  };

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ReaderSessionController.shared;
    _voiceRecorder = widget.voiceRecorder ?? SimpleVoiceRecordingService();
    WidgetsBinding.instance.addObserver(this);
    _lastRemoteCommandRevision = _session.remoteCommandRevision;
    _session.addListener(_handleRemoteCommand);
    _restore();
  }

  void _handleRemoteCommand() {
    final revision = _session.remoteCommandRevision;
    if (!mounted || revision == _lastRemoteCommandRevision) return;
    _lastRemoteCommandRevision = revision;

    switch (_session.lastRemoteCommand) {
      case ReaderRemoteCommand.togglePlayback:
        if (_session.settings.progressionMode ==
            ReaderProgressionMode.voiceMatching) {
          unawaited(_toggleVoiceMatch());
        } else if (_running) {
          _pause();
        } else {
          _start();
        }
        break;
      case ReaderRemoteCommand.play:
        if (_session.settings.progressionMode ==
            ReaderProgressionMode.voiceMatching) {
          if (!_session.isListening) unawaited(_toggleVoiceMatch());
        } else {
          _start();
        }
        break;
      case ReaderRemoteCommand.pause:
        if (_session.settings.progressionMode ==
            ReaderProgressionMode.voiceMatching) {
          if (_session.isListening) unawaited(_toggleVoiceMatch());
        } else {
          _pause();
        }
        break;
      case ReaderRemoteCommand.scrollUp:
      case ReaderRemoteCommand.scrollDown:
        if (_usesTimedFocus) {
          _jumpToWord(_session.currentIndex);
        } else if (_scroll.hasClients) {
          final direction =
              _session.lastRemoteCommand == ReaderRemoteCommand.scrollUp ? -1 : 1;
          final distance = _scroll.position.viewportDimension * 0.8;
          final target = (_scroll.offset + direction * distance)
              .clamp(0.0, _scroll.position.maxScrollExtent)
              .toDouble();
          unawaited(_scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          ));
        }
        break;
      case null:
        break;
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
          status: 'Voice Matching paused while app is in background',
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
        _session.settings.progressionMode != ReaderProgressionMode.voiceMatching &&
        _session.tokens.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _pick() async {
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Match before loading a different script.',
      );
      return;
    }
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
    setState(() => _hasStartedCurrentScript = false);
    if (_session.settings.autoScrollEnabled &&
        _session.settings.progressionMode != ReaderProgressionMode.voiceMatching) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _formatScriptForSpeaking() async {
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Match before changing the script text.',
      );
      return;
    }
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
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Match before loading a different script.',
      );
      return;
    }
    _pause();
    _remainingWordDuration = null;
    await _session.loadScriptFromText(_editor.text);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    setState(() => _hasStartedCurrentScript = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_session.settings.autoScrollEnabled &&
        _session.settings.progressionMode != ReaderProgressionMode.voiceMatching) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _clearScript() async {
    if (_session.isListening) {
      _session.setStatusMessage('Pause Voice Match before clearing the script.');
      return;
    }
    _pause();
    _remainingWordDuration = null;
    _editor.clear();
    await _session.clearScript();
    if (!mounted) return;
    setState(() => _hasStartedCurrentScript = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _start() {
    if (_session.tokens.isEmpty || _running) return;
    if (!_usesTimedFocus && !_scroll.hasClients) return;
    setState(() {
      _running = true;
      _hasStartedCurrentScript = true;
    });

    if (_usesTimedFocus) {
      _scheduleFocusWord();
      return;
    }

    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!_scroll.hasClients) return;
      final next = _scroll.offset + _session.settings.autoScrollSpeed / 25;
      if (next >= _scroll.position.maxScrollExtent) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        _finishReadingNaturally();
      } else {
        _scroll.jumpTo(next);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    final stopwatch = _wordStopwatch;
    final activeDuration = _activeWordDuration;
    if (_usesTimedFocus &&
        stopwatch != null &&
        activeDuration != null) {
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
        SpeechTimingProfileService.durationForWpm(
          tokens: _session.tokens,
          index: _session.currentIndex,
          wordsPerMinute: _session.settings.readingSpeedWpm,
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
    // A pause, route change or lifecycle event may arrive while language
    // identification is pending. Do not let that stale request reopen mic.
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
            ? 'Voice Match is unavailable. Check microphone permission, installed speech services and the selected language.'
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
        'Stop the separate voice recording before starting Voice Match. Both features use the microphone.',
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
      final permission = await Permission.microphone.request();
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
    if (_voiceRecording || _voiceStarting || _session.tokens.isEmpty) return;
    if (_session.isListening) {
      _session.setStatusMessage(
        'Pause Voice Match before starting a separate voice recording. Both features use the microphone.',
      );
      return;
    }
    setState(() => _voiceStarting = true);
    final startCompleter = Completer<void>();
    _voiceStartCompleter = startCompleter;
    try {
      final permission = await Permission.microphone.request();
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
        previous.allowNetworkRecognition !=
            nextSettings.allowNetworkRecognition;
    final stopSpeechForSettings = _session.isListening &&
        (speechConfigurationChanged ||
            previous.progressionMode != nextSettings.progressionMode);
    if (stopSpeechForSettings) {
      _session.setListeningState(
        false,
        status: 'Updating Voice Match settings…',
      );
      await _speechService.stopListening();
      if (!mounted) return;
    }
    final restart = _running &&
        (previous.focusLineMode != nextSettings.focusLineMode ||
            previous.progressionMode != nextSettings.progressionMode ||
            previous.readingSpeedWpm != nextSettings.readingSpeedWpm ||
            previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
            previous.timingProfileId != nextSettings.timingProfileId);
    if (restart) {
      _pause();
      if (previous.readingSpeedWpm != nextSettings.readingSpeedWpm ||
          previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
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
    if (restart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
  }


  Widget _buildDPadArrow({
    required String controlKey,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          key: ValueKey(controlKey),
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          icon: Icon(icon, color: Colors.white),
        ),
      );

  Widget _buildDPad() => SizedBox(
        key: const ValueKey('simple-reading-dpad'),
        width: 136,
        height: 136,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1B1B20),
            border: Border.all(color: const Color(0xFF55555D), width: 1.4),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-up',
                  tooltip: 'Increase speed · ${_session.settings.readingSpeedWpm} WPM',
                  icon: Icons.keyboard_arrow_up_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      readingSpeedWpm: (_session.settings.readingSpeedWpm + 5).clamp(80, 190).toInt(),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-down',
                  tooltip: 'Decrease speed · ${_session.settings.readingSpeedWpm} WPM',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      readingSpeedWpm: (_session.settings.readingSpeedWpm - 5).clamp(80, 190).toInt(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-left',
                  tooltip: 'Decrease font size · ${_session.settings.fontSize.toStringAsFixed(0)}',
                  icon: Icons.keyboard_arrow_left_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      fontSize: (_session.settings.fontSize - 1).clamp(16.0, 42.0).toDouble(),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-right',
                  tooltip: 'Increase font size · ${_session.settings.fontSize.toStringAsFixed(0)}',
                  icon: Icons.keyboard_arrow_right_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      fontSize: (_session.settings.fontSize + 1).clamp(16.0, 42.0).toDouble(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 48,
                top: 48,
                child: SizedBox(
                  key: const ValueKey('simple-reading-auto-play'),
                  width: 40,
                  height: 40,
                  child: Tooltip(
                    message: _running ? 'Pause Auto Play' : 'Start Auto Play',
                    child: Material(
                      color: const Color(0xFF3B321C),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _session.tokens.isEmpty || _session.isListening || _voiceMatchStarting
                            ? null
                            : _running ? _pause : _start,
                        child: Icon(
                          _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: const Color(0xFFFFD779),
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildRecordAction() => SizedBox(
        key: const ValueKey('simple-reading-record-button'),
        width: 64,
        height: 64,
        child: Tooltip(
          message: _voiceStarting
              ? 'Starting voice recording…'
              : _voiceStopping
                  ? 'Saving voice recording…'
                  : _voiceRecording ? 'Stop and save recording' : 'Start voice recording',
          child: Material(
            color: const Color(0xFFE83F43),
            shape: const CircleBorder(),
            elevation: 6,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _session.tokens.isEmpty || _voiceStarting || _voiceStopping ||
                      _session.isListening || _voiceMatchStarting
                  ? null
                  : _voiceRecording ? () => _stopVoiceRecording() : _startVoiceRecording,
              child: Center(
                child: _voiceStarting || _voiceStopping
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : _voiceRecording
                        ? Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          )
                        : Container(
                            width: 17,
                            height: 17,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
              ),
            ),
          ),
        ),
      );

  Widget _buildFooter() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_session.settings.readingSpeedWpm} WPM',
              key: const ValueKey('simple-reading-wpm-label'),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildRecordAction(),
                const SizedBox(width: 14),
                _buildDPad(),
              ],
            ),
            if (_session.isListening)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _session.liveTranscript.isEmpty
                      ? 'Voice Match active · Listening…'
                      : 'Voice Match · ${_session.liveTranscript}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      );

  Future<void> _handleBack() async {
    if (_backHandling) return;
    _backHandling = true;
    try {
      final start = _voiceStartCompleter;
      if (start != null) await start.future;
      if (!mounted) return;
      _pause();
      final stop = _voiceStopFuture;
      if (stop != null && !await stop) return;
      if (_voiceRecording && !await _stopVoiceRecording(showSavedMessage: false)) return;
      if (_session.isListening) {
        _session.setListeningState(false, status: 'Voice Match stopped');
        await _speechService.stopListening();
      }
      if (mounted) {
        setState(() => _allowPop = true);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) await Navigator.of(context).maybePop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not close Simple Reading: $error')),
        );
      }
    } finally {
      if (mounted) _backHandling = false;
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
        showVoiceSettings: true,
        simpleReadingMode: true,
      ),
    ),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_handleRemoteCommand);
    _timer?.cancel();
    _wordStopwatch?.stop();
    _voiceTicker?.cancel();
    if (_session.isListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_session.isListening) {
          _session.setListeningState(
            false,
            status: 'Voice Match stopped when Simple Reading closed',
          );
        }
      });
    }
    unawaited(_speechService.stopListening());
    unawaited(_disposeVoiceRecorder());
    _editor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) => PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_backHandling) unawaited(_handleBack());
      },
      child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('simple-reading-back'),
          tooltip: 'Back',
          onPressed: _handleBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Teleprompter\nRecorder'),
        actions: [
          IconButton(
            key: const ValueKey('simple-reading-voice-match'),
            tooltip: _session.isListening ? 'Pause Voice Match' : 'Start Voice Match',
            onPressed: _voiceRecording || _voiceStarting || _voiceStopping ||
                    _voiceMatchStarting || _session.tokens.isEmpty
                ? null
                : _toggleVoiceMatch,
            icon: Icon(
              _session.isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
              color: _session.isListening ? const Color(0xFFFF6B6B) : null,
            ),
          ),
          IconButton(
            key: const ValueKey('simple-reading-settings'),
            onPressed: _settings,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: _voiceRecording ? Colors.redAccent : Colors.white54, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _voiceRecording ? _formatVoiceDuration(_voiceElapsed) : '00:00',
                    key: const ValueKey('simple-reading-recording-timer'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('simple-reading-editor-toggle'),
              tooltip: _isScriptEditorExpanded ? 'Collapse script editor' : 'Expand script editor',
              onPressed: () => setState(() => _isScriptEditorExpanded = !_isScriptEditorExpanded),
              icon: AnimatedRotation(
                turns: _isScriptEditorExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: _isScriptEditorExpanded
                  ?
              SizedBox(
              // Keep the editor and highlight selector reachable on short
              // phone screens; their area scrolls instead of pushing the
              // reading viewport and bottom controls off-screen.
              height: MediaQuery.sizeOf(context).height < 650 ? 205 : 285,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text('Script Editor / स्क्रिप्ट करें', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white70)),
                    ),
                  ),
                  TextField(
                    readOnly: _voiceRecording || _voiceStarting ||
                        _voiceMatchStarting || _session.isListening,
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
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 3)),
                          onPressed: _voiceRecording || _voiceStarting || _voiceMatchStarting || _session.isListening ? null : _pick,
                          child: const Text('Gallery Text', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 3)),
                          onPressed: _editor.text.trim().isEmpty || _voiceRecording || _voiceStarting || _voiceMatchStarting || _session.isListening ? null : _formatScriptForSpeaking,
                          child: const Text('Ag Format', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 3)),
                          onPressed: _voiceRecording || _voiceStarting || _voiceMatchStarting || _session.isListening ? null : _load,
                          child: const Text('Load to Screen', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _editor.text.isEmpty && _session.tokens.isEmpty
                          ? null
                          : _clearScript,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Clear script'),
                    ),
                  ),

                ],
              ),
            ),
            if (_session.tokens.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: GestureDetector(
                  key: const ValueKey('simple-reading-style-selector'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity < -80) {
                      _selectHighlightStyle(
                        ScrollingHighlightStyle.wordHighlight,
                      );
                    } else if (velocity > 80) {
                      _selectHighlightStyle(
                        ScrollingHighlightStyle.fadeLine,
                      );
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '← Swipe to Switch →',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _selectHighlightStyle(
                                ScrollingHighlightStyle.fadeLine,
                              ),
                              style: ButtonStyle(
                                backgroundColor: WidgetStatePropertyAll<Color?>(
                                  _session.settings.highlightStyle == ScrollingHighlightStyle.fadeLine
                                      ? const Color(0x334A3B22)
                                      : null,
                                ),
                                side: WidgetStatePropertyAll<BorderSide>(
                                  BorderSide(
                                  color: _session.settings.highlightStyle ==
                                          ScrollingHighlightStyle.fadeLine
                                      ? const Color(0xFFE8C36E)
                                      : Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                              ),
                              key: const ValueKey('simple-reading-style-fade'),
                              child: const Text('Style 1 · Line'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _selectHighlightStyle(
                                ScrollingHighlightStyle.wordHighlight,
                              ),
                              style: ButtonStyle(
                                backgroundColor: WidgetStatePropertyAll<Color?>(
                                  _session.settings.highlightStyle == ScrollingHighlightStyle.wordHighlight
                                      ? const Color(0x334A3B22)
                                      : null,
                                ),
                                side: WidgetStatePropertyAll<BorderSide>(
                                  BorderSide(
                                  color: _session.settings.highlightStyle ==
                                          ScrollingHighlightStyle.wordHighlight
                                      ? const Color(0xFFE8C36E)
                                      : Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                              ),
                              key: const ValueKey('simple-reading-style-word'),
                              child: const Text('Style 2 · Word'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
                  ],
                ),
              ),
            )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: Container(
                key: const ValueKey('simple-reading-viewport-panel'),
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF151515),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: _session.tokens.isEmpty
                    ? const Center(child: Text('Paste text or open a supported text file to begin'))
                    : _usesTimedFocus
                        ? ScrollingScriptView(
                            tokens: _session.tokens,
                            currentIndex: _session.currentIndex,
                            settings: _session.settings.copyWith(focusLineMode: true),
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
            ),
            _buildFooter(),
          ],
        ),
      ),
      bottomNavigationBar: _hasStartedCurrentScript || !widget.showBannerAd
          ? null
          : const ConsentedBannerAd(),
      ),
    ),
  );
}
