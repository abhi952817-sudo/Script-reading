import 'dart:io';

import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class ScriptLoaderService {
  List<ScriptToken> parseFromString(String text) {
    final matches = RegExp(r'\S+').allMatches(text);
    final tokens = <ScriptToken>[];
    var previousEnd = 0;

    for (final match in matches) {
      final raw = match.group(0)!;
      final whitespaceBefore = text.substring(previousEnd, match.start);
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
