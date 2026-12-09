import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/local_app_storage.dart';
import '../widgets/consented_banner_ad.dart';
import '../widgets/privacy_options_button.dart';
import 'simple_reading_screen.dart';
import 'saved_recordings_screen.dart';
import 'teleprompter_camera_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _homeBackground = Color(0xFFF5F7FB);
  static const _navSelected = Color(0xFF263B60);
  static const _gold = Color(0xFFC59A3B);

  static final ThemeData _homeTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _navSelected,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: _homeBackground,
    textTheme: ThemeData.light().textTheme,
  );

  int _selectedTab = 0;
  String _scriptText = '';
  bool _scriptLoading = false;
  String? _scriptLoadError;

  Future<void> _refreshScript() async {
    try {
      final storedScript = await LocalAppStorage().loadLastScript();
      if (!mounted) return;
      setState(() {
        _scriptText = storedScript ?? '';
        _scriptLoadError = null;
        _scriptLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _scriptLoadError = 'The saved script could not be loaded.';
        _scriptLoading = false;
      });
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
      return;
    }
    if (_selectedTab != index) {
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
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => Theme(
        data: _homeTheme,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Settings',
                style: TextStyle(
                  color: Color(0xFF263B60),
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Profile settings will be added after the profile details and options are finalized.',
                style: TextStyle(
                  color: Color(0xFF596579),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              const PrivacyOptionsButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
      children: [
        const Text(
          'AK Teleprompt Recorder',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: _showSettings,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.settings,
                    color: _gold,
                    size: 48,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Settings',
                    style: TextStyle(
                      color: Color(0xFF987426),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: 0.9,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _HomeFeatureCard(
              icon: Icons.menu_book_rounded,
              title: 'Simple Reading',
              subtitle: 'Script + Voice Recording',
              colors: const [Color(0xFF5368C7), Color(0xFF344A9E)],
              onTap: () => unawaited(
                _openScreen(const SimpleReadingScreen()),
              ),
            ),
            _HomeFeatureCard(
              icon: Icons.mic_none_rounded,
              title: 'Voice Recording Library',
              subtitle: 'Saved audio recordings',
              colors: const [Color(0xFF9A4CB9), Color(0xFF703394)],
              onTap: () => unawaited(
                _openScreen(
                  const SavedRecordingsScreen(
                    filter: SavedRecordingsFilter.voice,
                  ),
                ),
              ),
            ),
            _HomeFeatureCard(
              icon: Icons.videocam_rounded,
              title: 'Camera Reading',
              subtitle: 'Video + Script Reading',
              colors: const [Color(0xFFEF866B), Color(0xFFD75E50)],
              onTap: () => unawaited(
                _openScreen(const TeleprompterCameraScreen()),
              ),
            ),
            _HomeFeatureCard(
              icon: Icons.video_library_rounded,
              title: 'Video Recording Library',
              subtitle: 'Saved videos',
              colors: const [Color(0xFF26A99A), Color(0xFF168579)],
              onTap: () => unawaited(
                _openScreen(
                  const SavedRecordingsScreen(
                    filter: SavedRecordingsFilter.video,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScriptTab() {
    final scriptIsEmpty = _scriptText.trim().isEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'Script',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'The latest script loaded in Simple Reading or Camera Reading appears here.',
          style: TextStyle(
            color: Color(0xFF687386),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        if (_scriptLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_scriptLoadError != null)
          Text(
            _scriptLoadError!,
            style: const TextStyle(color: Color(0xFFB42318)),
          )
        else if (scriptIsEmpty)
          const Text(
            'No script has been loaded yet. Paste or open a script in Simple Reading or Camera Reading. It will appear here after you load it.',
            style: TextStyle(
              color: Color(0xFF687386),
              height: 1.55,
              fontSize: 16,
            ),
          )
        else
          SelectableText(
            _scriptText,
            style: const TextStyle(
              color: Color(0xFF263247),
              fontSize: 18,
              height: 1.65,
            ),
          ),
      ],
    );
  }

  Widget _buildUpdatesTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
      children: [
        const Text(
          'App Updates',
          style: TextStyle(
            color: Color(0xFF1E2F50),
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'App information, release notes and announcements.',
          style: TextStyle(
            color: Color(0xFF687386),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE5EAF2)),
          ),
          child: const Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Latest updates',
                  style: TextStyle(
                    color: Color(0xFF263B60),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'There are no published updates yet. New releases and feature announcements will appear here.',
                  style: TextStyle(
                    color: Color(0xFF687386),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE5EAF2)),
          ),
          child: const Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'App information',
                  style: TextStyle(
                    color: Color(0xFF263B60),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'This section will contain app details, official website links, important notices and announcements about other apps. Links will be shown here when they are provided and verified.',
                  style: TextStyle(
                    color: Color(0xFF687386),
                    height: 1.5,
                  ),
                ),
              ],
            ),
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
        backgroundColor: _homeBackground,
        body: SafeArea(
          child: IndexedStack(
            index: _selectedTab,
            children: [
              _buildHomeTab(),
              _buildScriptTab(),
              _buildUpdatesTab(),
            ],
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: const ConsentedBannerAd(),
            ),
            _HomeNavigationBar(
              selectedIndex: _selectedTab,
              onSelected: _selectTab,
            ),
          ],
        ),
      ),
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
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
        child: Container(
          height: 66,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(36),
            boxShadow: const [
              BoxShadow(
                color: Color(0x160E1D3C),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              _HomeNavigationItem(
                label: 'Home',
                icon: Icons.home_rounded,
                selected: selectedIndex == 0,
                onTap: () => onSelected(0),
              ),
              _HomeNavigationItem(
                label: 'Script',
                icon: Icons.menu_book_rounded,
                selected: selectedIndex == 1,
                onTap: () => onSelected(1),
              ),
              _HomeNavigationItem(
                label: 'Updates',
                icon: Icons.info_outline_rounded,
                selected: selectedIndex == 2,
                onTap: () => onSelected(2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeNavigationItem extends StatelessWidget {
  const _HomeNavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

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
            borderRadius: BorderRadius.circular(32),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: 66,
                height: 48,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFE8EDF5)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: selected
                      ? const Color(0xFF263B60)
                      : const Color(0xFF697589),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeFeatureCard extends StatelessWidget {
  const _HomeFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.32),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: Colors.white,
                  size: 38,
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFECEFF7),
                    fontSize: 12,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
