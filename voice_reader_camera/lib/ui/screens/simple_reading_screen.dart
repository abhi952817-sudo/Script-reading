import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/reader_session_controller.dart';
import '../../services/app_ads_service.dart';
import '../../models/reader_settings.dart';
import '../../services/script_loader_service.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/script_format_dialog.dart';
import '../widgets/scrolling_script_view.dart';
import '../widgets/settings_filter_sheet.dart';

class SimpleReadingScreen extends StatefulWidget {
  const SimpleReadingScreen({super.key});
  @override
  State<SimpleReadingScreen> createState() => _SimpleReadingScreenState();
}

class _SimpleReadingScreenState extends State<SimpleReadingScreen>
    with WidgetsBindingObserver {
  final ReaderSessionController _session = ReaderSessionController();
  final TextEditingController _editor = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _timer;
  bool _running = false;
  bool _resumeAfterBackground = false;
  bool _hasStartedCurrentScript = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _resumeAfterBackground = _running;
      _pause();
    } else if (state == AppLifecycleState.resumed && _resumeAfterBackground) {
      _resumeAfterBackground = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
  }

  Future<void> _restore() async {
    await _session.initialize();
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    setState(() {});
    if (_session.settings.autoScrollEnabled && _session.tokens.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ScriptLoaderService.supportedTextExtensions,
    );
    if (!mounted || result == null || result.files.isEmpty) return;
    final path = result.files.first.path;
    if (path == null) {
      _session.setStatusMessage('Could not access the selected text file');
      return;
    }
    await _session.loadScriptFromPath(path);
    if (!mounted) return;
    _editor.text = _session.lastScriptText;
    setState(() => _hasStartedCurrentScript = false);
    _pause();
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _formatScriptForSpeaking() async {
    final formatted = await ScriptFormatDialog.show(
      context,
      sourceText: _editor.text,
      localeId: _session.settings.localeId,
    );
    if (formatted == null || !mounted) return;
    _editor.text = formatted;
    await _load();
    if (mounted) _session.setStatusMessage('Script formatted for speaking');
  }

  Future<void> _load() async {
    await _session.loadScriptFromText(_editor.text);
    if (!mounted) return;
    _pause();
    setState(() => _hasStartedCurrentScript = false);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_session.settings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _start() {
    if (_session.tokens.isEmpty || _running ||
        _session.settings.progressionMode != ReaderProgressionMode.speedAutoScroll) return;
    if (!_session.settings.focusLineMode && !_scroll.hasClients) return;
    setState(() {
      _running = true;
      _hasStartedCurrentScript = true;
    });

    if (_session.settings.focusLineMode) {
      final milliseconds = (30000 / _session.settings.autoScrollSpeed)
          .round().clamp(300, 6000);
      _timer = Timer.periodic(Duration(milliseconds: milliseconds), (_) {
        if (!mounted) return;
        final next = _session.currentIndex + 1;
        if (next >= _session.tokens.length) {
          _session.jumpToIndex(_session.tokens.length - 1);
          _finishReadingNaturally();
        } else if (!_session.advanceByAutoScroll()) {
          _finishReadingNaturally();
        }
      });
      return;
    }

    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!_scroll.hasClients) return;
      final next = _scroll.offset + _session.settings.autoScrollSpeed / 25;
      if (next >= _scroll.position.maxScrollExtent) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        _finishReadingNaturally();
      } else {
        _scroll.jumpTo(next);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    if (mounted && _running) setState(() => _running = false);
  }

  void _finishReadingNaturally() {
    _timer?.cancel();
    _timer = null;
    if (mounted) {
      // Keep the banner hidden after the user has started this script.
      // It may return only after a different script is loaded.
    }
    unawaited(AppAdsService.instance.showInterstitialAfterNaturalCompletion());
  }

  Future<void> _onSettingsChanged(ReaderSettings nextSettings) async {
    final previous = _session.settings;
    final restart = _running &&
        (previous.focusLineMode != nextSettings.focusLineMode ||
            previous.progressionMode != nextSettings.progressionMode ||
            previous.autoScrollSpeed != nextSettings.autoScrollSpeed ||
            previous.autoScrollEnabled != nextSettings.autoScrollEnabled);
    if (restart) _pause();
    await _session.updateSettings(nextSettings);
    if (!mounted) return;
    if (restart && nextSettings.autoScrollEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
  }

  void _settings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AnimatedBuilder(
      animation: _session,
      builder: (context, _) => SettingsFilterSheet(
        settings: _session.settings,
        onChanged: _onSettingsChanged,
        showCameraSettings: false,
        showVoiceSettings: false,
      ),
    ),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _session.dispose();
    _editor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _session,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Simple Reading'),
        actions: [
          IconButton(onPressed: _settings, icon: const Icon(Icons.tune)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: _editor,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Paste book text or script',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pick,
                          icon: const Icon(Icons.file_open),
                          label: const Text('Open text'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.menu_book),
                          label: const Text('Load text'),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _editor.text.trim().isEmpty
                          ? null
                          : _formatScriptForSpeaking,
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Format for speaking'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _session.tokens.isEmpty
                  ? const Center(child: Text('Paste text or open a supported text file to begin'))
                  : _session.settings.focusLineMode
                      ? ScrollingScriptView(
                          tokens: _session.tokens,
                          currentIndex: _session.currentIndex,
                          settings: _session.settings,
                          onTapWord: _session.jumpToIndex,
                        )
                      : SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.all(22),
                          child: SelectableText(
                            _session.lastScriptText,
                            style: TextStyle(
                              fontSize: _session.settings.fontSize,
                              height: _session.settings.lineHeight,
                            ),
                          ),
                        ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Speed: ${_session.settings.autoScrollSpeed.toStringAsFixed(0)}',
                    ),
                  ),
                  IconButton(
                    onPressed: () => _onSettingsChanged(
                      _session.settings.copyWith(
                        autoScrollSpeed: (_session.settings.autoScrollSpeed - 5)
                            .clamp(5, 100).toDouble(),
                      ),
                    ),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    onPressed: () => _onSettingsChanged(
                      _session.settings.copyWith(
                        autoScrollSpeed: (_session.settings.autoScrollSpeed + 5)
                            .clamp(5, 100).toDouble(),
                      ),
                    ),
                    icon: const Icon(Icons.add),
                  ),
                  FilledButton.icon(
                    onPressed: _running ? _pause : _start,
                    icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                    label: Text(_running ? 'Pause' : 'Auto-scroll'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _hasStartedCurrentScript
          ? null
          : const ConsentedBannerAd(),
    ),
  );
}
