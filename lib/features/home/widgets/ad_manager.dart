// ─────────────────────────────────────────────────────────────────────────────
//  ad_manager.dart
// ─────────────────────────────────────────────────────────────────────────────
// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdManager {
  AdManager._();
  static final AdManager instance = AdManager._();

  InterstitialAd? _interstitialAd;
  bool _isInterstitialReady = false;
  int  _detailTapCount      = 0;
  bool _isLoading           = false; // guard against concurrent loadInterstitial calls
  static const int _showEvery = 4;

  // ─── Ad Unit IDs ─────────────────────────────────────────────────────────

  static String get bannerAdUnitId => Platform.isAndroid
      ? 'ca-app-pub-0000000000000000/0000000000'
      : 'ca-app-pub-0000000000000000/0000000000'; // replace with real iOS ID

  static String get interstitialAdUnitId => Platform.isAndroid
      ? 'ca-app-pub-0000000000000000/0000000000'
      : 'ca-app-pub-0000000000000000/0000000000'; // replace with real iOS ID

  // ─── Interstitial ─────────────────────────────────────────────────────────

  void loadInterstitial() {
    // Prevent stacking multiple concurrent load requests.
    if (_isLoading || _isInterstitialReady) return;
    _isLoading = true;

    debugPrint('AdManager: loading interstitial…');
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('AdManager: interstitial loaded');
          _interstitialAd     = ad;
          _isInterstitialReady = true;
          _isLoading          = false;

          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd      = null;
              _isInterstitialReady = false;
              loadInterstitial(); // preload next
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              debugPrint('AdManager: failed to show — $error');
              ad.dispose();
              _interstitialAd      = null;
              _isInterstitialReady = false;
              loadInterstitial();
            },
          );
        },
        onAdFailedToLoad: (error) {
          debugPrint('AdManager: load failed — ${error.message}');
          _isInterstitialReady = false;
          _isLoading           = false;
          // Retry after a back-off period instead of immediately.
          Future.delayed(const Duration(seconds: 30), loadInterstitial);
        },
      ),
    );
  }

  /// Call every time the user opens a detail page.
  /// Shows the interstitial on every [_showEvery]th tap.
  void onDetailPageOpened(BuildContext context) {
    _detailTapCount++;
    if (_detailTapCount % _showEvery == 0 && _isInterstitialReady && _interstitialAd != null) {
      _interstitialAd!.show();
    }
  }

  void dispose() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}
