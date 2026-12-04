import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ui/screens/splash_screen.dart';
import 'ui/widgets/persistent_banner_ad.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(MobileAds.instance.initialize());
  runApp(const VoiceReaderCameraApp());
}

class VoiceReaderCameraApp extends StatelessWidget {
  const VoiceReaderCameraApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Voice Reader',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const SplashScreen(),
        builder: (context, child) => Column(
          children: [
            Expanded(child: child ?? const SizedBox.shrink()),
            const SafeArea(
              top: false,
              child: PersistentBannerAd(),
            ),
          ],
        ),
      );
}
