// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;

// ─── Profile Listings Section ─────────────────────────────────────────────────

class ProfileListingsSection extends StatelessWidget {
  final List<Map<String, dynamic>> listings;
  final void Function(Map<String, dynamic>) onListingTap;

  const ProfileListingsSection({
    Key? key,
    required this.listings,
    required this.onListingTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child:
        Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.06),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(count: listings.length),
            if (listings.isEmpty)
              const _EmptyListingsState()
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                itemCount: listings.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => ProfileListingCard(
                  listing: listings[i],
                  index: i,
                  onTap: () => onListingTap(listings[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Section Header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final int count;
  const _SectionHeader({required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_kPrimary, _kTeal]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.home_work_rounded,
                color: kWhite, size: 16),
          ),
          const SizedBox(width: 12),
          Text(AppStrings.s("my_listings"),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: kColorFF1B2838,
              letterSpacing: -0.3,
            ),
          ),
          const Spacer(),
          if (count > 0)
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_kPrimary, _kTeal]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(AppStrings.s("0").replaceAll("{0}", "$count"),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: kWhite,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Empty State ──────────────────────────────────────────────────────────────

class _EmptyListingsState extends StatelessWidget {
  const _EmptyListingsState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _kPrimary.withOpacity(0.06),
                  _kTeal.withOpacity(0.06),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.inventory_2_outlined,
                size: 44, color: _kPrimary.withOpacity(0.4)),
          ),
          const SizedBox(height: 18),
          Text(AppStrings.s("no_listings_yet"),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: kGrey700,
            ),
          ),
          const SizedBox(height: 6),
          Text(AppStrings.s("create_your_first_listing_to_start_renting"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: kGrey500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Listing Card ─────────────────────────────────────────────────────────────

class ProfileListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final int index;
  final VoidCallback onTap;

  const ProfileListingCard({
    Key? key,
    required this.listing,
    required this.index,
    required this.onTap,
  }) : super(key: key);

  static String _formatNumber(int n) => n.toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
  );

  static String _typeLabel(String type) {
    final s = type.endsWith('s') ? type.substring(0, type.length - 1) : type;
    return s.isEmpty ? 'Item' : '${s[0].toUpperCase()}${s.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final type       = (listing['type'] as String?) ?? 'houses';
    final images     = (listing['images'] as List?) ?? [];
    final title      = (listing['title'] as String?) ?? 'No Title';
    final price      = (listing['price'] as num?)?.toInt() ?? 0;
    final isPerDay   = listing['rentalPeriod'] == 'day';
    final views      = (listing['views'] as int?) ?? 0;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + index * 80),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
            offset: Offset(16 * (1 - v), 0), child: child),
      ),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            color: kWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kGrey100, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: kBlack.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(18)),
                child: images.isNotEmpty
                    ? Image.network(
                  images[0] as String,
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : _Placeholder(spinner: true),
                  errorBuilder: (_, __, ___) => const _Placeholder(),
                )
                    : const _Placeholder(),
              ),

              // Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _Badge(label: _typeLabel(type)),
                          const Spacer(),
                          _ViewsBadge(views: views),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: kColorFF1B2838,
                          letterSpacing: 0.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          ShaderMask(
                            shaderCallback: (b) => const LinearGradient(
                              colors: [_kPrimary, _kTeal],
                            ).createShader(b),
                            child: Text(
                              '\$${_formatNumber(price)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: kWhite,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          Text(
                            isPerDay ? '/day' : '/mo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: kGrey500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _kPrimary.withOpacity(0.06),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 12, color: _kPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Micro Widgets ────────────────────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  const _Badge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_kPrimary, _kTeal]),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: kWhite,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _ViewsBadge extends StatelessWidget {
  final int views;
  const _ViewsBadge({required this.views});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _kPrimary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.visibility_rounded,
              size: 11, color: _kPrimary),
          const SizedBox(width: 4),
          Text(AppStrings.s("0").replaceAll("{0}", "$views"),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _kPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final bool spinner;
  const _Placeholder({this.spinner = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      color: kColorFFF0EFFE,
      child: spinner
          ? const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor:
            AlwaysStoppedAnimation<Color>(_kPrimary),
          ),
        ),
      )
          : Icon(Icons.image_not_supported_rounded,
          color: _kPrimary.withOpacity(0.3), size: 28),
    );
  }
}
