import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/local_app_storage.dart';
import '../../services/script_library_service.dart';
import '../../services/script_loader_service.dart';
import '../widgets/privacy_options_button.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/settings_filter_sheet.dart';
import 'reading_modes_screen.dart';
import 'saved_recordings_screen.dart';
import 'voice_reading_screen.dart';
import 'teleprompter_camera_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.scriptLibrary});

  /// Injectable local library for tests; production uses the app-private store.
  final ScriptLibraryService? scriptLibrary;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _background = Color(0xFFF4F8FC);
  static const _navInk = Color(0xFF26364F);

  static final ThemeData _homeTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _navInk,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: _background,
    textTheme: ThemeData.light().textTheme,
  );

  int _selectedTab = 0;
  late final ScriptLibraryService _scriptLibrary;
  List<SavedScript> _savedScripts = const [];
  bool _scriptLoading = false;
  String? _scriptLoadError;

  @override
  void initState() {
    super.initState();
    _scriptLibrary = widget.scriptLibrary ?? ScriptLibraryService();
  }

  Future<void> _refreshScripts() async {
    try {
      var scripts = await _scriptLibrary.listScripts();
      // Migrate the earlier single-script preference once, without discarding
      // it or seeding sample content into a new installation.
      if (scripts.isEmpty) {
        final legacyScript = await LocalAppStorage().loadLastScript();
        if (legacyScript != null && legacyScript.trim().isNotEmpty) {
          await _scriptLibrary.saveScript(legacyScript);
          scripts = await _scriptLibrary.listScripts();
        }
      }
      if (!mounted) return;
      setState(() {
        _savedScripts = scripts;
        _scriptLoadError = null;
        _scriptLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scriptLoadError = 'Saved scripts could not be loaded from this device.';
        _scriptLoading = false;
      });
    }
  }

  void _showScriptMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openScriptEditor({
    SavedScript? existing,
    bool pasteMode = false,
  }) async {
    String initialText = '';
    if (existing != null) {
      try {
        initialText = await _scriptLibrary.loadScript(existing.id);
      } catch (_) {
        _showScriptMessage('This saved script could not be opened.');
        return;
      }
      if (!mounted) return;
    }

    final titleController = TextEditingController(text: existing?.title ?? '');
    final scriptController = TextEditingController(text: initialText);
    (String, String)? result;
    try {
      result = await showDialog<(String, String)>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            existing != null
                ? 'Edit Script'
                : pasteMode
                    ? 'Paste Text'
                    : 'Type Script',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    maxLength: 48,
                    decoration: const InputDecoration(
                      labelText: 'Script name',
                      hintText: 'Example: Morning News Read',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: scriptController,
                    autofocus: true,
                    minLines: 7,
                    maxLines: 12,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      alignLabelWithHint: true,
                      labelText: pasteMode ? 'Paste your text here' : 'Type your script',
                      hintText: 'Your script text…',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              key: const ValueKey('script-editor-save'),
              onPressed: () {
                if (scriptController.text.trim().isEmpty) return;
                Navigator.of(dialogContext).pop((
                  titleController.text,
                  scriptController.text,
                ));
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save Script'),
            ),
          ],
        ),
      );
    } finally {
      titleController.dispose();
      scriptController.dispose();
    }

    if (result == null || !mounted) return;
    try {
      await _scriptLibrary.saveScript(
        result.$2,
        title: result.$1,
        id: existing?.id,
      );
      await _refreshScripts();
      _showScriptMessage(
        existing == null ? 'Script saved on this device.' : 'Script updated.',
      );
    } catch (_) {
      _showScriptMessage('The script could not be saved. Check device storage.');
    }
  }

  Future<void> _importTxtScript() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ScriptLoaderService.supportedTextExtensions,
      withData: true,
    );
    if (!mounted || result == null || result.files.isEmpty) return;

    final selected = result.files.first;
    late final String text;
    try {
      final bytes = selected.bytes ??
          (selected.path == null
              ? null
              : await File(selected.path!).readAsBytes());
      if (bytes == null) {
        _showScriptMessage('The selected text file could not be accessed.');
        return;
      }
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        text = latin1.decode(bytes);
      }
      if (text.trim().isEmpty) {
        _showScriptMessage('The selected text file is empty.');
        return;
      }
      final title = selected.name.replaceFirst(RegExp(r'\.[^.]+

  void _selectTab(int index) {
    if (index < 0 || index > 2) return;
    if (index == 1) {
      setState(() {
        _selectedTab = index;
        _scriptLoading = true;
        _scriptLoadError = null;
      });
      unawaited(_refreshScripts());
    } else if (_selectedTab != index) {
      setState(() => _selectedTab = index);
    }
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted && _selectedTab == 1) await _refreshScripts();
  }

  void _showSettings() {
    // Load shared preferences only after the user opens Settings. Do not
    // construct LocalAppStorage during Splash/Home creation.
    final storage = LocalAppStorage();
    final settingsFuture = storage.loadSettings();
    ReaderSettings? currentSettings;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => Theme(
        data: _homeTheme,
        child: FutureBuilder<ReaderSettings>(
          future: settingsFuture,
          builder: (sheetContext, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 260,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const SizedBox(
                height: 220,
                child: Center(child: Text('Settings could not be loaded.')),
              );
            }
            currentSettings ??= snapshot.data!;

            return StatefulBuilder(
              builder: (context, setSheetState) => FractionallySizedBox(
                heightFactor: 0.9,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: const PrivacyOptionsButton(),
                      ),
                    ),
                    Expanded(
                      child: SettingsFilterSheet(
                        settings: currentSettings!,
                        onChanged: (settings) {
                          final safeSettings = settings.sanitized();
                          setSheetState(() => currentSettings = safeSettings);
                          unawaited(_persistReaderSettings(storage, safeSettings));
                        },
                        showCameraSettings: false,
                        showVoiceSettings: false,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _persistReaderSettings(
    LocalAppStorage storage,
    ReaderSettings settings,
  ) async {
    try {
      await storage.saveSettings(settings);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings could not be saved.')),
      );
    }
  }

  Widget _buildHomeTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 380;
        final horizontal = compact ? 14.0 : 18.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 10),
          child: Column(
            children: [
              const Text(
                'AK Teleprompt Recorder',
                key: ValueKey('home-title'),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFF080A0D),
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.85,
                  height: 1.18,
                ),
              ),
              const SizedBox(height: 18),
              _GoldSettingsControl(onTap: _showSettings),
              const SizedBox(height: 14),
              _HomeFeatureGrid(
                compact: compact,
                onSimple: () => unawaited(
                  _openScreen(const ReadingModesScreen()),
                ),
                onCamera: () => unawaited(
                  _openScreen(const TeleprompterCameraScreen()),
                ),
                onAudio: () => unawaited(
                  _openScreen(const VoiceReadingScreen()),
                ),
                onLibrary: () => unawaited(
                  _openScreen(
                    const SavedRecordingsScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 33),
              if (_selectedTab == 0) const _SponsoredAdPanel(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScriptTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'My Scripts',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Text(
          'Text Format Only',
          style: TextStyle(
            color: Color(0xFF927126),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _ScriptBookAction(
                key: const ValueKey('script-book-paste'),
                icon: Icons.content_paste_rounded,
                label: 'Paste Text',
                onTap: () => unawaited(_openScriptEditor(pasteMode: true)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScriptBookAction(
                key: const ValueKey('script-book-type'),
                icon: Icons.edit_outlined,
                label: 'Type Script',
                onTap: () => unawaited(_openScriptEditor()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScriptBookAction(
                key: const ValueKey('script-book-import'),
                icon: Icons.file_upload_outlined,
                label: 'Import TXT',
                onTap: () => unawaited(_importTxtScript()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 17, color: Color(0xFF697386)),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'PDF files are not allowed. Use .txt or another supported text format only.',
                style: TextStyle(
                  color: Color(0xFF697386),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_scriptLoading)
          const Center(child: CircularProgressIndicator())
        else if (_scriptLoadError != null)
          Text(
            _scriptLoadError!,
            style: const TextStyle(color: Color(0xFFB42318)),
          )
        else if (_savedScripts.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.menu_book_outlined, size: 30),
                  const SizedBox(height: 10),
                  const Text(
                    'No saved scripts yet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Paste text, type a script or import a supported TXT file. Your scripts stay on this device.',
                  ),
                ],
              ),
            ),
          )
        else
          for (final script in _savedScripts)
            _SavedScriptTile(
              key: ValueKey('saved-script-${script.id}'),
              script: script,
              onPlay: () => unawaited(_playSavedScript(script)),
              onEdit: () => unawaited(_openScriptEditor(existing: script)),
              onDelete: () => unawaited(_deleteSavedScript(script)),
            ),
      ],
    );
  }

  Widget _buildUpdatesTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'App Info',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        const Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.apps_outlined),
                title: Text('AK Teleprompt Recorder'),
                subtitle: Text('Version 1.0.0'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.storage_outlined),
                title: Text('Local storage'),
                subtitle: Text('Scripts and recordings are stored on this device.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy options'),
            trailing: const PrivacyOptionsButton(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _homeTheme,
      child: Scaffold(
        backgroundColor: _background,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFCFDFE),
                Color(0xFFF4F8FC),
                Color(0xFFE6ECF3),
              ],
              stops: [0, 0.58, 1],
            ),
          ),
          // Scaffold already positions its body below the system status bar.
          // Do not apply a second top SafeArea inset here.
          child: SafeArea(
            top: false,
            bottom: false,
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildHomeTab(),
                _buildScriptTab(),
                _buildUpdatesTab(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _HomeNavigationBar(
          selectedIndex: _selectedTab,
          onSelected: _selectTab,
        ),
      ),
    );
  }
}

class _ScriptBookAction extends StatelessWidget {
  const _ScriptBookAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF5DF),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 98,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9D7AA)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: const Color(0xFFB58A2B), size: 25),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  color: Color(0xFF614C22),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedScriptTile extends StatelessWidget {
  const _SavedScriptTile({
    super.key,
    required this.script,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
  });

  final SavedScript script;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final words = script.wordCount == 1 ? '1 word' : '${script.wordCount} words';
    final lines = script.lineCount == 1 ? '1 line' : '${script.lineCount} lines';
    return Card(
      color: Colors.white,
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    script.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF242A35),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$words · $lines',
                    style: const TextStyle(
                      color: Color(0xFF707784),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('script-play-${script.id}'),
              tooltip: 'Open ${script.title}',
              onPressed: onPlay,
              color: const Color(0xFF96701F),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFFFF2D8),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
            IconButton(
              key: ValueKey('script-edit-${script.id}'),
              tooltip: 'Edit ${script.title}',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              key: ValueKey('script-delete-${script.id}'),
              tooltip: 'Delete ${script.title}',
              onPressed: onDelete,
              color: const Color(0xFFB74747),
              icon: const Icon(Icons.delete_outline_rounded, size: 21),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoldSettingsControl extends StatelessWidget {
  const _GoldSettingsControl({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Settings',
      child: Tooltip(
        message: 'Settings',
        child: InkWell(
          key: const ValueKey('home-settings-control'),
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.35, -0.45),
                radius: 0.95,
                colors: [
                  Color(0xDFFFFFFF),
                  Color(0x78FFFFFF),
                  Color(0x18D8C18A),
                ],
                stops: [0, 0.62, 1],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.78),
                width: 1.1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1D9A7A37),
                  blurRadius: 15,
                  spreadRadius: 1,
                  offset: Offset(0, 4),
                ),
                BoxShadow(
                  color: Color(0x99FFFFFF),
                  blurRadius: 5,
                  offset: Offset(-2, -2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.settings_outlined,
              key: ValueKey('home-settings-gear'),
              size: 64,
              color: Color(0xFFB99132),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeFeatureGrid extends StatelessWidget {
  const _HomeFeatureGrid({
    required this.compact,
    required this.onSimple,
    required this.onCamera,
    required this.onAudio,
    required this.onLibrary,
  });

  final bool compact;
  final VoidCallback onSimple;
  final VoidCallback onCamera;
  final VoidCallback onAudio;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    final horizontalGap = compact ? 12.0 : 16.0;
    final verticalGap = compact ? 22.0 : 24.3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - horizontalGap) / 2;
        final cardHeight = cardWidth * 1.02;
        return SizedBox(
          height: cardHeight * 2 + verticalGap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.simple,
                              title: 'Simple Reading',
                              subtitle: 'Script + Voice Match',
                              onTap: onSimple,
                            ),
                          ),
                          SizedBox(width: horizontalGap),
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.camera,
                              title: 'Camera Reading',
                              subtitle: 'Script on Camera',
                              onTap: onCamera,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: verticalGap),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.audio,
                              title: 'Audio Only',
                              subtitle: 'Voice + Scrolling',
                              onTap: onAudio,
                            ),
                          ),
                          SizedBox(width: horizontalGap),
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.library,
                              title: 'Final Library',
                              subtitle: 'Saved Videos',
                              onTap: onLibrary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                child: Stack(
                  children: [
                    Positioned(
                      left: (cardWidth - 40) / 2,
                      top: cardHeight - 10,
                      width: 40,
                      height: verticalGap + 30,
                      child: const CustomPaint(
                        key: ValueKey('home-liquid-connector-left'),
                        painter: _LiquidConnectorPainter(),
                      ),
                    ),
                    Positioned(
                      left: cardWidth + horizontalGap + (cardWidth - 40) / 2,
                      top: cardHeight - 10,
                      width: 40,
                      height: verticalGap + 30,
                      child: const CustomPaint(
                        key: ValueKey('home-liquid-connector-right'),
                        painter: _LiquidConnectorPainter(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _FeatureKind { simple, camera, audio, library }

class _HomeFeatureCard extends StatelessWidget {
  const _HomeFeatureCard({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final _FeatureKind kind;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  List<Color> get _colors => switch (kind) {
        _FeatureKind.simple => const [Color(0xFF585EB5), Color(0xFF3D4391)],
        _FeatureKind.camera => const [Color(0xFFD94A35), Color(0xFFB92F20)],
        _FeatureKind.audio => const [Color(0xFF8B52B0), Color(0xFF663893)],
        _FeatureKind.library => const [Color(0xFF32AA97), Color(0xFF1B7D77)],
      };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Semantics(
      key: ValueKey('home-card-${kind.name}'),
      button: true,
      label: '$title. $subtitle',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(23),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
                stops: const [0.02, 1],
              ),
              borderRadius: BorderRadius.circular(23),
              border: Border.all(
                color: const Color(0xBFFFFFFF),
                width: 1.25,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.29),
                  blurRadius: 13,
                  spreadRadius: 0.25,
                  offset: const Offset(0, 6),
                ),
                const BoxShadow(
                  color: Color(0x88FFFFFF),
                  blurRadius: 2,
                  offset: Offset(-1, -2),
                ),
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(-3, -3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.25),
                            Colors.white.withValues(alpha: 0.02),
                            Colors.black.withValues(alpha: 0.10),
                          ],
                          stops: const [0, 0.34, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -38,
                    left: -22,
                    right: -22,
                    height: 100,
                    child: Transform.rotate(
                      angle: -0.12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.24),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 13, 8, 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: _FeatureArtwork(kind: kind),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.35,
                              shadows: [
                                Shadow(
                                  color: Color(0x44000000),
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.83),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureArtwork extends StatelessWidget {
  const _FeatureArtwork({required this.kind});

  final _FeatureKind kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(
          switch (kind) {
            _FeatureKind.simple => 114,
            _FeatureKind.camera => 97,
            _FeatureKind.audio => 100,
            _FeatureKind.library => 91,
          },
          switch (kind) {
            _FeatureKind.simple => 96,
            _FeatureKind.camera => 87,
            _FeatureKind.audio => 89,
            _FeatureKind.library => 89,
          },
        ),
        key: ValueKey('home-artwork-${kind.name}'),
        painter: _FeatureArtworkPainter(kind),
      );
}

/// Draws the illustrated icon compositions from the supplied reference with
/// light-weight vector paths instead of unrelated one-piece Material glyphs.
class _FeatureArtworkPainter extends CustomPainter {
  const _FeatureArtworkPainter(this.kind);

  final _FeatureKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 124, size.height / 104);
    switch (kind) {
      case _FeatureKind.simple:
        _paintOpenBook(canvas);
        break;
      case _FeatureKind.camera:
        _paintCameraEye(canvas);
        break;
      case _FeatureKind.audio:
        _paintAudioMicrophone(canvas);
        break;
      case _FeatureKind.library:
        _paintVideoFolder(canvas);
        break;
    }
    canvas.restore();
  }

  void _paintOpenBook(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final leftPage = Path()
      ..moveTo(59, 20)
      ..lineTo(29, 20)
      ..quadraticBezierTo(22, 20, 22, 28)
      ..lineTo(22, 78)
      ..lineTo(59, 78)
      ..close();
    final rightBook = Path()
      ..moveTo(65, 20)
      ..lineTo(91, 20)
      ..quadraticBezierTo(99, 20, 99, 28)
      ..lineTo(99, 78)
      ..lineTo(65, 78)
      ..close();
    canvas.drawPath(leftPage, ink);
    canvas.drawPath(rightBook, ink);
    canvas.drawLine(const Offset(62, 20), const Offset(62, 78), ink);
    canvas.drawCircle(const Offset(82, 49), 9, ink);
  }

  void _paintCameraEye(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final camera = Path()
      ..moveTo(28, 33)
      ..lineTo(40, 33)
      ..lineTo(48, 23)
      ..lineTo(76, 23)
      ..lineTo(84, 33)
      ..lineTo(96, 33)
      ..quadraticBezierTo(103, 33, 103, 41)
      ..lineTo(103, 76)
      ..quadraticBezierTo(103, 83, 96, 83)
      ..lineTo(28, 83)
      ..quadraticBezierTo(21, 83, 21, 76)
      ..lineTo(21, 41)
      ..quadraticBezierTo(21, 33, 28, 33)
      ..close();
    canvas.drawPath(camera, ink);
    canvas.drawCircle(const Offset(62, 58), 16, ink);
  }

  void _paintAudioMicrophone(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(48, 10, 28, 53),
        const Radius.circular(15),
      ),
      ink,
    );
    canvas.drawArc(const Rect.fromLTWH(31, 29, 62, 53), 0, math.pi, false, ink);
    canvas.drawLine(const Offset(62, 82), const Offset(62, 94), ink);
    canvas.drawLine(const Offset(43, 95), const Offset(81, 95), ink);
  }

  void _paintVideoFolder(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final folder = Path()
      ..moveTo(18, 34)
      ..lineTo(18, 27)
      ..quadraticBezierTo(18, 21, 25, 21)
      ..lineTo(49, 21)
      ..lineTo(58, 32)
      ..lineTo(98, 32)
      ..quadraticBezierTo(106, 32, 106, 40)
      ..lineTo(106, 76)
      ..quadraticBezierTo(106, 84, 98, 84)
      ..lineTo(26, 84)
      ..quadraticBezierTo(18, 84, 18, 76)
      ..close();
    canvas.drawPath(folder, ink);
    final play = Path()
      ..moveTo(54, 43)
      ..lineTo(54, 69)
      ..lineTo(76, 56)
      ..close();
    canvas.drawPath(play, ink);
  }

  @override
  bool shouldRepaint(covariant _FeatureArtworkPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

class _LiquidConnectorPainter extends CustomPainter {
  const _LiquidConnectorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final height = size.height;

    // Filled hourglass-shaped translucent ribbon. The source image has a
    // wide glass flare where it leaves/enters each card and a narrow waist.
    final liquid = Path()
      ..moveTo(2, 0)
      ..cubicTo(8, height * 0.14, 22, height * 0.23, center - 7, height * 0.43)
      ..cubicTo(center - 11, height * 0.60, 10, height * 0.82, 2, height)
      ..lineTo(size.width - 2, height)
      ..cubicTo(size.width - 10, height * 0.82, center + 11, height * 0.60, center + 7, height * 0.43)
      ..cubicTo(size.width - 22, height * 0.23, size.width - 8, height * 0.14, size.width - 2, 0)
      ..close();

    final softGlow = Paint()
      ..color = const Color(0x66FFFFFF)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 4.5);
    canvas.drawPath(liquid, softGlow);

    final glassFill = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, 0),
        Offset(0, height),
        const [
          Color(0x28FFFFFF),
          Color(0xA6FFFFFF),
          Color(0x70EAFBFF),
          Color(0x9CFFFFFF),
          Color(0x24FFFFFF),
        ],
        const [0.0, 0.18, 0.48, 0.82, 1.0],
      );
    canvas.drawPath(liquid, glassFill);

    final outerEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xAFFFFFFF);
    canvas.drawPath(liquid, outerEdge);

    // Two brighter edge reflections give the connector a curved, wet-glass
    // appearance rather than the look of a thin white line.
    final leftHighlight = Path()
      ..moveTo(3, 1)
      ..cubicTo(9, height * 0.18, 24, height * 0.27, center - 8, height * 0.45)
      ..cubicTo(center - 12, height * 0.61, 12, height * 0.82, 3, height - 1);
    final rightHighlight = Path()
      ..moveTo(size.width - 3, 1)
      ..cubicTo(size.width - 9, height * 0.18, size.width - 24, height * 0.27, center + 8, height * 0.45)
      ..cubicTo(center + 12, height * 0.61, size.width - 12, height * 0.82, size.width - 3, height - 1);

    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3
      ..color = const Color(0xBFFFFFFF)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 1.1);
    canvas.drawPath(leftHighlight, highlightPaint);
    canvas.drawPath(rightHighlight, highlightPaint);

    // A fine central glint follows the narrowed waist and fades toward both
    // cards, matching the glossy reflections in the reference artwork.
    final centerGlint = Path()
      ..moveTo(center - 1, height * 0.06)
      ..cubicTo(center + 2, height * 0.28, center - 2, height * 0.45, center, height * 0.56)
      ..cubicTo(center + 2, height * 0.73, center - 1, height * 0.86, center + 1, height * 0.98);
    final glintPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5
      ..color = const Color(0x88FFFFFF);
    canvas.drawPath(centerGlint, glintPaint);

    // Tiny translucent droplet at the end of the right-hand connector.
    final drop = Path()
      ..moveTo(center + 8, height * 0.70)
      ..cubicTo(center + 14, height * 0.80, center + 12, height * 0.89, center + 8, height * 0.92)
      ..cubicTo(center + 4, height * 0.88, center + 3, height * 0.80, center + 8, height * 0.70)
      ..close();
    canvas.drawPath(
      drop,
      Paint()..color = const Color(0x44FFFFFF),
    );
    canvas.drawPath(
      drop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x88FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidConnectorPainter oldDelegate) => false;
}

class _SponsoredAdPanel extends StatelessWidget {
  const _SponsoredAdPanel();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = MediaQuery.sizeOf(context);
        // ConsentedBannerAd sizes its adaptive request from MediaQuery width.
        // Give it the actual Home panel width so the native ad cannot overflow
        // the rounded sponsored tile.
        final adMedia = MediaQuery.of(context).copyWith(
          size: Size(constraints.maxWidth, screenSize.height),
        );

        return Container(
          key: const ValueKey('home-sponsored-ad'),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 62),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xBFFFFFFF),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x160D2440),
                blurRadius: 13,
                offset: Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Container(
                      key: const ValueKey('home-sponsored-ad-icon'),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EDF3),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.image_outlined,
                        color: Color(0xFF7B8794),
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 13),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sponsored Ad',
                            style: TextStyle(
                              color: Color(0xFF171B20),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Ad text goes here',
                            style: TextStyle(
                              color: Color(0xFF68727C),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              MediaQuery(
                data: adMedia,
                child: const ConsentedBannerAd(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeNavigationBar extends StatelessWidget {
  const _HomeNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              key: const ValueKey('home-bottom-navigation'),
              height: 66,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(40),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.96),
                  width: 1.4,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A172B49),
                    blurRadius: 18,
                    offset: Offset(0, 5),
                  ),
                  BoxShadow(
                    color: Color(0x99FFFFFF),
                    blurRadius: 3,
                    offset: Offset(-2, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _HomeNavigationItem(
                    label: 'Home',
                    selected: selectedIndex == 0,
                    onTap: () => onSelected(0),
                    icon: const _NavHomeGlyph(),
                  ),
                  _HomeNavigationItem(
                    label: 'Script Book',
                    selected: selectedIndex == 1,
                    onTap: () => onSelected(1),
                    icon: const _NavScriptGlyph(),
                  ),
                  _HomeNavigationItem(
                    label: 'Info',
                    selected: selectedIndex == 2,
                    onTap: () => onSelected(2),
                    icon: const _NavUpdatesGlyph(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeNavigationItem extends StatelessWidget {
  const _HomeNavigationItem({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: label,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFDDE4E9).withValues(alpha: 0.88)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                  border: selected
                      ? Border.all(color: Colors.white.withValues(alpha: 0.9))
                      : null,
                  boxShadow: selected
                      ? const [
                          BoxShadow(
                            color: Color(0x22FFFFFF),
                            blurRadius: 7,
                            offset: Offset(-2, -2),
                          ),
                          BoxShadow(
                            color: Color(0x110D2440),
                            blurRadius: 5,
                            offset: Offset(2, 3),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(height: 1),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        color: selected
                            ? const Color(0xFF8A6B32)
                            : const Color(0xFF68727C),
                        fontSize: 10.5,
                        height: 1,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavGlyph { home, script, updates }

class _NavHomeGlyph extends StatelessWidget {
  const _NavHomeGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.home),
      );
}

class _NavScriptGlyph extends StatelessWidget {
  const _NavScriptGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.script),
      );
}

class _NavUpdatesGlyph extends StatelessWidget {
  const _NavUpdatesGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.updates),
      );
}

class _NavGlyphPainter extends CustomPainter {
  const _NavGlyphPainter(this.kind);

  final _NavGlyph kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    switch (kind) {
      case _NavGlyph.home:
        _paintHome(canvas);
        break;
      case _NavGlyph.script:
        _paintScript(canvas);
        break;
      case _NavGlyph.updates:
        _paintUpdates(canvas);
        break;
    }
    canvas.restore();
  }

  void _paintHome(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF263B60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final roof = Path()
      ..moveTo(7, 22)
      ..lineTo(24, 8)
      ..lineTo(41, 22);
    canvas.drawPath(roof, ink);
    final house = Path()
      ..moveTo(12, 20)
      ..lineTo(12, 40)
      ..lineTo(36, 40)
      ..lineTo(36, 20);
    canvas.drawPath(house, ink);
    canvas.drawLine(const Offset(21, 40), const Offset(21, 28), ink);
    canvas.drawLine(const Offset(21, 28), const Offset(28, 28), ink);
    canvas.drawLine(const Offset(28, 28), const Offset(28, 40), ink);
  }

  void _paintScript(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF75828C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final book = Path()
      ..moveTo(7, 12)
      ..quadraticBezierTo(16, 10, 23, 15)
      ..lineTo(23, 39)
      ..quadraticBezierTo(15, 34, 7, 37)
      ..close()
      ..moveTo(41, 12)
      ..quadraticBezierTo(32, 10, 25, 15)
      ..lineTo(25, 39)
      ..quadraticBezierTo(33, 34, 41, 37)
      ..close();
    canvas.drawPath(book, ink);
    canvas.drawLine(const Offset(24, 15), const Offset(24, 39), ink..strokeWidth = 2.0);
  }

  void _paintUpdates(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF78858E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(24, 24), 16, ink);
    canvas.drawCircle(
      const Offset(24, 16),
      1.6,
      Paint()..color = const Color(0xFF78858E),
    );
    canvas.drawLine(const Offset(24, 21), const Offset(24, 32), ink);
  }

  @override
  bool shouldRepaint(covariant _NavGlyphPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

), '');
      await _scriptLibrary.saveScript(text, title: title);
      await _refreshScripts();
      _showScriptMessage('Text file imported into Script Book.');
    } catch (_) {
      _showScriptMessage('The text file could not be imported.');
    }
  }

  Future<void> _playSavedScript(SavedScript script) async {
    try {
      final text = await _scriptLibrary.loadScript(script.id);
      await ReaderSessionController.shared.loadScriptFromText(text);
      if (!mounted) return;
      await _openScreen(const ReadingModesScreen());
    } catch (_) {
      _showScriptMessage('The selected script could not be loaded.');
    }
  }

  Future<void> _deleteSavedScript(SavedScript script) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Script?'),
        content: Text('“${script.title}” will be removed from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB42318),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _scriptLibrary.deleteScript(script.id);
      await _refreshScripts();
      _showScriptMessage('Script deleted from this device.');
    } catch (_) {
      _showScriptMessage('The selected script could not be deleted.');
    }
  }

  void _selectTab(int index) {
    if (index < 0 || index > 2) return;
    if (index == 1) {
      setState(() {
        _selectedTab = index;
        _scriptLoading = true;
        _scriptLoadError = null;
      });
      unawaited(_refreshScript());
    } else if (_selectedTab != index) {
      setState(() => _selectedTab = index);
    }
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted && _selectedTab == 1) await _refreshScript();
  }

  void _showSettings() {
    // Load shared preferences only after the user opens Settings. Do not
    // construct LocalAppStorage during Splash/Home creation.
    final storage = LocalAppStorage();
    final settingsFuture = storage.loadSettings();
    ReaderSettings? currentSettings;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => Theme(
        data: _homeTheme,
        child: FutureBuilder<ReaderSettings>(
          future: settingsFuture,
          builder: (sheetContext, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 260,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return const SizedBox(
                height: 220,
                child: Center(child: Text('Settings could not be loaded.')),
              );
            }
            currentSettings ??= snapshot.data!;

            return StatefulBuilder(
              builder: (context, setSheetState) => FractionallySizedBox(
                heightFactor: 0.9,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: const PrivacyOptionsButton(),
                      ),
                    ),
                    Expanded(
                      child: SettingsFilterSheet(
                        settings: currentSettings!,
                        onChanged: (settings) {
                          final safeSettings = settings.sanitized();
                          setSheetState(() => currentSettings = safeSettings);
                          unawaited(_persistReaderSettings(storage, safeSettings));
                        },
                        showCameraSettings: false,
                        showVoiceSettings: false,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _persistReaderSettings(
    LocalAppStorage storage,
    ReaderSettings settings,
  ) async {
    try {
      await storage.saveSettings(settings);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings could not be saved.')),
      );
    }
  }

  Widget _buildHomeTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 380;
        final horizontal = compact ? 14.0 : 18.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 10),
          child: Column(
            children: [
              const Text(
                'AK Teleprompt Recorder',
                key: ValueKey('home-title'),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  color: Color(0xFF080A0D),
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.85,
                  height: 1.18,
                ),
              ),
              const SizedBox(height: 18),
              _GoldSettingsControl(onTap: _showSettings),
              const SizedBox(height: 14),
              _HomeFeatureGrid(
                compact: compact,
                onSimple: () => unawaited(
                  _openScreen(const ReadingModesScreen()),
                ),
                onCamera: () => unawaited(
                  _openScreen(const TeleprompterCameraScreen()),
                ),
                onAudio: () => unawaited(
                  _openScreen(const VoiceReadingScreen()),
                ),
                onLibrary: () => unawaited(
                  _openScreen(
                    const SavedRecordingsScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 33),
              if (_selectedTab == 0) const _SponsoredAdPanel(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScriptTab() {
    final scriptIsEmpty = _scriptText.trim().isEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'Script Book',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        if (_scriptLoading)
          const Center(child: CircularProgressIndicator())
        else if (_scriptLoadError != null)
          Text(
            _scriptLoadError!,
            style: const TextStyle(color: Color(0xFFB42318)),
          )
        else if (scriptIsEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.menu_book_outlined, size: 30),
                  const SizedBox(height: 10),
                  const Text(
                    'No saved script yet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () =>
                        unawaited(_openScreen(const ReadingModesScreen())),
                    icon: const Icon(Icons.add),
                    label: const Text('Choose Reading Mode'),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () =>
                  unawaited(_openScreen(const ReadingModesScreen())),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Choose Reading Mode'),
            ),
          ),
          SelectableText(
            _scriptText,
            style: const TextStyle(
              color: Color(0xFF263247),
              fontSize: 18,
              height: 1.65,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildUpdatesTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'App Info',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        const Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.apps_outlined),
                title: Text('AK Teleprompt Recorder'),
                subtitle: Text('Version 1.0.0'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.storage_outlined),
                title: Text('Local storage'),
                subtitle: Text('Scripts and recordings are stored on this device.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy options'),
            trailing: const PrivacyOptionsButton(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _homeTheme,
      child: Scaffold(
        backgroundColor: _background,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFCFDFE),
                Color(0xFFF4F8FC),
                Color(0xFFE6ECF3),
              ],
              stops: [0, 0.58, 1],
            ),
          ),
          // Scaffold already positions its body below the system status bar.
          // Do not apply a second top SafeArea inset here.
          child: SafeArea(
            top: false,
            bottom: false,
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildHomeTab(),
                _buildScriptTab(),
                _buildUpdatesTab(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _HomeNavigationBar(
          selectedIndex: _selectedTab,
          onSelected: _selectTab,
        ),
      ),
    );
  }
}

class _GoldSettingsControl extends StatelessWidget {
  const _GoldSettingsControl({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Settings',
      child: Tooltip(
        message: 'Settings',
        child: InkWell(
          key: const ValueKey('home-settings-control'),
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.35, -0.45),
                radius: 0.95,
                colors: [
                  Color(0xDFFFFFFF),
                  Color(0x78FFFFFF),
                  Color(0x18D8C18A),
                ],
                stops: [0, 0.62, 1],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.78),
                width: 1.1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1D9A7A37),
                  blurRadius: 15,
                  spreadRadius: 1,
                  offset: Offset(0, 4),
                ),
                BoxShadow(
                  color: Color(0x99FFFFFF),
                  blurRadius: 5,
                  offset: Offset(-2, -2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.settings_outlined,
              key: ValueKey('home-settings-gear'),
              size: 64,
              color: Color(0xFFB99132),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeFeatureGrid extends StatelessWidget {
  const _HomeFeatureGrid({
    required this.compact,
    required this.onSimple,
    required this.onCamera,
    required this.onAudio,
    required this.onLibrary,
  });

  final bool compact;
  final VoidCallback onSimple;
  final VoidCallback onCamera;
  final VoidCallback onAudio;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    final horizontalGap = compact ? 12.0 : 16.0;
    final verticalGap = compact ? 22.0 : 24.3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - horizontalGap) / 2;
        final cardHeight = cardWidth * 1.02;
        return SizedBox(
          height: cardHeight * 2 + verticalGap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.simple,
                              title: 'Simple Reading',
                              subtitle: 'Script + Voice Match',
                              onTap: onSimple,
                            ),
                          ),
                          SizedBox(width: horizontalGap),
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.camera,
                              title: 'Camera Reading',
                              subtitle: 'Script on Camera',
                              onTap: onCamera,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: verticalGap),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.audio,
                              title: 'Audio Only',
                              subtitle: 'Voice + Scrolling',
                              onTap: onAudio,
                            ),
                          ),
                          SizedBox(width: horizontalGap),
                          Expanded(
                            child: _HomeFeatureCard(
                              kind: _FeatureKind.library,
                              title: 'Final Library',
                              subtitle: 'Saved Videos',
                              onTap: onLibrary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                child: Stack(
                  children: [
                    Positioned(
                      left: (cardWidth - 40) / 2,
                      top: cardHeight - 10,
                      width: 40,
                      height: verticalGap + 30,
                      child: const CustomPaint(
                        key: ValueKey('home-liquid-connector-left'),
                        painter: _LiquidConnectorPainter(),
                      ),
                    ),
                    Positioned(
                      left: cardWidth + horizontalGap + (cardWidth - 40) / 2,
                      top: cardHeight - 10,
                      width: 40,
                      height: verticalGap + 30,
                      child: const CustomPaint(
                        key: ValueKey('home-liquid-connector-right'),
                        painter: _LiquidConnectorPainter(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _FeatureKind { simple, camera, audio, library }

class _HomeFeatureCard extends StatelessWidget {
  const _HomeFeatureCard({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final _FeatureKind kind;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  List<Color> get _colors => switch (kind) {
        _FeatureKind.simple => const [Color(0xFF585EB5), Color(0xFF3D4391)],
        _FeatureKind.camera => const [Color(0xFFD94A35), Color(0xFFB92F20)],
        _FeatureKind.audio => const [Color(0xFF8B52B0), Color(0xFF663893)],
        _FeatureKind.library => const [Color(0xFF32AA97), Color(0xFF1B7D77)],
      };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Semantics(
      key: ValueKey('home-card-${kind.name}'),
      button: true,
      label: '$title. $subtitle',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(23),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
                stops: const [0.02, 1],
              ),
              borderRadius: BorderRadius.circular(23),
              border: Border.all(
                color: const Color(0xBFFFFFFF),
                width: 1.25,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.29),
                  blurRadius: 13,
                  spreadRadius: 0.25,
                  offset: const Offset(0, 6),
                ),
                const BoxShadow(
                  color: Color(0x88FFFFFF),
                  blurRadius: 2,
                  offset: Offset(-1, -2),
                ),
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(-3, -3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.25),
                            Colors.white.withValues(alpha: 0.02),
                            Colors.black.withValues(alpha: 0.10),
                          ],
                          stops: const [0, 0.34, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -38,
                    left: -22,
                    right: -22,
                    height: 100,
                    child: Transform.rotate(
                      angle: -0.12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.24),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 13, 8, 12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: _FeatureArtwork(kind: kind),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.35,
                              shadows: [
                                Shadow(
                                  color: Color(0x44000000),
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.83),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureArtwork extends StatelessWidget {
  const _FeatureArtwork({required this.kind});

  final _FeatureKind kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(
          switch (kind) {
            _FeatureKind.simple => 114,
            _FeatureKind.camera => 97,
            _FeatureKind.audio => 100,
            _FeatureKind.library => 91,
          },
          switch (kind) {
            _FeatureKind.simple => 96,
            _FeatureKind.camera => 87,
            _FeatureKind.audio => 89,
            _FeatureKind.library => 89,
          },
        ),
        key: ValueKey('home-artwork-${kind.name}'),
        painter: _FeatureArtworkPainter(kind),
      );
}

/// Draws the illustrated icon compositions from the supplied reference with
/// light-weight vector paths instead of unrelated one-piece Material glyphs.
class _FeatureArtworkPainter extends CustomPainter {
  const _FeatureArtworkPainter(this.kind);

  final _FeatureKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 124, size.height / 104);
    switch (kind) {
      case _FeatureKind.simple:
        _paintOpenBook(canvas);
        break;
      case _FeatureKind.camera:
        _paintCameraEye(canvas);
        break;
      case _FeatureKind.audio:
        _paintAudioMicrophone(canvas);
        break;
      case _FeatureKind.library:
        _paintVideoFolder(canvas);
        break;
    }
    canvas.restore();
  }

  void _paintOpenBook(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final leftPage = Path()
      ..moveTo(59, 20)
      ..lineTo(29, 20)
      ..quadraticBezierTo(22, 20, 22, 28)
      ..lineTo(22, 78)
      ..lineTo(59, 78)
      ..close();
    final rightBook = Path()
      ..moveTo(65, 20)
      ..lineTo(91, 20)
      ..quadraticBezierTo(99, 20, 99, 28)
      ..lineTo(99, 78)
      ..lineTo(65, 78)
      ..close();
    canvas.drawPath(leftPage, ink);
    canvas.drawPath(rightBook, ink);
    canvas.drawLine(const Offset(62, 20), const Offset(62, 78), ink);
    canvas.drawCircle(const Offset(82, 49), 9, ink);
  }

  void _paintCameraEye(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final camera = Path()
      ..moveTo(28, 33)
      ..lineTo(40, 33)
      ..lineTo(48, 23)
      ..lineTo(76, 23)
      ..lineTo(84, 33)
      ..lineTo(96, 33)
      ..quadraticBezierTo(103, 33, 103, 41)
      ..lineTo(103, 76)
      ..quadraticBezierTo(103, 83, 96, 83)
      ..lineTo(28, 83)
      ..quadraticBezierTo(21, 83, 21, 76)
      ..lineTo(21, 41)
      ..quadraticBezierTo(21, 33, 28, 33)
      ..close();
    canvas.drawPath(camera, ink);
    canvas.drawCircle(const Offset(62, 58), 16, ink);
  }

  void _paintAudioMicrophone(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(48, 10, 28, 53),
        const Radius.circular(15),
      ),
      ink,
    );
    canvas.drawArc(const Rect.fromLTWH(31, 29, 62, 53), 0, math.pi, false, ink);
    canvas.drawLine(const Offset(62, 82), const Offset(62, 94), ink);
    canvas.drawLine(const Offset(43, 95), const Offset(81, 95), ink);
  }

  void _paintVideoFolder(Canvas canvas) {
    final ink = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final folder = Path()
      ..moveTo(18, 34)
      ..lineTo(18, 27)
      ..quadraticBezierTo(18, 21, 25, 21)
      ..lineTo(49, 21)
      ..lineTo(58, 32)
      ..lineTo(98, 32)
      ..quadraticBezierTo(106, 32, 106, 40)
      ..lineTo(106, 76)
      ..quadraticBezierTo(106, 84, 98, 84)
      ..lineTo(26, 84)
      ..quadraticBezierTo(18, 84, 18, 76)
      ..close();
    canvas.drawPath(folder, ink);
    final play = Path()
      ..moveTo(54, 43)
      ..lineTo(54, 69)
      ..lineTo(76, 56)
      ..close();
    canvas.drawPath(play, ink);
  }

  @override
  bool shouldRepaint(covariant _FeatureArtworkPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

class _LiquidConnectorPainter extends CustomPainter {
  const _LiquidConnectorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final height = size.height;

    // Filled hourglass-shaped translucent ribbon. The source image has a
    // wide glass flare where it leaves/enters each card and a narrow waist.
    final liquid = Path()
      ..moveTo(2, 0)
      ..cubicTo(8, height * 0.14, 22, height * 0.23, center - 7, height * 0.43)
      ..cubicTo(center - 11, height * 0.60, 10, height * 0.82, 2, height)
      ..lineTo(size.width - 2, height)
      ..cubicTo(size.width - 10, height * 0.82, center + 11, height * 0.60, center + 7, height * 0.43)
      ..cubicTo(size.width - 22, height * 0.23, size.width - 8, height * 0.14, size.width - 2, 0)
      ..close();

    final softGlow = Paint()
      ..color = const Color(0x66FFFFFF)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 4.5);
    canvas.drawPath(liquid, softGlow);

    final glassFill = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, 0),
        Offset(0, height),
        const [
          Color(0x28FFFFFF),
          Color(0xA6FFFFFF),
          Color(0x70EAFBFF),
          Color(0x9CFFFFFF),
          Color(0x24FFFFFF),
        ],
        const [0.0, 0.18, 0.48, 0.82, 1.0],
      );
    canvas.drawPath(liquid, glassFill);

    final outerEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xAFFFFFFF);
    canvas.drawPath(liquid, outerEdge);

    // Two brighter edge reflections give the connector a curved, wet-glass
    // appearance rather than the look of a thin white line.
    final leftHighlight = Path()
      ..moveTo(3, 1)
      ..cubicTo(9, height * 0.18, 24, height * 0.27, center - 8, height * 0.45)
      ..cubicTo(center - 12, height * 0.61, 12, height * 0.82, 3, height - 1);
    final rightHighlight = Path()
      ..moveTo(size.width - 3, 1)
      ..cubicTo(size.width - 9, height * 0.18, size.width - 24, height * 0.27, center + 8, height * 0.45)
      ..cubicTo(center + 12, height * 0.61, size.width - 12, height * 0.82, size.width - 3, height - 1);

    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3
      ..color = const Color(0xBFFFFFFF)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 1.1);
    canvas.drawPath(leftHighlight, highlightPaint);
    canvas.drawPath(rightHighlight, highlightPaint);

    // A fine central glint follows the narrowed waist and fades toward both
    // cards, matching the glossy reflections in the reference artwork.
    final centerGlint = Path()
      ..moveTo(center - 1, height * 0.06)
      ..cubicTo(center + 2, height * 0.28, center - 2, height * 0.45, center, height * 0.56)
      ..cubicTo(center + 2, height * 0.73, center - 1, height * 0.86, center + 1, height * 0.98);
    final glintPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5
      ..color = const Color(0x88FFFFFF);
    canvas.drawPath(centerGlint, glintPaint);

    // Tiny translucent droplet at the end of the right-hand connector.
    final drop = Path()
      ..moveTo(center + 8, height * 0.70)
      ..cubicTo(center + 14, height * 0.80, center + 12, height * 0.89, center + 8, height * 0.92)
      ..cubicTo(center + 4, height * 0.88, center + 3, height * 0.80, center + 8, height * 0.70)
      ..close();
    canvas.drawPath(
      drop,
      Paint()..color = const Color(0x44FFFFFF),
    );
    canvas.drawPath(
      drop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x88FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidConnectorPainter oldDelegate) => false;
}

class _SponsoredAdPanel extends StatelessWidget {
  const _SponsoredAdPanel();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = MediaQuery.sizeOf(context);
        // ConsentedBannerAd sizes its adaptive request from MediaQuery width.
        // Give it the actual Home panel width so the native ad cannot overflow
        // the rounded sponsored tile.
        final adMedia = MediaQuery.of(context).copyWith(
          size: Size(constraints.maxWidth, screenSize.height),
        );

        return Container(
          key: const ValueKey('home-sponsored-ad'),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 62),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xBFFFFFFF),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x160D2440),
                blurRadius: 13,
                offset: Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Container(
                      key: const ValueKey('home-sponsored-ad-icon'),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EDF3),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.image_outlined,
                        color: Color(0xFF7B8794),
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 13),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sponsored Ad',
                            style: TextStyle(
                              color: Color(0xFF171B20),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Ad text goes here',
                            style: TextStyle(
                              color: Color(0xFF68727C),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              MediaQuery(
                data: adMedia,
                child: const ConsentedBannerAd(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeNavigationBar extends StatelessWidget {
  const _HomeNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              key: const ValueKey('home-bottom-navigation'),
              height: 66,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(40),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.96),
                  width: 1.4,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A172B49),
                    blurRadius: 18,
                    offset: Offset(0, 5),
                  ),
                  BoxShadow(
                    color: Color(0x99FFFFFF),
                    blurRadius: 3,
                    offset: Offset(-2, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _HomeNavigationItem(
                    label: 'Home',
                    selected: selectedIndex == 0,
                    onTap: () => onSelected(0),
                    icon: const _NavHomeGlyph(),
                  ),
                  _HomeNavigationItem(
                    label: 'Script Book',
                    selected: selectedIndex == 1,
                    onTap: () => onSelected(1),
                    icon: const _NavScriptGlyph(),
                  ),
                  _HomeNavigationItem(
                    label: 'Info',
                    selected: selectedIndex == 2,
                    onTap: () => onSelected(2),
                    icon: const _NavUpdatesGlyph(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeNavigationItem extends StatelessWidget {
  const _HomeNavigationItem({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: label,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFDDE4E9).withValues(alpha: 0.88)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                  border: selected
                      ? Border.all(color: Colors.white.withValues(alpha: 0.9))
                      : null,
                  boxShadow: selected
                      ? const [
                          BoxShadow(
                            color: Color(0x22FFFFFF),
                            blurRadius: 7,
                            offset: Offset(-2, -2),
                          ),
                          BoxShadow(
                            color: Color(0x110D2440),
                            blurRadius: 5,
                            offset: Offset(2, 3),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(height: 1),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        color: selected
                            ? const Color(0xFF8A6B32)
                            : const Color(0xFF68727C),
                        fontSize: 10.5,
                        height: 1,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavGlyph { home, script, updates }

class _NavHomeGlyph extends StatelessWidget {
  const _NavHomeGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.home),
      );
}

class _NavScriptGlyph extends StatelessWidget {
  const _NavScriptGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.script),
      );
}

class _NavUpdatesGlyph extends StatelessWidget {
  const _NavUpdatesGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(24, 24),
        painter: _NavGlyphPainter(_NavGlyph.updates),
      );
}

class _NavGlyphPainter extends CustomPainter {
  const _NavGlyphPainter(this.kind);

  final _NavGlyph kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    switch (kind) {
      case _NavGlyph.home:
        _paintHome(canvas);
        break;
      case _NavGlyph.script:
        _paintScript(canvas);
        break;
      case _NavGlyph.updates:
        _paintUpdates(canvas);
        break;
    }
    canvas.restore();
  }

  void _paintHome(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF263B60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final roof = Path()
      ..moveTo(7, 22)
      ..lineTo(24, 8)
      ..lineTo(41, 22);
    canvas.drawPath(roof, ink);
    final house = Path()
      ..moveTo(12, 20)
      ..lineTo(12, 40)
      ..lineTo(36, 40)
      ..lineTo(36, 20);
    canvas.drawPath(house, ink);
    canvas.drawLine(const Offset(21, 40), const Offset(21, 28), ink);
    canvas.drawLine(const Offset(21, 28), const Offset(28, 28), ink);
    canvas.drawLine(const Offset(28, 28), const Offset(28, 40), ink);
  }

  void _paintScript(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF75828C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final book = Path()
      ..moveTo(7, 12)
      ..quadraticBezierTo(16, 10, 23, 15)
      ..lineTo(23, 39)
      ..quadraticBezierTo(15, 34, 7, 37)
      ..close()
      ..moveTo(41, 12)
      ..quadraticBezierTo(32, 10, 25, 15)
      ..lineTo(25, 39)
      ..quadraticBezierTo(33, 34, 41, 37)
      ..close();
    canvas.drawPath(book, ink);
    canvas.drawLine(const Offset(24, 15), const Offset(24, 39), ink..strokeWidth = 2.0);
  }

  void _paintUpdates(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF78858E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(24, 24), 16, ink);
    canvas.drawCircle(
      const Offset(24, 16),
      1.6,
      Paint()..color = const Color(0xFF78858E),
    );
    canvas.drawLine(const Offset(24, 21), const Offset(24, 32), ink);
  }

  @override
  bool shouldRepaint(covariant _NavGlyphPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

