// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;

// ─── Stats Section ────────────────────────────────────────────────────────────

class ProfileStatsSection extends StatelessWidget {
  final int totalListings;
  final int totalViews;
  final int favoriteCount;
  final VoidCallback onFavoritesTap;

  const ProfileStatsSection({
    Key? key,
    required this.totalListings,
    required this.totalViews,
    required this.favoriteCount,
    required this.onFavoritesTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child:
        Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 20),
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
        child: Row(
          children: [
            _StatItem(
              icon: Icons.home_work_rounded,
              value: totalListings,
              label: AppStrings.s("listings"),
              gradientColors: [_kPrimary, kColorFF8B85FF],
            ),
            _VerticalDivider(),
            _StatItem(
              icon: Icons.visibility_rounded,
              value: totalViews,
              label: AppStrings.s("total_views_d7f83b7"),
              gradientColors: [_kTeal, kColorFF45B7D1],
            ),
            _VerticalDivider(),
            _StatItem(
              icon: Icons.favorite_rounded,
              value: favoriteCount,
              label: AppStrings.s("favorites"),
              gradientColors: [
                kColorFFFF6B9D,
                kColorFFFF8E6B
              ],
              onTap: () {
                HapticFeedback.lightImpact();
                onFavoritesTap();
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Vertical Divider ─────────────────────────────────────────────────────────

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 52,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          kGrey100,
          kGrey200,
          kGrey100,
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
  );
}

// ─── Stat Item ────────────────────────────────────────────────────────────────

class _StatItem extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final List<Color> gradientColors;
  final VoidCallback? onTap;

  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.gradientColors,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = gradientColors[0];

    return Expanded(
      child: Material(
        color: kTransparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                // Gradient icon
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        gradientColors[0].withOpacity(0.12),
                        gradientColors[1].withOpacity(0.12),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ShaderMask(
                    shaderCallback: (bounds) => LinearGradient(
                      colors: gradientColors,
                    ).createShader(bounds),
                    child: Icon(icon, color: kWhite, size: 22),
                  ),
                ),
                const SizedBox(height: 10),

                // Animated counter
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: value),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOutCubic,
                  builder: (_, animated, __) => ShaderMask(
                    shaderCallback: (bounds) => LinearGradient(
                      colors: gradientColors,
                    ).createShader(bounds),
                    child: Text(AppStrings.s("0").replaceAll("{0}", "$animated"),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: kWhite,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),

                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: kGrey500,
                    letterSpacing: 0.3,
                  ),
                ),

                // Tap indicator for favorites
                if (onTap != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(AppStrings.s("view_all"),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: primary,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}