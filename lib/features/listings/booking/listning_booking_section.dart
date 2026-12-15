// lib/features/home/widgets/listing_bookings_section.dart
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'booking model.dart';
import 'booking_service.dart';

import '../../../translation/App Strings.dart';
// ─── Design tokens ────────────────────────────────────────────────────────────

const _kPrimary  = kPrimary;
const _kTeal     = kTeal;
const _kGold     = kGold;
const _kInk      = kColorFF12101F;
const _kInkSoft  = kColorFF2C2843;
const _kMuted    = kColorFF8E8BAA;
const _kMutedSoft= kColorFFBBB9D0;
const _kBg       = kColorFFF4F3FF;
const _kBgDeep   = kColorFFECEBFF;
const _kDiv      = kColorFFE6E4F8;
const _kSuccess  = kColorFF27AE74;
const _kDanger   = kColorFFE05050;

const _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

const _kGradientDiag = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.topLeft,
  end:   Alignment.bottomRight,
);

BoxDecoration _cardDeco({double radius = 20}) => BoxDecoration(
  color: kWhite,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _kDiv, width: 1),
  boxShadow: const [
    BoxShadow(
      color: kColor0C6C63FF,
      blurRadius: 24,
      spreadRadius: 0,
      offset: Offset(0, 6),
    ),
  ],
);

// ═══════════════════════════════════════════════════════════════════════════════
//  ListingBookingsSection
// ═══════════════════════════════════════════════════════════════════════════════

/// Compact bookings preview shown inside the listing detail page (owner only).
/// Shows the 3 most recent bookings with status controls + a "See all" button.
class ListingBookingsSection extends StatelessWidget {
  final String listingType;
  final String listingId;
  final VoidCallback onSeeAll;

  const ListingBookingsSection({
    Key? key,
    required this.listingType,
    required this.listingId,
    required this.onSeeAll,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: _cardDeco(radius: 22),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Section header ───────────────────────────────────────────────
          _SectionHeader(onSeeAll: onSeeAll),
          const SizedBox(height: 16),

          // ── Stream ───────────────────────────────────────────────────────
          StreamBuilder<List<BookingModel>>(
            stream: BookingService.listingBookingsStream(listingType, listingId),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const _SkeletonList();
              }
              final bookings = (snap.data ?? []).take(3).toList();
              if (bookings.isEmpty) return const _EmptyState();

              return Column(
                children: bookings.asMap().entries.map((e) => _BookingTile(
                  booking: e.value,
                  isLast:  e.key == bookings.length - 1,
                )).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─── Section header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final VoidCallback onSeeAll;
  const _SectionHeader({required this.onSeeAll});

  @override
  Widget build(BuildContext context) => Row(children: [
    // Gradient accent bar
    Container(
      width: 3,
      height: 20,
      decoration: BoxDecoration(
        gradient: _kGradientDiag,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
    const SizedBox(width: 10),
    Text(AppStrings.s("bookings"),
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: _kInk,
        letterSpacing: -0.2,
      ),
    ),
    const Spacer(),
    // See-all pill
    GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onSeeAll();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: _kGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _kPrimary.withOpacity(0.25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(AppStrings.s("see_all_2941c5c"),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: kWhite,
          ),
        ),
      ),
    ),
  ]);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  _BookingTile  — the core row widget
// ═══════════════════════════════════════════════════════════════════════════════

class _BookingTile extends StatefulWidget {
  final BookingModel booking;
  final bool         isLast;
  const _BookingTile({required this.booking, required this.isLast});

  @override
  State<_BookingTile> createState() => _BookingTileState();
}

class _BookingTileState extends State<_BookingTile>
    with SingleTickerProviderStateMixin {
  bool _loading = false;

  // Subtle press-scale animation
  late final AnimationController _pressCtrl;
  late final Animation<double>   _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.97,
      upperBound: 1.0,
      value: 1.0,
    );
    _scaleAnim = _pressCtrl;
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  Future<void> _changeStatus(BookingStatus newStatus) async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await BookingService.updateStatus(widget.booking, newStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            newStatus == BookingStatus.confirmed
                ? '✓ Booking confirmed'
                : '✗ Booking declined',
            style: const TextStyle(color: kWhite, fontWeight: FontWeight.w600),
          ),
          backgroundColor: newStatus == BookingStatus.confirmed
              ? _kSuccess
              : _kDanger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppStrings.s("failed_0").replaceAll("{0}", "$e"),
              style: const TextStyle(color: kWhite, fontWeight: FontWeight.w600)),
          backgroundColor: _kDanger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;

    return ScaleTransition(
      scale: _scaleAnim,
      child: GestureDetector(
        onTapDown: (_) => _pressCtrl.reverse(),
        onTapUp:   (_) => _pressCtrl.forward(),
        onTapCancel: ()  => _pressCtrl.forward(),
        child: Container(
          margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 12),
          decoration: BoxDecoration(
            color: _kBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _kDiv, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top band: status accent ──────────────────────────────────
              _StatusBand(status: b.status, bookingId: b.id),

              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Identity row ─────────────────────────────────────
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      _Avatar(name: b.renterName),
                      const SizedBox(width: 10),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.renterName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _kInk,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            b.renterEmail,
                            style: const TextStyle(fontSize: 11, color: _kMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      )),
                    ]),

                    const SizedBox(height: 12),

                    // ── Info pill row ────────────────────────────────────
                    _InfoPillRow(booking: b),

                    // ── Actions (pending only) ───────────────────────────
                    if (b.status == BookingStatus.pending) ...[
                      const SizedBox(height: 12),
                      _loading
                          ? const Center(
                        child: SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(_kPrimary),
                          ),
                        ),
                      )
                          : _ActionRow(
                        onConfirm: () => _changeStatus(BookingStatus.confirmed),
                        onDecline: () => _changeStatus(BookingStatus.cancelled),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Status band at the top of each tile ─────────────────────────────────────

class _StatusBand extends StatelessWidget {
  final BookingStatus status;
  final String bookingId;
  const _StatusBand({required this.status, required this.bookingId});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    final IconData icon;

    switch (status) {
      case BookingStatus.pending:
        color = _kGold;
        label = 'Pending';
        icon  = Icons.schedule_rounded;
        break;
      case BookingStatus.confirmed:
        color = _kSuccess;
        label = 'Confirmed';
        icon  = Icons.check_circle_rounded;
        break;
      case BookingStatus.cancelled:
        color = _kDanger;
        label = 'Cancelled';
        icon  = Icons.cancel_rounded;
        break;
    }

    final shortId = bookingId.isNotEmpty
        ? '#${bookingId.substring(0, bookingId.length.clamp(0, 8)).toUpperCase()}'
        : '#—';

    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(bottom: BorderSide(color: color.withOpacity(0.15))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.2,
          ),
        ),
        const Spacer(),
        Text(
          shortId,
          style: TextStyle(
              fontSize: 10,
              color: color.withOpacity(0.6),
              fontWeight: FontWeight.w600),
        ),
      ]),
    );
  }
}
// ─── Info pill row ────────────────────────────────────────────────────────────

class _InfoPillRow extends StatelessWidget {
  final BookingModel booking;
  const _InfoPillRow({required this.booking});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kDiv),
      ),
      child: Row(children: [
        // Dates
        Expanded(
          flex: 5,
          child: _PillCell(
            icon: Icons.calendar_today_rounded,
            value: '${b.formattedStartDate} → ${b.formattedEndDate}',
            color: _kPrimary,
          ),
        ),
        Container(width: 1, height: 24, color: _kDiv, margin: const EdgeInsets.symmetric(horizontal: 8)),
        // Duration
        Expanded(
          flex: 3,
          child: _PillCell(
            icon: Icons.schedule_rounded,
            value: b.durationLabel,
            color: _kTeal,
          ),
        ),
        Container(width: 1, height: 24, color: _kDiv, margin: const EdgeInsets.symmetric(horizontal: 8)),
        // Price
        Expanded(
          flex: 3,
          child: _PillCell(
            icon: Icons.payments_rounded,
            value: '${b.totalPrice.toStringAsFixed(0)} ${b.currency}',
            color: _kGold,
          ),
        ),
      ]),
    );
  }
}

class _PillCell extends StatelessWidget {
  final IconData icon;
  final String   value;
  final Color    color;
  const _PillCell({required this.icon, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 11, color: color),
      ),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          value,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: color,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

// ─── Action row ───────────────────────────────────────────────────────────────

class _ActionRow extends StatelessWidget {
  final VoidCallback onConfirm;
  final VoidCallback onDecline;
  const _ActionRow({required this.onConfirm, required this.onDecline});

  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: _ActionBtn(
      label: AppStrings.s("confirm"),
      icon: Icons.check_rounded,
      gradient: const LinearGradient(colors: [_kSuccess, kColorFF1E9460]),
      onTap: onConfirm,
    )),
    const SizedBox(width: 8),
    Expanded(child: _ActionBtn(
      label: AppStrings.s("decline"),
      icon: Icons.close_rounded,
      gradient: LinearGradient(colors: [_kDanger, _kDanger.withOpacity(0.82)]),
      onTap: onDecline,
    )),
  ]);
}

class _ActionBtn extends StatelessWidget {
  final String          label;
  final IconData        icon;
  final LinearGradient  gradient;
  final VoidCallback    onTap;
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: gradient.colors.first.withOpacity(0.28),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: kTransparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        splashColor: kWhite.withOpacity(0.2),
        onTap: onTap,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: kWhite, size: 15),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: kWhite,
                letterSpacing: 0.1,
              )),
        ]),
      ),
    ),
  );
}

// ─── Avatar ───────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String name;
  final double size;
  const _Avatar({required this.name, this.size = 38});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      gradient: _kGradientDiag,
      shape: BoxShape.circle,
    ),
    child: Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
          color: kWhite,
        ),
      ),
    ),
  );
}

// ─── Skeleton loader ──────────────────────────────────────────────────────────

class _SkeletonList extends StatefulWidget {
  const _SkeletonList();

  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final opacity = 0.38 + _anim.value * 0.32;
        return Column(
          children: List.generate(2, (i) => Container(
            margin: EdgeInsets.only(bottom: i == 1 ? 0 : 12),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _kDiv),
            ),
            child: Column(children: [
              // Status band skeleton
              Container(
                height: 34,
                decoration: BoxDecoration(
                  color: _kDiv.withOpacity(opacity),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  Row(children: [
                    Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: _kDiv.withOpacity(opacity),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(height: 13, width: 120,
                            decoration: BoxDecoration(color: _kDiv.withOpacity(opacity), borderRadius: BorderRadius.circular(6))),
                        const SizedBox(height: 6),
                        Container(height: 11, width: 180,
                            decoration: BoxDecoration(color: _kDiv.withOpacity(opacity * 0.7), borderRadius: BorderRadius.circular(6))),
                      ],
                    )),
                  ]),
                  const SizedBox(height: 12),
                  Container(height: 44,
                      decoration: BoxDecoration(color: _kDiv.withOpacity(opacity * 0.8), borderRadius: BorderRadius.circular(12))),
                ]),
              ),
            ]),
          )),
        );
      },
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _kPrimary.withOpacity(0.08),
                _kTeal.withOpacity(0.06),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: BoxShape.circle,
            border: Border.all(color: _kDiv, width: 1.5),
          ),
          child: const Icon(
            Icons.calendar_today_outlined,
            color: _kPrimary,
            size: 26,
          ),
        ),
        const SizedBox(height: 14),
        Text(AppStrings.s("no_bookings_yet"),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: _kInk,
          ),
        ),
        const SizedBox(height: 6),
        Text(AppStrings.s("booking_requests_will_appear_here"),
          style: TextStyle(fontSize: 12, color: _kMuted, height: 1.4),
        ),
      ]),
    );
  }
}
