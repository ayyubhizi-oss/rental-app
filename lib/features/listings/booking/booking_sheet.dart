// lib/features/bookings/booking_sheet.dart
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:final_rental_app2/payment/payment_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../payment/payment_sheet.dart';
import '../add-listning/widgets/listing_form_fields.dart';
import 'booking model.dart';
import 'booking_service.dart';

import '../../../translation/App Strings.dart';
// ─── Public entry point ───────────────────────────────────────────────────────

Future<BookingModel?> showBookingSheet(
  BuildContext context, {
  required Map<String, dynamic> listingData,
  required String listingType,
  required String listingId,
  String currency = 'USD', // ← pass your app's resolved currency here
}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    if (context.mounted) {
      Navigator.pushNamed(
        context,
        '/login',
        arguments: {'redirectRoute': '/home'},
      );
    }
    return null;
  }
  if (!context.mounted) return null;

  return showModalBottomSheet<BookingModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kTransparent,
    useSafeArea: true,
    builder: (_) => _BookingSheet(
      listingData: listingData,
      listingType: listingType,
      listingId: listingId,
      user: user,
      currency: currency,
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════

class _BookingSheet extends StatefulWidget {
  final Map<String, dynamic> listingData;
  final String listingType;
  final String listingId;
  final User user;
  final String currency;

  const _BookingSheet({
    required this.listingData,
    required this.listingType,
    required this.listingId,
    required this.user,
    required this.currency,
  });

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet>
    with SingleTickerProviderStateMixin {
  // ── Day-mode
  DateTime? _start;
  DateTime? _end;
  bool _pickingEnd = false;
  String _renterCountryCode = 'USA';
  // ── Month-mode
  int? _selectedMonthIdx;
  int _selYear = DateTime.now().year;
  final _msgCtrl = TextEditingController();
  // ── Day calendar view
  int _viewYear = DateTime.now().year;
  int _viewMonth = DateTime.now().month - 1;

  final _phoneCtrl = TextEditingController();

  bool _loading = false;
  bool _loadingUnavail = false;
  bool _hasConflict = false;
  bool _success = false;

  List<DateRange> _unavailable = [];

  // ── Payment selection (chosen in Step 1 before booking is created)
  PaymentSelection? _paymentSelection;

  late final AnimationController _checkCtrl;
  late final Animation<double> _checkAnim;

  // ── Listing props
  RentalPeriod get _period =>
      RentalPeriodX.fromString(widget.listingData['rentalPeriod'] as String?);
  bool get _isMonthly => _period == RentalPeriod.month;
  double get _unitPrice =>
      (widget.listingData['price'] as num?)?.toDouble() ?? 0;

  int get _units {
    if (_isMonthly) return _selectedMonthIdx != null ? 1 : 0;
    if (_start == null || _end == null) return 0;
    return _end!.difference(_start!).inDays.clamp(1, 9999);
  }

  double get _total => _unitPrice * _units;

  bool get _hasSelection =>
      _isMonthly ? _selectedMonthIdx != null : (_start != null && _end != null);

  bool get _canBook =>
      _hasSelection &&
      _phoneCtrl.text.trim().length >= 6 &&
      !_hasConflict &&
      !_loading &&
      !_loadingUnavail;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _checkAnim = CurvedAnimation(parent: _checkCtrl, curve: Curves.elasticOut);
    _phoneCtrl.addListener(() => setState(() {}));
    _loadUnavailable();
    _loadCountryCode();
  }

  @override
  void dispose() {
    _checkCtrl.dispose();
    _phoneCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCountryCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cc = (prefs.getString('countryCode') ?? 'USA').toUpperCase();
      if (mounted) setState(() => _renterCountryCode = cc);
    } catch (_) {}
  }

  Future<void> _loadUnavailable() async {
    setState(() => _loadingUnavail = true);
    try {
      _unavailable = await BookingService.fetchUnavailableDates(
        widget.listingType,
        widget.listingId,
      );
    } catch (_) {}
    if (mounted) setState(() => _loadingUnavail = false);
  }

  bool _dayIsUnavailable(DateTime d) =>
      _unavailable.any((r) => r.containsDay(d));

  bool _monthIsUnavailable(int y, int m) {
    final first = DateTime(y, m, 1);
    // Date ranges use an exclusive end, so include the whole final day by
    // comparing against midnight on the first day of the following month.
    final last = DateTime(y, m + 1, 1);
    return _unavailable.any((r) => r.overlaps(first, last));
  }

  bool _rangeHasUnavailable(DateTime s, DateTime e) =>
      _unavailable.any((r) => r.overlaps(s, e));

  void _prevMonth() => setState(() {
    _viewMonth--;
    if (_viewMonth < 0) {
      _viewMonth = 11;
      _viewYear--;
    }
  });

  void _nextMonth() => setState(() {
    _viewMonth++;
    if (_viewMonth > 11) {
      _viewMonth = 0;
      _viewYear++;
    }
  });

  void _prevYear() => setState(() => _selYear--);
  void _nextYear() => setState(() => _selYear++);

  void _onDayTap(DateTime tapped) {
    final today = _today();
    if (tapped.isBefore(today) || _dayIsUnavailable(tapped)) return;
    setState(() {
      if (!_pickingEnd || _start == null) {
        _start = tapped;
        _end = null;
        _pickingEnd = true;
        _hasConflict = false;
      } else {
        if (!tapped.isAfter(_start!)) {
          _start = tapped;
          _end = null;
          _hasConflict = false;
        } else if (_rangeHasUnavailable(_start!, tapped)) {
          _hasConflict = true;
          _end = null;
          _pickingEnd = false;
        } else {
          _end = tapped;
          _pickingEnd = false;
          _hasConflict = false;
        }
      }
    });
  }

  void _onMonthTap(int y, int m) {
    if (_monthIsUnavailable(y, m)) return;
    final now = DateTime.now();
    if (y < now.year || (y == now.year && m < now.month)) return;
    setState(() {
      final idx = m - 1;
      if (_selectedMonthIdx == idx && _selYear == y) {
        _selectedMonthIdx = null;
      } else {
        _selectedMonthIdx = idx;
        _selYear = y;
        _hasConflict = false;
      }
    });
  }

  // ── Submit: Step 1 → payment picker, Step 2 → create booking + pay ────────

  Future<void> _submit() async {
    if (!_canBook) return;
    HapticFeedback.mediumImpact();

    // ── Step 1: pick payment method BEFORE creating the booking ──
    final selection = await showPaymentSheet(
      context,
      amount: _total,
      currency: widget.currency,
      listingTitle: widget.listingData['title'] as String? ?? '',
    );
    if (selection == null || !mounted) return; // user dismissed

    setState(() => _loading = true);

    try {
      String renterName =
          widget.user.displayName ??
          widget.user.email?.split('@').first ??
          'Guest';
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.user.uid)
            .get();
        final n = doc.data()?['name'] as String?;
        if (n != null && n.trim().isNotEmpty) renterName = n.trim();
      } catch (_) {}

      final ownerId = widget.listingData['userId'] as String? ?? '';
      if (ownerId.isEmpty) throw Exception('Owner information is missing.');

      final images = widget.listingData['images'] as List?;

      DateTime bookStart, bookEnd;
      if (_isMonthly) {
        final m = _selectedMonthIdx! + 1;
        bookStart = DateTime(_selYear, m, 1);
        // Booking ranges use an exclusive end date. Using midnight on the
        // month's final day accidentally excluded that whole day.
        bookEnd = DateTime(_selYear, m + 1, 1);
      } else {
        bookStart = _start!;
        bookEnd = _end!;
      }

      final booking = BookingModel(
        id: '',
        listingId: widget.listingId,
        listingType: widget.listingType,
        listingTitle: widget.listingData['title'] as String? ?? '',
        listingImage: images?.isNotEmpty == true ? images![0] as String : null,
        pricePerUnit: _unitPrice,
        currency: widget.currency,
        rentalPeriod: _period,
        ownerId: ownerId,
        ownerEmail: widget.listingData['userEmail'] as String?,
        ownerName: widget.listingData['userName'] as String? ?? 'Owner',
        ownerPhone: widget.listingData['phone'] as String?, // ← new field
        renterId: widget.user.uid,
        renterName: renterName,
        renterEmail: widget.user.email ?? '',
        renterPhone:
            _phoneFieldKey.currentState?.fullNumber ?? _phoneCtrl.text.trim(),
        startDate: bookStart,
        endDate: bookEnd,
        units: _units,
        totalPrice: _total,
        status: BookingStatus.pending,
        createdAt: DateTime.now(),
        paymentMethod: selection.method.value, // ← attach chosen method
        renterMessage: _msgCtrl.text.trim().isEmpty
            ? null
            : _msgCtrl.text.trim(),
      );

      setState(() => _paymentSelection = selection);
      final savedBooking = await BookingService.createBooking(booking);
      if (!mounted) return;

      setState(() {
        _loading = false;
        _success = true;
      });
      _checkCtrl.forward();
      await Future.delayed(const Duration(milliseconds: 2800));
      if (mounted) Navigator.pop(context, savedBooking);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.93,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: _success ? _buildSuccess() : _buildForm(),
    );
  }

  // ── Success ───────────────────────────────────────────────────────────────

  Widget _buildSuccess() => Padding(
    padding: const EdgeInsets.all(36),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ScaleTransition(
          scale: _checkAnim,
          child: Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.10),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.success.withOpacity(0.30),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.success,
              size: 42,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          AppStrings.s('booking_request_sent'),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          AppStrings.s("your_request_was_sent_nthe_owner_will_revi_6e38415"),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.muted,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 24),
        _successSummary(),
      ],
    ),
  );

  Widget _successSummary() {
    final rangeText = _isMonthly
        ? '${_monthName(_selectedMonthIdx! + 1)} $_selYear (1 month)'
        : '${_fmtDate(_start!)} → ${_fmtDate(_end!)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.div),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_month_rounded,
                size: 17,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  rangeText,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_total.toStringAsFixed(0)} ${widget.currency}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ),
          if (_paymentSelection != null) ...[
            const SizedBox(height: 10),
            const Divider(color: AppColors.div, height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  _paymentSelection!.method.icon,
                  size: 15,
                  color: _paymentSelection!.method.color,
                ),
                const SizedBox(width: 8),
                Text(
                  _paymentSelection!.method.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _paymentSelection!.method.color,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Form ──────────────────────────────────────────────────────────────────

  Widget _buildForm() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _buildHandle(),
      _buildHeader(),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _priceChip(),
              const SizedBox(height: 20),
              _sectionLabel(_isMonthly ? 'Select a month' : 'Select dates'),
              const SizedBox(height: 12),
              if (_loadingUnavail) _calendarSkeleton(),
              if (!_loadingUnavail && _isMonthly) _monthGrid(),
              if (!_loadingUnavail && !_isMonthly) _dayCalendar(),
              const SizedBox(height: 12),
              if (!_isMonthly) _selectionChips(),
              if (_hasConflict) ...[
                const SizedBox(height: 8),
                _banner(
                  icon: Icons.block_rounded,
                  message:
                      'That date overlaps unavailable dates. Please choose another.',
                  color: AppColors.danger,
                ),
              ] else if (_hasSelection) ...[
                const SizedBox(height: 8),
                _banner(
                  icon: Icons.check_circle_rounded,
                  message: _isMonthly
                      ? '${_monthName(_selectedMonthIdx! + 1)} $_selYear selected'
                      : 'Dates available!',
                  color: AppColors.success,
                ),
              ],
              if (_hasSelection && !_hasConflict) ...[
                const SizedBox(height: 14),
                _priceBreakdown(),
              ],
              const SizedBox(height: 20),
              _sectionLabel('Your phone number'),
              const SizedBox(height: 10),
              _phoneField(),
              const SizedBox(height: 14),
              _messageField(),
              const SizedBox(height: 6),
              _infoNote(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      _footer(),
    ],
  );

  // ── Day calendar ──────────────────────────────────────────────────────────

  Widget _dayCalendar() {
    final today = _today();
    final firstWeekday = DateTime(_viewYear, _viewMonth + 1, 1).weekday % 7;
    final daysInMonth = DateTime(_viewYear, _viewMonth + 2, 0).day;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.div),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          _calNav(
            label: '${_monthName(_viewMonth + 1)} $_viewYear',
            onPrev: _prevMonth,
            onNext: _nextMonth,
          ),
          const SizedBox(height: 10),
          Row(
            children: ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']
                .map(
                  (d) => Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
            ),
            itemCount: firstWeekday + daysInMonth,
            itemBuilder: (_, i) {
              if (i < firstWeekday) return const SizedBox.shrink();
              final day = i - firstWeekday + 1;
              final date = DateTime(_viewYear, _viewMonth + 1, day);
              return _DayCell(
                day: day,
                date: date,
                today: today,
                start: _start,
                end: _end,
                unavailable: _dayIsUnavailable(date),
                onTap: () => _onDayTap(date),
              );
            },
          ),
          const SizedBox(height: 10),
          _calLegend(monthly: false),
        ],
      ),
    );
  }

  // ── Month grid ────────────────────────────────────────────────────────────

  Widget _monthGrid() {
    final now = DateTime.now();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.div),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          _calNav(
            label: AppStrings.s("0").replaceAll("{0}", "$_selYear"),
            onPrev: _prevYear,
            onNext: _nextYear,
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.touch_app_rounded,
                  size: 13,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  AppStrings.s("tap_a_month_to_select_it"),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 2.0,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: 12,
            itemBuilder: (_, m) {
              final taken = _monthIsUnavailable(_selYear, m + 1);
              final isPast =
                  _selYear < now.year ||
                  (_selYear == now.year && m + 1 < now.month);
              final isSelected = _selectedMonthIdx == m && !isPast && !taken;

              Color? bg;
              Color fg = AppColors.muted;
              Border? border;

              if (isPast) {
                fg = AppColors.div;
              } else if (taken) {
                bg = AppColors.danger.withOpacity(0.08);
                fg = AppColors.danger;
                border = Border.all(color: AppColors.danger.withOpacity(0.25));
              } else if (isSelected) {
                bg = AppColors.primary;
                fg = AppColors.white;
              } else {
                bg = AppColors.white;
                border = Border.all(color: AppColors.div);
              }

              return GestureDetector(
                onTap: (taken || isPast)
                    ? null
                    : () => _onMonthTap(_selYear, m + 1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                    border: border,
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.30),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _monthName(m + 1, short: true),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: fg,
                          decoration: taken ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (isSelected)
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: kWhite,
                            shape: BoxShape.circle,
                          ),
                        ),
                      if (taken)
                        Text(
                          AppStrings.s("taken"),
                          style: TextStyle(
                            fontSize: 9,
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _calLegend(monthly: true),
        ],
      ),
    );
  }

  // ── Sub-widgets ───────────────────────────────────────────────────────────

  Widget _buildHandle() => Column(
    children: [
      const SizedBox(height: 14),
      Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.div,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    ],
  );

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    child: Column(
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: AppColors.white,
                size: 21,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.s("book_this_listing"),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    widget.listingData['title'] as String? ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _isMonthly
                    ? AppColors.teal.withOpacity(0.10)
                    : AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _isMonthly ? 'Monthly' : 'Daily',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _isMonthly ? AppColors.teal : AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Divider(color: AppColors.div, height: 1),
      ],
    ),
  );

  Widget _priceChip() => Wrap(
    spacing: 8,
    children: [
      _chip(
        icon: Icons.payments_rounded,
        label:
            '${_unitPrice.toStringAsFixed(0)} ${widget.currency} / ${_period.label}',
        color: AppColors.primary,
      ),
      if (widget.listingData['city'] != null)
        _chip(
          icon: Icons.location_on_rounded,
          label: widget.listingData['city'] as String,
          color: AppColors.muted,
        ),
    ],
  );

  Widget _chip({
    required IconData icon,
    required String label,
    required Color color,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: color.withOpacity(0.20)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _sectionLabel(String text) => Row(
    children: [
      Container(
        width: 3,
        height: 14,
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
    ],
  );

  Widget _calNav({
    required String label,
    required VoidCallback onPrev,
    required VoidCallback onNext,
  }) => Row(
    children: [
      _navBtn(Icons.chevron_left_rounded, onPrev),
      Expanded(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      _navBtn(Icons.chevron_right_rounded, onNext),
    ],
  );

  Widget _navBtn(IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.div),
      ),
      child: Icon(icon, size: 18, color: AppColors.muted),
    ),
  );

  Widget _calLegend({required bool monthly}) {
    final items = monthly
        ? [
            _LegendItem(
              color: AppColors.primary,
              label: AppStrings.s("selected"),
            ),
            _LegendItem(color: AppColors.danger, label: AppStrings.s("taken")),
          ]
        : [
            _LegendItem(
              color: AppColors.primary,
              label: AppStrings.s("selected"),
            ),
            _LegendItem(
              color: AppColors.primary.withOpacity(0.15),
              label: AppStrings.s("in_range"),
            ),
            _LegendItem(
              color: AppColors.danger,
              label: AppStrings.s("unavailable"),
            ),
          ];
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: items
          .map(
            (l) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: l.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  l.label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  Widget _selectionChips() {
    final startText = _start != null ? _fmtDate(_start!) : 'Check-in';
    final endText = _end != null
        ? _fmtDate(_end!)
        : _start != null
        ? 'Check-out'
        : '—';
    return Row(
      children: [
        Expanded(
          child: _rangeChip(label: startText, selected: _start != null),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: AppColors.muted,
          ),
        ),
        Expanded(
          child: _rangeChip(label: endText, selected: _end != null),
        ),
      ],
    );
  }

  Widget _rangeChip({required String label, required bool selected}) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.div,
            width: selected ? 0 : 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.white : AppColors.muted,
          ),
        ),
      );

  Widget _banner({
    required IconData icon,
    required String message,
    required Color color,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      color: color.withOpacity(0.07),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withOpacity(0.20)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _priceBreakdown() {
    final unit = _isMonthly
        ? _period.label
        : (_units == 1 ? _period.label : _period.labelPlural);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.div),
      ),
      child: Column(
        children: [
          _priceRow(
            '${_unitPrice.toStringAsFixed(0)} ${widget.currency} × $_units $unit',
            '${_total.toStringAsFixed(0)} ${widget.currency}',
            bold: false,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: AppColors.div, height: 1),
          ),
          _priceRow(
            'Total',
            '${_total.toStringAsFixed(0)} ${widget.currency}',
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _priceRow(String label, String value, {required bool bold}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 6,
        child: Text(
          label,
          softWrap: true,
          style: TextStyle(
            fontSize: bold ? 14 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: bold ? AppColors.ink : AppColors.muted,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 4,
        child: Text(
          value,
          softWrap: true,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: bold ? 17 : 13,
            fontWeight: FontWeight.w800,
            color: bold ? AppColors.primary : AppColors.ink,
          ),
        ),
      ),
    ],
  );

  final _phoneFieldKey = GlobalKey<PhoneFieldState>();
  Widget _phoneField() => PhoneField(
    key: _phoneFieldKey,
    controller: _phoneCtrl,
    defaultCountryCode: _renterCountryCode,
  );
  // ← replaces the old static "cash-only" payment note
  Widget _paymentMethodHint() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.primary.withOpacity(0.06),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.primary.withOpacity(0.18)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.payment_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            AppStrings.s("you_ll_choose_your_payment_method_card_pay_4af18a2"),
            style: TextStyle(
              fontSize: 12,
              color: AppColors.muted,
              height: 1.55,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _infoNote() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(
        Icons.info_outline_rounded,
        size: 14,
        color: AppColors.primary,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          AppStrings.s("your_request_is_pending_until_the_owner_ap_cb7bab8"),
          style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.5),
        ),
      ),
    ],
  );

  Widget _calendarSkeleton() => Container(
    height: 260,
    decoration: BoxDecoration(
      color: AppColors.bg,
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Center(
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation(AppColors.primary),
      ),
    ),
  );

  Widget _footer() {
    final String label;
    if (!_hasSelection) {
      label = _isMonthly
          ? 'Select a month to continue'
          : 'Select dates to continue';
    } else if (_phoneCtrl.text.trim().length < 6) {
      label = 'Enter your phone number';
    } else {
      label = 'Send Request · ${_total.toStringAsFixed(0)} ${widget.currency}';
    }

    return Container(
      color: AppColors.white,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: AnimatedOpacity(
          opacity: _canBook ? 1.0 : 0.45,
          duration: const Duration(milliseconds: 200),
          child: ElevatedButton(
            onPressed: _canBook ? _submit : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              disabledBackgroundColor: AppColors.primary,
            ),
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation(AppColors.white),
                    ),
                  )
                : Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _messageField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionLabel('Message to owner (optional)'),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.div),
        ),
        child: TextField(
          controller: _msgCtrl,
          maxLines: 3,
          maxLength: 300,
          style: const TextStyle(fontSize: 14, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: AppStrings.s(
              "e_g_i_ll_arrive_around_3_pm_any_parking_ne",
            ),
            hintStyle: TextStyle(color: AppColors.muted, fontSize: 13),
            border: InputBorder.none,
            contentPadding: EdgeInsets.all(14),
            counterStyle: TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ),
      ),
    ],
  );
  // ── Utilities ─────────────────────────────────────────────────────────────

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/'
      '${d.year}';

  static String _monthName(int m, {bool short = false}) {
    const full = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const brief = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return short ? brief[m] : full[m];
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

class _LegendItem {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});
}

// ─── DayCell ──────────────────────────────────────────────────────────────────

class _DayCell extends StatelessWidget {
  final int day;
  final DateTime date;
  final DateTime today;
  final DateTime? start;
  final DateTime? end;
  final bool unavailable;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.date,
    required this.today,
    required this.start,
    required this.end,
    required this.unavailable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPast = date.isBefore(today);
    final isToday = date == today;
    final isStart = start != null && date == start;
    final isEnd = end != null && date == end;
    final inRange =
        start != null &&
        end != null &&
        date.isAfter(start!) &&
        date.isBefore(end!);

    Color? bg;
    Color fg = AppColors.ink;
    BorderRadius radius = BorderRadius.circular(8);

    if (isPast) {
      fg = AppColors.div;
    } else if (unavailable) {
      bg = AppColors.danger.withOpacity(0.08);
      fg = AppColors.danger;
    } else if (isStart && isEnd) {
      bg = AppColors.primary;
      fg = AppColors.white;
    } else if (isStart) {
      bg = AppColors.primary;
      fg = AppColors.white;
      radius = const BorderRadius.only(
        topLeft: Radius.circular(8),
        bottomLeft: Radius.circular(8),
      );
    } else if (isEnd) {
      bg = AppColors.primary;
      fg = AppColors.white;
      radius = const BorderRadius.only(
        topRight: Radius.circular(8),
        bottomRight: Radius.circular(8),
      );
    } else if (inRange) {
      bg = AppColors.primary.withOpacity(0.12);
      fg = AppColors.primary;
      radius = BorderRadius.zero;
    } else if (isToday) {
      fg = AppColors.primary;
    }

    return GestureDetector(
      onTap: (isPast || unavailable) ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        decoration: BoxDecoration(color: bg, borderRadius: radius),
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              AppStrings.s("0").replaceAll("{0}", "$day"),
              style: TextStyle(
                fontSize: 12,
                fontWeight: (isStart || isEnd || isToday)
                    ? FontWeight.w800
                    : FontWeight.w500,
                color: fg,
                decoration: unavailable ? TextDecoration.lineThrough : null,
              ),
            ),
            if (unavailable)
              Positioned(
                bottom: 2,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.danger,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
