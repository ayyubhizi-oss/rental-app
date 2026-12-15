// lib/features/home/widgets/home_bottom_nav_bar.dart
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../app_Token.dart';
import '../../../translation/App Strings.dart';
import '../../../translation/Translation Provider.dart';
import '../../listings/booking/booking model.dart' hide AppColors;
import '../../listings/booking/booking_service.dart';
import '../app_constants.dart';

// NOTE: this file previously used AppColors.primaryPurple / secondaryTeal
// from app_constants.dart instead of app_Token.dart's kPrimary / kTeal —
// swapped over so colors stay consistent with the rest of the app (they
// were the same purple/teal, just declared in a second place).

class HomeBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final String? userState;
  final Animation<double> fabScaleAnimation;
  final Animation<double> fabRotationAnimation;
  final ValueChanged<int> onNavItemTap;
  final VoidCallback onAddTap;

  const HomeBottomNavBar({
    Key? key,
    required this.selectedIndex,
    required this.userState,
    required this.fabScaleAnimation,
    required this.fabRotationAnimation,
    required this.onNavItemTap,
    required this.onAddTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    return Container(
      decoration: BoxDecoration(
        color: kSurface,
        boxShadow: [
          BoxShadow(
            color: kBlack.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            color: kSurface.withOpacity(0.9),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              // BUGFIX: both branches of this ternary returned 50, so the
              // condition (whether the device has a home-indicator safe
              // area) never actually changed anything. Now it adds the
              // real inset on devices that have one, with a flat fallback
              // otherwise — double check this against a notched device.
              bottom: MediaQuery.of(context).viewPadding.bottom > 0
                  ? MediaQuery.of(context).viewPadding.bottom + 8
                  : 20,
            ),
            // BUGFIX (RenderFlex overflow): this Row used to lay out 3
            // NavItems + the FAB + _ProfileNavItem all at their natural
            // width with mainAxisAlignment.spaceAround — spaceAround only
            // distributes leftover space, it doesn't shrink children that
            // don't fit. On the narrower end of phone widths, or with a
            // translated label a few pixels longer than the English
            // original, the total was just wide enough to overflow.
            // Wrapping each nav item in Expanded makes them share
            // whatever width is actually available, so this can't
            // overflow regardless of label length or screen width.
            child: Row(
              children: [
                Expanded(
                  child: NavItem(icon: Icons.home_rounded, label: AppStrings.s('home'),
                    index: 0,
                    selectedIndex: selectedIndex,
                    onTap: onNavItemTap,
                  ),
                ),
                Expanded(
                  child: NavItem(
                    icon: Icons.location_on_outlined,
                    label: AppStrings.s('map'),
                    index: 1,
                    selectedIndex: selectedIndex,
                    onTap: onNavItemTap,
                  ),
                ),
                SizedBox(
                  width: 64,
                  child: Transform.translate(
                    offset: const Offset(0, -14),
                    child: AddButton(
                      scaleAnimation: fabScaleAnimation,
                      onTap: onAddTap,
                    ),
                  ),
                ),
                // BUGFIX: key was 'Messages' (capital M) — every other key
                // in this app is lowercase_with_underscores, so this one
                // almost certainly never matched anything in the
                // translation map. Changed to 'messages'.
                Expanded(
                  child: NavItem(icon: Icons.chat_bubble_rounded, label: AppStrings.s('messages'),
                    index: 2,
                    selectedIndex: selectedIndex,
                    onTap: onNavItemTap,
                    showUnreadBadge: true,
                  ),
                ),
                // Profile icon wrapped with booking pending badge
                Expanded(
                  child: _ProfileNavItem(
                    index: 3,
                    selectedIndex: selectedIndex,
                    onTap: onNavItemTap,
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

// ─── Profile nav item with dual badge (chat unread + pending bookings) ────────

class _ProfileNavItem extends StatelessWidget {
  final int index;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _ProfileNavItem({
    required this.index,
    required this.selectedIndex,
    required this.onTap,
  });

  bool get isSelected => selectedIndex == index;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final profileLabel = AppStrings.s('profile');

    return Semantics(
      label: profileLabel,
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onTap(index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(colors: [
              kPrimary.withOpacity(0.15),
              kTeal.withOpacity(0.15),
            ])
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Badge stack
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _NavIcon(
                      icon: Icons.person_rounded, isSelected: isSelected),
                  // Pending bookings red dot
                  if (uid != null)
                    _BookingsBadgeDot(uid: uid),
                ],
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? kPrimary : kInkLight,
                ),
                child: Text(profileLabel, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Red dot that appears when there are pending bookings (as owner OR renter)
class _BookingsBadgeDot extends StatelessWidget {
  final String uid;
  const _BookingsBadgeDot({required this.uid});

  @override
  Widget build(BuildContext context) {
    // We combine two streams: pending as owner + pending as renter
    final ownerStream = BookingService.ownerBookingsStream(uid);
    final renterStream = BookingService.renterBookingsStream(uid);

    return StreamBuilder<List<BookingModel>>(
      stream: ownerStream,
      builder: (_, ownerSnap) {
        return StreamBuilder<List<BookingModel>>(
          stream: renterStream,
          builder: (_, renterSnap) {
            final ownerPending = (ownerSnap.data ?? [])
                .where((b) => b.status == BookingStatus.pending)
                .length;
            final renterPending = (renterSnap.data ?? [])
                .where((b) => b.status == BookingStatus.pending)
                .length;
            final total = ownerPending + renterPending;

            if (total == 0) return const SizedBox.shrink();

            return Positioned(
              top: -4,
              right: -6,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: kError,
                  shape: BoxShape.circle,
                  border: Border.all(color: kSurface, width: 1.5),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ─── NavItem ──────────────────────────────────────────────────────────────────

class NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final bool showUnreadBadge;

  const NavItem({
    Key? key,
    required this.icon,
    required this.label,
    required this.index,
    required this.selectedIndex,
    required this.onTap,
    this.showUnreadBadge = false,
  }) : super(key: key);

  bool get isSelected => selectedIndex == index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onTap(index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(colors: [
              kPrimary.withOpacity(0.15),
              kTeal.withOpacity(0.15),
            ])
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _NavIcon(icon: icon, isSelected: isSelected),
                  if (showUnreadBadge) const _UnreadBadge(),
                ],
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                    isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? kPrimary : kInkLight,
                  ),
                  child: Text(label, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool isSelected;

  const _NavIcon({required this.icon, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.0, end: isSelected ? 1.2 : 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.elasticOut,
      builder: (context, scale, child) {
        return Transform.scale(
          scale: scale,
          child: Icon(
            icon,
            size: 24,
            color: isSelected ? kPrimary : kLight,
          ),
        );
      },
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge();

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: currentUser.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        int totalUnread = 0;
        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final unread = data['unreadCount_${currentUser.uid}'] ?? 0;
          totalUnread += unread as int;
        }

        if (totalUnread == 0) return const SizedBox.shrink();

        return Positioned(
          top: -4,
          right: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              // No second "light red" token exists in app_Token.dart, so the
              // second gradient stop is derived from kError rather than a
              // fresh literal.
              gradient: LinearGradient(
                colors: [kError, Color.lerp(kError, kWhite, 0.25)!],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: kError.withOpacity(0.4),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            constraints:
            const BoxConstraints(minWidth: 18, minHeight: 18),
            child: Center(
              child: Text(
                totalUnread > 99 ? '99+' : '$totalUnread',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: kWhite,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─── AddButton ────────────────────────────────────────────────────────────────

class AddButton extends StatelessWidget {
  final Animation<double> scaleAnimation;
  final VoidCallback onTap;

  const AddButton({
    Key? key,
    required this.scaleAnimation,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: scaleAnimation,
      child: Container(
        width: 54,
        height: 38,
        decoration: BoxDecoration(
          gradient: kAccentGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: kPrimary.withOpacity(0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: kTransparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child:
            const Icon(Icons.add_rounded, size: 28, color: kWhite),
          ),
        ),
      ),
    );
  }
}
