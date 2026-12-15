// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'help_support.dart';

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;

// ─── Quick Actions ────────────────────────────────────────────────────────────

class ProfileQuickActions extends StatelessWidget {

  final VoidCallback onSupport;
  final VoidCallback onAbout;
  final VoidCallback onLogout;
// Settings button in ProfilePage AppBar:

  const ProfileQuickActions({
    Key? key,
    required this.onSupport,
    required this.onAbout,
    required this.onLogout,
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
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [_kPrimary, _kTeal]),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.grid_view_rounded,
                        color: kWhite, size: 16),
                  ),
                  const SizedBox(width: 12),
                  Text(AppStrings.s("quick_actions"),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: kColorFF1B2838,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),

            // Tiles
            ActionTile(
              icon: Icons.help_outline_rounded,
              title: AppStrings.s("help_support"),
              subtitle: AppStrings.s("get_help_and_contact_support"),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportPage())),

  colors: [_kPrimary, _kTeal],
            ),
            _Divider(),
            ActionTile(
              icon: Icons.info_outline_rounded,
              title: AppStrings.s("about"),
              subtitle: AppStrings.s("app_version_and_information"),
              onTap: onAbout,
              colors: [_kTeal, kColorFF45B7D1],
            ),
            _Divider(),
            ActionTile(
              icon: Icons.logout_rounded,
              title: AppStrings.s("sign_out_61fd08f"),
              subtitle: AppStrings.s("sign_out_of_your_account"),
              onTap: onLogout,
              isDestructive: true,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Divider(
      height: 1,
      color: kGrey100,
      thickness: 1,
    ),
  );
}

// ─── Action Tile ──────────────────────────────────────────────────────────────

class ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isDestructive;
  final List<Color> colors;

  const ActionTile({
    Key? key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDestructive = false,
    this.colors = const [_kPrimary, _kTeal],
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final iconBgColor = isDestructive
        ? kRed50
        : colors[0].withOpacity(0.08);
    final iconColor =
    isDestructive ? kRed400 : colors[0];
    final titleColor = isDestructive
        ? kRed400
        : kColorFF1B2838;

    return Material(
      color: kTransparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              // Icon container
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: isDestructive
                    ? Icon(icon, color: iconColor, size: 20)
                    : DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colors[0].withOpacity(0.12),
                        colors[1].withOpacity(0.12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Text
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: kGrey500,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isDestructive
                      ? kRed.withOpacity(0.06)
                      : kGrey100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 11,
                  color: isDestructive
                      ? kRed300
                      : kGrey400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}