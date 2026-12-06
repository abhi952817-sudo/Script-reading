import 'package:material_ui/material_ui.dart';

import '../widgets/consented_banner_ad.dart';

import 'simple_reading_screen.dart';
import 'voice_reading_screen.dart';

class ReadingModesScreen extends StatelessWidget {
  const ReadingModesScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reading workspace')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Choose your reading mode',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Both modes use the same focus-line style and saved reading preferences. Choose voice matching only when you need it.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 22),
              _ReadingModeCard(
                icon: Icons.menu_book_rounded,
                title: 'Simple Reading',
                subtitle: 'Read scripts with smooth auto-scroll. No camera or speech matching; optional local voice recording is available.',
                points: const [
                  'Fixed reading highlight and adjustable focus group',
                  'Font size, speed and reading position controls',
                  'Paste text or open a supported text file',
                ],
                onTap: () => _open(context, const SimpleReadingScreen()),
              ),
              const SizedBox(height: 14),
              _ReadingModeCard(
                icon: Icons.record_voice_over_rounded,
                title: 'Voice Reading',
                subtitle: 'Follow your spoken words with optional speech matching.',
                points: const [
                  'Hindi and English recognition options',
                  'Live preview with confirmed word matching',
                  'Microphone starts only when you press Listen',
                ],
                onTap: () => _open(context, const VoiceReadingScreen()),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.tune_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Reading controls stay inside each mode. You can adjust highlight words, 1–3 focus lines, position, font size and reading speed without opening a separate settings page.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: const ConsentedBannerAd(),
      );
}

class _ReadingModeCard extends StatelessWidget {
  const _ReadingModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.points,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      child: Icon(icon, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded),
                  ],
                ),
                const SizedBox(height: 10),
                Text(subtitle),
                const SizedBox(height: 12),
                ...points.map(
                  (point) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(point)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
