import 'dart:io';

import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class ScriptLoaderService {
  /// Plain-text formats. Binary containers such as PDF and DOCX are excluded
  /// until a local document parser is added.
  static const supportedTextExtensions = <String>[
    'txt', 'md', 'markdown', 'html', 'htm', 'csv', 'json', 'xml',
    'yaml', 'yml', 'srt', 'vtt', 'log', 'dart', 'kt', 'java', 'py',
    'js', 'ts', 'jsx', 'tsx', 'css', 'scss', 'sql', 'c', 'cc',
    'cpp', 'h', 'hpp', 'sh', 'go', 'rs', 'rb',
  ];
  /// Re-checks session state after an asynchronous system file picker returns.
  ///
  /// The session can start recording or Voice Matching while the picker is
  /// foregrounded. In that case the selected file must not mutate the script.
  static Future<T?> pickWithMutationGuard<T>({
    required Future<T?> Function() pick,
    required bool Function() isMutationBlocked,
    required void Function() onMutationBlocked,
  }) async {
    final selection = await pick();
    if (selection == null) return null;
    if (isMutationBlocked()) {
      onMutationBlocked();
      return null;
    }
    return selection;
  }

  /// Normalizes pasted text. In fixed highlight timing mode, hard-wrapped
  /// single newlines are reflowed into natural line wrapping. By default,
  /// explicit line breaks remain intact for line-based voice matching.
  static String normalizeForDisplay(
    String text, {
    bool reflowHardWrappedLines = false,
  }) {
    final normalizedNewlines = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');

    if (!reflowHardWrappedLines) {
      return normalizedNewlines
          .replaceAll(RegExp(r'[ \t]+\n'), '\n')
          .replaceAll(RegExp(r'\n[ \t]+'), '\n')
          .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();
    }

    const paragraphMarker = '\u0000PARAGRAPH_BREAK\u0000';
    return normalizedNewlines
        .replaceAll(
          RegExp(r'[ \t]*\n[ \t]*\n(?:[ \t]*\n)*[ \t]*'),
          paragraphMarker,
        )
        .replaceAll(RegExp(r'[ \t]*\n[ \t]*'), ' ')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .replaceAll(paragraphMarker, '\n\n')
        .trim();
  }

  List<ScriptToken> parseFromString(
    String text, {
    bool reflowHardWrappedLines = false,
  }) {
    final normalizedText = normalizeForDisplay(
      text,
      reflowHardWrappedLines: reflowHardWrappedLines,
    );
    final matches = RegExp(r'\S+').allMatches(normalizedText);
    final tokens = <ScriptToken>[];
    var previousEnd = 0;

    for (final match in matches) {
      final raw = match.group(0)!;
      final whitespaceBefore = normalizedText.substring(previousEnd, match.start);
      final lineBreaksBefore = tokens.isEmpty
          ? 0
          : RegExp(r'\r\n|\n|\r').allMatches(whitespaceBefore).length;

      tokens.add(
        ScriptToken(
          index: tokens.length,
          rawText: raw,
          normalized: TextNormalizer.clean(raw),
          lineBreaksBefore: lineBreaksBefore,
        ),
      );
      previousEnd = match.end;
    }

    return tokens;
  }

  Future<List<ScriptToken>> loadFromTxtFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const [];
    }
    final content = await file.readAsString();
    return parseFromString(content);
  }
}
