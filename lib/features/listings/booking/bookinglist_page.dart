// lib/features/bookings/bookings_list_page.dart
//
// ═══════════════════════════════════════════════════════════════════════════════
//  REDESIGN — "Command Center" on white
//  • White page background
//  • Gradient header (violet → blue) with orbs + dot grid — same as v1
//  • Tab bar sits BELOW the header via SliverAppBar.bottom — never overlaps
//  • Owner Confirm / Decline actions fully present on pending bookings
//  • Renter Cancel action fully present on pending bookings
// ═══════════════════════════════════════════════════════════════════════════════
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import '../../../payment/ContratService.dart';
import '../../../payment/payment_model.dart';
import '../../../payment/payment_sheet.dart';
import '../../chat/chatpage.dart';
import 'booking model.dart';
import 'booking_service.dart';

import '../../../translation/App Strings.dart';
// ─── Design Tokens ────────────────────────────────────────────────────────────

const _violet = kPrimary;
const _teal = kTeal;
const _gold = kGold;

const _ink = kInk;
const _muted = kColorFF9896B0;
const _fieldBg = kColorFFF7F6FF;
const _rim = kColorFFEAE8F8;

const _success = kColorFF27AE74;
const _danger = kColorFFE05252;

const _gradHeader = LinearGradient(
  colors: [kColorFF8B84FF, _violet, kColorFF5468FF],
  stops: [0.0, 0.55, 1.0],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const _gradFull = LinearGradient(
  colors: [_violet, kColorFF5A8EFF, _teal],
  stops: [0, 0.5, 1],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

List<BoxShadow> _cardShadow() => [
  BoxShadow(
    color: _violet.withOpacity(0.08),
    blurRadius: 24,
    offset: const Offset(0, 6),
  ),
  BoxShadow(
    color: kBlack.withOpacity(0.04),
    blurRadius: 6,
    offset: const Offset(0, 2),
  ),
];
List<BoxShadow> _btnGlow(Color c) => [
  BoxShadow(
    color: c.withOpacity(0.26),
    blurRadius: 10,
    offset: const Offset(0, 4),
  ),
];

// ─── Launch helpers ───────────────────────────────────────────────────────────

Future<void> _launchPhone(BuildContext ctx, String phone) async {
  final cleaned = phone.replaceAll(RegExp(r'[\s\-()]+'), '');
  if (cleaned.isEmpty) return;
  try {
    await launchUrl(Uri(scheme: 'tel', path: cleaned));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: cleaned));
    if (ctx.mounted) _toast(ctx, 'Phone copied: $cleaned', _teal);
  }
}

Future<void> _launchEmail(BuildContext ctx, String email) async {
  final trimmed = email.trim();
  if (trimmed.isEmpty) return;
  try {
    await launchUrl(
      Uri(scheme: 'mailto', path: trimmed),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (ctx.mounted) _toast(ctx, 'Email copied', _violet);
  }
}

void _toast(BuildContext ctx, String msg, Color accent) {
  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Container(
            width: 3,
            height: 22,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: kWhite,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _rim),
      ),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      duration: const Duration(seconds: 3),
      elevation: 6,
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BookingsListPage
// ═══════════════════════════════════════════════════════════════════════════════

class BookingsListPage extends StatefulWidget {
  final String? listingId;
  final String? listingTitle;
  final bool isRenterView;

  const BookingsListPage({
    Key? key,
    this.listingId,
    this.listingTitle,
    this.isRenterView = false,
  }) : super(key: key);

  @override
  State<BookingsListPage> createState() => _BookingsListPageState();
}

class _BookingsListPageState extends State<BookingsListPage>
    with TickerProviderStateMixin {
  static const _tabs = ['All', 'Pending', 'Confirmed', 'Cancelled'];
  late final TabController _tabCtrl;
  late final AnimationController _headerAnim;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: _tabs.length, vsync: this);
    _headerAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _headerAnim.dispose();
    super.dispose();
  }

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Stream<List<BookingModel>> get _stream {
    if (_uid == null) return const Stream.empty();
    if (widget.isRenterView) return BookingService.renterBookingsStream(_uid!);
    final base = BookingService.ownerBookingsStream(_uid!);
    if (widget.listingId == null) return base;
    return base.map(
      (l) => l.where((b) => b.listingId == widget.listingId).toList(),
    );
  }

  List<BookingModel> _filter(List<BookingModel> all, String tab) =>
      switch (tab) {
        'Pending' =>
          all.where((b) => b.status == BookingStatus.pending).toList(),
        'Confirmed' =>
          all.where((b) => b.status == BookingStatus.confirmed).toList(),
        'Cancelled' =>
          all.where((b) => b.status == BookingStatus.cancelled).toList(),
        _ => all,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kWhite, // ← WHITE background
      body: StreamBuilder<List<BookingModel>>(
        stream: _stream,
        builder: (_, snap) {
          final all = snap.data ?? [];
          final isLoading = snap.connectionState == ConnectionState.waiting;
          final pending = all
              .where((b) => b.status == BookingStatus.pending)
              .length;
          final confirmed = all
              .where((b) => b.status == BookingStatus.confirmed)
              .length;
          final cancelled = all
              .where((b) => b.status == BookingStatus.cancelled)
              .length;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── Gradient SliverAppBar ─────────────────────────────────
              // expandedHeight = header content only (no tab bar height here)
              // The tab bar lives in `bottom` so it always renders BELOW the
              // gradient, never on top of it.
              SliverAppBar(
                expandedHeight: 250,
                pinned: true,
                stretch: true,
                backgroundColor: _violet, // pinned bar colour when collapsed
                surfaceTintColor: kTransparent,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _GlassBtn(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(context);
                    },
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: _GradientHeader(
                    isRenterView: widget.isRenterView,
                    title: widget.listingTitle,
                    total: all.length,
                    pending: pending,
                    confirmed: confirmed,
                    anim: _headerAnim,
                  ),
                ),
                // Tab strip lives here → always BELOW the gradient header
                bottom: _WhiteTabStrip(
                  controller: _tabCtrl,
                  tabs: _tabs,
                  counts: {
                    'Pending': pending,
                    'Confirmed': confirmed,
                    'Cancelled': cancelled,
                  },
                ),
              ),

              // ── List content ─────────────────────────────────────────
              if (isLoading)
                const SliverFillRemaining(child: _LoadingView())
              else if (snap.hasError)
                SliverFillRemaining(child: _ErrorView(error: snap.error))
              else
                SliverFillRemaining(
                  child: TabBarView(
                    controller: _tabCtrl,
                    physics: const BouncingScrollPhysics(),
                    children: _tabs.map((tab) {
                      final items = _filter(all, tab);
                      if (items.isEmpty) return _EmptyView(tab: tab);
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
                        physics: const BouncingScrollPhysics(),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _StaggeredItem(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: BookingCard(
                              booking: items[i],
                              isRenterView: widget.isRenterView,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Gradient header ──────────────────────────────────────────────────────────

class _GradientHeader extends StatelessWidget {
  final bool isRenterView;
  final String? title;
  final int total, pending, confirmed;
  final AnimationController anim;

  const _GradientHeader({
    required this.isRenterView,
    required this.title,
    required this.total,
    required this.pending,
    required this.confirmed,
    required this.anim,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Container(decoration: const BoxDecoration(gradient: _gradHeader)),
      // Orb — top right
      Positioned(
        top: -30,
        right: -20,
        child: Container(
          width: 180,
          height: 180,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: kWhite.withOpacity(0.07),
          ),
        ),
      ),
      // Orb — bottom left (teal)
      Positioned(
        bottom: 20,
        left: -30,
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _teal.withOpacity(0.18),
          ),
        ),
      ),
      // Orb — gold accent
      Positioned(
        top: 55,
        right: MediaQuery.of(context).size.width * 0.38,
        child: Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _gold.withOpacity(0.12),
          ),
        ),
      ),
      // Dot grid
      Positioned.fill(child: CustomPaint(painter: _DotGridPainter())),
      // Content
      SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
          child: AnimatedBuilder(
            animation: anim,
            builder: (_, __) {
              final t = CurvedAnimation(
                parent: anim,
                curve: Curves.easeOutCubic,
              ).value;
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - t)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Eye-brow
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _teal,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: _teal.withOpacity(0.6),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppStrings.s(
                              isRenterView
                                  ? 'ui_dashboard_renter'
                                  : 'ui_dashboard_owner',
                            ),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: kWhite.withOpacity(0.78),
                              letterSpacing: 2.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.s(
                          isRenterView ? 'ui_my_bookings' : 'bookings',
                        ),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: kWhite,
                          letterSpacing: -1.0,
                          height: 1.05,
                        ),
                      ),
                      if (title != null && title!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          title!,
                          style: TextStyle(
                            fontSize: 13,
                            color: kWhite.withOpacity(0.68),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _StatPill(
                            label: AppStrings.s("total"),
                            value: total,
                            color: kWhite,
                          ),
                          const SizedBox(width: 8),
                          _StatPill(
                            label: AppStrings.s("pending"),
                            value: pending,
                            color: _gold,
                          ),
                          const SizedBox(width: 8),
                          _StatPill(
                            label: AppStrings.s("confirmed"),
                            value: confirmed,
                            color: _teal,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ],
  );
}

class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = kWhite.withOpacity(0.055);
    const step = 22.0;
    for (double x = 0; x < size.width; x += step)
      for (double y = 0; y < size.height; y += step)
        canvas.drawCircle(Offset(x, y), 1, p);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _StatPill extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 11),
      decoration: BoxDecoration(
        color: kWhite.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kWhite.withOpacity(0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.s("0").replaceAll("{0}", "$value"),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w700,
              color: color.withOpacity(0.78),
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}

class _GlassBtn extends StatelessWidget {
  final VoidCallback onTap;
  const _GlassBtn({required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        color: kWhite.withOpacity(0.18),
        shape: BoxShape.circle,
        border: Border.all(color: kWhite.withOpacity(0.28)),
      ),
      child: const Icon(
        Icons.arrow_back_ios_new_rounded,
        color: kWhite,
        size: 16,
      ),
    ),
  );
}

// ─── White tab strip (PreferredSizeWidget → SliverAppBar.bottom) ──────────────

class _WhiteTabStrip extends StatelessWidget implements PreferredSizeWidget {
  final TabController controller;
  final List<String> tabs;
  final Map<String, int> counts;
  const _WhiteTabStrip({
    required this.controller,
    required this.tabs,
    required this.counts,
  });

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    decoration: const BoxDecoration(
      color: kWhite,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: TabBar(
      controller: controller,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: _violet,
      unselectedLabelColor: _muted,
      labelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      unselectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      indicator: UnderlineTabIndicator(
        borderSide: const BorderSide(color: _violet, width: 2.5),
        borderRadius: BorderRadius.circular(3),
        insets: const EdgeInsets.symmetric(horizontal: 4),
      ),
      indicatorSize: TabBarIndicatorSize.label,
      splashFactory: NoSplash.splashFactory,
      overlayColor: MaterialStateProperty.all(kTransparent),
      tabs: tabs.map((t) {
        final n = counts[t] ?? 0;
        return Tab(
          height: 48,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t),
              if (n > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (t == 'Pending'
                                ? _gold
                                : t == 'Confirmed'
                                ? _teal
                                : _danger)
                            .withOpacity(0.13),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    AppStrings.s("0").replaceAll("{0}", "$n"),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: t == 'Pending'
                          ? _gold
                          : t == 'Confirmed'
                          ? _teal
                          : _danger,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    ),
  );
}

// ─── Staggered entrance ───────────────────────────────────────────────────────

class _StaggeredItem extends StatefulWidget {
  final int index;
  final Widget child;
  const _StaggeredItem({required this.index, required this.child});
  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    Future.delayed(Duration(milliseconds: widget.index * 55), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BookingCard
// ═══════════════════════════════════════════════════════════════════════════════

class BookingCard extends StatefulWidget {
  final BookingModel booking;
  final bool isRenterView;
  const BookingCard({
    Key? key,
    required this.booking,
    this.isRenterView = false,
  }) : super(key: key);

  @override
  State<BookingCard> createState() => _BookingCardState();
}

class _BookingCardState extends State<BookingCard>
    with SingleTickerProviderStateMixin {
  bool _loading = false;
  bool _expanded = false;
  late final AnimationController _exp;
  late final Animation<double> _expAnim;

  @override
  void initState() {
    super.initState();
    _exp = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _expAnim = CurvedAnimation(parent: _exp, curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    _exp.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _expanded = !_expanded);
    _expanded ? _exp.forward() : _exp.reverse();
  }

  // ── Owner: confirm or decline ─────────────────────────────────────────────
  Future<void> _changeStatus(BookingStatus s) async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await BookingService.updateStatus(widget.booking, s);
      if (mounted)
        _toast(
          context,
          s == BookingStatus.confirmed
              ? '✓ Booking confirmed'
              : '✗ Booking request cancelled',
          s == BookingStatus.confirmed ? _success : _danger,
        );
    } catch (e) {
      if (mounted) _toast(context, 'Failed: $e', _danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openContract(BuildContext ctx, String bookingId) async {
    try {
      final bytes = await ContractService.getContractBytes(bookingId);
      if (!ctx.mounted) return;
      if (bytes == null) {
        _toast(ctx, 'This contract must be generated again.', _danger);
        return;
      }
      final renderObject = ctx.findRenderObject();
      final shareOrigin = renderObject is RenderBox
          ? renderObject.localToGlobal(Offset.zero) & renderObject.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          title: 'Rental contract',
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: ['rental_contract_$bookingId.pdf'],
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (_) {
      if (ctx.mounted)
        _toast(ctx, 'Could not prepare the private contract.', _danger);
    }
  }

  Future<void> _openChat(BuildContext ctx) async {
    final b = widget.booking;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final q = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: uid)
          .get();
      String? chatId;
      for (final doc in q.docs) {
        if ((doc.data()['participants'] as List).contains(b.renterId)) {
          chatId = doc.id;
          break;
        }
      }
      chatId ??= (await FirebaseFirestore.instance.collection('chats').add({
        'participants': [uid, b.renterId],
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount_${b.renterId}': 0,
        'unreadCount_$uid': 0,
      })).id;
      if (!ctx.mounted) return;
      Navigator.push(
        ctx,
        MaterialPageRoute(
          builder: (_) => ChatPage(
            chatId: chatId!,
            otherUserId: b.renterId,
            otherUserName: b.renterName,
            listingId: b.listingId,
            listingTitle: b.listingTitle,
            listingImage: b.listingImage,
          ),
        ),
      );
    } catch (e) {
      if (ctx.mounted) _toast(ctx, 'Could not open chat', _danger);
    }
  }

  Future<void> _handleRenterPayment(BuildContext ctx, BookingModel b) async {
    final selection = await showPaymentSheet(
      ctx,
      amount: b.totalPrice,
      currency: b.currency,
      listingTitle: b.listingTitle,
    );
    if (selection == null || !ctx.mounted) return;

    setState(() => _loading = true);
    try {
      final payment = await executePayment(
        ctx,
        booking: b,
        selection: selection,
      );
      if (!ctx.mounted) return;
      if (payment != null || selection.method == PaymentMethod.cash) {
        // ← Use markPaid instead of a raw update — this triggers contract generation
        await BookingService.markPaid(b, selection.method.value);
        _toast(ctx, '✓ Payment confirmed!', _success);
      }
    } catch (e) {
      if (ctx.mounted) _toast(ctx, 'Payment failed: $e', _danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color get _statusAccent => switch (widget.booking.status) {
    BookingStatus.pending => _gold,
    BookingStatus.confirmed => _success,
    BookingStatus.cancelled => _danger,
  };

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;

    // ── null-safe conditions ───────────────────────────────────────────────
    final showContract = b.contractPath?.isNotEmpty == true;

    final showOwnerActions =
        !widget.isRenterView && b.status == BookingStatus.pending;

    final showRenterCancel =
        widget.isRenterView && b.status == BookingStatus.pending;

    final showRenterPay =
        widget.isRenterView &&
        b.status == BookingStatus.confirmed &&
        (b.paymentMethod == null ||
            b.paymentMethod!.isEmpty ||
            b.paymentMethod == 'pending') &&
        b.paymentMethod != 'cash' &&
        b.contractPath?.isNotEmpty != true;

    final personName = widget.isRenterView ? b.ownerName : b.renterName;
    final personSub = widget.isRenterView
        ? (b.ownerEmail ?? '')
        : b.renterPhone;

    return Container(
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _rim),
        boxShadow: _cardShadow(),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Status ribbon ─────────────────────────────────────────────
          _StatusRibbon(status: b.status, bookingId: b.id),

          // ── Hero image or thin accent line ───────────────────────────
          if (b.listingImage != null)
            _HeroImage(url: b.listingImage!, period: b.rentalPeriod)
          else
            _AccentLine(color: _statusAccent),

          // ── Card body ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title + expand toggle
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        b.listingTitle,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                          letterSpacing: -0.4,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ExpandToggle(expanded: _expanded, onTap: _toggle),
                  ],
                ),

                const SizedBox(height: 12),

                // Dates / duration / price grid
                _InfoGrid(booking: b),

                const SizedBox(height: 12),

                // Person row
                _PersonRow(
                  name: personName,
                  subtitle: personSub,
                  roleLabel: widget.isRenterView ? 'Owner' : 'Renter',
                ),

                // Expandable detail panel
                SizeTransition(
                  sizeFactor: _expAnim,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 14),
                      _SectionLabel(
                        label: widget.isRenterView
                            ? 'Owner details'
                            : 'Renter details',
                      ),
                      const SizedBox(height: 10),
                      _DetailPanel(
                        booking: b,
                        isRenterView: widget.isRenterView,
                      ),
                      if (!widget.isRenterView) ...[
                        const SizedBox(height: 12),
                        _SectionLabel(label: AppStrings.s("quick_contact")),
                        const SizedBox(height: 10),
                        _ContactRow(
                          onChat: () => _openChat(context),
                          onCall: () => _launchPhone(context, b.renterPhone),
                          onEmail: () => _launchEmail(context, b.renterEmail),
                        ),
                      ],
                    ],
                  ),
                ),

                // ── OWNER: Confirm / Decline ──────────────────────────────
                if (showOwnerActions) ...[
                  const SizedBox(height: 14),
                  _loading
                      ? const _Spinner()
                      : _OwnerActions(
                          onConfirm: () =>
                              _changeStatus(BookingStatus.confirmed),
                          onDecline: () =>
                              _changeStatus(BookingStatus.cancelled),
                        ),
                ],

                // ── RENTER: Cancel ────────────────────────────────────────
                if (showRenterCancel) ...[
                  const SizedBox(height: 14),
                  _loading
                      ? const _Spinner()
                      : _ActionBtn(
                          label: AppStrings.s("cancel_request"),
                          icon: Icons.cancel_outlined,
                          color: _danger,
                          fullWidth: true,
                          onTap: () => _changeStatus(BookingStatus.cancelled),
                        ),
                ],
                if (showRenterPay) ...[
                  const SizedBox(height: 14),
                  _loading
                      ? const _Spinner()
                      : _ActionBtn(
                          label: AppStrings.s("confirm_pay"),
                          icon: Icons.payment_rounded,
                          color: _success,
                          fullWidth: true,
                          onTap: () => _handleRenterPayment(context, b),
                        ),
                ],

                if (showContract) ...[
                  const SizedBox(height: 14),
                  _ActionBtn(
                    label: AppStrings.s("view_contract"),
                    icon: Icons.description_rounded,
                    color: _violet,
                    fullWidth: true,
                    onTap: () => _openContract(context, b.id),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Status ribbon ────────────────────────────────────────────────────────────

class _StatusRibbon extends StatelessWidget {
  final BookingStatus status;
  final String bookingId;
  const _StatusRibbon({required this.status, required this.bookingId});

  Color get _c => switch (status) {
    BookingStatus.pending => _gold,
    BookingStatus.confirmed => _success,
    BookingStatus.cancelled => _danger,
  };
  String get _label => switch (status) {
    BookingStatus.pending => 'PENDING',
    BookingStatus.confirmed => 'CONFIRMED',
    BookingStatus.cancelled => 'CANCELLED',
  };
  IconData get _icon => switch (status) {
    BookingStatus.pending => Icons.hourglass_top_rounded,
    BookingStatus.confirmed => Icons.verified_rounded,
    BookingStatus.cancelled => Icons.block_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final shortId = bookingId.isNotEmpty
        ? '#${bookingId.substring(0, bookingId.length.clamp(0, 8)).toUpperCase()}'
        : '#—';
    return Container(
      height: 34,
      color: _c.withOpacity(0.07),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Container(
            width: 2.5,
            height: 13,
            decoration: BoxDecoration(
              color: _c,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 7),
          Icon(_icon, size: 11, color: _c),
          const SizedBox(width: 5),
          Text(
            _label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: _c,
              letterSpacing: 1.8,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _c.withOpacity(0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              shortId,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: _c.withOpacity(0.85),
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Hero image ───────────────────────────────────────────────────────────────

class _HeroImage extends StatelessWidget {
  final String url;
  final RentalPeriod period;
  const _HeroImage({required this.url, required this.period});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 148,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: _fieldBg,
            child: const Center(
              child: Icon(Icons.home_work_rounded, color: _muted, size: 40),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kTransparent, kWhite.withOpacity(0.55)],
                stops: const [0.55, 1.0],
              ),
            ),
          ),
        ),
        Positioned(bottom: 10, left: 12, child: _PeriodTag(period: period)),
      ],
    ),
  );
}

class _AccentLine extends StatelessWidget {
  final Color color;
  const _AccentLine({required this.color});

  @override
  Widget build(BuildContext context) => Container(
    height: 3,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [color, color.withOpacity(0.0)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    ),
  );
}

class _PeriodTag extends StatelessWidget {
  final RentalPeriod period;
  const _PeriodTag({required this.period});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: kBlack.withOpacity(0.38),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: kWhite.withOpacity(0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              period == RentalPeriod.month
                  ? Icons.calendar_view_month_rounded
                  : Icons.today_rounded,
              size: 10,
              color: _teal,
            ),
            const SizedBox(width: 4),
            Text(
              AppStrings.s(
                period == RentalPeriod.month ? 'ui_monthly' : 'ui_daily',
              ),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: kWhite,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ExpandToggle extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;
  const _ExpandToggle({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: expanded ? _violet.withOpacity(0.09) : _fieldBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: expanded ? _violet.withOpacity(0.28) : _rim),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppStrings.s(expanded ? 'ui_less' : 'ui_details'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: expanded ? _violet : _muted,
            ),
          ),
          const SizedBox(width: 2),
          AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 240),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 14,
              color: expanded ? _violet : _muted,
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── Info grid ────────────────────────────────────────────────────────────────

class _InfoGrid extends StatelessWidget {
  final BookingModel booking;
  const _InfoGrid({required this.booking});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final price = b.totalPrice > 0
        ? '${b.totalPrice.toStringAsFixed(0)} ${b.currency}'
        : '—';
    return Container(
      decoration: BoxDecoration(
        color: _fieldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _rim),
      ),
      child: Column(
        children: [
          // Row 1 — full-width dates
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 9),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _rim)),
            ),
            child: Row(
              children: [
                _IconBox(icon: Icons.calendar_today_rounded, color: _violet),
                const SizedBox(width: 8),
                Flexible(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          b.formattedStartDate,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _violet,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 11,
                          color: _muted,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          b.formattedEndDate,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _violet,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Row 2 — duration | price
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        _IconBox(icon: Icons.schedule_rounded, color: _teal),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            b.durationLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _teal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(width: 1, color: _rim),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        _IconBox(icon: Icons.payments_rounded, color: _gold),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            price,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBox({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: color.withOpacity(0.11),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Icon(icon, size: 13, color: color),
  );
}

// ─── Person row ───────────────────────────────────────────────────────────────

class _PersonRow extends StatelessWidget {
  final String name, subtitle, roleLabel;
  const _PersonRow({
    required this.name,
    required this.subtitle,
    required this.roleLabel,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Avatar(name: name),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            if (subtitle.isNotEmpty)
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: (roleLabel == 'Owner' ? _gold : _violet).withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (roleLabel == 'Owner' ? _gold : _violet).withOpacity(0.25),
          ),
        ),
        child: Text(
          roleLabel,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: roleLabel == 'Owner' ? _gold : _violet,
          ),
        ),
      ),
    ],
  );
}

class _Avatar extends StatelessWidget {
  final String name;
  const _Avatar({required this.name});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: const BoxDecoration(
      gradient: _gradFull,
      shape: BoxShape.circle,
    ),
    child: Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: kWhite,
        ),
      ),
    ),
  );
}

// ─── Section label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 3,
        height: 12,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_violet, _teal],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: _muted,
          letterSpacing: 1.8,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(child: Container(height: 0.5, color: _rim)),
    ],
  );
}

// ─── Detail panel ─────────────────────────────────────────────────────────────

class _DetailPanel extends StatelessWidget {
  final BookingModel booking;
  final bool isRenterView;
  const _DetailPanel({required this.booking, required this.isRenterView});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final shortId =
        '#${b.id.substring(0, b.id.length.clamp(0, 8)).toUpperCase()}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _fieldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _rim),
      ),
      child: Column(
        children: [
          if (isRenterView) ...[
            // Renter sees OWNER details
            _DetailRow(
              icon: Icons.person_rounded,
              label: AppStrings.s("owner"),
              value: b.ownerName,
              color: _violet,
            ),
            const SizedBox(height: 8),
            if (b.ownerEmail != null && b.ownerEmail!.isNotEmpty)
              _DetailRow(
                icon: Icons.email_outlined,
                label: AppStrings.s("email"),
                value: b.ownerEmail!,
                color: _violet,
              ),
            if (b.ownerEmail != null && b.ownerEmail!.isNotEmpty)
              const SizedBox(height: 8),
            if (b.ownerPhone != null && b.ownerPhone!.isNotEmpty)
              _DetailRow(
                icon: Icons.phone_rounded,
                label: AppStrings.s("phone"),
                value: b.ownerPhone!,
                color: _teal,
              ),
            if (b.ownerPhone != null && b.ownerPhone!.isNotEmpty)
              const SizedBox(height: 8),
          ] else ...[
            // Owner sees RENTER details
            _DetailRow(
              icon: Icons.phone_rounded,
              label: AppStrings.s("phone"),
              value: b.renterPhone.isNotEmpty ? b.renterPhone : '—',
              color: _teal,
            ),
            const SizedBox(height: 8),
            _DetailRow(
              icon: Icons.email_outlined,
              label: AppStrings.s("email"),
              value: b.renterEmail.isNotEmpty ? b.renterEmail : '—',
              color: _violet,
            ),
            const SizedBox(height: 8),
            if (b.renterMessage != null && b.renterMessage!.isNotEmpty) ...[
              _DetailRow(
                icon: Icons.chat_bubble_outline_rounded,
                label: AppStrings.s("message"),
                value: b.renterMessage!,
                color: _gold,
              ),
              const SizedBox(height: 8),
            ],
            if (b.paymentMethod != null && b.paymentMethod!.isNotEmpty) ...[
              _DetailRow(
                icon: Icons.payment_rounded,
                label: AppStrings.s("payment"),
                value: _paymentLabel(b.paymentMethod),
                color: _success,
              ),
              const SizedBox(height: 8),
            ],
          ],
          _DetailRow(
            icon: Icons.tag_rounded,
            label: AppStrings.s("booking_id"),
            value: shortId,
            color: _gold,
          ),
          const SizedBox(height: 8),
          _DetailRow(
            icon: Icons.schedule_rounded,
            label: AppStrings.s("submitted"),
            value:
                '${b.createdAt.day.toString().padLeft(2, '0')}/'
                '${b.createdAt.month.toString().padLeft(2, '0')}/'
                '${b.createdAt.year}',
            color: _muted,
          ),
        ],
      ),
    );
  }

  String _paymentLabel(String? method) {
    switch (method) {
      case 'card':
        return 'Credit / Debit Card';
      case 'paypal':
        return 'PayPal';
      case 'apple_pay':
        return 'Apple Pay';
      case 'google_pay':
        return 'Google Pay';
      case 'cash':
        return 'Cash on Arrival';
      default:
        return 'Pending';
    }
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _IconBox(icon: icon, color: color),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.s("0_1aa6c6c").replaceAll("{0}", "$label"),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _muted,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

// ─── Contact row ──────────────────────────────────────────────────────────────

class _ContactRow extends StatelessWidget {
  final VoidCallback onChat, onCall, onEmail;
  const _ContactRow({
    required this.onChat,
    required this.onCall,
    required this.onEmail,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _ContactBtn(
          icon: Icons.chat_bubble_rounded,
          label: AppStrings.s("message"),
          color: _violet,
          onTap: onChat,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _ContactBtn(
          icon: Icons.phone_rounded,
          label: AppStrings.s("call"),
          color: _teal,
          onTap: onCall,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _ContactBtn(
          icon: Icons.email_rounded,
          label: AppStrings.s("email"),
          color: _gold,
          onTap: onEmail,
        ),
      ),
    ],
  );
}

class _ContactBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ContactBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── Owner confirm / decline ──────────────────────────────────────────────────

class _OwnerActions extends StatelessWidget {
  final VoidCallback onConfirm, onDecline;
  const _OwnerActions({required this.onConfirm, required this.onDecline});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _ActionBtn(
          label: AppStrings.s("confirm"),
          icon: Icons.check_circle_outline_rounded,
          color: _success,
          onTap: onConfirm,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _ActionBtn(
          label: AppStrings.s("decline"),
          icon: Icons.cancel_outlined,
          color: _danger,
          onTap: onDecline,
        ),
      ),
    ],
  );
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool fullWidth;
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 44,
      width: fullWidth ? double.infinity : null,
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withOpacity(0.28)),
        boxShadow: _btnGlow(color),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox(
      width: 22,
      height: 22,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        valueColor: AlwaysStoppedAnimation(_violet),
      ),
    ),
  );
}

// ─── State views ──────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView();
  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(
      strokeWidth: 2.5,
      valueColor: AlwaysStoppedAnimation(_violet),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  final Object? error;
  const _ErrorView({this.error});
  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppStrings.s("error_0").replaceAll("{0}", "$error"),
      style: const TextStyle(color: _danger, fontSize: 13),
    ),
  );
}

class _EmptyView extends StatelessWidget {
  final String tab;
  const _EmptyView({required this.tab});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PulsingRing(
            child: Icon(
              Icons.calendar_today_outlined,
              color: _violet,
              size: 28,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            tab == 'All'
                ? AppStrings.s('no_bookings_yet')
                : AppStrings.s('ui_no_tab_bookings').replaceAll('{0}', tab),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: _ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tab == 'All'
                ? AppStrings.s('ui_booking_requests_will_appear')
                : AppStrings.s(
                    'ui_no_tab_bookings_at_moment',
                  ).replaceAll('{0}', tab),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _muted, height: 1.6),
          ),
        ],
      ),
    ),
  );
}

class _PulsingRing extends StatefulWidget {
  final Widget child;
  const _PulsingRing({required this.child});
  @override
  State<_PulsingRing> createState() => _PulsingRingState();
}

class _PulsingRingState extends State<_PulsingRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) => Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: (1 - _c.value) * 0.45,
          child: Container(
            width: 80 + _c.value * 18,
            height: 80 + _c.value * 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _violet.withOpacity(0.25), width: 1),
            ),
          ),
        ),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: _violet.withOpacity(0.07),
            shape: BoxShape.circle,
            border: Border.all(color: _violet.withOpacity(0.25), width: 1.5),
          ),
          child: widget.child,
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  ListingBookingsSection — compact widget for detail pages
// ═══════════════════════════════════════════════════════════════════════════════

class ListingBookingsSection extends StatelessWidget {
  final String listingType, listingId;
  final VoidCallback onSeeAll;

  const ListingBookingsSection({
    Key? key,
    required this.listingType,
    required this.listingId,
    required this.onSeeAll,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    decoration: BoxDecoration(
      color: kWhite,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _rim),
      boxShadow: _cardShadow(),
    ),
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 18,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_violet, _teal],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              AppStrings.s("bookings"),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                onSeeAll();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_violet, _teal]),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: _btnGlow(_violet),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppStrings.s("see_all_2941c5c"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: kWhite,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, size: 11, color: kWhite),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<BookingModel>>(
          stream: BookingService.listingBookingsStream(listingType, listingId),
          builder: (ctx, snap) {
            if (snap.connectionState == ConnectionState.waiting)
              return const _SkeletonList();
            final items = (snap.data ?? []).take(3).toList();
            if (items.isEmpty) return const _EmptyPreview();
            return Column(
              children: items
                  .asMap()
                  .entries
                  .map(
                    (e) => _CompactTile(
                      booking: e.value,
                      isLast: e.key == items.length - 1,
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    ),
  );
}

// ─── Compact tile ─────────────────────────────────────────────────────────────

class _CompactTile extends StatefulWidget {
  final BookingModel booking;
  final bool isLast;
  const _CompactTile({required this.booking, required this.isLast});
  @override
  State<_CompactTile> createState() => _CompactTileState();
}

class _CompactTileState extends State<_CompactTile> {
  bool _loading = false;

  Future<void> _act(BookingStatus s) async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await BookingService.updateStatus(widget.booking, s);
    } catch (e) {
      if (mounted) _toast(context, 'Failed: $e', _danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    return Container(
      margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 12),
      decoration: BoxDecoration(
        color: _fieldBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _rim),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatusRibbon(status: b.status, bookingId: b.id),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Avatar(name: b.renterName),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.renterName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            b.renterPhone,
                            style: const TextStyle(fontSize: 11, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _InfoGrid(booking: b),
                // Owner actions in compact tile too
                if (b.status == BookingStatus.pending) ...[
                  const SizedBox(height: 10),
                  _loading
                      ? const _Spinner()
                      : Row(
                          children: [
                            Expanded(
                              child: _ActionBtn(
                                label: AppStrings.s("confirm"),
                                icon: Icons.check_rounded,
                                color: _success,
                                onTap: () => _act(BookingStatus.confirmed),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ActionBtn(
                                label: AppStrings.s("decline"),
                                icon: Icons.close_rounded,
                                color: _danger,
                                onTap: () => _act(BookingStatus.cancelled),
                              ),
                            ),
                          ],
                        ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Skeleton ─────────────────────────────────────────────────────────────────

class _SkeletonList extends StatefulWidget {
  const _SkeletonList();
  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, __) {
      final op = 0.35 + _c.value * 0.28;
      return Column(
        children: List.generate(
          2,
          (i) => Container(
            margin: EdgeInsets.only(bottom: i == 1 ? 0 : 12),
            height: 110,
            decoration: BoxDecoration(
              color: _rim.withOpacity(op),
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      );
    },
  );
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: _violet.withOpacity(0.08),
            shape: BoxShape.circle,
            border: Border.all(color: _violet.withOpacity(0.20)),
          ),
          child: const Icon(
            Icons.calendar_today_outlined,
            color: _violet,
            size: 22,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          AppStrings.s("no_bookings_yet"),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppStrings.s("booking_requests_will_appear_here"),
          style: TextStyle(fontSize: 12, color: _muted),
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  BookingsPendingBadge
// ═══════════════════════════════════════════════════════════════════════════════

class BookingsPendingBadge extends StatelessWidget {
  final Widget child;
  const BookingsPendingBadge({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return child;
    return StreamBuilder<List<BookingModel>>(
      stream: BookingService.ownerBookingsStream(uid),
      builder: (_, ownerSnap) => StreamBuilder<List<BookingModel>>(
        stream: BookingService.renterBookingsStream(uid),
        builder: (_, renterSnap) {
          final n = ((ownerSnap.data ?? []) + (renterSnap.data ?? []))
              .where((b) => b.status == BookingStatus.pending)
              .length;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              child,
              if (n > 0)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _danger,
                      shape: BoxShape.circle,
                      border: Border.all(color: kWhite, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: _danger.withOpacity(0.4),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        AppStrings.s("0").replaceAll("{0}", "$n"),
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                          color: kWhite,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
