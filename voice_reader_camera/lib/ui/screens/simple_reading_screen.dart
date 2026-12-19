import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controllers/reader_session_controller.dart';
import '../../services/app_ads_service.dart';
import '../../services/simple_voice_recording_service.dart';
import '../../services/speech_controller_service.dart';
import '../../models/reader_settings.dart';
import '../widgets/scrolling_script_view.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/settings_filter_sheet.dart';

enum _SimpleReadingHighlightStyle { line, phrase, word }

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({
    super.key,
    this.session,
    this.startVoiceRecording,
    this.stopAndSaveVoiceRecording,
    this.speechService,
    this.showBannerAd = true,
    this.microphonePermissionRequest,
    this.pickTextFile,
  });

  final ReaderSessionController? session;
  final Future<void> Function()? startVoiceRecording;
  final Future<File> Function()? stopAndSaveVoiceRecording;
  final SpeechControllerService? speechService;
  final bool showBannerAd;
  final Future<bool> Function()? microphonePermissionRequest;
  final Future<String?> Function()? pickTextFile;

  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver {
  late final ReaderSessionController _session;
  late final SimpleVoiceRecordingService? _voiceRecorder;
  late final SpeechControllerService _speechService;
  final SpeechSessionRecoveryTracker _speechRecovery =
      SpeechSessionRecoveryTracker();
  final TextEditingController _editor = TextEditingController();
  final ScrollController _scroll = ScrollController();
  int? _lastLineStyleLine;
  double? _lastLineStyleWidth;
  double? _lastLineStyleHeight;
  double? _lastLineStyleTextScale;
  double? _lastLineStyleFocusPosition;
  bool? _lastLineStyleFocusAuto;
  int _lineScrollLayoutRetries = 0;
  bool _loaderExpanded = true;
  bool _responsiveLayoutInitialized = false;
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
  bool _backHandling = false;
  bool _appIsActive = true;
  Timer? _voiceTicker;
  Stopwatch? _voiceStopwatch;
  Duration _voiceElapsed = Duration.zero;
  Completer<void>? _voiceStartCompleter;
  Completer<void>? _voiceMatchStartCompleter;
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
    _voiceRecorder = widget.startVoiceRecording == null
        ? SimpleVoiceRecordingService()
        : null;
    _speechService = widget.speechService ?? SpeechControllerService();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (!_responsiveLayoutInitialized) {
      _loaderExpanded = size.width >= 280 && size.height >= 640;
      _responsiveLayoutInitialized = true;
    } else if (size.width < 280 || size.height < 640) {
      // A rotation or split-screen resize must never leave the editor
      // consuming the reader area on a compact viewport.
      _loaderExpanded = false;
    }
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

  bool get _scriptControlsLocked =>
      _voiceRecording ||
      _voiceStarting ||
      _voiceStopping ||
      _session.isListening ||
      _voiceMatchStarting;

  void _selectHighlightStyle(_SimpleReadingHighlightStyle style) {
    if (_highlightStyle == style || !mounted) return;
    final resume = _running;
    if (resume) _pause();
    // A remaining duration belongs to the previous mode's unit (one word or
    // a phrase group). Recalculate from the current cursor after mode changes.
    _remainingWordDuration = null;
    if (style == _SimpleReadingHighlightStyle.line) _lastLineStyleLine = null;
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
    try {
      final injectedPicker = widget.pickTextFile;
      String? path;
      if (injectedPicker != null) {
        path = await injectedPicker();
        if (!mounted || path == null) return;
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ScriptLoaderService.supportedTextExtensions,
        );
        if (!mounted || result == null || result.files.isEmpty) return;
        path = result.files.first.path;
      }
      if (!mounted) return;
      if (path == null || path.isEmpty) {
        _session.setStatusMessage('Could not access the selected text file.');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access the selected text file.')),
        );
        return;
      }

      if (!await File(path).exists()) {
        _session.setStatusMessage('The selected text file is no longer available.');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The selected text file is no longer available.')),
        );
        return;
      }
      _pause();
      _remainingWordDuration = null;
      await _session.loadScriptFromPath(path);
      if (!mounted) return;
      if (_session.tokens.isEmpty) {
        _editor.text = _session.lastScriptText;
        _lastLineStyleLine = null;
        setState(() {
          _hasStartedCurrentScript = false;
          _loaderExpanded = true;
        });
        const message = 'The selected file does not contain readable text.';
        _session.setStatusMessage(message);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(message)),
        );
        return;
      }
      _editor.text = _session.lastScriptText;
      _lastLineStyleLine = null;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      setState(() {
        _hasStartedCurrentScript = false;
        _loaderExpanded = false;
      });
      if (_session.settings.autoScrollEnabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _start());
      }
    } catch (error) {
      if (!mounted) return;
      _session.setStatusMessage('Could not open the selected text file: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the selected text file.')),
      );
    }
  }

  Future<void> _formatScriptForSpeaking() async {
    if (_editor.text.trim().isEmpty) return;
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
    if (_editor.text.trim().isEmpty) {
      _session.setStatusMessage('Enter or import a script before loading.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter or import a script before loading.')),
      );
      return;
    }
    _pause();
    _remainingWordDuration = null;
    await _session.loadScriptFromText(_editor.text);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    _lastLineStyleLine = null;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _hasStartedCurrentScript = false;
      _loaderExpanded = false;
    });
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

    final stepWordCount = _highlightStyle == _SimpleReadingHighlightStyle.phrase
        ? SpeechTimingProfileService.phraseWordCount(
            tokens: _session.tokens,
            index: _session.currentIndex,
            requestedWordCount: 3,
          )
        : 1;
    final duration = _remainingWordDuration ??
        SpeechTimingProfileService.durationForWpmGroup(
          tokens: _session.tokens,
          index: _session.currentIndex,
          wordsPerMinute: _session.settings.readingSpeedWpm,
          requestedWordCount: stepWordCount,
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

      if (_session.currentIndex + stepWordCount >= _session.tokens.length) {
        _finishReadingNaturally();
        return;
      }
      // Word and Line advance one token at a time; Phrase advances as a
      // complete group so its three highlighted words share one dwell window.
      // Simple Reading remains speed-driven even if another reader mode uses
      // Voice Matching progression.
      _session.jumpToIndex(_session.currentIndex + stepWordCount);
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
      const message =
          'Voice Match paused: the script language was not identified confidently.';
      _session.setListeningState(false, status: message);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(message)),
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
        final previousConfirmedIndex = _session.confirmedIndex;
        _session.onSpeechTranscript(text, isFinal: isFinal);
        if (isFinal &&
            _session.confirmedIndex > previousConfirmedIndex &&
            !_hasStartedCurrentScript) {
          setState(() => _hasStartedCurrentScript = true);
        }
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_speechRecovery.pauseMessage)),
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(status)),
          );
        }
      },
    );

    if (!started && mounted && _session.isListening) {
      final previousStatus = _session.statusMessage;
      final message = previousStatus.startsWith('Starting')
          ? 'Voice Match is unavailable. Check the speech service and the installed language pack.'
          : previousStatus;
      _session.setListeningState(false, status: message);
      unawaited(_speechService.stopListening());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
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
      _remainingWordDuration = null;
      await _session.loadScriptFromText(_editor.text);
      if (!mounted) return;
      _editor.text = _session.lastScriptText;
      _lastLineStyleLine = null;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      setState(() {
        _hasStartedCurrentScript = false;
        _loaderExpanded = false;
      });
    }
    if (!mounted) return;
    if (_session.tokens.isEmpty) {
      _session.setStatusMessage('Paste or load a script before starting Voice Match.');
      return;
    }
    if (_loaderExpanded) setState(() => _loaderExpanded = false);

    setState(() => _voiceMatchStarting = true);
    final startCompleter = Completer<void>();
    _voiceMatchStartCompleter = startCompleter;
    try {
      final permission = await _requestMicrophonePermission();
      if (!mounted) return;
      if (!permission.isGranted) {
        final permanentlyBlocked =
            permission.isPermanentlyDenied || permission.isRestricted;
        final message = permanentlyBlocked
            ? 'Microphone access is blocked. Open Android Settings to allow it.'
            : 'Microphone permission is required for Voice Match.';
        _session.setStatusMessage(message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            action: permanentlyBlocked
                ? SnackBarAction(
                    label: 'Open Settings',
                    onPressed: () => unawaited(_openMicrophoneSettings()),
                  )
                : null,
          ),
        );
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
    } catch (error) {
      if (mounted) {
        final message = 'Voice Match could not start: $error';
        _session.setListeningState(false, status: message);
        unawaited(_speechService.stopListening());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } finally {
      if (!startCompleter.isCompleted) startCompleter.complete();
      if (identical(_voiceMatchStartCompleter, startCompleter)) {
        _voiceMatchStartCompleter = null;
      }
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
        _session.tokens.isEmpty) {
      return;
    }
    setState(() => _voiceStarting = true);
    final startCompleter = Completer<void>();
    _voiceStartCompleter = startCompleter;
    try {
      final permission = await _requestMicrophonePermission();
      if (!mounted) return;
      if (!permission.isGranted) {
        final permanentlyBlocked =
            permission.isPermanentlyDenied || permission.isRestricted;
        final message = permanentlyBlocked
            ? 'Microphone access is blocked. Open Android Settings to allow it.'
            : 'Microphone permission is needed to record your voice. Allow access to continue.';
        _session.setStatusMessage(message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            action: permanentlyBlocked
                ? SnackBarAction(
                    label: 'Open Settings',
                    onPressed: () => unawaited(_openMicrophoneSettings()),
                  )
                : null,
          ),
        );
        return;
      }
      final startRecorder = widget.startVoiceRecording;
      if (startRecorder != null) {
        await startRecorder();
      } else {
        await _voiceRecorder!.start();
      }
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
      final saveRecorder = widget.stopAndSaveVoiceRecording;
      final file = saveRecorder != null
          ? await saveRecorder()
          : await _voiceRecorder!.stopAndSave();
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
    final recorder = _voiceRecorder;
    if (recorder != null) await recorder.dispose();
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
    final lineLayoutChanged =
        previous.fontSize != nextSettings.fontSize ||
        previous.lineHeight != nextSettings.lineHeight ||
        previous.fontWeight != nextSettings.fontWeight ||
        previous.focusAnchorAuto != nextSettings.focusAnchorAuto ||
        previous.focusAnchorPosition != nextSettings.focusAnchorPosition ||
        previous.focusLineMode != nextSettings.focusLineMode;
    if (lineLayoutChanged) _lastLineStyleLine = null;
    final cadenceChanged =
        previous.readingSpeedWpm != nextSettings.readingSpeedWpm ||
            previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
            previous.timingProfileId != nextSettings.timingProfileId;
    final restart = _running &&
        (previous.focusLineMode != nextSettings.focusLineMode ||
            previous.progressionMode != nextSettings.progressionMode ||
            cadenceChanged);
    if (restart) _pause();
    // A paused word's remaining duration was calculated at the previous WPM.
    // Discard it even when Auto Play is currently paused.
    if (cadenceChanged) _remainingWordDuration = null;
    await _session.updateSettings(nextSettings);
    if (!mounted) return;
    if (stopSpeechForSettings &&
        nextSettings.progressionMode == ReaderProgressionMode.voiceMatching) {
      _speechRecovery.reset();
      _session.setListeningState(true, status: 'Restarting Voice Match…');
      await _startVoiceMatchListening();
    }
    // autoScrollEnabled controls automatic start after restore/load only.
    // A user-started Auto Play session must keep running when its speed changes.
    if (restart) {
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
        simpleReadingMode: true,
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
      unawaited(_speechService.stopListening());
    }
    unawaited(_disposeVoiceRecorder());
    if (widget.session == null) _session.dispose();
    _editor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _buildLineHighlightText(BuildContext context) {
    final tokens = _session.tokens;
    final activeLine = tokens
        .takeWhile((token) => token.index <= _session.currentIndex)
        .fold<int>(0, (line, token) => line + token.lineBreaksBefore);
    final spans = <TextSpan>[];
    var line = 0;
    var charOffset = 0;
    var activeWordOffset = 0;

    for (final token in tokens) {
      if (token.lineBreaksBefore > 0) {
        spans.add(TextSpan(text: '\n' * token.lineBreaksBefore));
        line += token.lineBreaksBefore;
        charOffset += token.lineBreaksBefore;
      }
      if (token.index == _session.currentIndex) activeWordOffset = charOffset;
      final isActiveLine = line == activeLine;
      spans.add(
        TextSpan(
          text: '${token.rawText} ',
          style: TextStyle(
            color: isActiveLine
                ? const Color(0xFFFFD779)
                : token.index < _session.currentIndex
                    ? const Color(0xFF77777E)
                    : const Color(0xFFBEBEC4),
            backgroundColor:
                isActiveLine ? const Color(0x334A3B22) : Colors.transparent,
            fontSize: _session.settings.fontSize,
            height: _session.settings.lineHeight,
            fontWeight: isActiveLine
                ? FontWeight.w700
                : _fontWeightFor(_session.settings.fontWeight),
          ),
        ),
      );
      charOffset += token.rawText.length + 1;
    }
    final text = TextSpan(children: spans);
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final lineTextScale = textScaler.scale(24);
        if (_lastLineStyleLine != activeLine ||
            _lastLineStyleWidth != constraints.maxWidth ||
            _lastLineStyleHeight != constraints.maxHeight ||
            _lastLineStyleTextScale != lineTextScale ||
            _lastLineStyleFocusPosition !=
                _session.settings.focusAnchorPosition ||
            _lastLineStyleFocusAuto != _session.settings.focusAnchorAuto) {
          _lastLineStyleLine = activeLine;
          _lastLineStyleWidth = constraints.maxWidth;
          _lastLineStyleHeight = constraints.maxHeight;
          _lastLineStyleTextScale = lineTextScale;
          _lastLineStyleFocusPosition = _session.settings.focusAnchorPosition;
          _lastLineStyleFocusAuto = _session.settings.focusAnchorAuto;
          final painter = TextPainter(
            text: text,
            textDirection: Directionality.of(context),
            textScaler: textScaler,
          )..layout(maxWidth: constraints.maxWidth - 28);
          final caret = painter.getOffsetForCaret(
            TextPosition(offset: activeWordOffset),
            Rect.zero,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (!_scroll.hasClients ||
                !_scroll.position.hasContentDimensions ||
                (_scroll.position.maxScrollExtent <= 0 &&
                    painter.height + 240 > constraints.maxHeight + 1)) {
              // The first layout can build the text before ScrollPosition has
              // published its content dimensions. Retry after a fresh frame;
              // otherwise the cached line would suppress the required scroll.
              if (_lineScrollLayoutRetries < 2) {
                _lineScrollLayoutRetries++;
                _lastLineStyleLine = null;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() {});
                });
              }
              return;
            }
            _lineScrollLayoutRetries = 0;
            final focusPosition = _session.settings.focusAnchorAuto
                ? 0.42
                : _session.settings.focusAnchorPosition
                    .clamp(0.15, 0.80)
                    .toDouble();
            // Content starts 120dp below the scroll origin. Align the active
            // caret to the configured fraction of the visible viewport.
            final target = (caret.dy + 120 -
                    _scroll.position.viewportDimension * focusPosition)
                .clamp(
                  _scroll.position.minScrollExtent,
                  _scroll.position.maxScrollExtent,
                )
                .toDouble();
            if ((target - _scroll.offset).abs() < 2) return;
            _scroll.animateTo(
              target,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOutCubic,
            );
          });
        }
        return SingleChildScrollView(
          key: const ValueKey('simple-reading-line-scroll-view'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(14, 120, 14, 120),
          child: RichText(
            text: text,
            textAlign: TextAlign.start,
            textScaler: textScaler,
          ),
        );
      },
    );
  }

  Widget _buildLoaderPanel() => Container(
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
                    readOnly: _scriptControlsLocked,
                    controller: _editor,
                    onChanged: (_) {
                      if (mounted) setState(() {});
                    },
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
                          key: const ValueKey('simple-reading-gallery-text'),
                          label: 'Gallery Text',
                          icon: Icons.description_outlined,
                          onPressed: _scriptControlsLocked ? null : _pick,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _LoaderAction(
                          key: const ValueKey('simple-reading-format-script'),
                          label: 'Ag Format',
                          icon: Icons.auto_fix_high_rounded,
                          onPressed: _editor.text.trim().isEmpty ||
                                  _scriptControlsLocked
                              ? null
                              : _formatScriptForSpeaking,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _LoaderAction(
                          key: const ValueKey('simple-reading-load-script'),
                          label: 'Load to Screen',
                          icon: Icons.menu_book_rounded,
                          isPrimary: true,
                          onPressed: _editor.text.trim().isEmpty ||
                                  _scriptControlsLocked
                              ? null
                              : _load,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

  Widget _buildLoader({bool compact = false}) {
    if (compact) return const SizedBox.shrink();
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: _loaderExpanded
          ? _buildLoaderPanel()
          : const SizedBox(key: ValueKey('simple-reading-loader-collapsed')),
    );
  }

  Widget _buildStyleSelector({bool compact = false}) {
    final lineSelected = _highlightStyle == _SimpleReadingHighlightStyle.line;
    final phraseSelected = _highlightStyle == _SimpleReadingHighlightStyle.phrase;
    final wordSelected = _highlightStyle == _SimpleReadingHighlightStyle.word;
    return GestureDetector(
      key: const ValueKey('simple-reading-style-selector'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        final modes = _SimpleReadingHighlightStyle.values;
        final current = modes.indexOf(_highlightStyle);
        if (velocity < -80) {
          _selectHighlightStyle(modes[(current + 1) % modes.length]);
        } else if (velocity > 80) {
          _selectHighlightStyle(modes[(current - 1 + modes.length) % modes.length]);
        }
      },
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.only(top: compact ? 4 : 8),
        padding: EdgeInsets.fromLTRB(6, compact ? 4 : 7, 6, compact ? 4 : 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181A),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF38383D)),
        ),
        child: Row(
          children: [
            Expanded(child: OutlinedButton(
              key: const ValueKey('simple-reading-style-line'),
              onPressed: () => _selectHighlightStyle(_SimpleReadingHighlightStyle.line),
              style: _styleButtonStyle(lineSelected, compact: compact),
              child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Style 1 (Line)', maxLines: 1)),
            )),
            const SizedBox(width: 4),
            Expanded(child: OutlinedButton(
              key: const ValueKey('simple-reading-style-phrase'),
              onPressed: () => _selectHighlightStyle(_SimpleReadingHighlightStyle.phrase),
              style: _styleButtonStyle(phraseSelected, compact: compact),
              child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Style 2 (Phrase)', maxLines: 1)),
            )),
            const SizedBox(width: 4),
            Expanded(child: OutlinedButton(
              key: const ValueKey('simple-reading-style-word'),
              onPressed: () => _selectHighlightStyle(_SimpleReadingHighlightStyle.word),
              style: _styleButtonStyle(wordSelected, compact: compact),
              child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Style 3 (Word)', maxLines: 1)),
            )),
          ],
        ),
      ),
    );
  }
  ButtonStyle _styleButtonStyle(bool selected, {bool compact = false}) =>
      ButtonStyle(
        minimumSize: WidgetStatePropertyAll<Size>(
          Size(0, compact ? 36 : 48),
        ),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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

  Widget _buildDPadArrow({
    required String controlKey,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) => SizedBox(
        width: 48,
        height: 48,
        child: ClipOval(
          child: IconButton(
            key: ValueKey(controlKey),
            tooltip: tooltip,
            onPressed: onPressed,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
            icon: Icon(icon, color: Colors.white),
          ),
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
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4)),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-up',
                  tooltip:
                      'Increase reading speed · ${_session.settings.readingSpeedWpm} WPM',
                  icon: Icons.keyboard_arrow_up_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      readingSpeedWpm: (_session.settings.readingSpeedWpm + 5)
                          .clamp(80, 190).toInt(),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-down',
                  tooltip:
                      'Decrease reading speed · ${_session.settings.readingSpeedWpm} WPM',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      readingSpeedWpm: (_session.settings.readingSpeedWpm - 5)
                          .clamp(80, 190).toInt(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-left',
                  tooltip:
                      'Decrease font size · ${_session.settings.fontSize.toStringAsFixed(0)}',
                  icon: Icons.keyboard_arrow_left_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      fontSize: (_session.settings.fontSize - 1)
                          .clamp(16.0, 42.0).toDouble(),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 44,
                child: _buildDPadArrow(
                  controlKey: 'simple-reading-dpad-right',
                  tooltip:
                      'Increase font size · ${_session.settings.fontSize.toStringAsFixed(0)}',
                  icon: Icons.keyboard_arrow_right_rounded,
                  onPressed: () => _onSettingsChanged(
                    _session.settings.copyWith(
                      fontSize: (_session.settings.fontSize + 1)
                          .clamp(16.0, 42.0).toDouble(),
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
                    child: Semantics(
                      button: true,
                      label: _running ? 'Pause Auto Play' : 'Start Auto Play',
                      child: Material(
                        color: const Color(0xFF3B321C),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _session.tokens.isEmpty || _session.isListening ||
                                  _voiceMatchStarting
                              ? null
                              : _running
                                  ? _pause
                                  : _start,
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
                  : _voiceRecording
                      ? 'Stop and save recording'
                      : 'Start voice recording',
          child: Semantics(
          button: true,
          label: _voiceStarting
              ? 'Starting voice recording'
              : _voiceStopping
                  ? 'Saving voice recording'
                  : _voiceRecording
                      ? 'Stop and save voice recording'
                      : 'Start voice recording',
          child: Material(
            color: const Color(0xFFE83F43),
            shape: const CircleBorder(),
            elevation: 6,
            shadowColor: const Color(0x88FF4A4A),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _session.tokens.isEmpty || _voiceStarting || _voiceStopping ||
                      _session.isListening || _voiceMatchStarting
                  ? null
                  : _voiceRecording
                      ? () => _stopVoiceRecording()
                      : _startVoiceRecording,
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
        ),
      );

  Widget _buildFooter() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildRecordAction(),
          const SizedBox(width: 14),
          _buildDPad(),
        ],
      );

  Future<void> _handleBack() async {
    if (_backHandling) return;
    _backHandling = true;
    try {
      final recordingStart = _voiceStartCompleter;
      if (recordingStart != null) await recordingStart.future;
      if (!mounted) return;
      final voiceMatchStart = _voiceMatchStartCompleter;
      if (voiceMatchStart != null) await voiceMatchStart.future;
      if (!mounted) return;
      _pause();

      final pendingStop = _voiceStopFuture;
      if (pendingStop != null && !await pendingStop) return;
      if (_voiceRecording &&
          !await _stopVoiceRecording(showSavedMessage: false)) {
        return;
      }
      if (_session.isListening) {
        _session.setListeningState(false, status: 'Voice Match stopped');
        await _speechService.stopListening();
      }
      if (mounted) await Navigator.of(context).maybePop();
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

  Widget _buildHeader() => SizedBox(
        height: 52,
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('simple-reading-back'),
              tooltip: 'Back',
              onPressed: _handleBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: const Text(
                  'Teleprompter\nRecorder',
                  maxLines: 2,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: 1.05,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('simple-reading-voice-match'),
              tooltip: _session.isListening ? 'Pause Voice Match' : 'Start Voice Match',
              onPressed: _voiceRecording || _voiceStarting || _voiceStopping ||
                      _voiceMatchStarting || _session.tokens.isEmpty
                  ? null
                  : _toggleVoiceMatch,
              icon: Icon(
                _session.isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                color: _session.isListening ? const Color(0xFFFF6B6B) : Colors.white,
              ),
            ),
            IconButton(
              key: const ValueKey('simple-reading-settings'),
              tooltip: 'Settings',
              onPressed: _voiceStarting || _voiceStopping || _voiceMatchStarting
                  ? null
                  : _settings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
      );

  Widget _buildTimerDisplay() => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            key: const ValueKey('simple-reading-recording-timer'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _voiceRecording
                      ? const Color(0xFFFF4A4A)
                      : const Color(0xFF686870),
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
        ),
      );

  Widget _buildLoaderToggle() => SizedBox(
        height: 48,
        child: IconButton(
          key: const ValueKey('simple-reading-loader-toggle'),
          tooltip: _loaderExpanded ? 'Collapse script loader' : 'Expand script loader',
          onPressed: () => setState(() => _loaderExpanded = !_loaderExpanded),
          icon: Icon(
            _loaderExpanded
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: const Color(0xFFBDBDC3),
            size: 24,
          ),
        ),
      );

  Widget _buildScriptSurface() => Container(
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
                          : _highlightStyle == _SimpleReadingHighlightStyle.word
                              ? ScrollingScriptView(
                                  tokens: _session.tokens,
                                  currentIndex: _session.currentIndex,
                                  settings: _session.settings.copyWith(
                                    focusLineMode: true,
                                    focusLineCount: 1,
                                    focusWordCount: 1,
                                  ),
                                  onTapWord: _jumpToWord,
                                )
                              : _highlightStyle == _SimpleReadingHighlightStyle.line
                              ? _buildLineHighlightText(context)
                              : ScrollingScriptView(
                                  tokens: _session.tokens,
                                  currentIndex: _session.currentIndex,
                                  settings: _session.settings.copyWith(
                                    focusLineMode: true,
                                    focusLineCount: 1,
                                    focusWordCount: 3,
                                  ),
                                  highlightFollowingWords: true,
                                  onTapWord: _jumpToWord,
                                ),
                    ),
                  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) {
      final compactHeight = MediaQuery.sizeOf(context).height < 440;
      return Scaffold(
        backgroundColor: const Color(0xFF0D0D0F),
        appBar: null,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Column(
              children: [
                _buildHeader(),
                if (compactHeight)
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(child: _buildTimerDisplay()),
                        SizedBox(width: 48, child: _buildLoaderToggle()),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: _buildTimerDisplay(),
                        ),
                        _buildLoaderToggle(),
                      ],
                    ),
                  ),
                _buildLoader(compact: compactHeight),
                if (compactHeight)
                  Expanded(
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            if (_session.tokens.isNotEmpty)
                              _buildStyleSelector(compact: true),
                            const SizedBox(height: 4),
                            Expanded(child: _buildScriptSurface()),
                          ],
                        ),
                        if (_loaderExpanded)
                          Positioned(
                            top: 4,
                            left: 0,
                            right: 0,
                            child: Material(
                              color: const Color(0xFF101014),
                              elevation: 12,
                              borderRadius: BorderRadius.circular(20),
                              child: ConstrainedBox(
                                key: const ValueKey('simple-reading-landscape-loader-viewport'),
                                constraints: const BoxConstraints(maxHeight: 136),
                                child: SingleChildScrollView(
                                  physics: const ClampingScrollPhysics(),
                                  child: _buildLoaderPanel(),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                else ...[
                  if (_session.tokens.isNotEmpty) _buildStyleSelector(),
                  const SizedBox(height: 8),
                  Expanded(child: _buildScriptSurface()),
                ],
                Padding(
                  padding: EdgeInsets.only(
                    top: compactHeight ? 4 : 8,
                  ),
                  child: _buildFooter(),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _hasStartedCurrentScript || !widget.showBannerAd
            ? null
            : const ConsentedBannerAd(),
      );
    },
  );
}

class _LoaderAction extends StatelessWidget {
  const _LoaderAction({
    super.key,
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
        height: 44,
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
