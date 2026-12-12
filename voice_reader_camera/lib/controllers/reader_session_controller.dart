import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import '../models/reader_settings.dart';
import '../models/recording_session.dart';
import '../models/script_token.dart';
import '../services/local_app_storage.dart';
import '../services/script_loader_service.dart';
import '../services/strict_line_matcher_service.dart';
import '../services/voice_matcher_service.dart';
import '../services/script_language_detection_service.dart';
import '../utils/speech_locale_resolver.dart';

enum ReaderRemoteCommand {
  togglePlayback,
  play,
  pause,
  scrollUp,
  scrollDown,
}

class ReaderSessionController extends ChangeNotifier {
  /// One in-memory reading session shared by Simple Reading and Camera.
  /// It keeps the loaded script, settings and reading cursor in one place.
  static final ReaderSessionController shared = ReaderSessionController();

  ReaderSessionController({
    LocalAppStorage? localStorage,
    ScriptLanguageDetectionService? languageDetectionService,
  })  : _localStorage = localStorage ?? LocalAppStorage(),
        _scriptLanguageDetector =
            languageDetectionService ?? ScriptLanguageDetectionService();

  final ScriptLoaderService _scriptLoader = ScriptLoaderService();
  final LocalAppStorage _localStorage;
  final ScriptLanguageDetectionService _scriptLanguageDetector;
  final StrictLineMatcherService _strictLineMatcher = const StrictLineMatcherService();

  List<ScriptToken> _tokens = const [];
  int _currentIndex = 0;
  int _displayIndex = 0;
  bool _isLiveMatchPreview = false;
  bool _isListening = false;
  bool _isRecording = false;
  String _liveTranscript = '';
  String _statusMessage = 'Ready';
  String _lastScriptText = '';
  String _sourceScriptText = '';
  ReaderSettings _settings = const ReaderSettings();
  RecordingSession? _activeSession;
  bool _disposed = false;
  bool _initialized = false;
  int _scriptRevision = 0;
  int _remoteCommandRevision = 0;
  ReaderRemoteCommand? _lastRemoteCommand;
  int _speechProfileSampleCount = 0;
  String? _resolvedSpeechLocaleId;
  bool _speechLocaleDetectionPending = false;
  bool _speechLocaleDetectionComplete = false;
  int _speechLocaleGeneration = 0;
  Future<String?> _speechLocaleResolution = Future<String?>.value();

  void _beginSpeechLocaleDetection({required String statusPrefix}) {
    final text = _lastScriptText;
    final generation = ++_speechLocaleGeneration;
    _resolvedSpeechLocaleId = null;
    _speechLocaleDetectionComplete = false;
    _speechLocaleDetectionPending = true;

    if (_tokens.isEmpty || text.trim().isEmpty) {
      _speechLocaleDetectionPending = false;
      _speechLocaleDetectionComplete = true;
      _speechLocaleResolution = Future<String?>.value();
      _statusMessage = 'No words found in script';
      _notifyIfAlive();
      return;
    }

    _statusMessage =
        '$statusPrefix (${_tokens.length} words) · Detecting speech language on device…';
    // Publish the matching Future before notifying listeners so any
    // re-entrant start request awaits this exact script revision.
    _speechLocaleResolution = _resolveSpeechLocale(
      text: text,
      generation: generation,
      statusPrefix: statusPrefix,
    );
    _notifyIfAlive();
  }

  Future<String?> _resolveSpeechLocale({
    required String text,
    required int generation,
    required String statusPrefix,
  }) async {
    final localeId = await _scriptLanguageDetector.detectLocaleId(text);
    if (_disposed || generation != _speechLocaleGeneration ||
        text != _lastScriptText) {
      return null;
    }

    _resolvedSpeechLocaleId = localeId;
    _speechLocaleDetectionPending = false;
    _speechLocaleDetectionComplete = true;
    if (localeId == null) {
      _statusMessage =
          '$statusPrefix (${_tokens.length} words) · On-device language detection could not identify this script confidently. Voice Matching will not guess a language.';
    } else {
      final language = SpeechLocaleResolver.languageLabel(localeId);
      _statusMessage =
          '$statusPrefix (${_tokens.length} words) · Speech language auto-detected: $language';
    }
    _notifyIfAlive();
    return localeId;
  }

  /// Waits for background script-language identification before opening the
  /// speech recognizer. Ambiguous text returns null; no default locale is used.
  Future<String?> ensureSpeechLocaleResolved() async {
    if (_disposed || _tokens.isEmpty || _lastScriptText.trim().isEmpty) {
      return null;
    }
    if (_speechLocaleDetectionComplete) return _resolvedSpeechLocaleId;
    if (!_speechLocaleDetectionPending) {
      _beginSpeechLocaleDetection(statusPrefix: 'Script loaded');
    }
    return _speechLocaleResolution;
  }

  void _notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }

  List<ScriptToken> get tokens => _tokens;
  int get currentIndex => _displayIndex;
  int get confirmedIndex => _currentIndex;
  bool get isLiveMatchPreview => _isLiveMatchPreview;
  bool get isListening => _isListening;
  bool get isRecording => _isRecording;
  String get liveTranscript => _liveTranscript;
  String get statusMessage => _statusMessage;
  String get lastScriptText => _lastScriptText;
  ReaderSettings get settings => _settings;
  String? get resolvedSpeechLocaleId => _resolvedSpeechLocaleId;
  bool get isSpeechLocaleDetectionPending => _speechLocaleDetectionPending;
  RecordingSession? get activeSession => _activeSession;
  int get remoteCommandRevision => _remoteCommandRevision;
  ReaderRemoteCommand? get lastRemoteCommand => _lastRemoteCommand;

  /// Routes a hardware remote or Settings control through the one shared
  /// reader session. Scroll commands move the existing focus cursor; playback
  /// commands are consumed by whichever reading mode is currently visible.
  void dispatchRemoteCommand(ReaderRemoteCommand command) {
    if (_disposed) return;
    _lastRemoteCommand = command;
    _remoteCommandRevision++;

    if (_tokens.isEmpty) {
      _statusMessage = 'Load a script before using remote reading controls.';
      _notifyIfAlive();
      return;
    }

    switch (command) {
      case ReaderRemoteCommand.scrollUp:
        _currentIndex = (_currentIndex - 1).clamp(0, _tokens.length - 1).toInt();
        _displayIndex = _currentIndex;
        _isLiveMatchPreview = false;
        _statusMessage = 'Remote · Previous word';
        break;
      case ReaderRemoteCommand.scrollDown:
        _currentIndex = (_currentIndex + 1).clamp(0, _tokens.length - 1).toInt();
        _displayIndex = _currentIndex;
        _isLiveMatchPreview = false;
        _statusMessage = 'Remote · Next word';
        break;
      case ReaderRemoteCommand.togglePlayback:
        _statusMessage = 'Remote · Play/Pause';
        break;
      case ReaderRemoteCommand.play:
        _statusMessage = 'Remote · Play';
        break;
      case ReaderRemoteCommand.pause:
        _statusMessage = 'Remote · Pause';
        break;
    }
    _notifyIfAlive();
  }

  bool get _shouldReflowHardWrappedLines =>
      _settings.focusLineMode &&
      _settings.progressionMode == ReaderProgressionMode.speedAutoScroll &&
      _settings.matchedRecordingMode == MatchedRecordingMode.normalVideo;

  Future<void> initialize() async {
    if (_disposed || _initialized) return;
    final scriptRevisionAtStart = _scriptRevision;
    // Set before the first await so two screens opening together cannot race
    // and restore over a newer script or reading position.
    _initialized = true;
    try {
      final storedSettings = await _localStorage.loadSettings();
      if (_disposed) return;
      // Language selection is derived from the loaded script, not legacy prefs.
      _settings = storedSettings.localeId == 'auto'
          ? storedSettings
          : storedSettings.copyWith(localeId: 'auto');
      final savedScript = await _localStorage.loadLastScript();
      if (_disposed) return;
      // A script loaded/cleared while preferences were restoring always wins
      // over this older asynchronous snapshot.
      if (savedScript != null && scriptRevisionAtStart == _scriptRevision) {
        _sourceScriptText = savedScript;
        _lastScriptText = ScriptLoaderService.normalizeForDisplay(
          _sourceScriptText,
          reflowHardWrappedLines: _shouldReflowHardWrappedLines,
        );
      }
      if (savedScript != null && savedScript.trim().isNotEmpty) {
        _tokens = _scriptLoader.parseFromString(_lastScriptText);
        _beginSpeechLocaleDetection(statusPrefix: 'Last script restored');
      }
      _notifyIfAlive();
    } catch (error) {
      if (_disposed) return;
      _statusMessage = 'Local data could not be restored: $error';
      _notifyIfAlive();
    }
  }

  Future<void> loadScriptFromText(
    String text, {
    bool? reflowHardWrappedLines,
  }) async {
    if (_disposed) return;
    _scriptRevision++;
    _sourceScriptText = text;
    final normalizedText = ScriptLoaderService.normalizeForDisplay(
      _sourceScriptText,
      reflowHardWrappedLines:
          reflowHardWrappedLines ?? _shouldReflowHardWrappedLines,
    );
    _lastScriptText = normalizedText;
    _tokens = _scriptLoader.parseFromString(normalizedText);
    _currentIndex = 0;
    _displayIndex = 0;
    _isLiveMatchPreview = false;
    _liveTranscript = '';
    _beginSpeechLocaleDetection(statusPrefix: 'Script loaded');
    try {
      await _localStorage.saveLastScript(_sourceScriptText);
    } catch (error) {
      if (_disposed) return;
      _statusMessage = 'Script loaded but could not be saved locally: $error';
      _notifyIfAlive();
    }
  }

  /// Clears the one shared script source for both reading modes.
  Future<void> clearScript() async {
    if (_disposed) return;
    _scriptRevision++;
    _sourceScriptText = '';
    _lastScriptText = '';
    _tokens = const [];
    _currentIndex = 0;
    _displayIndex = 0;
    _isLiveMatchPreview = false;
    _liveTranscript = '';
    _resolvedSpeechLocaleId = null;
    _speechLocaleGeneration++;
    _speechLocaleDetectionPending = false;
    _speechLocaleDetectionComplete = true;
    _speechLocaleResolution = Future<String?>.value();
    _statusMessage = 'Script cleared';
    _notifyIfAlive();
    try {
      await _localStorage.saveLastScript('');
    } catch (error) {
      if (_disposed) return;
      _statusMessage = 'Script cleared from memory but could not be cleared from local storage: $error';
      _notifyIfAlive();
    }
  }

  /// Persist editor text without notifying listeners; safe during screen disposal.
  Future<void> persistScriptText(String text) async {
    _sourceScriptText = text;
    try {
      await _localStorage.saveLastScript(text);
    } catch (error) {
      debugPrint('Could not flush pending script to local storage: $error');
    }
  }

  Future<bool> loadScriptFromPath(
    String filePath, {
    bool Function()? canCommit,
  }) async {
    if (_disposed) return false;
    late final String content;
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        _statusMessage = 'Selected file is no longer available';
        _notifyIfAlive();
        return false;
      }
      if (_disposed) return false;
      final bytes = await file.readAsBytes();
      // Prefer UTF-8; replace malformed bytes rather than failing the import.
      // Latin-1 remains a fallback for older plain-text exports.
      try {
        content = utf8.decode(bytes);
      } on FormatException {
        content = latin1.decode(bytes);
      }
    } catch (error) {
      if (_disposed) return false;
      _statusMessage = 'Could not read selected file: $error';
      _notifyIfAlive();
      return false;
    }
    if (_disposed) return false;
    _scriptRevision++;
    final decodedContent =
        content.startsWith(String.fromCharCode(0xFEFF))
            ? content.substring(1)
            : content;
    if (decodedContent.trim().isEmpty) {
      _statusMessage = 'Selected text file is empty';
      _notifyIfAlive();
      return false;
    }
    // File I/O is asynchronous. Let the screen re-check its recording and
    // voice-matching lock immediately before the loaded text replaces state.
    if (canCommit != null && !canCommit()) {
      _statusMessage =
          'Script import cancelled because recording or Voice Matching started.';
      _notifyIfAlive();
      return false;
    }
    _sourceScriptText = decodedContent;
    final normalizedContent = ScriptLoaderService.normalizeForDisplay(
      _sourceScriptText,
      reflowHardWrappedLines: _shouldReflowHardWrappedLines,
    );
    _lastScriptText = normalizedContent;
    _tokens = _scriptLoader.parseFromString(normalizedContent);
    _currentIndex = 0;
    _displayIndex = 0;
    _isLiveMatchPreview = false;
    _liveTranscript = '';
    _beginSpeechLocaleDetection(statusPrefix: 'File loaded');
    try {
      await _localStorage.saveLastScript(_sourceScriptText);
    } catch (error) {
      if (_disposed) return false;
      _statusMessage = 'File loaded but could not be saved locally: $error';
      _notifyIfAlive();
    }
    return true;
  }

  /// Advances exactly one focus word only when speed-based progression is active.
  /// Returns false when the mode is voice matching or the script has ended.
  bool advanceByAutoScroll() {
    if (_disposed ||
        _settings.progressionMode != ReaderProgressionMode.speedAutoScroll ||
        _tokens.isEmpty ||
        _currentIndex >= _tokens.length - 1) {
      return false;
    }
    _currentIndex++;
    _displayIndex = _currentIndex;
    _isLiveMatchPreview = false;
    _notifyIfAlive();
    return true;
  }

  void jumpToIndex(int index) {
    if (_disposed || _tokens.isEmpty) return;
    _currentIndex = index.clamp(0, _tokens.length - 1).toInt();
    _displayIndex = _currentIndex;
    _isLiveMatchPreview = false;
    _notifyIfAlive();
  }

  Future<void> updateSettings(ReaderSettings newSettings) async {
    if (_disposed) return;
    // Keep the setting for backwards-compatible storage, but do not expose a
    // manual language override: the script's detected language is authoritative.
    _settings = newSettings.copyWith(localeId: 'auto');
    final formattedText = ScriptLoaderService.normalizeForDisplay(
      _sourceScriptText,
      reflowHardWrappedLines: _shouldReflowHardWrappedLines,
    );
    if (formattedText != _lastScriptText) {
      _lastScriptText = formattedText;
      _tokens = _scriptLoader.parseFromString(formattedText);
      _currentIndex = _tokens.isEmpty
          ? 0
          : _currentIndex.clamp(0, _tokens.length - 1).toInt();
      _displayIndex = _currentIndex;
      _isLiveMatchPreview = false;
      _liveTranscript = '';
      _beginSpeechLocaleDetection(statusPrefix: 'Script layout updated');
    } else {
      _notifyIfAlive();
    }
    try {
      await _localStorage.saveSettings(_settings);
    } catch (error) {
      if (_disposed) return;
      _statusMessage = 'Settings changed but could not be saved: $error';
      _notifyIfAlive();
    }
  }

  void setStatusMessage(String status) {
    if (_disposed) return;
    _statusMessage = status;
    _notifyIfAlive();
  }

  void setListeningState(bool listening, {String? status}) {
    if (_disposed) return;
    _isListening = listening;
    if (status != null) _statusMessage = status;
    _notifyIfAlive();
  }

  void setRecordingState(bool recording, {String? mediaPath, String? status}) {
    if (_disposed) return;
    _isRecording = recording;
    if (recording) {
      _activeSession = RecordingSession(startedAt: DateTime.now(), mediaFilePath: mediaPath);
    } else if (_activeSession != null) {
      _activeSession = _activeSession!.copyWith(
        endedAt: DateTime.now(),
        mediaFilePath: mediaPath ?? _activeSession!.mediaFilePath,
      );
    }
    if (status != null) _statusMessage = status;
    _notifyIfAlive();
  }

  void onSpeechTranscript(String transcript, {bool isFinal = true}) {
    if (_disposed) return;
    _liveTranscript = transcript;
    if (_settings.progressionMode != ReaderProgressionMode.voiceMatching) {
      _displayIndex = _currentIndex > 0 ? _currentIndex - 1 : 0;
      _isLiveMatchPreview = false;
      _notifyIfAlive();
      return;
    }
    if (_tokens.isEmpty) {
      _displayIndex = 0;
      _notifyIfAlive();
      return;
    }

    // Match every interim update from the last confirmed position. Speech
    // providers often send cumulative/corrected phrases, so interim matches
    // are previews only and never advance the confirmed cursor or logs.
    final profileStopwatch = Stopwatch()..start();
    final matcher = VoiceMatcherService(lookAheadWindow: _settings.lookAheadWindow);
    final matchedIndices = matcher.matchTranscriptIndices(
      transcript: transcript,
      tokens: _tokens,
      currentIndex: _currentIndex,
      allowPartial: !isFinal,
    );
    final matcherElapsedUs = profileStopwatch.elapsedMicroseconds;
    _speechProfileSampleCount++;
    if (kDebugMode &&
        (_speechProfileSampleCount % 25 == 0 || matcherElapsedUs >= 10000)) {
      debugPrint(
        '[VoicePerf] matcher=' +
            (matcherElapsedUs / 1000).toStringAsFixed(3) +
            'ms final=' +
            isFinal.toString() +
            ' tokens=' +
            _tokens.length.toString() +
            ' matched=' +
            matchedIndices.length.toString(),
      );
    }
    // The matcher cursor points to the next expected token, but the reader
    // highlight must remain on the last word actually spoken.
    _displayIndex = matchedIndices.isEmpty
        ? (_currentIndex > 0 ? _currentIndex - 1 : 0)
        : matchedIndices.last;
    _isLiveMatchPreview = !isFinal && matchedIndices.isNotEmpty;

    if (isFinal && matchedIndices.isNotEmpty) {
      final newLogs = List<MatchedWordLog>.from(_activeSession?.logs ?? const []);
      for (final index in matchedIndices) {
        newLogs.add(MatchedWordLog(
          wordIndex: index,
          word: _tokens[index].rawText,
          timestamp: DateTime.now(),
        ));
      }
      _currentIndex = matchedIndices.last + 1;
      _displayIndex = matchedIndices.last;
      if (_activeSession != null) {
        _activeSession = _activeSession!.copyWith(logs: newLogs);
      }
    } else if (isFinal) {
      _displayIndex = _currentIndex > 0 ? _currentIndex - 1 : 0;
      _isLiveMatchPreview = false;
    }
    _notifyIfAlive();
  }

  /// Strict complete-line recognition path for matched-recording sessions.
  /// This is deliberately separate from progressive Voice Reading matching.
  StrictLineMatchResult onStrictLineTranscript(
    String transcript, {
    bool isFinal = true,
  }) {
    _liveTranscript = transcript;
    final result = _strictLineMatcher.matchNextLine(
      transcript: transcript,
      tokens: _tokens,
      currentIndex: _currentIndex,
      isFinal: isFinal,
    );

    if (_disposed) return result;
    _isLiveMatchPreview = false;

    if (result.status == StrictLineMatchStatus.accepted) {
      final now = DateTime.now();
      final newLogs = List<MatchedWordLog>.from(_activeSession?.logs ?? const []);
      for (var index = result.lineStartIndex; index < result.lineEndIndex; index++) {
        newLogs.add(MatchedWordLog(
          wordIndex: index,
          word: _tokens[index].rawText,
          timestamp: now,
        ));
      }
      _currentIndex = result.lineEndIndex;
      _displayIndex = result.lineEndIndex > 0 ? result.lineEndIndex - 1 : 0;
      if (_activeSession != null) {
        _activeSession = _activeSession!.copyWith(logs: newLogs);
      }
      _statusMessage = 'Complete line matched';
    } else if (result.status == StrictLineMatchStatus.rejected) {
      _displayIndex = result.lineStartIndex;
      _statusMessage = 'Line not accepted. Read the complete line again.';
    } else if (result.status == StrictLineMatchStatus.pending) {
      _displayIndex = result.lineStartIndex;
      _statusMessage = 'Waiting for the complete line match…';
    }

    _notifyIfAlive();
    return result;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_scriptLanguageDetector.dispose());
    super.dispose();
  }
}
