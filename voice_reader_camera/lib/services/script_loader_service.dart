import 'dart:io';
import '../models/script_token.dart';
import '../utils/text_normalizer.dart';

class ScriptLoaderService {
  List<ScriptToken> parseFromString(String text) {
    final words = TextNormalizer.tokenizeWords(text);
    return List.generate(words.length, (i) {
      final raw = words[i];
      return ScriptToken(
        index: i,
        rawText: raw,
        normalized: TextNormalizer.clean(raw),
      );
    });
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
