import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/app_ads_service.dart';

/// Mount only on screens where the approved placement allows a banner.
class ConsentedBannerAd extends StatefulWidget {
  const ConsentedBannerAd({super.key});

  @override
  State<ConsentedBannerAd> createState() => _ConsentedBannerAdState();
}

class _ConsentedBannerAdState extends State<ConsentedBannerAd> {
  final AppAdsService _ads = AppAdsService.instance;
  BannerAd? _banner;
  bool _loaded = false;
  int? _requestedWidth;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _ads.addListener(_onAdsStateChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad();
  }

  void _onAdsStateChanged() {
    if (!mounted) return;
    if (!_ads.canRequestAds) {
      _disposeBanner();
      setState(() {});
      return;
    }
    _maybeLoad();
  }

  void _maybeLoad() {
    if (!_ads.canRequestAds ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0 || width == _requestedWidth) return;
    _requestedWidth = width;
    unawaited(_loadBanner(width));
  }

  Future<void> _loadBanner(int width) async {
    final token = ++_requestToken;
    final previous = _banner;
    _banner = null;
    _loaded = false;
    if (previous != null) unawaited(previous.dispose());

    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted ||
        token != _requestToken ||
        size == null ||
        !_ads.canRequestAds) {
      return;
    }

    final banner = BannerAd(
      adUnitId: 'ca-app-pub-3940256099942544/9214589741',
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || token != _requestToken || !_ads.canRequestAds) {
            unawaited(ad.dispose());
            return;
          }
          setState(() {
            _banner = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          unawaited(ad.dispose());
          if (mounted && token == _requestToken) {
            setState(() {
              _banner = null;
              _loaded = false;
            });
          }
          debugPrint('Banner test ad failed to load: $error');
        },
      ),
    );
    _banner = banner;
    try {
      await banner.load();
    } catch (error) {
      if (token == _requestToken) {
        _banner = null;
        _loaded = false;
      }
      unawaited(banner.dispose());
      debugPrint('Banner test ad request failed: $error');
    }
  }

  void _disposeBanner() {
    _requestToken++;
    final banner = _banner;
    _banner = null;
    _loaded = false;
    if (banner != null) unawaited(banner.dispose());
  }

  @override
  void dispose() {
    _ads.removeListener(_onAdsStateChanged);
    _disposeBanner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android ||
        !_ads.canRequestAds ||
        !_loaded ||
        _banner == null) {
      return const SizedBox.shrink();
    }

    final banner = _banner!;
    return SafeArea(
      top: false,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SizedBox(
          width: banner.size.width.toDouble(),
          height: banner.size.height.toDouble(),
          child: AdWidget(ad: banner),
        ),
      ),
    );
  }
}
