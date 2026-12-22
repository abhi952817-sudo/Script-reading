import 'package:material_ui/material_ui.dart';

import '../../services/app_ads_service.dart';

class PrivacyOptionsButton extends StatefulWidget {
  const PrivacyOptionsButton({super.key});

  @override
  State<PrivacyOptionsButton> createState() => _PrivacyOptionsButtonState();
}

class _PrivacyOptionsButtonState extends State<PrivacyOptionsButton> {
  Future<bool> _requirement =
      AppAdsService.instance.isPrivacyOptionsRequired();

  Future<void> _openPrivacyOptions() async {
    await AppAdsService.instance.presentPrivacyOptions();
    if (!mounted) return;
    setState(() {
      _requirement = AppAdsService.instance.isPrivacyOptionsRequired();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _requirement,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return IconButton(
          tooltip: 'Privacy options',
          onPressed: _openPrivacyOptions,
          icon: const Icon(Icons.privacy_tip_outlined),
        );
      },
    );
  }
}
