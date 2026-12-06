import 'package:material_ui/material_ui.dart';

import '../widgets/consented_banner_ad.dart';
import '../widgets/privacy_options_button.dart';

import '../widgets/script_reader_logo.dart';
import 'reading_modes_screen.dart';
import 'saved_recordings_screen.dart';
import 'teleprompter_camera_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Voice Reader'),
          actions: [
            const PrivacyOptionsButton(),
            IconButton(
              tooltip: 'Saved recordings',
              onPressed: () => _open(context, const SavedRecordingsScreen()),
              icon: const Icon(Icons.video_library_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Center(
                child: Hero(
                  tag: scriptReaderLogoHeroTag,
                  flightShuttleBuilder: scriptReaderLogoFlightShuttleBuilder,
                  child: ScriptReaderLogo(
                    key: const ValueKey<String>('home-brand-logo'),
                    size: 112,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Your reading studio',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Read, practise and record from one simple workspace.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 22),
              _HomeFeatureCard(
                icon: Icons.menu_book_rounded,
                title: 'Reading workspace',
                subtitle: 'Simple Reading and optional Voice Matching',
                detail: 'Open reading modes',
                onTap: () => _open(context, const ReadingModesScreen()),
              ),
              const SizedBox(height: 12),
              _HomeFeatureCard(
                icon: Icons.videocam_rounded,
                title: 'Camera recording',
                subtitle: 'Teleprompter, camera controls, filters and recording',
                detail: 'Open camera studio',
                onTap: () => _open(context, const TeleprompterCameraScreen()),
              ),
              const SizedBox(height: 12),
              _HomeFeatureCard(
                icon: Icons.video_library_rounded,
                title: 'Saved library',
                subtitle: 'Play, seek, share or delete saved videos, voice recordings and clean audio',
                detail: 'Open saved recordings',
                onTap: () => _open(context, const SavedRecordingsScreen()),
              ),
              const SizedBox(height: 20),
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local-first by design',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Your scripts and recordings stay on this device. Camera and microphone are used only when the selected feature needs them.',
                            ),
                          ],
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

class _HomeFeatureCard extends StatelessWidget {
  const _HomeFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        detail,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      );
}
