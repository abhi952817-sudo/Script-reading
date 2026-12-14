import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../controllers/reader_session_controller.dart';
import '../../models/reader_settings.dart';
import '../../services/local_app_storage.dart';
import '../../services/recording_file_store.dart';
import '../../services/script_library_service.dart';
import '../widgets/privacy_options_button.dart';
import '../widgets/settings_filter_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.remoteControlEnabled,
    required this.onRemoteControlChanged,
    required this.onRemoteCommand,
  });

  final bool remoteControlEnabled;
  final ValueChanged<bool> onRemoteControlChanged;
  final ValueChanged<ReaderRemoteCommand> onRemoteCommand;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocalAppStorage _storage = LocalAppStorage();
  late Future<ReaderSettings> _settingsFuture;
  late bool _remoteEnabled;
  String _profileName = '';
  String _profileEmail = '';
  bool _profileLoading = true;

  @override
  void initState() {
    super.initState();
    _settingsFuture = _storage.loadSettings();
    _remoteEnabled = widget.remoteControlEnabled;
    unawaited(_loadLocalProfile());
  }

  Future<void> _loadLocalProfile() async {
    try {
      final values = await Future.wait<String?>([
        _storage.loadProfileName(),
        _storage.loadProfileEmail(),
      ]);
      if (!mounted) return;
      setState(() {
        _profileName = values[0] ?? '';
        _profileEmail = values[1] ?? '';
        _profileLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _profileLoading = false);
    }
  }

  String _profileInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return 'AK';
    final first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return first.toUpperCase();
    final last = String.fromCharCode(parts.last.runes.first);
    return '$first$last'.toUpperCase();
  }

  Future<void> _editLocalProfile() async {
    var name = _profileName;
    var email = _profileEmail;
    try {
      final result = await showDialog<(String, String)>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Local Profile'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    key: const ValueKey('local-profile-name'),
                    initialValue: name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    onChanged: (value) => setDialogState(() => name = value),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const ValueKey('local-profile-email'),
                    initialValue: email,
                    keyboardType: TextInputType.emailAddress,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Email address (optional)',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    onChanged: (value) => setDialogState(() => email = value),
                  ),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Saved only on this device. This does not create an account or send details to a server.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF697386)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('local-profile-save'),
                onPressed: () => Navigator.of(dialogContext).pop((
                  name,
                  email,
                )),
                child: const Text('Save Profile'),
              ),
            ],
          ),
        ),
      );
      if (result == null || !mounted) return;
      await _storage.saveLocalProfile(
        name: result.$1,
        email: result.$2,
      );
      if (!mounted) return;
      setState(() {
        _profileName = result.$1.trim();
        _profileEmail = result.$2.trim();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local profile saved on this device.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local profile could not be saved.')),
      );
    }
  }

  Future<void> _openSettingsPanel({
    required ReaderSettings initialSettings,
    required bool showReaderSettings,
  }) async {
    var currentSettings = initialSettings;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => FractionallySizedBox(
          heightFactor: 0.92,
          child: SettingsFilterSheet(
            settings: currentSettings,
            showReaderSettings: showReaderSettings,
            showCameraSettings: !showReaderSettings,
            showVoiceSettings: showReaderSettings,
            onChanged: (updated) {
              final safe = updated.sanitized();
              setSheetState(() => currentSettings = safe);
              unawaited(_persistSettings(safe));
            },
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _settingsFuture = _storage.loadSettings());
  }

  Future<void> _persistSettings(ReaderSettings settings) async {
    try {
      await _storage.saveSettings(settings);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings could not be saved.')),
        );
      }
    }
  }

  Future<void> _showLogoutInformation() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Local Device Profile'),
        content: const Text(
          'This version stores scripts and recordings on this device. '
          'It does not use a sign-in account, so there is no account to log out of.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAppData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete All App Data?'),
        content: const Text(
          'This permanently removes saved scripts, local recordings and app settings '
          'from this device. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB42318),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete All Data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final session = ReaderSessionController.shared;
      await session.clearScript();
      await session.updateSettings(const ReaderSettings());
      await ScriptLibraryService().clearAll();
      await RecordingFileStore().clearAllRecordings();
      await _storage.clearAll();
      if (!mounted) return;
      setState(() {
        _settingsFuture = Future.value(const ReaderSettings());
        _profileName = '';
        _profileEmail = '';
        _profileLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('App-private scripts, recordings and settings were deleted.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('App data could not be fully deleted. Check device storage.'),
        ),
      );
    }
  }

  Widget _settingsCategory({
    required IconData icon,
    required String title,
    required VoidCallback onOpen,
  }) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF98752B)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onOpen,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.light(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF98752B),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F2FA),
      ),
      child: Scaffold(
      backgroundColor: const Color(0xFFF3F2FA),
      body: FutureBuilder<ReaderSettings>(
        future: _settingsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('Settings could not be loaded.'));
          }
          final settings = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Text('Settings', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xFF202633))),
                    SizedBox(height: 3),
                    Text('AK Teleprompt Recorder', style: TextStyle(fontSize: 13, color: Color(0xFF98752B), fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Card(
                key: const ValueKey('local-profile-card'),
                child: ListTile(
                  onTap: _profileLoading ? null : _editLocalProfile,
                  leading: CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0xFFFFF0CD),
                    child: Text(
                      _profileLoading ? '…' : _profileInitials(_profileName),
                      style: const TextStyle(
                        color: Color(0xFF98752B),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  title: Text(
                    _profileName.isEmpty ? 'Your name' : _profileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _profileEmail.isEmpty
                        ? 'AK TELEPROMP RECORDER · Local profile'
                        : _profileEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(
                    Icons.edit_outlined,
                    color: Color(0xFF98752B),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bluetooth, color: Color(0xFF2769B0)),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Remote Control',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            _remoteEnabled ? 'Listening' : 'Off',
                            style: TextStyle(
                              color: _remoteEnabled
                                  ? const Color(0xFF237A4B)
                                  : const Color(0xFF697386),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Pair a standard Bluetooth HID remote or keyboard in Android Bluetooth Settings first. '
                        'Connect enables this app to receive its key events; the app does not scan for or pair Bluetooth devices itself.',
                        style: TextStyle(fontSize: 12, height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('remote-control-connect'),
                          onPressed: () {
                            setState(() => _remoteEnabled = !_remoteEnabled);
                            widget.onRemoteControlChanged(_remoteEnabled);
                          },
                          icon: Icon(
                            _remoteEnabled
                                ? Icons.bluetooth_disabled
                                : Icons.bluetooth_connected,
                          ),
                          label: Text(
                            _remoteEnabled ? 'Disconnect' : 'Connect',
                          ),
                        ),
                      ),
                      const Divider(height: 22),
                      const Text(
                        'Remote controls',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => widget.onRemoteCommand(
                                ReaderRemoteCommand.togglePlayback,
                              ),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Play / Pause'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => widget.onRemoteCommand(
                                ReaderRemoteCommand.scrollUp,
                              ),
                              icon: const Icon(Icons.keyboard_arrow_up_rounded),
                              label: const Text('Scroll Up'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => widget.onRemoteCommand(
                                ReaderRemoteCommand.scrollDown,
                              ),
                              icon: const Icon(Icons.keyboard_arrow_down_rounded),
                              label: const Text('Scroll Down'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 8, 4, 8),
                child: Text('COLLAPSED SETTINGS', style: TextStyle(color: Color(0xFF68727C), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              ),
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    _settingsCategory(
                      icon: Icons.menu_book_outlined,
                      title: 'Simple Script Scrolling',
                      onOpen: () => unawaited(_openSettingsPanel(initialSettings: settings, showReaderSettings: true)),
                    ),
                    const Divider(height: 1, indent: 56),
                    _settingsCategory(
                      icon: Icons.videocam_outlined,
                      title: 'Camera Recording & Video',
                      onOpen: () => unawaited(_openSettingsPanel(initialSettings: settings, showReaderSettings: false)),
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.logout_outlined, color: Color(0xFFB74747)),
                      title: const Text('Logout', style: TextStyle(color: Color(0xFFB74747))),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFB74747)),
                      onTap: _showLogoutInformation,
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.delete_forever_outlined, color: Color(0xFFB74747)),
                      title: const Text('Delete App Data', style: TextStyle(color: Color(0xFFB74747))),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFB74747)),
                      onTap: _deleteAppData,
                    ),
                  ],
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy options'),
                  trailing: const PrivacyOptionsButton(),
                ),
              ),
            ],
          );
        },
      ),
    ),
    );
  }
}
