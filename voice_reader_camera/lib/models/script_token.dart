class ScriptToken {
  final int index;
  final String rawText;
  final String normalized;

  /// Number of newline sequences immediately before this token.
  ///
  /// The first token in a script always starts at the beginning of the
  /// rendered content, so leading whitespace/newlines are intentionally
  /// ignored by the parser.
  final int lineBreaksBefore;

  const ScriptToken({
    required this.index,
    required this.rawText,
    required this.normalized,
    this.lineBreaksBefore = 0,
  });
}
