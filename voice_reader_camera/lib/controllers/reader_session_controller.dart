import 'package:flutter/foundation.dart';
import '../models/reader_settings.dart';
import '../models/recording_session.dart';
import '../models/script_token.dart';
import '../services/script_loader_service.dart';
import '../services/voice_matcher_service.dart';

class ReaderSessionController extends ChangeNotifier {
  final ScriptLoaderService _scriptLoader = ScriptLoaderService();

  List<ScriptToken> _tokens = const [];
  int _currentIndex = 0;
  bool _isListening = false;
  bool _isRecording = false;
  String _liveTranscript = '';
  String _statusMessage = 'Ready';
  ReaderSettings _settings = const ReaderSettings();
  RecordingSession? _activeSession;

  List<ScriptToken> get tokens => _tokens;
  int get currentIndex => _currentIndex;
  bool get isListening => _isListening;
  bool get isRecording => _isRecording;
  String get liveTranscript => _liveTranscript;
  String get statusMessage => _statusMessage;
  ReaderSettings get settings => _settings;
  RecordingSession? get activeSession => _activeSession;

  void loadScriptFromText(String text) {
    _tokens = _scriptLoader.parseFromString(text);
    _currentIndex = 0;
    _statusMessage = 'Script loaded (${_tokens.length} words)';
    notifyListeners();
  }

  Future<void> loadScriptFromPath(String filePath) async {
    _tokens = await _scriptLoader.loadFromTxtFile(filePath);
    _currentIndex = 0;
    _statusMessage = _tokens.isEmpty
        ? 'File empty or not found'
        : 'File loaded (${_tokens.length} words)';
    notifyListeners();
  }

  void jumpToIndex(int index) {
    if (_tokens.isEmpty) return;
    _currentIndex = index.clamp(0, _tokens.length - 1).toInt();
    notifyListeners();
  }

  void updateSettings(ReaderSettings newSettings) {
    _settings = newSettings;
    notifyListeners();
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
      _activeSession = RecordingSession(
        startedAt: DateTime.now(),
        mediaFilePath: mediaPath,
      );
    } else if (_activeSession != null) {
      _activeSession = _activeSession!.copyWith(
        endedAt: DateTime.now(),
        mediaFilePath: mediaPath ?? _activeSession!.mediaFilePath,
      );
    }
    if (status != null) _statusMessage = status;
    notifyListeners();
  }

  void onSpeechTranscript(String transcript) {
    _liveTranscript = transcript;
    if (_tokens.isEmpty) {
      notifyListeners();
      return;
    }

    final matcher = VoiceMatcherService(
      lookAheadWindow: _settings.lookAheadWindow,
    );
    final updated = matcher.matchTranscript(
      transcript: transcript,
      tokens: _tokens,
      currentIndex: _currentIndex,
    );

    if (updated != _currentIndex) {
      final newLogs = List<MatchedWordLog>.from(_activeSession?.logs ?? const []);
      for (int i = _currentIndex; i < updated && i < _tokens.length; i++) {
        newLogs.add(
          MatchedWordLog(
            wordIndex: i,
            word: _tokens[i].rawText,
            timestamp: DateTime.now(),
          ),
        );
      }
      _currentIndex = updated;
      if (_activeSession != null) {
        _activeSession = _activeSession!.copyWith(logs: newLogs);
      }
    }
    notifyListeners();
  }
}
