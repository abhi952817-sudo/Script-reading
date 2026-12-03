import 'package:material_ui/material_ui.dart';

import '../../services/script_formatter_service.dart';

class ScriptFormatDialog extends StatelessWidget {
  const ScriptFormatDialog({super.key, required this.formattedText});

  final String formattedText;

  static Future<String?> show(
    BuildContext context, {
    required String sourceText,
    required String localeId,
  }) {
    final formatted = const ScriptFormatterService().formatForReading(
      sourceText,
      localeId: localeId,
    );
    return showDialog<String>(
      context: context,
      builder: (_) => ScriptFormatDialog(formattedText: formatted),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Format for speaking'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Preview. Your original script is not changed unless you press Apply.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                SelectableText(formattedText),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(formattedText),
            icon: const Icon(Icons.check),
            label: const Text('Apply'),
          ),
        ],
      );
}
