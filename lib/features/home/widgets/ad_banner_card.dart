// ─────────────────────────────────────────────────────────────────────────────
//  ad_banner_card.dart
// ─────────────────────────────────────────────────────────────────────────────
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_manager.dart';

class AdBannerCard extends StatefulWidget {
  const AdBannerCard({Key? key}) : super(key: key);

  @override
  State<AdBannerCard> createState() => _AdBannerCardState();
}

class _AdBannerCardState extends State<AdBannerCard> {
  BannerAd? _ad;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    // Defer to first frame so MediaQuery is available.
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _loadAd(); });
  }

  Future<void> _loadAd() async {
    final width = MediaQuery.of(context).size.width.truncate();

    final adSize = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);

    final ad = BannerAd(
      adUnitId: AdManager.bannerAdUnitId,
      size:     adSize ?? AdSize.banner, // fall back to standard 320×50
      request:  const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _isLoaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('AdBannerCard: failed — ${error.message}');
          ad.dispose();
        },
      ),
    )..load();

    if (mounted) setState(() => _ad = ad);
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded || _ad == null) {
      // Minimal placeholder — no visible "Ad loading..." text
      return Container(
        height: 60,
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: kGrey100,
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      alignment: Alignment.center,
      width:  _ad!.size.width.toDouble(),
      height: _ad!.size.height.toDouble(),
      child: AdWidget(ad: _ad!),
    );
  }
}
