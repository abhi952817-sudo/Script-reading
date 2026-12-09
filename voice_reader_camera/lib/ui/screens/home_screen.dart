import 'dart:async';
import 'dart:ui' as ui;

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
  static const _background = Color(0xFFF4F8FC);
  static const _navInk = Color(0xFF26364F);
  static const _gold = Color(0xFFC69B43);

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
    } catch (_) {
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
                  color: _navInk,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Profile settings will be added after the profile details and options are finalized.',
                style: TextStyle(color: Color(0xFF596579), height: 1.45),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 380;
        final horizontal = compact ? 15.0 : 20.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontal, 18, horizontal, 18),
          child: Column(
            children: [
              const Text(
                'AK Teleprompt Recorder',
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
              const SizedBox(height: 22),
              _GoldSettingsControl(onTap: _showSettings),
              const SizedBox(height: 27),
              _HomeFeatureGrid(
                compact: compact,
                onSimple: () => unawaited(
                  _openScreen(const SimpleReadingScreen()),
                ),
                onCamera: () => unawaited(
                  _openScreen(const TeleprompterCameraScreen()),
                ),
                onAudio: () => unawaited(
                  _openScreen(
                    const SavedRecordingsScreen(
                      filter: SavedRecordingsFilter.voice,
                    ),
                  ),
                ),
                onLibrary: () => unawaited(
                  _openScreen(
                    const SavedRecordingsScreen(
                      filter: SavedRecordingsFilter.video,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const _SponsoredAdPanel(),
              const SizedBox(height: 4),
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
          style: TextStyle(color: Color(0xFF687386), height: 1.45),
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
          style: TextStyle(color: Color(0xFF687386), height: 1.45),
        ),
        const SizedBox(height: 20),
        const _InfoCard(
          title: 'Latest updates',
          description:
              'There are no published updates yet. New releases and feature announcements will appear here.',
        ),
        const SizedBox(height: 12),
        const _InfoCard(
          title: 'App information',
          description:
              'This section will contain app details, official website links, important notices and announcements about other apps. Links will be shown here when they are provided and verified.',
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
                Color(0xFFEAF1F7),
              ],
              stops: [0, 0.58, 1],
            ),
          ),
          child: SafeArea(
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(32),
        child: SizedBox(
          width: 112,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFF4C9),
                      Color(0xFFE6C46E),
                      Color(0xFFB9852E),
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55A77B25),
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                    BoxShadow(
                      color: Color(0xBFFFFFF0),
                      blurRadius: 2,
                      offset: Offset(-2, -2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.settings_rounded,
                  size: 66,
                  color: Color(0xFFB18432),
                  shadows: [
                    Shadow(
                      color: Color(0x99FFF6D5),
                      blurRadius: 3,
                      offset: Offset(-1, -2),
                    ),
                    Shadow(
                      color: Color(0x55704B13),
                      blurRadius: 3,
                      offset: Offset(2, 3),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Settings',
                style: TextStyle(
                  color: Color(0xFF9B7B35),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ],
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
    final gap = compact ? 12.0 : 15.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - gap) / 2;
        final cardHeight = cardWidth * 1.02;
        return SizedBox(
          height: cardHeight * 2 + gap,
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
                          SizedBox(width: gap),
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
                    SizedBox(height: gap),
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
                          SizedBox(width: gap),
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
                child: Center(
                  child: SizedBox(
                    width: gap + 34,
                    height: gap + 34,
                    child: CustomPaint(painter: _LiquidConnectorPainter()),
                  ),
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
        _FeatureKind.simple => const [Color(0xFF6876D4), Color(0xFF263C91)],
        _FeatureKind.camera => const [Color(0xFFFFA184), Color(0xFFE65F4E)],
        _FeatureKind.audio => const [Color(0xFFB75AD0), Color(0xFF71319A)],
        _FeatureKind.library => const [Color(0xFF39BDAA), Color(0xFF087F78)],
      };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(29),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(29),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
                stops: const [0.02, 1],
              ),
              borderRadius: BorderRadius.circular(29),
              border: Border.all(
                color: const Color(0xBFFFFFFF),
                width: 1.25,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.29),
                  blurRadius: 15,
                  spreadRadius: 0.5,
                  offset: const Offset(0, 8),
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
              borderRadius: BorderRadius.circular(28),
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
  Widget build(BuildContext context) {
    const white = Color(0xFFF8FAFF);
    switch (kind) {
      case _FeatureKind.simple:
        return SizedBox(
          width: 112,
          height: 94,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.menu_book_rounded, size: 83, color: white.withValues(alpha: 0.95)),
              Positioned(
                right: 1,
                bottom: 0,
                child: _IconBubble(
                  child: const Icon(Icons.mic_none_rounded, size: 27, color: Color(0xFF5665B4)),
                ),
              ),
            ],
          ),
        );
      case _FeatureKind.camera:
        return SizedBox(
          width: 120,
          height: 94,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.photo_camera_rounded, size: 82, color: white),
              Positioned(
                bottom: 2,
                right: 0,
                child: Transform.rotate(
                  angle: -0.12,
                  child: const Icon(Icons.visibility_rounded, size: 39, color: Color(0xFFFFE4DC)),
                ),
              ),
              Positioned(
                top: 18,
                left: 39,
                child: Icon(Icons.subject_rounded, size: 30, color: Color(0xFFE77B66)),
              ),
            ],
          ),
        );
      case _FeatureKind.audio:
        return SizedBox(
          width: 118,
          height: 94,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned(
                left: 4,
                bottom: 0,
                child: Icon(Icons.mic_rounded, size: 78, color: white),
              ),
              Positioned(
                right: 0,
                top: 21,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SoundLine(width: 45),
                    const SizedBox(height: 7),
                    _SoundLine(width: 35),
                    const SizedBox(height: 7),
                    _SoundLine(width: 42),
                    const SizedBox(height: 7),
                    _SoundLine(width: 28),
                  ],
                ),
              ),
            ],
          ),
        );
      case _FeatureKind.library:
        return SizedBox(
          width: 120,
          height: 94,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 12,
                top: 7,
                child: Icon(Icons.folder_rounded, size: 80, color: white.withValues(alpha: 0.48)),
              ),
              Positioned(
                left: 7,
                top: 22,
                child: Transform.rotate(
                  angle: 0.06,
                  child: const Icon(Icons.folder_rounded, size: 80, color: Color(0xFFE2FFF8)),
                ),
              ),
              const Positioned(
                left: 36,
                top: 40,
                child: Icon(Icons.play_arrow_rounded, size: 35, color: Color(0xFF168E83)),
              ),
              const Positioned(
                right: 0,
                bottom: 3,
                child: Icon(Icons.videocam_rounded, size: 37, color: white),
              ),
            ],
          ),
        );
    }
  }
}

class _IconBubble extends StatelessWidget {
  const _IconBubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 43,
      height: 43,
      decoration: BoxDecoration(
        color: const Color(0xFFE9F0FF),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x550D1740),
            blurRadius: 7,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

class _SoundLine extends StatelessWidget {
  const _SoundLine({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 4,
        decoration: BoxDecoration(
          color: const Color(0xFFF4E8FF),
          borderRadius: BorderRadius.circular(5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55702A91),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
      );
}

class _LiquidConnectorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final top = Path()
      ..moveTo(center - 8, 0)
      ..cubicTo(center - 8, size.height * 0.30, center - 18, size.height * 0.36, center - 9, size.height * 0.52)
      ..cubicTo(center - 2, size.height * 0.66, center + 7, size.height * 0.70, center + 7, size.height);
    final bottom = Path()
      ..moveTo(center + 8, 0)
      ..cubicTo(center + 8, size.height * 0.30, center + 18, size.height * 0.36, center + 9, size.height * 0.52)
      ..cubicTo(center + 2, size.height * 0.66, center - 7, size.height * 0.70, center - 7, size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..shader = const LinearGradient(
        colors: [
          Color(0x00FFFFFF),
          Color(0xCCFFFFFF),
          Color(0x66DDFBFF),
          Color(0x00FFFFFF),
        ],
      ).createShader(Offset.zero & size)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 1.8);
    canvas.drawPath(top, paint);
    canvas.drawPath(bottom, paint..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _LiquidConnectorPainter oldDelegate) => false;
}

class _SponsoredAdPanel extends StatelessWidget {
  const _SponsoredAdPanel();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xBFFFFFFF), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x160D2440),
                blurRadius: 13,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EEF2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.image_rounded,
                        color: Color(0xFFA6B2BC),
                        size: 34,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sponsored Ad',
                            style: TextStyle(
                              color: Color(0xFF171B20),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Neat, tidy ad graphic and call-to-action badge',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF68727D),
                              fontSize: 11.5,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const ConsentedBannerAd(),
            ],
          ),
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
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 70,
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
                    label: 'Script',
                    selected: selectedIndex == 1,
                    onTap: () => onSelected(1),
                    icon: const _NavScriptGlyph(),
                  ),
                  _HomeNavigationItem(
                    label: 'Updates',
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
                width: 94,
                height: 56,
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
                child: Center(child: icon),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavHomeGlyph extends StatelessWidget {
  const _NavHomeGlyph();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.home_rounded, size: 43, color: Color(0xFF263B60)),
            Positioned(
              bottom: 8,
              child: Icon(Icons.menu_book_rounded, size: 18, color: Color(0xFF263B60)),
            ),
          ],
        ),
      );
}

class _NavScriptGlyph extends StatelessWidget {
  const _NavScriptGlyph();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.menu_book_rounded, size: 42, color: Color(0xFF73818C)),
            Positioned(
              top: 1,
              child: Icon(Icons.account_circle_rounded, size: 18, color: Color(0xFF73818C)),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF73818C)),
            ),
          ],
        ),
      );
}

class _NavUpdatesGlyph extends StatelessWidget {
  const _NavUpdatesGlyph();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.info_outline_rounded, size: 40, color: Color(0xFF73818C)),
            Positioned(
              top: 0,
              right: 0,
              child: Icon(Icons.refresh_rounded, size: 17, color: Color(0xFF73818C)),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Icon(Icons.play_circle_fill_rounded, size: 19, color: Color(0xFF73818C)),
            ),
          ],
        ),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE5EAF2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _HomeScreenState._navInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFF596579),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
}
