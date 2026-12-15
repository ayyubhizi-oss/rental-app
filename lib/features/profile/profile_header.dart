// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;

// ─── Profile Header ───────────────────────────────────────────────────────────

class ProfileHeader extends StatelessWidget {
  final Map<String, dynamic>? userData;
  final String? userCity;
  final String? userState;
  final bool isUploading;
  final VoidCallback onEditProfile;
  final VoidCallback onPickImage;

  const ProfileHeader({
    Key? key,
    required this.userData,
    required this.userCity,
    required this.userState,
    required this.isUploading,
    required this.onEditProfile,
    required this.onPickImage,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final user      = FirebaseAuth.instance.currentUser;
    final avatarUrl = userData?['avatar'] as String?;
    final name      = (userData?['name'] as String?)?.trim();
    final email     = user?.email ?? '';
    final phone     = userData?['phone'] as String?;

    final displayName = (name != null && name.isNotEmpty) ? name : 'User';
    final initials    = _initials(displayName);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.08),
              blurRadius: 32,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            // Gradient banner
            Container(
              height: 80,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_kPrimary, _kTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Stack(
                children: [
                  // Decorative circles
                  Positioned(
                    right: -20,
                    top: -20,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: kWhite.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 40,
                    bottom: -30,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: kWhite.withOpacity(0.06),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Avatar overlapping banner
            Transform.translate(
              offset: const Offset(0, -44),
              child: Column(
                children: [
                  _AvatarWithEditButton(
                    avatarUrl: avatarUrl,
                    initials: initials,
                    isUploading: isUploading,
                    onTap: isUploading ? null : onPickImage,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: kColorFF1B2838,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 13,
                      color: kGrey500,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (phone != null && phone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      phone,
                      style: TextStyle(
                        fontSize: 13,
                        color: kGrey400,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (userCity != null && userCity!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _LocationChip(city: userCity!, state: userState ?? ''),
                  ],
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ProfileGradientButton(
                      label: AppStrings.s("edit_profile"),
                      icon: Icons.edit_rounded,
                      onTap: onEditProfile,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }
}

// ─── Location Chip ────────────────────────────────────────────────────────────

class _LocationChip extends StatelessWidget {
  final String city;
  final String state;

  const _LocationChip({required this.city, required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _kPrimary.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kPrimary.withOpacity(0.15), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _kPrimary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_on_rounded,
              size: 12,
              color: _kPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            state.isNotEmpty ? '$city, $state' : city,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _kPrimary,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Avatar ───────────────────────────────────────────────────────────────────

class _AvatarWithEditButton extends StatelessWidget {
  final String? avatarUrl;
  final String initials;
  final bool isUploading;
  final VoidCallback? onTap;

  const _AvatarWithEditButton({
    required this.avatarUrl,
    required this.initials,
    required this.isUploading,
    required this.onTap,
  });

  static String _proxied(String url) =>
      kIsWeb ? 'https://corsproxy.io/?$url' : url;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Gradient ring
        Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [_kPrimary, _kTeal],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: kWhite,
            ),
            child: CircleAvatar(
              radius: 52,
              backgroundColor: kColorFFF0EFFE,
              backgroundImage: avatarUrl != null
                  ? NetworkImage(_proxied(avatarUrl!))
                  : null,
              child: avatarUrl == null
                  ? ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [_kPrimary, _kTeal],
                ).createShader(bounds),
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: kWhite,
                  ),
                ),
              )
                  : null,
            ),
          ),
        ),

        // Camera button
        Positioned(
          bottom: 2,
          right: 2,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_kPrimary, _kTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                border: Border.all(color: kWhite, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: _kPrimary.withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: isUploading
                  ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                  AlwaysStoppedAnimation<Color>(kWhite),
                ),
              )
                  : const Icon(Icons.camera_alt_rounded,
                  color: kWhite, size: 16),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Gradient Button (reusable across profile widgets) ────────────────────────

class ProfileGradientButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final List<Color> colors;

  const ProfileGradientButton({
    Key? key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.colors = const [_kPrimary, _kTeal],
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors[0].withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: kTransparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.mediumImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: kWhite, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kWhite,
                    letterSpacing: 0.3,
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