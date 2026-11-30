import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import '../models/reader_settings.dart';
import '../models/recording_session.dart';
import '../models/script_token.dart';
import '../services/local_app_storage.dart';
import '../services/script_loader_service.dart';
import '../services/voice_matcher_service.dart';

class ReaderSessionController extends ChangeNotifier {
  ReaderSessionController({LocalAppStorage? localStorage})
      : _localStorage = localStorage ?? LocalAppStorage();

  final ScriptLoaderService _scriptLoader = ScriptLoaderService();
  final LocalAppStorage _localStorage;

  List<ScriptToken> _tokens = const [];
  int _currentIndex = 0;
  bool _isListening = false;
  bool _isRecording = false;
  String _liveTranscript = '';
  String _statusMessage = 'Ready';
  String _lastScriptText = '';
  ReaderSettings _settings = const ReaderSettings();
  RecordingSession? _activeSession;

  List<ScriptToken> get tokens => _tokens;
  int get currentIndex => _currentIndex;
  bool get isListening => _isListening;
  bool get isRecording => _isRecording;
  String get liveTranscript => _liveTranscript;
  String get statusMessage => _statusMessage;
  String get lastScriptText => _lastScriptText;
  ReaderSettings get settings => _settings;
  RecordingSession? get activeSession => _activeSession;

  Future<void> initialize() async {
    try {
      _settings = await _localStorage.loadSettings();
      final savedScript = await _localStorage.loadLastScript();
      if (savedScript != null) {
        _lastScriptText = savedScript;
      }
      if (savedScript != null && savedScript.trim().isNotEmpty) {
        _tokens = _scriptLoader.parseFromString(savedScript);
        _statusMessage = 'Last script restored (${_tokens.length} words)';
      }
      notifyListeners();
    } catch (error) {
      _statusMessage = 'Local data could not be restored: $error';
      notifyListeners();
    }
  }

  Future<void> loadScriptFromText(String text) async {
    _lastScriptText = text;
    _tokens = _scriptLoader.parseFromString(text);
    _currentIndex = 0;
    _statusMessage = _tokens.isEmpty
        ? 'No words found in script'
        : 'Script loaded (${_tokens.length} words)';
    notifyListeners();
    try {
      await _localStorage.saveLastScript(text);
    } catch (error) {
      _statusMessage = 'Script loaded but could not be saved locally: $error';
      notifyListeners();
    }
  }

  /// Persist editor text without notifying listeners; safe during screen disposal.
  Future<void> persistScriptText(String text) async {
    try {
      await _localStorage.saveLastScript(text);
    } catch (error) {
      debugPrint('Could not flush pending script to local storage: $error');
    }
  }

  Future<void> loadScriptFromPath(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        _statusMessage = 'Selected file is no longer available';
        notifyListeners();
        return;
      }
      final content = await file.readAsString();
      _lastScriptText = content;
      _tokens = _scriptLoader.parseFromString(content);
      _currentIndex = 0;
      _statusMessage = _tokens.isEmpty
          ? 'File empty'
          : 'File loaded (${_tokens.length} words)';
      await _localStorage.saveLastScript(content);
    } catch (error) {
      _statusMessage = 'Could not read selected file: $error';
    }
    notifyListeners();
  }

  void jumpToIndex(int index) {
    if (_tokens.isEmpty) return;
    _currentIndex = index.clamp(0, _tokens.length - 1).toInt();
    notifyListeners();
  }

  Future<void> updateSettings(ReaderSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();
    try {
      await _localStorage.saveSettings(newSettings);
    } catch (error) {
      _statusMessage = 'Settings changed but could not be saved: $error';
      notifyListeners();
    }
  }

  void setStatusMessage(String status) {
    _statusMessage = status;
    notifyListeners();
  }

  void setListeningState(bool listening, {String? status}) {
    _isListening = listening;
    if (status != null) _statusMessage = status;
    notifyListeners();
  }

  void setRecordingState(bool recording, {String? mediaPath, String? status}) {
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
    notifyListeners();
  }

  void onSpeechTranscript(String transcript, {bool isFinal = true}) {
    _liveTranscript = transcript;
    // Android speech providers commonly send cumulative interim transcripts
    // (e.g. 'hello', then 'hello world'). Do not commit interim words: a later
    // correction could otherwise advance the reader twice or to the wrong line.
    if (!isFinal || _tokens.isEmpty) {
      notifyListeners();
      return;
    }

    final matcher = VoiceMatcherService(lookAheadWindow: _settings.lookAheadWindow);
    final matchedIndices = matcher.matchTranscriptIndices(
      transcript: transcript,
      tokens: _tokens,
      currentIndex: _currentIndex,
    );

    if (matchedIndices.isNotEmpty) {
      final newLogs = List<MatchedWordLog>.from(_activeSession?.logs ?? const []);
      for (final index in matchedIndices) {
        newLogs.add(MatchedWordLog(
          wordIndex: index,
          word: _tokens[index].rawText,
          timestamp: DateTime.now(),
        ));
      }
      _currentIndex = matchedIndices.last + 1;
      if (_activeSession != null) {
        _activeSession = _activeSession!.copyWith(logs: newLogs);
      }
    }
    notifyListeners();
  }
}
