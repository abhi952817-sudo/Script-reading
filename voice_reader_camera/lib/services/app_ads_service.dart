import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads_frequency_policy.dart';

/// Consent-gated Google Mobile Ads integration for the two approved formats:
/// adaptive Banner and completion-triggered Interstitial.
/// All IDs remain Google's Android demo IDs until the owner supplies production IDs.
class AppAdsService extends ChangeNotifier {
  AppAdsService._();

  static final AppAdsService instance = AppAdsService._();

  static const String _interstitialTestId =
      'ca-app-pub-3940256099942544/1033173712';

  static const String successfulLaunchCountKey =
      'ads.successful_launch_count.v1';
  static const String lastInterstitialAtKey =
      'ads.last_interstitial_at_ms.v1';

  // Preserve a recent legacy App Open timestamp as a cooldown on upgrade.
  // The App Open ad format itself is no longer requested or displayed.
  static const String _legacyLastAppOpenAtKey =
      'ads.last_app_open_at_ms.v1';

  SharedPreferences? _preferences;
  Future<SharedPreferences>? _preferencesFuture;
  Future<void>? _startupFuture;
  Future<void>? _sdkInitializationFuture;

  bool _canRequestAds = false;
  bool _sdkInitialized = false;
  bool _loadingInterstitial = false;
  bool _showingInterstitial = false;

  int _successfulLaunchesBeforeThisLaunch = 0;
  late final SuccessfulLaunchCounter _launchCounter = SuccessfulLaunchCounter(
    readCount: () async {
      final preferences = await _loadPreferences();
      return preferences.getInt(successfulLaunchCountKey) ?? 0;
    },
    writeCount: (value) async {
      final preferences = await _loadPreferences();
      await preferences.setInt(successfulLaunchCountKey, value);
    },
  );
  InterstitialAd? _interstitialAd;

  bool get canRequestAds => _canRequestAds && _sdkInitialized;
  bool get isSdkInitialized => _sdkInitialized;

  Future<void> initializeForAppLaunch() {
    return _startupFuture ??= _initializeForAppLaunch();
  }

  Future<void> _initializeForAppLaunch() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await _loadPreferences();
      _successfulLaunchesBeforeThisLaunch =
          await _launchCounter.launchesBeforeThisLaunch;
      await _refreshConsentAndAdsPermission();
    } catch (error, stackTrace) {
      debugPrint('Ad startup is safely disabled: $error\n$stackTrace');
      _canRequestAds = false;
      notifyListeners();
    }
  }

  /// Count only after the branded splash reaches its Home hand-off.
  Future<void> markAppLaunchSuccessful() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _successfulLaunchesBeforeThisLaunch =
        await _launchCounter.launchesBeforeThisLaunch;
    await _launchCounter.markSuccessfulLaunch();
  }

  Future<SharedPreferences> _loadPreferences() {
    return _preferencesFuture ??= SharedPreferences.getInstance().then((prefs) {
      _preferences = prefs;
      return prefs;
    }).catchError((Object error) {
      _preferencesFuture = null;
      throw error;
    });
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
      await completed.future.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      // Fail closed if UMP cannot reply; app navigation remains independent.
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
    if (!_canRequestAds) _disposeInterstitial();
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

  /// Call only after natural completion in Simple Reading or Audio Only.
  /// Camera recording, navigation, app startup and background stops never call this.
  /// No App Open or scheduled interstitial requests are supported.
  Future<bool> showInterstitialAfterCompletedWork() async {
    // Acquire synchronously, before any await. Multiple completion callbacks
    // can arrive in the same frame (for example stop + save completion).
    if (!canRequestAds || _interstitialAd == null || _showingInterstitial) {
      return false;
    }
    _showingInterstitial = true;

    SharedPreferences preferences;
    try {
      preferences = await _loadPreferences();
    } catch (error) {
      _showingInterstitial = false;
      debugPrint('Interstitial cooldown could not be checked; ad skipped: $error');
      return false;
    }

    // Consent may have changed while preferences were being read.
    if (!canRequestAds || _interstitialAd == null) {
      _showingInterstitial = false;
      return false;
    }

    var previousTimestamp = preferences.getInt(lastInterstitialAtKey);
    final legacyAppOpenTimestamp =
        preferences.getInt(_legacyLastAppOpenAtKey);
    if (legacyAppOpenTimestamp != null &&
        (previousTimestamp == null ||
            legacyAppOpenTimestamp > previousTimestamp)) {
      previousTimestamp = legacyAppOpenTimestamp;
    }
    final lastShownAt = previousTimestamp == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(previousTimestamp);
    final now = DateTime.now();

    if (!AdsFrequencyPolicy.canShowInterstitial(
      successfulLaunchesBeforeThisLaunch: _successfulLaunchesBeforeThisLaunch,
      now: now,
      lastShownAt: lastShownAt,
    )) {
      _showingInterstitial = false;
      return false;
    }

    final ad = _interstitialAd!;
    _interstitialAd = null;

    // Persist before display to survive process death during the ad.
    try {
      await preferences.setInt(lastInterstitialAtKey, now.millisecondsSinceEpoch);
    } catch (error) {
      _showingInterstitial = false;
      _interstitialAd = ad;
      debugPrint('Interstitial cooldown could not be saved; ad skipped: $error');
      return false;
    }
    var failureHandled = false;

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (dismissedAd) {
        _showingInterstitial = false;
        unawaited(dismissedAd.dispose());
        unawaited(_loadInterstitial());
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        failureHandled = true;
        _showingInterstitial = false;
        debugPrint('Interstitial ad failed to show: $error');
        unawaited(_restoreLastInterstitialTimestamp(previousTimestamp));
        unawaited(failedAd.dispose());
        unawaited(_loadInterstitial());
      },
    );

    try {
      await ad.show();
      return true;
    } catch (error) {
      debugPrint('Interstitial ad show failed: $error');
      if (!failureHandled) {
        _showingInterstitial = false;
        await _restoreLastInterstitialTimestamp(previousTimestamp);
        unawaited(ad.dispose());
        unawaited(_loadInterstitial());
      }
      return false;
    }
  }

  Future<void> _restoreLastInterstitialTimestamp(
    int? previousTimestamp,
  ) async {
    try {
      final preferences = await _loadPreferences();
      if (previousTimestamp == null) {
        await preferences.remove(lastInterstitialAtKey);
      } else {
        await preferences.setInt(lastInterstitialAtKey, previousTimestamp);
      }
    } catch (error) {
      debugPrint('Could not restore interstitial cooldown timestamp: $error');
    }
  }

  void _disposeInterstitial() {
    final ad = _interstitialAd;
    _interstitialAd = null;
    if (ad != null) unawaited(ad.dispose());
    _showingInterstitial = false;
  }

  @override
  void dispose() {
    _disposeInterstitial();
    super.dispose();
  }
}
