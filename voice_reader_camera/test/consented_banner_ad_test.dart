import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:voice_reader_camera/services/app_ads_service.dart';
import 'package:voice_reader_camera/ui/widgets/consented_banner_ad.dart';

void main() {
  testWidgets('banner stays hidden until consent and SDK initialization allow ads',
      (tester) async {
    // A fresh app process starts with ad requests disabled. UMP must grant
    // eligibility and the Mobile Ads SDK must initialize before a banner mounts.
    expect(AppAdsService.instance.canRequestAds, isFalse);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ConsentedBannerAd(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AdWidget), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
