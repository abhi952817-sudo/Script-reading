import 'package:material_ui/material_ui.dart';

/// A compact, fully transparent script loader controlled by one chevron.
///
/// When collapsed, only the chevron is laid out. The input and action buttons
/// are conditionally removed, so the loader does not leave an empty panel.
class ScriptLoaderToggle extends StatefulWidget {
  final VoidCallback onPickFile;
  final ValueChanged<String> onLoadText;

  const ScriptLoaderToggle({
    super.key,
    required this.onPickFile,
    required this.onLoadText,
  });

  @override
  State<ScriptLoaderToggle> createState() => _ScriptLoaderToggleState();
}

class _ScriptLoaderToggleState extends State<ScriptLoaderToggle> {
  final TextEditingController _textController = TextEditingController();
  bool _isExpanded = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() => _isExpanded = !_isExpanded);
  }

  void _loadScript() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    widget.onLoadText(text);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.center,
            child: IconButton(
              key: const ValueKey('script-loader-arrow'),
              onPressed: _toggleExpanded,
              tooltip: _isExpanded ? 'Close script loader' : 'Open script loader',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 48, height: 44),
              padding: EdgeInsets.zero,
              icon: AnimatedRotation(
                turns: _isExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white,
                  size: 30,
                  shadows: [
                    Shadow(color: Colors.black87, blurRadius: 5),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            child: _isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Paste script',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 5),
                            ],
                          ),
                        ),
                        TextField(
                          key: const ValueKey('script-loader-input'),
                          controller: _textController,
                          onChanged: (_) => setState(() {}),
                          minLines: 1,
                          maxLines: 3,
                          style: const TextStyle(color: Colors.white),
                          cursorColor: Colors.white,
                          decoration: const InputDecoration(
                            hintText: 'Paste your script here',
                            hintStyle: TextStyle(color: Colors.white70),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 8),
                          ),
                        ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            TextButton.icon(
                              key: const ValueKey('script-loader-upload'),
                              onPressed: widget.onPickFile,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              icon: const Icon(Icons.file_upload_outlined, size: 19),
                              label: const Text('Gallery / Upload'),
                            ),
                            TextButton.icon(
                              key: const ValueKey('script-loader-load'),
                              onPressed: _textController.text.trim().isEmpty
                                  ? null
                                  : _loadScript,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white38,
                                backgroundColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              icon: const Icon(Icons.subject, size: 19),
                              label: const Text('Load on Screen'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
