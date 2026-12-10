import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_ads_service.dart';

/// Shows a one-time notice, then runs UMP on every Android app launch.
/// The checkbox records that the notice was read; it is not ad consent.
class AppStartupGate extends StatefulWidget {
  const AppStartupGate({super.key, required this.child});

  final Widget child;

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
        _ready = acknowledged;
      });
      // UMP and Mobile Ads initialize in the background. The UI never waits
      // on a network consent update before opening the splash/home flow.
      if (acknowledged) unawaited(_startAppServices());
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
    if (!mounted) return;
    setState(() {
      _starting = false;
      _ready = true;
    });
    unawaited(_startAppServices());
  }

  Future<void> _startAppServices() async {
    try {
      await AppAdsService.instance.initializeForAppLaunch();
    } catch (error) {
      debugPrint('Ad services stayed disabled after startup error: $error');
    }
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
                                  'Google Mobile Ads may process device and ad-interaction data when ads are allowed.',
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Scripts and recordings are not added to ad requests. Online speech recognition, when enabled, is a separate service.',
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Google may show a separate ad-consent form where required. Camera and microphone permissions are requested only when their features are used.',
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
