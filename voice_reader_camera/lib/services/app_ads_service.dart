import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads_frequency_policy.dart';

/// Central, consent-gated Google Mobile Ads integration.
///
/// All IDs intentionally remain Google's Android demo IDs until the owner
/// supplies production IDs. AdRequest never contains user content.
class AppAdsService extends ChangeNotifier {
  AppAdsService._();

  static final AppAdsService instance = AppAdsService._();

  static const String _interstitialTestId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _appOpenTestId =
      'ca-app-pub-3940256099942544/9257395921';

  static const String successfulLaunchCountKey =
      'ads.successful_launch_count.v1';
  static const String lastAppOpenAtKey = 'ads.last_app_open_at_ms.v1';
  static const String lastInterstitialAtKey =
      'ads.last_interstitial_at_ms.v1';

  SharedPreferences? _preferences;
  Future<void>? _startupFuture;
  Future<void>? _sdkInitializationFuture;

  bool _canRequestAds = false;
  bool _sdkInitialized = false;
  bool _appOpenEligibleThisLaunch = false;
  bool _successfulLaunchRecorded = false;
  int _successfulLaunchesBeforeThisLaunch = 0;
  int _interstitialsShownThisSession = 0;

  InterstitialAd? _interstitialAd;
  AppOpenAd? _appOpenAd;
  bool _loadingInterstitial = false;
  bool _loadingAppOpen = false;

  bool get canRequestAds => _canRequestAds && _sdkInitialized;
  bool get isSdkInitialized => _sdkInitialized;

  Future<void> initializeForAppLaunch() {
    return _startupFuture ??= _initializeForAppLaunch();
  }

  Future<void> _initializeForAppLaunch() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      _preferences = await SharedPreferences.getInstance();
      _successfulLaunchesBeforeThisLaunch =
          _preferences!.getInt(successfulLaunchCountKey) ?? 0;

      final lastMs = _preferences!.getInt(lastAppOpenAtKey);
      final lastShownAt =
          lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs);
      _appOpenEligibleThisLaunch = AdsFrequencyPolicy.shouldShowAppOpen(
        previousSuccessfulLaunches: _successfulLaunchesBeforeThisLaunch,
        now: DateTime.now(),
        lastShownAt: lastShownAt,
      );

      await _refreshConsentAndAdsPermission();
    } catch (error, stackTrace) {
      debugPrint('Ad startup is safely disabled: $error\n$stackTrace');
      _canRequestAds = false;
      notifyListeners();
    }
  }

  /// Count only after the branded splash reaches the Home hand-off.
  Future<void> markAppLaunchSuccessful() async {
    if (_successfulLaunchRecorded ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final preferences =
        _preferences ??= await SharedPreferences.getInstance();
    await preferences.setInt(
      successfulLaunchCountKey,
      _successfulLaunchesBeforeThisLaunch + 1,
    );
    _successfulLaunchRecorded = true;
  }

  Future<void> _refreshConsentAndAdsPermission() async {
    final completed = Completer<void>();

    void finishOnce() {
      if (!completed.isCompleted) completed.complete();
    }

    Future<void> resolveAfterConsent() async {
      await _updateCanRequestAds();
      if (_canRequestAds) unawaited(_ensureSdkInitialized());
      finishOnce();
    }

    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          try {
            await ConsentForm.loadAndShowConsentFormIfRequired(
              (FormError? error) {
                if (error != null) {
                  debugPrint(
                    'UMP consent form: ${error.errorCode} ${error.message}',
                  );
                }
              },
            );
          } catch (error) {
            debugPrint('UMP consent form could not be shown: $error');
          }
          await resolveAfterConsent();
        },
        (FormError error) async {
          debugPrint(
            'UMP consent update failed: ${error.errorCode} ${error.message}',
          );
          // UMP can retain a valid decision from an earlier session.
          await resolveAfterConsent();
        },
      );
    } catch (error) {
      debugPrint('UMP consent update could not start: $error');
      await resolveAfterConsent();
    }

    try {
      await completed.future.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      // Fail closed if UMP cannot reply; a late valid callback can still
      // refresh consent and enable ads without blocking app navigation.
      debugPrint('UMP consent update timed out; ad requests remain disabled.');
      _canRequestAds = false;
      notifyListeners();
    }
  }

  Future<void> _updateCanRequestAds() async {
    var allowed = false;
    try {
      allowed = await ConsentInformation.instance.canRequestAds();
    } catch (error) {
      debugPrint('UMP canRequestAds check failed: $error');
    }

    _canRequestAds = allowed;
    if (!_canRequestAds) _disposeFullscreenAds();
    notifyListeners();
  }

  Future<void> _ensureSdkInitialized() async {
    if (!_canRequestAds || _sdkInitialized) return;
    final existing = _sdkInitializationFuture;
    if (existing != null) {
      await existing;
      return;
    }

    final initialization = MobileAds.instance.initialize().then((_) {
      _sdkInitialized = true;
      notifyListeners();
      unawaited(_loadInterstitial());
      if (_appOpenEligibleThisLaunch) unawaited(_loadAppOpen());
    });
    _sdkInitializationFuture = initialization;

    try {
      await initialization;
    } catch (error, stackTrace) {
      _sdkInitializationFuture = null;
      _sdkInitialized = false;
      debugPrint('Google Mobile Ads initialization failed: $error\n$stackTrace');
      notifyListeners();
    }
  }

  Future<bool> isPrivacyOptionsRequired() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (error) {
      debugPrint('UMP privacy-options status check failed: $error');
      return false;
    }
  }

  Future<void> presentPrivacyOptions() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await ConsentForm.showPrivacyOptionsForm((FormError? error) {
        if (error != null) {
          debugPrint(
            'UMP privacy options: ${error.errorCode} ${error.message}',
          );
        }
      });
      await _updateCanRequestAds();
      if (_canRequestAds) {
        await _ensureSdkInitialized();
        unawaited(_loadInterstitial());
      }
    } catch (error) {
      debugPrint('UMP privacy options form failed: $error');
    }
  }

  Future<void> _loadInterstitial() async {
    if (!canRequestAds || _loadingInterstitial || _interstitialAd != null) {
      return;
    }
    _loadingInterstitial = true;
    try {
      await InterstitialAd.load(
        adUnitId: _interstitialTestId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingInterstitial = false;
            if (!canRequestAds) {
              unawaited(ad.dispose());
              return;
            }
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (error) {
            _loadingInterstitial = false;
            debugPrint('Interstitial test ad failed to load: $error');
          },
        ),
      );
    } catch (error) {
      _loadingInterstitial = false;
      debugPrint('Interstitial test ad request failed: $error');
    }
  }

  /// Only natural end-of-script completion may call this method.
  Future<bool> showInterstitialAfterNaturalCompletion() async {
    if (!canRequestAds || _interstitialAd == null) return false;

    final preferences =
        _preferences ??= await SharedPreferences.getInstance();
    final lastMs = preferences.getInt(lastInterstitialAtKey);
    final lastShownAt =
        lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs);
    final now = DateTime.now();

    if (!AdsFrequencyPolicy.canShowInterstitial(
      shownThisSession: _interstitialsShownThisSession,
      now: now,
      lastShownAt: lastShownAt,
    )) {
      return false;
    }

    final ad = _interstitialAd!;
    _interstitialAd = null;
    _interstitialsShownThisSession++;
    await preferences.setInt(lastInterstitialAtKey, now.millisecondsSinceEpoch);

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (dismissedAd) {
        unawaited(dismissedAd.dispose());
        unawaited(_loadInterstitial());
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        debugPrint('Interstitial ad failed to show: $error');
        unawaited(failedAd.dispose());
        unawaited(_loadInterstitial());
      },
    );

    try {
      await ad.show();
      return true;
    } catch (error) {
      debugPrint('Interstitial ad show failed: $error');
      unawaited(ad.dispose());
      unawaited(_loadInterstitial());
      return false;
    }
  }

  Future<void> _loadAppOpen() async {
    if (!canRequestAds ||
        !_appOpenEligibleThisLaunch ||
        _loadingAppOpen ||
        _appOpenAd != null) {
      return;
    }
    _loadingAppOpen = true;
    try {
      await AppOpenAd.load(
        adUnitId: _appOpenTestId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingAppOpen = false;
            if (!canRequestAds || !_appOpenEligibleThisLaunch) {
              unawaited(ad.dispose());
              return;
            }
            _appOpenAd = ad;
          },
          onAdFailedToLoad: (error) {
            _loadingAppOpen = false;
            debugPrint('App-open test ad failed to load: $error');
          },
        ),
      );
    } catch (error) {
      _loadingAppOpen = false;
      debugPrint('App-open test ad request failed: $error');
    }
  }

  /// Called only at the end of the startup splash, never during navigation.
  /// If the ad is not already loaded, Home opens immediately.
  Future<bool> showAppOpenOnStartup() async {
    if (!canRequestAds || !_appOpenEligibleThisLaunch || _appOpenAd == null) {
      return false;
    }

    final preferences =
        _preferences ??= await SharedPreferences.getInstance();
    final previousTimestamp = preferences.getInt(lastAppOpenAtKey);
    final now = DateTime.now();
    final ad = _appOpenAd!;
    _appOpenAd = null;
    _appOpenEligibleThisLaunch = false;
    await preferences.setInt(lastAppOpenAtKey, now.millisecondsSinceEpoch);

    final completed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdDismissedFullScreenContent: (dismissedAd) {
        unawaited(dismissedAd.dispose());
        if (!completed.isCompleted) completed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        debugPrint('App-open ad failed to show: $error');
        unawaited(failedAd.dispose());
        unawaited(_restoreLastAppOpenTimestamp(previousTimestamp));
        if (!completed.isCompleted) completed.complete(false);
      },
    );

    try {
      await ad.show();
      return await completed.future;
    } catch (error) {
      debugPrint('App-open ad show failed: $error');
      unawaited(ad.dispose());
      await _restoreLastAppOpenTimestamp(previousTimestamp);
      return false;
    }
  }

  Future<void> _restoreLastAppOpenTimestamp(int? previousTimestamp) async {
    final preferences =
        _preferences ??= await SharedPreferences.getInstance();
    if (previousTimestamp == null) {
      await preferences.remove(lastAppOpenAtKey);
    } else {
      await preferences.setInt(lastAppOpenAtKey, previousTimestamp);
    }
  }

  void _disposeFullscreenAds() {
    final interstitial = _interstitialAd;
    final appOpen = _appOpenAd;
    _interstitialAd = null;
    _appOpenAd = null;
    if (interstitial != null) unawaited(interstitial.dispose());
    if (appOpen != null) unawaited(appOpen.dispose());
  }

  @override
  void dispose() {
    _disposeFullscreenAds();
    super.dispose();
  }
}
