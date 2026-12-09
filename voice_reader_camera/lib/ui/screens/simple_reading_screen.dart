import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controllers/reader_session_controller.dart';
import '../../services/app_ads_service.dart';
import '../../services/simple_voice_recording_service.dart';
import '../../models/reader_settings.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/simple_reading_script_view.dart';

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({super.key});
  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver {
  final ReaderSessionController _session = ReaderSessionController();
  final TextEditingController _editor = TextEditingController();
  Timer? _timer;
  Stopwatch? _wordStopwatch;
  Duration? _activeWordDuration;
  Duration? _remainingWordDuration;
  bool _running = false;
  bool _resumeAfterBackground = false;
  bool _hasStartedCurrentScript = false;
  final SimpleVoiceRecordingService _voiceRecorder =
      SimpleVoiceRecordingService();
  bool _voiceRecording = false;
  bool _voiceStarting = false;
  bool _voiceStopping = false;
  bool _appIsActive = true;
  Timer? _voiceTicker;
  Stopwatch? _voiceStopwatch;
  Duration _voiceElapsed = Duration.zero;
  Completer<void>? _voiceStartCompleter;
  Future<bool>? _voiceStopFuture;
  SimpleReadingHighlightStyle _highlightStyle =
      SimpleReadingHighlightStyle.fadeLine;

  void _selectHighlightStyle(SimpleReadingHighlightStyle style) {
    if (_highlightStyle == style || !mounted) return;
    // Style changes are presentation-only: preserve the current token and timer.
    setState(() => _highlightStyle = style);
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
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _resumeAfterBackground = _running;
      _pause();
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
    setState(() => _hasStartedCurrentScript = false);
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
    setState(() => _hasStartedCurrentScript = false);
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _start() {
    if (_session.tokens.isEmpty || _running) return;
    setState(() {
      _running = true;
      _hasStartedCurrentScript = true;
    });
    // Both Simple Reading styles use the existing word-timing engine. Their
    // difference is only visual; neither starts a camera or speech matcher.
    _scheduleFocusWord();
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    final stopwatch = _wordStopwatch;
    final activeDuration = _activeWordDuration;
    if (stopwatch != null &&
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
    final resume = _running;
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

  Future<void> _startVoiceRecording() async {
    if (_voiceRecording || _voiceStarting || _session.tokens.isEmpty) return;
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
    final restart = _running &&
        (previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
            previous.timingProfileId != nextSettings.timingProfileId ||
            previous.autoScrollEnabled != nextSettings.autoScrollEnabled);
    if (restart) {
      _pause();
      if (previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
          previous.timingProfileId != nextSettings.timingProfileId) {
        _remainingWordDuration = null;
      }
    }
    await _session.updateSettings(nextSettings);
    if (!mounted) return;
    if (restart && nextSettings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
  }

  void _settings() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: const Color(0xFF1D232E),
        builder: (_) => AnimatedBuilder(
          animation: _session,
          builder: (context, _) => _SimpleReadingSettingsSheet(
            settings: _session.settings,
            onChanged: _onSettingsChanged,
          ),
        ),
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _wordStopwatch?.stop();
    _voiceTicker?.cancel();
    unawaited(_disposeVoiceRecorder());
    _session.dispose();
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) => Scaffold(
      backgroundColor: const Color(0xFF11141C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11141C),
        foregroundColor: const Color(0xFFF4F5F7),
        elevation: 0,
        title: const Text(
          'Simple Reading',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Reading settings',
            onPressed: _settings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF171B25),
              Color(0xFF11141C),
              Color(0xFF0B0E14),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final readingHeight =
                  (constraints.maxHeight * 0.42).clamp(210.0, 360.0).toDouble();
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xCC242A35),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0x66FFFFFF),
                      width: 1,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Script Editor / स्क्रिप्ट डालें',
                              style: TextStyle(
                                color: Color(0xFFCFD5DF),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            _session.tokens.isEmpty
                                ? 'Not loaded'
                                : '${_session.tokens.length} words',
                            style: const TextStyle(
                              color: Color(0xFF98A2B3),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey('simple-reading-script-editor'),
                        readOnly: _voiceRecording || _voiceStarting,
                        controller: _editor,
                        minLines: 2,
                        maxLines: 3,
                        style: TextStyle(
                          color: const Color(0xFFF4F5F7),
                          fontFamily: 'sans-serif',
                          fontSize:
                              _session.settings.fontSize.clamp(16, 22).toDouble(),
                          height: _session.settings.lineHeight,
                          fontWeight:
                              _fontWeightFor(_session.settings.fontWeight),
                        ),
                        decoration: InputDecoration(
                          hintText: 'यहाँ अपना टेक्स्ट लिखें या पेस्ट करें…',
                          hintStyle: const TextStyle(
                            color: Color(0xFF9AA3B2),
                            fontSize: 15,
                          ),
                          filled: true,
                          fillColor: const Color(0x552D3441),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0x558B96A8),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0x558B96A8),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5C16D),
                              width: 1.3,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _voiceRecording || _voiceStarting
                                  ? null
                                  : _pick,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFE3E7ED),
                                side: const BorderSide(
                                  color: Color(0x778B96A8),
                                ),
                                minimumSize: const Size(0, 46),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                              ),
                              icon: const Icon(Icons.file_open_rounded, size: 17),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Open text'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _editor.text.trim().isEmpty ||
                                      _voiceRecording ||
                                      _voiceStarting
                                  ? null
                                  : _formatScriptForSpeaking,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFE3E7ED),
                                side: const BorderSide(
                                  color: Color(0x778B96A8),
                                ),
                                minimumSize: const Size(0, 46),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                              ),
                              icon: const Icon(Icons.text_format_rounded, size: 17),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Format'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: FilledButton.icon(
                              key: const ValueKey('simple-reading-load'),
                              onPressed: _voiceRecording || _voiceStarting
                                  ? null
                                  : _load,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF94743A),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 46),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                              ),
                              icon: const Icon(Icons.upload_rounded, size: 17),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Load to Screen'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                child: Column(
                  children: [
                    const Text(
                      'SWIPE TO SWITCH READING STYLE',
                      style: TextStyle(
                        color: Color(0xFF9099A8),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SimpleReadingStyleSelector(
                      selectedStyle: _highlightStyle,
                      onChanged: _selectHighlightStyle,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: readingHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x99202731),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0x77919BAA),
                          width: 1,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x55000000),
                            blurRadius: 16,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: SimpleReadingScriptView(
                        key: const ValueKey('simple-reading-script-viewport'),
                        tokens: _session.tokens,
                        currentIndex: _session.currentIndex,
                        settings: _session.settings,
                        highlightStyle: _highlightStyle,
                        onTapWord: _jumpToWord,
                        onSwipeStyle: _selectHighlightStyle,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Speed',
                          style: TextStyle(
                            color: Color(0xFFB9C1CC),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_session.settings.autoScrollSpeed.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Color(0xFFFFE5A5),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Decrease reading speed',
                          visualDensity: VisualDensity.compact,
                          color: const Color(0xFFE1E5EB),
                          onPressed: () => _onSettingsChanged(
                            _session.settings.copyWith(
                              autoScrollSpeed:
                                  (_session.settings.autoScrollSpeed - 5)
                                      .clamp(5, 100)
                                      .toDouble(),
                            ),
                          ),
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                        ),
                        IconButton(
                          tooltip: 'Increase reading speed',
                          visualDensity: VisualDensity.compact,
                          color: const Color(0xFFE1E5EB),
                          onPressed: () => _onSettingsChanged(
                            _session.settings.copyWith(
                              autoScrollSpeed:
                                  (_session.settings.autoScrollSpeed + 5)
                                      .clamp(5, 100)
                                      .toDouble(),
                            ),
                          ),
                          icon: const Icon(Icons.add_circle_outline_rounded),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _session.tokens.isEmpty
                                ? null
                                : _running
                                    ? _pause
                                    : _start,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFD3A83F),
                              foregroundColor: const Color(0xFF17191E),
                              minimumSize: const Size(0, 52),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: Icon(
                              _running
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(_running ? 'Pause' : 'Auto Play'),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _session.tokens.isEmpty ||
                                    _voiceStarting ||
                                    _voiceStopping
                                ? null
                                : _voiceRecording
                                    ? () => _stopVoiceRecording()
                                    : _startVoiceRecording,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _voiceRecording
                                  ? const Color(0xFFFF9898)
                                  : const Color(0xFFF0F2F5),
                              side: BorderSide(
                                color: _voiceRecording
                                    ? const Color(0xFFE76565)
                                    : const Color(0xFF7D8898),
                              ),
                              minimumSize: const Size(0, 52),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            icon: Icon(
                              _voiceRecording
                                  ? Icons.stop_circle_rounded
                                  : Icons.mic_none_rounded,
                            ),
                            label: Text(
                              _voiceStarting
                                  ? 'Starting…'
                                  : _voiceStopping
                                      ? 'Saving…'
                                      : _voiceRecording
                                          ? 'Stop & Save'
                                          : 'Record Voice',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    if (_voiceRecording)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.fiber_manual_record,
                            color: Colors.redAccent,
                            size: 12,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Audio recording • ${_formatVoiceDuration(_voiceElapsed)}',
                            style: const TextStyle(
                              color: Color(0xFFFFC7C7),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'Local audio recording • separate from text scrolling',
                        style: TextStyle(
                          color: const Color(0xFF9AA3B2)
                              .withValues(alpha: 0.88),
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _hasStartedCurrentScript
          ? null
          : const ConsentedBannerAd(),
    ),
  );
}

class _SimpleReadingSettingsSheet extends StatelessWidget {
  const _SimpleReadingSettingsSheet({
    required this.settings,
    required this.onChanged,
  });

  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final timingProfile = SpeechTimingProfileService.isKnownProfile(
      settings.timingProfileId,
    )
        ? settings.timingProfileId
        : SpeechTimingProfileService.none;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Simple Reading Settings',
              style: TextStyle(
                color: Color(0xFFF4F5F7),
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Text size',
                    style: TextStyle(color: Color(0xFFD8DEE8)),
                  ),
                ),
                Text(
                  '${settings.fontSize.round()}',
                  style: const TextStyle(
                    color: Color(0xFFFFE2A0),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Slider(
              min: 16,
              max: 42,
              divisions: 26,
              value: settings.fontSize.clamp(16, 42).toDouble(),
              onChanged: (value) =>
                  onChanged(settings.copyWith(fontSize: value)),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Line spacing',
                    style: TextStyle(color: Color(0xFFD8DEE8)),
                  ),
                ),
                Text(
                  '${settings.lineHeight.toStringAsFixed(1)}×',
                  style: const TextStyle(
                    color: Color(0xFFFFE2A0),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Slider(
              min: 1.1,
              max: 2.2,
              divisions: 11,
              value: settings.lineHeight.clamp(1.1, 2.2).toDouble(),
              onChanged: (value) =>
                  onChanged(settings.copyWith(lineHeight: value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-play after loading',
                style: TextStyle(color: Color(0xFFE1E5EB)),
              ),
              subtitle: const Text(
                'Start timed reading when a script is loaded',
                style: TextStyle(color: Color(0xFF9DA7B5), fontSize: 12),
              ),
              value: settings.autoScrollEnabled,
              onChanged: (value) => onChanged(
                settings.copyWith(autoScrollEnabled: value),
              ),
              activeThumbColor: const Color(0xFFE8C36E),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<ReaderFontWeight>(
              initialValue: settings.fontWeight,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Font weight',
                labelStyle: TextStyle(color: Color(0xFFBFC7D3)),
                prefixIcon: Icon(Icons.format_bold, color: Color(0xFFBFC7D3)),
              ),
              dropdownColor: const Color(0xFF252C38),
              style: const TextStyle(color: Color(0xFFF2F4F7)),
              items: ReaderFontWeight.values
                  .map(
                    (weight) => DropdownMenuItem(
                      value: weight,
                      child: Text(
                        weight.name[0].toUpperCase() + weight.name.substring(1),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (weight) {
                if (weight != null) {
                  onChanged(settings.copyWith(fontWeight: weight));
                }
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: timingProfile,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Reading pace profile',
                labelStyle: TextStyle(color: Color(0xFFBFC7D3)),
                prefixIcon:
                    Icon(Icons.timeline_rounded, color: Color(0xFFBFC7D3)),
              ),
              dropdownColor: const Color(0xFF252C38),
              style: const TextStyle(color: Color(0xFFF2F4F7)),
              items: [
                const DropdownMenuItem<String>(
                  value: SpeechTimingProfileService.none,
                  child: Text('Manual speed'),
                ),
                ...SpeechTimingProfileService.patterns.map(
                  (pattern) => DropdownMenuItem<String>(
                    value: pattern.id,
                    child: Text(
                      pattern.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(settings.copyWith(timingProfileId: value));
                }
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'The two highlight styles use the same timed reading engine. '
              'Choose their appearance on the reading screen; these settings '
              'only change text and pacing.',
              style: TextStyle(
                color: Color(0xFF9DA7B5),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
