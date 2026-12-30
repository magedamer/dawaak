import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Defaults are Google's public TEST units. Pass real ones with --dart-define.
const kBannerUnit =
    String.fromEnvironment('ADMOB_BANNER_ID', defaultValue: 'ca-app-pub-3940256099942544/6300978111');
const kInterstitialUnit =
    String.fromEnvironment('ADMOB_INTERSTITIAL_ID', defaultValue: 'ca-app-pub-3940256099942544/1033173712');

class Ads {
  static Future<void>? _init;
  static InterstitialAd? _interstitial;
  static DateTime _last = DateTime.now();
  static int _views = 0;

  static Future<void> init() => _init ??= MobileAds.instance.initialize().then((_) => _load());

  static void _load() => InterstitialAd.load(
        adUnitId: kInterstitialUnit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => _interstitial = ad,
          onAdFailedToLoad: (_) {},
        ),
      );

  /// Called after leaving a details page: at most one every 3 minutes and 6 views.
  static void afterDetails() {
    _views++;
    final ad = _interstitial;
    if (ad == null || _views < 6 || DateTime.now().difference(_last) < const Duration(minutes: 3)) return;
    _views = 0;
    _last = DateTime.now();
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _load();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _load();
      },
    );
    ad.show();
  }
}

class BannerSlot extends StatefulWidget {
  const BannerSlot({super.key});

  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Ads.init().then((_) {
      if (!mounted) return;
      _ad = BannerAd(
        adUnitId: kBannerUnit,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            _ad = null;
          },
        ),
      )..load();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded && _ad != null
      ? Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(children: [
            const Text('إعلان', style: TextStyle(fontSize: 11)),
            SizedBox(width: 320, height: 50, child: AdWidget(ad: _ad!)),
          ]),
        )
      : const SizedBox.shrink();
}
