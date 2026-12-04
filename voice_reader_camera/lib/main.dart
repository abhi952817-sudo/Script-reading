import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'ui/screens/splash_screen.dart';

const _androidTestBannerAdUnitId = 'ca-app-pub-3940256099942544/9214589741';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultTargetPlatform == TargetPlatform.android) {
    unawaited(MobileAds.instance.initialize());
  }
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
              child: _PersistentBannerAd(),
            ),
          ],
        ),
      );
}

class _PersistentBannerAd extends StatefulWidget {
  const _PersistentBannerAd();

  @override
  State<_PersistentBannerAd> createState() => _PersistentBannerAdState();
}

class _PersistentBannerAdState extends State<_PersistentBannerAd> {
  BannerAd? _bannerAd;
  int? _requestedWidth;
  int _requestToken = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width > 0 && width != _requestedWidth) {
      _requestedWidth = width;
      unawaited(_loadBanner(width));
    }
  }

  Future<void> _loadBanner(int width) async {
    final token = ++_requestToken;
    final previousAd = _bannerAd;
    _bannerAd = null;
    previousAd?.dispose();

    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || token != _requestToken || size == null) return;

    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: _androidTestBannerAdUnitId,
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || token != _requestToken) {
            ad.dispose();
            return;
          }
          setState(() => _bannerAd = ad as BannerAd);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted && token == _requestToken) {
            setState(() => _bannerAd = null);
          }
          debugPrint('Banner ad failed to load: $error');
        },
      ),
    );
    await banner.load();
  }

  @override
  void dispose() {
    _requestToken++;
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    final ad = _bannerAd;
    if (ad == null) return const SizedBox.shrink();

    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
