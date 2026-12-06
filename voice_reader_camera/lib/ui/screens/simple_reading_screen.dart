import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../controllers/reader_session_controller.dart';
import '../../services/app_ads_service.dart';
import '../../services/simple_voice_recording_service.dart';
import '../../models/reader_settings.dart';
import '../../services/script_loader_service.dart';
import '../../services/speech_timing_profile_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({super.key});
  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final ReaderSessionController _session = ReaderSessionController();
  final TextEditingController _editor = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _timer;
  late final Ticker _normalScrollTicker;
  Duration? _lastNormalScrollFrame;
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
    _normalScrollTicker = createTicker(_tickNormalScroll);
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _resumeAfterBackground = _running;
      _pause();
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
    _editor.text = _session.lastScriptText;
    setState(() {});
    if (_session.settings.autoScrollEnabled && _session.tokens.isNotEmpty) {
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
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _start() {
    if (_session.tokens.isEmpty || _running) return;
    if (_session.settings.progressionMode != ReaderProgressionMode.speedAutoScroll) {
      _session.setStatusMessage(
        'Simple Reading uses timing-based auto-scroll. Voice Matching is available in Camera / Voice Reading.',
      );
      return;
    }
    if (!_session.settings.focusLineMode && !_scroll.hasClients) return;
    setState(() {
      _running = true;
      _hasStartedCurrentScript = true;
    });

    if (_session.settings.focusLineMode) {
      _scheduleFocusWord();
      return;
    }

    // Frame-aligned scrolling keeps the selected px/s speed stable when a
    // device misses frames; the old 40 ms timer updated at only 25 Hz.
    _lastNormalScrollFrame = null;
    _normalScrollTicker.start();
  }

  void _tickNormalScroll(Duration elapsed) {
    if (!mounted || !_running || !_scroll.hasClients) return;
    final previous = _lastNormalScrollFrame;
    _lastNormalScrollFrame = elapsed;
    if (previous == null) return;

    final deltaSeconds =
        (elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond;
    if (deltaSeconds <= 0) return;

    final position = _scroll.position;
    final next =
        position.pixels + (_session.settings.autoScrollSpeed * deltaSeconds);
    if (next >= position.maxScrollExtent) {
      _scroll.jumpTo(position.maxScrollExtent);
      _normalScrollTicker.stop();
      _finishReadingNaturally();
    } else if (next > position.minScrollExtent) {
      _scroll.jumpTo(next);
    }
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    _normalScrollTicker.stop();
    _lastNormalScrollFrame = null;
    final stopwatch = _wordStopwatch;
    final activeDuration = _activeWordDuration;
    if (_session.settings.focusLineMode &&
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
      if (!_session.advanceByAutoScroll()) {
        _finishReadingNaturally();
        return;
      }
      _scheduleFocusWord();
    });
  }

  void _jumpToWord(int index) {
    final resume = _running && _session.settings.focusLineMode;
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
    _normalScrollTicker.stop();
    _lastNormalScrollFrame = null;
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

  Future<void> _startVoiceRecording() async {
    if (_voiceRecording || _voiceStarting || _session.tokens.isEmpty) return;
    setState(() => _voiceStarting = true);
    final startCompleter = Completer<void>();
    _voiceStartCompleter = startCompleter;
    try {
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
    _normalScrollTicker.dispose();
    _wordStopwatch?.stop();
    _voiceTicker?.cancel();
    unawaited(_disposeVoiceRecorder());
    _session.dispose();
    _editor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) => Scaffold(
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
                        child: Text(() {
                          final profile = SpeechTimingProfileService.patternFor(
                            _session.settings.timingProfileId,
                          );
                          if (!_session.settings.focusLineMode) {
                            return 'Scroll speed · ${_session.settings.autoScrollSpeed.toStringAsFixed(0)} px/s';
                          }
                          if (profile != null) {
                            return '${profile.label} · ${profile.startWpm}/${profile.middleWpm}/${profile.endWpm} WPM';
                          }
                          return 'Manual pace · ~${(_session.settings.autoScrollSpeed * 2).round()} WPM';
                        }()),
                      ),
                      if (!_session.settings.focusLineMode ||
                          SpeechTimingProfileService.patternFor(
                                _session.settings.timingProfileId,
                              ) ==
                              null) ...[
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
      bottomNavigationBar: _hasStartedCurrentScript
          ? null
          : const ConsentedBannerAd(),
    ),
  );
}
