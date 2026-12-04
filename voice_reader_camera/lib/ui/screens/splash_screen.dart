import 'package:material_ui/material_ui.dart';

import '../widgets/script_reader_logo.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<Offset> _rise;
  bool _openingHome = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1180),
    );

    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.28, curve: Curves.easeOutCubic),
    );

    _scale = Tween<double>(begin: 0.88, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.76, curve: Curves.easeOutCubic),
      ),
    );

    _rise = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.72, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward().whenComplete(_openHome);
  }

  void _openHome() {
    if (!mounted || _openingHome) return;
    _openingHome = true;

    Navigator.of(context).pushReplacement<void, void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 880),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const HomeScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final eased = CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
          );
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(eased);

          return FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: slide,
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF07091F),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.18),
              radius: 1.2,
              colors: [
                Color(0xFF17133E),
                Color(0xFF0B0D2D),
                Color(0xFF07091F),
              ],
              stops: [0, 0.55, 1],
            ),
          ),
          child: SizedBox.expand(
            child: Center(
              child: AnimatedBuilder(
                animation: _controller,
                child: Hero(
                  tag: scriptReaderLogoHeroTag,
                  child: ScriptReaderLogo(
                    key: const ValueKey<String>('splash-brand-logo'),
                    size: 220,
                  ),
                ),
                builder: (context, child) => FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _rise,
                    child: Transform.scale(
                      scale: _scale.value,
                      alignment: Alignment.center,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
