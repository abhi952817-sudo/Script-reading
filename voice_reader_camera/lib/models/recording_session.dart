class MatchedWordLog {
  final int wordIndex;
  final String word;
  final DateTime timestamp;

  const MatchedWordLog({
    required this.wordIndex,
    required this.word,
    required this.timestamp,
  });
}

class RecordingSession {
  final String? mediaFilePath;
  final DateTime startedAt;
  final DateTime? endedAt;
  final List<MatchedWordLog> logs;

  const RecordingSession({
    this.mediaFilePath,
    required this.startedAt,
    this.endedAt,
    this.logs = const [],
  });

  RecordingSession copyWith({
    String? mediaFilePath,
    DateTime? startedAt,
    DateTime? endedAt,
    List<MatchedWordLog>? logs,
  }) {
    return RecordingSession(
      mediaFilePath: mediaFilePath ?? this.mediaFilePath,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      logs: logs ?? this.logs,
    );
  }
}
