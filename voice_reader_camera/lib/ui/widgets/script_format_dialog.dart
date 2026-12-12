import 'package:material_ui/material_ui.dart';

import '../../services/script_formatter_service.dart';

class ScriptFormatDialog extends StatefulWidget {
  const ScriptFormatDialog({
    super.key,
    required this.sourceText,
    required this.localeId,
  });

  final String sourceText;
  final String localeId;

  static Future<String?> show(
    BuildContext context, {
    required String sourceText,
    required String localeId,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => ScriptFormatDialog(
        sourceText: sourceText,
        localeId: localeId,
      ),
    );
  }

  @override
  State<ScriptFormatDialog> createState() => _ScriptFormatDialogState();
}

class _ScriptFormatDialogState extends State<ScriptFormatDialog> {
  final ScriptFormatterService _formatter = const ScriptFormatterService();
  ScriptFormatMode _mode = ScriptFormatMode.automatic;

  String get _formattedText => _formatter.formatForReading(
        widget.sourceText,
        localeId: widget.localeId,
        mode: _mode,
      );

  String get _modeDescription => switch (_mode) {
        ScriptFormatMode.automatic =>
          'Detects code-like text automatically. Other text is formatted as natural speech.',
        ScriptFormatMode.naturalSpeech =>
          'Removes common markup and expands common symbols while preserving commas as pause cues.',
        ScriptFormatMode.readCodeSymbols =>
          'Reads operators, brackets and code punctuation aloud. It does not explain what the code does.',
      };

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Format script for speaking'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<ScriptFormatMode>(
                  initialValue: _mode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Reading format',
                    prefixIcon: Icon(Icons.record_voice_over_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: ScriptFormatMode.automatic,
                      child: Text('Automatic'),
                    ),
                    DropdownMenuItem(
                      value: ScriptFormatMode.naturalSpeech,
                      child: Text('Natural speech'),
                    ),
                    DropdownMenuItem(
                      value: ScriptFormatMode.readCodeSymbols,
                      child: Text('Read code symbols'),
                    ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) setState(() => _mode = mode);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  _modeDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 260),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(_formattedText),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _formattedText.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _formattedText),
            child: const Text('Apply'),
          ),
        ],
      );
}
