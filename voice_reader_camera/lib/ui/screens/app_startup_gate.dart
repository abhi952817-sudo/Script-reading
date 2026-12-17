import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_ads_service.dart';

/// Shows a one-time notice, then runs UMP on every Android app launch.
/// The checkbox records that the notice was read; it is not ad consent.
class AppStartupGate extends StatefulWidget {
  const AppStartupGate({
    super.key,
    required this.child,
    this.initializeServices,
  });

  final Widget child;
  @visibleForTesting
  final Future<void> Function()? initializeServices;

  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  static const _noticeAcknowledgedKey =
      'privacy.advisory_acknowledged.v1';

  bool _checking = true;
  bool _showNotice = false;
  bool _noticeChecked = false;
  bool _starting = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _checkFirstRunNotice();
  }

  Future<void> _checkFirstRunNotice() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final acknowledged =
          preferences.getBool(_noticeAcknowledgedKey) ?? false;
      if (!mounted) return;
      setState(() {
        _checking = false;
        _showNotice = !acknowledged;
      });
      if (acknowledged) await _startAppServices();
    } catch (error) {
      debugPrint('Could not read privacy notice preference: $error');
      if (!mounted) return;
      setState(() {
        _checking = false;
        _showNotice = true;
      });
    }
  }

  Future<void> _acknowledgeAndContinue() async {
    if (!_noticeChecked || _starting) return;
    setState(() {
      _starting = true;
      _showNotice = false;
    });
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_noticeAcknowledgedKey, true);
    } catch (error) {
      debugPrint('Could not save privacy notice acknowledgement: $error');
    }
    await _startAppServices();
  }

  Future<void> _startAppServices() async {
    if (!_starting && mounted) setState(() => _starting = true);

    // UMP/Ads can wait for native or network callbacks. Start them only after
    // the notice is acknowledged, but never hold the user at a spinner.
    try {
      final initialize =
          widget.initializeServices ?? AppAdsService.instance.initializeForAppLaunch;
      unawaited(
        initialize().then((_) {
          // Keep launch accounting and the existing App Open policy tied to
          // successful consent-service initialization, off the Home path.
          unawaited(
            AppAdsService.instance.markAppLaunchSuccessful().catchError((Object error) {
              debugPrint('Could not persist successful launch count: $error');
            }),
          );
          unawaited(
            AppAdsService.instance.showAppOpenOnStartup().catchError((Object error) {
              debugPrint('Startup ad was skipped safely: $error');
              return false;
            }),
          );
        }).catchError((Object error) {
          debugPrint('Ad services stayed disabled after startup error: $error');
        }),
      );
    } catch (error) {
      debugPrint('Ad services stayed disabled after startup error: $error');
    }

    if (!mounted) return;
    setState(() {
      _starting = false;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;

    if (_checking || _starting) {
      return const Scaffold(
        backgroundColor: Color(0xFF07091F),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_showNotice) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: const Color(0xFF07091F),
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Privacy information'),
            backgroundColor: const Color(0xFF07091F),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Card(
                  margin: const EdgeInsets.all(16),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.shield_outlined, size: 42),
                        const SizedBox(height: 12),
                        const Text(
                          'A few things to know before using Voice Reader',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        const Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• When ads are enabled on Android, Google Mobile Ads may process technical information such as IP address, device or advertising identifiers, ad interactions and diagnostics to deliver and measure ads.',
                                ),
                                SizedBox(height: 12),
                                Text(
                                  '• The app does not intentionally attach your scripts, file names, photos, videos, recordings or reading history to ad requests. This is separate from speech recognition: when network recognition is enabled, the chosen speech service may process microphone audio over the network.',
                                ),
                                SizedBox(height: 12),
                                Text(
                                  '• Camera and microphone permissions are requested only when you open and use a feature that needs them. This notice does not grant Android permissions.',
                                ),
                                SizedBox(height: 12),
                                Text(
                                  '• Avoid entering passwords, bank details, confidential business information or private documents into features that may use an external service.',
                                ),
                                SizedBox(height: 12),
                                Text(
                                  '• Google UMP may show a separate consent form where required. This checkbox only confirms that you read this notice; it is not Google ad consent or a substitute for that form.',
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          value: _noticeChecked,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (value) {
                            setState(() => _noticeChecked = value ?? false);
                          },
                          title: const Text(
                            'I have read and understood this information.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _noticeChecked
                                ? _acknowledgeAndContinue
                                : null,
                            child: const Text('Continue'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return const Scaffold(
      backgroundColor: Color(0xFF07091F),
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
