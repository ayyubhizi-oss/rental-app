// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../detailpage.dart';

import '../../../translation/App Strings.dart';
// ─── Brand tokens ─────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kGold    = kGold;
const _kInk     = kInk;
const _kMuted   = kInkLight;
const _kBg      = kColorFFF6F5FF;
const _kDivider = kDivider;

const LinearGradient _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

/// Horizontal scroll strip of similar listings in the same city.
class SimilarListings extends StatelessWidget {
  final List<Map<String, dynamic>> listings;
  final String city;
  final String listingType;

  const SimilarListings({
    Key? key,
    required this.listings,
    required this.city,
    required this.listingType,
  }) : super(key: key);

  String _corsUrl(String url) =>
      kIsWeb ? 'https://corsproxy.io/?${Uri.encodeComponent(url)}' : url;

  String _fmtNumber(int n) => n
      .toString()
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  @override
  Widget build(BuildContext context) {
    if (listings.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: BoxDecoration(
        color: kWhite,
        boxShadow: [
          BoxShadow(
            color: _kPrimary.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              // Gradient accent bar
              Container(
                width: 3, height: 20,
                decoration: BoxDecoration(
                  gradient: _kGradient,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Text(AppStrings.s("similar_in_0").replaceAll("{0}", "$city"),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _kInk,
                  letterSpacing: -0.3,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 238,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: listings.length,
              itemBuilder: (context, index) => _SimilarCard(
                listing: listings[index],
                listingType: listingType,
                corsUrl: _corsUrl,
                fmtNumber: _fmtNumber,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimilarCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final String listingType;
  final String Function(String) corsUrl;
  final String Function(int) fmtNumber;

  const _SimilarCard({
    required this.listing,
    required this.listingType,
    required this.corsUrl,
    required this.fmtNumber,
  });

  String get _symbol {
    final sym = listing['currencySymbol'];
    if (sym != null && (sym as String).isNotEmpty) return sym;
    final code = listing['currency'];
    if (code != null && (code as String).isNotEmpty) return code;
    return '\$';
  }

  String get _period =>
      listing['rentalPeriod'] == 'day' ? 'day' : 'mo';

  @override
  Widget build(BuildContext context) {
    final images = listing['images'] as List? ?? [];
    final price  = (listing['price'] as num?)?.toInt() ?? 0;
    final title  = listing['title'] as String? ?? 'Untitled';

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => ListingDetailPage(
              listingId: listing['id'] as String,
              listingType: listingType,
            ),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 250),
          ),
        );
      },
      child: Container(
        width: 168,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
          border: Border.all(color: _kDivider),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Thumbnail ─────────────────────────────────────────────────
            Stack(
              children: [
                SizedBox(
                  height: 118,
                  width: double.infinity,
                  child: images.isNotEmpty
                      ? Image.network(
                    corsUrl(images[0] as String),
                    fit: BoxFit.cover,
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: _kPrimary.withOpacity(0.05),
                        child: Center(
                          child: SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                              const AlwaysStoppedAnimation(_kPrimary),
                            ),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => _Placeholder(),
                  )
                      : _Placeholder(),
                ),
                // Gradient fade at bottom of image
                Positioned(
                  bottom: 0, left: 0, right: 0, height: 40,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [kTransparent, kBlack.withOpacity(0.18)],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // ── Info ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kInk,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Price row with gradient text effect via ShaderMask
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 2,
                    runSpacing: 2,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) =>
                            _kGradient.createShader(bounds),
                        child: Text(
                          '$_symbol${fmtNumber(price)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: kWhite, // ShaderMask paints over this
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 1),
                        child: Text(AppStrings.s("0_bb78e19").replaceAll("{0}", "$_period"),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _kMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kBg,
      child: Center(
        child: Icon(Icons.image_not_supported,
            color: _kPrimary.withOpacity(0.25), size: 34),
      ),
    );
  }
}
