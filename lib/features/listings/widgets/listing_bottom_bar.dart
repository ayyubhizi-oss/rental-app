// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../translation/App Strings.dart';
// ─── Brand tokens (unified) ───────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kGold    = kGold;
const _kGreen   = kColorFF25D366;
const _kInk     = kInk;
const _kBg      = kColorFFF6F5FF;
const _kDivider = kDivider;

const LinearGradient _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

const LinearGradient _kGoldGradient = LinearGradient(
  colors: [_kGold, kColorFFE8C070],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

/// Bottom bar — non-owners see WhatsApp + Message, owners see Edit + Stats.
class ListingBottomBar extends StatelessWidget {
  final bool isOwner;
  final VoidCallback onWhatsApp;
  final VoidCallback onMessage;
  final VoidCallback onEdit;
  final VoidCallback onStats;

  const ListingBottomBar({
    Key? key,
    required this.isOwner,
    required this.onWhatsApp,
    required this.onMessage,
    required this.onEdit,
    required this.onStats,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kWhite,
        boxShadow: [
          BoxShadow(
            color: _kPrimary.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: isOwner
                ? [
              _GradientBtn(
                label: AppStrings.s("edit"),
                icon: Icons.edit_rounded,
                onTap: onEdit,
                gradient: _kGradient,
              ),
              const SizedBox(width: 12),
              _OutlineBtn(
                label: AppStrings.s("stats"),
                icon: Icons.bar_chart_rounded,
                onTap: onStats,
                color: _kGold,
              ),
            ]
                : [
              _OutlineBtn(
                label: AppStrings.s("whatsapp"),
                icon: Icons.phone_rounded,
                onTap: onWhatsApp,
                color: _kGreen,
              ),
              const SizedBox(width: 12),
              _GradientBtn(
                label: AppStrings.s("message"),
                icon: Icons.chat_bubble_rounded,
                onTap: onMessage,
                gradient: _kGradient,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gradient-filled primary button.
class _GradientBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final LinearGradient gradient;

  const _GradientBtn({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.35),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: kTransparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: kWhite.withOpacity(0.15),
            onTap: () { HapticFeedback.mediumImpact(); onTap(); },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: kWhite, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kWhite,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined secondary button with tinted background.
class _OutlineBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  const _OutlineBtn({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SizedBox(
        height: 52,
        child: Material(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: color.withOpacity(0.12),
            onTap: () { HapticFeedback.mediumImpact(); onTap(); },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.4), width: 1.5),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating quick-action column (scroll-to-top, share, favorite).
class QuickActionsFAB extends StatelessWidget {
  final Animation<double> animation;
  final bool isOwner;
  final bool isFavorite;
  final VoidCallback onScrollTop;
  final VoidCallback onShare;
  final VoidCallback onToggleFavorite;

  const QuickActionsFAB({
    Key? key,
    required this.animation,
    required this.isOwner,
    required this.isFavorite,
    required this.onScrollTop,
    required this.onShare,
    required this.onToggleFavorite,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: animation,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _FabCircle(
            heroTag: 'scroll_top',
            icon: Icons.arrow_upward_rounded,
            color: _kPrimary,
            onTap: () { HapticFeedback.lightImpact(); onScrollTop(); },
          ),
          if (!isOwner) ...[
            const SizedBox(height: 10),
            _FabCircle(
              heroTag: 'share',
              icon: Icons.share_rounded,
              color: _kTeal,
              onTap: onShare,
            ),
            const SizedBox(height: 10),
            _FabCircle(
              heroTag: 'favorite',
              icon: isFavorite ? Icons.bookmark : Icons.bookmark_border_rounded,
              color: isFavorite ? _kGold : _kInk,
              onTap: () { HapticFeedback.mediumImpact(); onToggleFavorite(); },
              filled: isFavorite,
            ),
          ],
        ],
      ),
    );
  }
}

/// Single circular FAB — gradient ring when filled.
class _FabCircle extends StatelessWidget {
  final String     heroTag;
  final IconData   icon;
  final Color      color;
  final VoidCallback onTap;
  final bool       filled;

  const _FabCircle({
    required this.heroTag,
    required this.icon,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? color : kWhite,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: color.withOpacity(0.30),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Icon(
            icon,
            size: 20,
            color: filled ? kWhite : color,
          ),
        ),
      ),
    );
  }
}