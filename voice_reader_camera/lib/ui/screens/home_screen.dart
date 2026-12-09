import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../services/local_app_storage.dart';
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
        final horizontal = compact ? 14.0 : 18.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontal, 82, horizontal, 10),
          child: Column(
            children: [
              const Text(
                'AK Teleprompt Recorder',
                key: const ValueKey('home-title'),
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
              const SizedBox(height: 6),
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
              const SizedBox(height: 33),
              const _SponsoredAdPanel(),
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(32),
        child: SizedBox(
          width: 112,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 112,
                height: 76,
                key: const ValueKey('home-settings-gear'),
                child: const Center(
                  child: CustomPaint(
                    size: Size(76, 76),
                    painter: _GoldGearPainter(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Settings',
                style: TextStyle(
                  color: Color(0xFF9B7B35),
                  fontSize: 15,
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


class _GoldGearPainter extends CustomPainter {
  const _GoldGearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const teeth = 10;
    final path = Path()..fillType = PathFillType.evenOdd;
    for (var tooth = 0; tooth < teeth; tooth++) {
      final base = (tooth * 2 * 3.141592653589793) / teeth;
      final angles = [
        base - 0.15,
        base - 0.105,
        base + 0.105,
        base + 0.15,
      ];
      final radii = [26.0, 33.0, 33.0, 26.0];
      for (var point = 0; point < angles.length; point++) {
        final p = Offset(
          center.dx + radii[point] * math.cos(angles[point]),
          center.dy + radii[point] * math.sin(angles[point]),
        );
        if (tooth == 0 && point == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      final next = base + (2 * 3.141592653589793 / teeth) - 0.15;
      final p = Offset(center.dx + 26 * math.cos(next), center.dy + 26 * math.sin(next));
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    path.addOval(Rect.fromCircle(center: center, radius: 12.5));

    canvas.drawShadow(path, const Color(0x886D501C), 5, true);
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(12, 10),
          const Offset(60, 62),
          const [
            Color(0xFFFFF2B9),
            Color(0xFFE6C46E),
            Color(0xFFAF7C28),
          ],
          const [0, 0.52, 1],
        ),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFE9CE83)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = const Color(0xFFFFFDF2)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = const Color(0xFFB78A37)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _GoldGearPainter oldDelegate) => false;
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
        _FeatureKind.camera => const [Color(0xFFEF8A6D), Color(0xFFE26E59)],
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
    final left = Path()
      ..moveTo(61, 22)
      ..cubicTo(49, 17, 35, 17, 20, 21)
      ..lineTo(20, 70)
      ..cubicTo(35, 66, 49, 67, 61, 74)
      ..close();
    final right = Path()
      ..moveTo(63, 22)
      ..cubicTo(76, 17, 90, 17, 105, 21)
      ..lineTo(105, 70)
      ..cubicTo(90, 66, 76, 67, 63, 74)
      ..close();

    canvas.drawShadow(left, const Color(0x88303D83), 5, true);
    canvas.drawShadow(right, const Color(0x88303D83), 5, true);
    final pagePaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(25, 18),
        const Offset(92, 78),
        const [Color(0xFFFFFFFF), Color(0xFFDDE5FF)],
      );
    canvas.drawPath(left, pagePaint);
    canvas.drawPath(right, pagePaint);
    final edge = Paint()
      ..color = const Color(0xFFD8E0FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawPath(left, edge);
    canvas.drawPath(right, edge);
    canvas.drawLine(
      const Offset(62, 22),
      const Offset(62, 74),
      Paint()
        ..color = const Color(0xFFAEBBEA)
        ..strokeWidth = 2.1,
    );

    final textPaint = Paint()
      ..color = const Color(0xFF6576B9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var line = 0; line < 5; line++) {
      final y = 32.0 + line * 7.2;
      canvas.drawPath(
        Path()
          ..moveTo(29, y)
          ..quadraticBezierTo(42, y - 2, 53, y + 3),
        textPaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(70, y + 3)
          ..quadraticBezierTo(83, y - 2, 96, y),
        textPaint,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(21, 73)
        ..quadraticBezierTo(43, 69, 61, 78)
        ..quadraticBezierTo(83, 69, 104, 73),
      Paint()
        ..color = const Color(0xFFB9C5EE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Small circular microphone badge overlapping the lower page corner.
    canvas.drawShadow(
      Path()..addOval(Rect.fromCircle(center: const Offset(95, 77), radius: 17)),
      const Color(0x88303D83),
      5,
      true,
    );
    canvas.drawCircle(const Offset(95, 77), 17, Paint()..color = const Color(0xFFEAF0FF));
    canvas.drawCircle(
      const Offset(95, 77),
      16,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final mic = Paint()
      ..color = const Color(0xFF6175BF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(91, 68, 8, 14),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF6175BF),
    );
    canvas.drawArc(const Rect.fromLTWH(87, 72, 16, 16), 0, 3.14, false, mic);
    canvas.drawLine(const Offset(95, 86), const Offset(95, 90), mic);
    canvas.drawLine(const Offset(90, 90), const Offset(100, 90), mic);
  }

  void _paintCameraEye(Canvas canvas) {
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(18, 27, 86, 48),
      const Radius.circular(9),
    );
    final bodyPath = Path()..addRRect(body);
    canvas.drawShadow(bodyPath, const Color(0x887A382F), 5, true);
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(25, 27),
          const Offset(90, 76),
          const [Color(0xFFFFE2D8), Color(0xFFF4A18D)],
        ),
    );
    final top = Path()
      ..moveTo(35, 28)
      ..lineTo(43, 16)
      ..quadraticBezierTo(45, 13, 50, 13)
      ..lineTo(68, 13)
      ..quadraticBezierTo(73, 13, 75, 19)
      ..lineTo(82, 28)
      ..close();
    canvas.drawPath(top, Paint()..color = const Color(0xFFFFE7DF));
    canvas.drawPath(
      top,
      Paint()
        ..color = const Color(0xFFFFF7F3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.drawCircle(const Offset(91, 37), 4, Paint()..color = const Color(0xFFE68C78));

    canvas.drawCircle(
      const Offset(60, 51),
      19,
      Paint()..color = const Color(0xFFE67D69),
    );
    canvas.drawCircle(
      const Offset(60, 51),
      17,
      Paint()
        ..color = const Color(0xFFFFB19E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final script = Paint()
      ..color = const Color(0xFFFFE2D9)
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = 41.0 + i * 7.0;
      canvas.drawLine(Offset(52, y), Offset(i == 3 ? 64 : 69, y), script);
    }

    // Eye-shaped overlay at the lower-right corner of the camera body.
    final eye = Path()
      ..moveTo(72, 76)
      ..cubicTo(80, 59, 101, 58, 113, 73)
      ..cubicTo(105, 89, 84, 91, 72, 76)
      ..close();
    canvas.drawShadow(eye, const Color(0x88783A34), 3, true);
    canvas.drawPath(eye, Paint()..color = const Color(0xFFFFE9E1));
    canvas.drawPath(
      eye,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(const Offset(92, 75), 7.5, Paint()..color = const Color(0xFFE48A78));
    canvas.drawCircle(const Offset(92, 75), 3.1, Paint()..color = const Color(0xFFFFF9F6));
    canvas.drawCircle(const Offset(94, 72), 1.6, Paint()..color = Colors.white);
  }

  void _paintAudioMicrophone(Canvas canvas) {
    final micRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, 13, 25, 51),
      const Radius.circular(13),
    );
    canvas.drawShadow(
      Path()..addRRect(micRect),
      const Color(0x88482470),
      4,
      true,
    );
    canvas.drawRRect(
      micRect,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(27, 13),
          const Offset(50, 67),
          const [Color(0xFFFFFFFF), Color(0xFFD7D1F1)],
        ),
    );
    final grille = Paint()
      ..color = const Color(0xFF9779BB)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = 25.0 + i * 8.0;
      canvas.drawLine(Offset(31, y), Offset(46, y), grille);
    }
    final stand = Paint()
      ..color = const Color(0xFFE5DDF7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(const Rect.fromLTWH(19, 42, 39, 38), 0, 3.14, false, stand);
    canvas.drawLine(const Offset(38.5, 80), const Offset(38.5, 91), stand);
    canvas.drawLine(const Offset(26, 93), const Offset(51, 93), stand);

    final lines = Paint()
      ..color = const Color(0xFFEFE7FB)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final lengths = [39.0, 30.0, 37.0, 25.0];
    for (var i = 0; i < lengths.length; i++) {
      final y = 28.0 + i * 9.0;
      canvas.drawLine(
        Offset(70, y),
        Offset(70 + lengths[i], y),
        lines,
      );
    }
  }

  void _paintVideoFolder(Canvas canvas) {
    final backFolder = Path()
      ..moveTo(20, 21)
      ..quadraticBezierTo(20, 16, 26, 16)
      ..lineTo(52, 16)
      ..quadraticBezierTo(56, 16, 59, 21)
      ..lineTo(91, 21)
      ..quadraticBezierTo(98, 21, 98, 28)
      ..lineTo(98, 70)
      ..quadraticBezierTo(98, 76, 91, 76)
      ..lineTo(25, 76)
      ..quadraticBezierTo(19, 76, 19, 69)
      ..close();
    canvas.drawShadow(backFolder, const Color(0x66406F68), 4, true);
    canvas.drawPath(
      backFolder,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(24, 16),
          const Offset(91, 75),
          const [Color(0xFFBDF4E9), Color(0xFF65BFB2)],
        ),
    );

    final frontFolder = Path()
      ..moveTo(15, 35)
      ..quadraticBezierTo(15, 29, 22, 29)
      ..lineTo(104, 29)
      ..quadraticBezierTo(112, 29, 110, 37)
      ..lineTo(103, 76)
      ..quadraticBezierTo(102, 82, 96, 82)
      ..lineTo(20, 82)
      ..quadraticBezierTo(13, 82, 14, 75)
      ..close();
    canvas.drawShadow(frontFolder, const Color(0x88407870), 5, true);
    canvas.drawPath(
      frontFolder,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(25, 30),
          const Offset(90, 82),
          [const Color(0xFFFFFFFF), const Color(0xFFBDEFE5)],
        ),
    );
    canvas.drawPath(
      frontFolder,
      Paint()
        ..color = const Color(0xFFD9FFF5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final play = Path()
      ..moveTo(54, 43)
      ..quadraticBezierTo(51, 41, 51, 46)
      ..lineTo(51, 67)
      ..quadraticBezierTo(52, 71, 56, 68)
      ..lineTo(75, 57)
      ..quadraticBezierTo(79, 54, 75, 52)
      ..close();
    canvas.drawPath(play, Paint()..color = const Color(0xFF168C80));

    final cameraBody = RRect.fromRectAndRadius(
      const Rect.fromLTWH(87, 72, 24, 17),
      const Radius.circular(4),
    );
    canvas.drawRRect(cameraBody, Paint()..color = const Color(0xFFE2FFF8));
    final lens = Path()
      ..moveTo(111, 76)
      ..lineTo(120, 72)
      ..lineTo(120, 88)
      ..lineTo(111, 84)
      ..close();
    canvas.drawPath(lens, Paint()..color = const Color(0xFFE2FFF8));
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

class _AdImagePlaceholderPainter extends CustomPainter {
  const _AdImagePlaceholderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    canvas.drawRRect(shape, Paint()..color = const Color(0xFFE8EEF2));
    canvas.drawCircle(
      Offset(size.width * 0.68, size.height * 0.30),
      size.width * 0.10,
      Paint()..color = const Color(0xFFAFBCC6),
    );
    final mountain = Path()
      ..moveTo(size.width * 0.08, size.height * 0.76)
      ..lineTo(size.width * 0.39, size.height * 0.42)
      ..quadraticBezierTo(size.width * 0.44, size.height * 0.37, size.width * 0.50, size.height * 0.44)
      ..lineTo(size.width * 0.91, size.height * 0.82)
      ..lineTo(size.width * 0.12, size.height * 0.82)
      ..close();
    canvas.drawPath(mountain, Paint()..color = const Color(0xFFAAB7C0));
    final nearMountain = Path()
      ..moveTo(size.width * 0.03, size.height * 0.82)
      ..lineTo(size.width * 0.31, size.height * 0.58)
      ..quadraticBezierTo(size.width * 0.36, size.height * 0.53, size.width * 0.42, size.height * 0.60)
      ..lineTo(size.width * 0.66, size.height * 0.86)
      ..lineTo(size.width * 0.03, size.height * 0.86)
      ..close();
    canvas.drawPath(nearMountain, Paint()..color = const Color(0xFF9DAEB9));
  }

  @override
  bool shouldRepaint(covariant _AdImagePlaceholderPainter oldDelegate) => false;
}

class _SponsoredAdPanel extends StatelessWidget {
  const _SponsoredAdPanel();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      key: const ValueKey('home-sponsored-ad'),
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(16),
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
                padding: const EdgeInsets.fromLTRB(12, 10.5, 12, 10.5),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EEF2),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const CustomPaint(
                        painter: _AdImagePlaceholderPainter(),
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
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Neat, tidy ad graphic and call-to-action badge',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: TextStyle(
                                color: Color(0xFF68727D),
                                fontSize: 11.5,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
                width: 122,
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
                child: Center(child: icon),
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
        size: Size(42, 42),
        painter: _NavGlyphPainter(_NavGlyph.home),
      );
}

class _NavScriptGlyph extends StatelessWidget {
  const _NavScriptGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(42, 42),
        painter: _NavGlyphPainter(_NavGlyph.script),
      );
}

class _NavUpdatesGlyph extends StatelessWidget {
  const _NavUpdatesGlyph();

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(42, 42),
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
      ..moveTo(5, 22)
      ..lineTo(23.5, 7)
      ..lineTo(43, 22);
    canvas.drawPath(roof, ink);
    final house = Path()
      ..moveTo(10, 20)
      ..lineTo(10, 42)
      ..lineTo(37, 42)
      ..lineTo(37, 20);
    canvas.drawPath(house, ink);
    canvas.drawLine(const Offset(34, 15), const Offset(40, 20), ink);
    final book = Path()
      ..moveTo(14, 29)
      ..quadraticBezierTo(19, 26, 23.5, 30)
      ..quadraticBezierTo(28, 26, 33, 29)
      ..lineTo(33, 39)
      ..quadraticBezierTo(28, 36, 23.5, 40)
      ..quadraticBezierTo(19, 36, 14, 39)
      ..close();
    canvas.drawPath(book, Paint()..color = const Color(0xFFEAF0F7));
    canvas.drawPath(book, ink..strokeWidth = 1.8);
    canvas.drawLine(const Offset(23.5, 30), const Offset(23.5, 39), ink..strokeWidth = 1.5);
  }

  void _paintScript(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF75828C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final left = Path()
      ..moveTo(5, 17)
      ..lineTo(11, 19)
      ..lineTo(11, 40)
      ..quadraticBezierTo(18, 37, 23.5, 43)
      ..lineTo(23.5, 22)
      ..quadraticBezierTo(16, 16, 5, 17)
      ..close();
    final right = Path()
      ..moveTo(42, 17)
      ..lineTo(36, 19)
      ..lineTo(36, 40)
      ..quadraticBezierTo(29, 37, 24.5, 43)
      ..lineTo(24.5, 22)
      ..quadraticBezierTo(31, 16, 42, 17)
      ..close();
    canvas.drawPath(left, ink);
    canvas.drawPath(right, ink);
    for (var line = 0; line < 3; line++) {
      final y = 25.0 + line * 5.0;
      canvas.drawLine(Offset(13, y), Offset(20, y + 1), ink..strokeWidth = 1.45);
      canvas.drawLine(Offset(29, y + 1), Offset(35, y), ink..strokeWidth = 1.45);
    }
    // Presenter head above the book.
    canvas.drawCircle(const Offset(24, 10), 7, Paint()..color = const Color(0xFFE6ECEF));
    canvas.drawCircle(const Offset(24, 10), 7, ink..style = PaintingStyle.stroke);
    canvas.drawCircle(const Offset(21.5, 9), 0.8, Paint()..color = const Color(0xFF697781));
    canvas.drawCircle(const Offset(26.5, 9), 0.8, Paint()..color = const Color(0xFF697781));
    canvas.drawArc(
      const Rect.fromLTWH(21, 9, 6, 4),
      0.2,
      2.7,
      false,
      Paint()
        ..color = const Color(0xFF697781)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    // Curved refresh arrow overlays the lower outside page corner.
    final refresh = Path()
      ..moveTo(29, 43)
      ..quadraticBezierTo(35, 47, 41, 42)
      ..quadraticBezierTo(44, 38, 41, 35);
    canvas.drawPath(refresh, ink..strokeWidth = 1.9);
    final arrow = Path()
      ..moveTo(38, 35)
      ..lineTo(42, 34)
      ..lineTo(42, 39);
    canvas.drawPath(arrow, ink..strokeWidth = 1.9);
  }

  void _paintUpdates(Canvas canvas) {
    final ink = Paint()
      ..color = const Color(0xFF78858E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(const Offset(21, 27), 16, ink);
    canvas.drawCircle(const Offset(21, 19), 1.6, Paint()..color = const Color(0xFF78858E));
    canvas.drawLine(const Offset(21, 24), const Offset(21, 34), ink);
    canvas.drawLine(const Offset(18, 34), const Offset(24, 34), ink);
    // Update/refresh arrow above the information ring.
    final refresh = Path()
      ..moveTo(29, 8)
      ..quadraticBezierTo(38, 3, 42, 12);
    canvas.drawPath(refresh, ink..strokeWidth = 2.2);
    canvas.drawPath(
      Path()
        ..moveTo(38, 6)
        ..lineTo(43, 11)
        ..lineTo(37, 13),
      ink..strokeWidth = 2.2,
    );
    // Small play marker over the lower-right edge of the information ring.
    canvas.drawCircle(
      const Offset(37, 37),
      9,
      Paint()..color = const Color(0xFFEAF0F3),
    );
    canvas.drawCircle(
      const Offset(37, 37),
      8,
      Paint()
        ..color = const Color(0xFF78858E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final play = Path()
      ..moveTo(35, 32)
      ..lineTo(42, 37)
      ..lineTo(35, 42)
      ..close();
    canvas.drawPath(play, Paint()..color = const Color(0xFF78858E));
  }

  @override
  bool shouldRepaint(covariant _NavGlyphPainter oldDelegate) =>
      kind != oldDelegate.kind;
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
