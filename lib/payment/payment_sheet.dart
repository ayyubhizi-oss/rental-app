// lib/features/payments/payment_sheet.dart
//
// ════════════════════════════════════════════════════════════════════════════
//  showPaymentSheet()
//
//  Drop-in bottom sheet shown DURING the booking flow so the user chooses
//  a payment method before confirming.
//
//  Usage (inside booking_sheet.dart, BEFORE calling createBooking):
//  ──────────────────────────────────────────────────────────────────
//    final result = await showPaymentSheet(
//      context,
//      amount:      calculatedTotal,
//      currency:    'USD',          // pass your app's resolved currency
//      listingTitle: listing.title,
//    );
//    if (result == null) return;   // user dismissed
//
//    // result.method and result.currency are now available to attach
//    // to the booking before calling createBooking().
//
//  After createBooking() succeeds, call PaymentService.createPayment()
//  with the same method and currency.
// ════════════════════════════════════════════════════════════════════════════
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/listings/booking/booking model.dart';
import 'payment_model.dart';
import 'payment_service.dart';

import '../translation/App Strings.dart';
// ─── Result returned to the caller ───────────────────────────────────────────

class PaymentSelection {
  final PaymentMethod method;
  final String        currency;
  const PaymentSelection({required this.method, required this.currency});
}

// ─── Public entry point ───────────────────────────────────────────────────────

/// Shows the payment method picker.  Returns a [PaymentSelection] when the
/// user confirms, or `null` if they dismiss without choosing.
Future<PaymentSelection?> showPaymentSheet(
    BuildContext context, {
      required double amount,
      required String currency,
      required String listingTitle,
    }) {
  return showModalBottomSheet<PaymentSelection>(
    context:            context,
    isScrollControlled: true,
    backgroundColor:    kTransparent,
    useSafeArea:        true,
    builder: (_) => _PaymentSheet(
      amount:       amount,
      currency:     currency,
      listingTitle: listingTitle,
    ),
  );
}

// ─── Post-booking payment execution ──────────────────────────────────────────

/// Called AFTER createBooking() succeeds.
/// Creates the Firestore payment record and polls for online confirmation.
///
/// Returns the completed [PaymentModel] or null if the user cancels polling.
Future<PaymentModel?> executePayment(
    BuildContext context, {
      required BookingModel     booking,
      required PaymentSelection selection,
    }) {
  return showModalBottomSheet<PaymentModel>(
    context:            context,
    isScrollControlled: true,
    backgroundColor:    kTransparent,
    useSafeArea:        true,
    builder: (_) => _PaymentExecutor(
      booking:   booking,
      selection: selection,
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  _PaymentSheet — Step 1: method selection
// ═════════════════════════════════════════════════════════════════════════════

class _PaymentSheet extends StatefulWidget {
  final double amount;
  final String currency;
  final String listingTitle;

  const _PaymentSheet({
    required this.amount,
    required this.currency,
    required this.listingTitle,
  });

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  PaymentMethod _selected = PaymentMethod.cash;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: const BoxDecoration(
        color:        AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHandle(),
          _buildHeader(),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AmountBanner(
                    amount:   widget.amount,
                    currency: widget.currency,
                  ),
                  const SizedBox(height: 20),
                  _sectionLabel(AppStrings.s('how_would_you_like_to_pay')),
                  const SizedBox(height: 12),
                  ..._buildMethodCards(),
                  const SizedBox(height: 16),
                  _PaymentInfoNote(method: _selected),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.s('online_payments_not_available'),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  List<Widget> _buildMethodCards() {
    // Hide methods until their server-side checkout flows are configured.
    return PaymentMethod.values.where((m) => m == PaymentMethod.cash).map((m) {
      final isSelected = m == _selected;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _MethodCard(
          method:     m,
          isSelected: isSelected,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selected = m);
          },
        ),
      );
    }).toList();
  }

  Widget _buildHandle() => Column(children: [
    const SizedBox(height: 14),
    Center(
      child: Container(
        width:  36,
        height: 4,
        decoration: BoxDecoration(
          color:        AppColors.div,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ),
  ]);

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    child: Column(children: [
      Row(children: [
        Container(
          width:  42,
          height: 42,
          decoration: BoxDecoration(
            gradient:     AppColors.gradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.payment_rounded,
              color: AppColors.white, size: 21),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.s("payment_method"),
                  style: TextStyle(
                    fontSize:     17,
                    fontWeight:   FontWeight.w800,
                    color:        AppColors.ink,
                    letterSpacing: -0.3,
                  )),
              Text(
                widget.listingTitle,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.muted),
                maxLines:  1,
                overflow:  TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ]),
      const SizedBox(height: 14),
      const Divider(color: AppColors.div, height: 1),
    ]),
  );

  Widget _sectionLabel(String text) => Row(children: [
    Container(
      width:  3,
      height: 14,
      decoration: BoxDecoration(
        color:        AppColors.gold,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
    const SizedBox(width: 8),
    Text(text,
        style: const TextStyle(
            fontSize:   13,
            fontWeight: FontWeight.w700,
            color:      AppColors.ink)),
  ]);

  Widget _buildFooter() {
    final isCash = _selected == PaymentMethod.cash;
    final label  = isCash
        ? 'Confirm — Pay on arrival'
        : 'Continue with ${_selected.shortLabel}';

    return Container(
      color: AppColors.white,
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, MediaQuery.of(context).padding.bottom + 16),
      child: SizedBox(
        width:  double.infinity,
        height: 54,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient:     AppColors.gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color:      AppColors.primary.withOpacity(0.30),
                blurRadius: 14,
                offset:     const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(context).pop(
                PaymentSelection(
                  method:   _selected,
                  currency: widget.currency,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor:        kTransparent,
              shadowColor:            kTransparent,
              foregroundColor:        AppColors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(label,
                style: const TextStyle(
                    fontSize:   15,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  _PaymentExecutor — Step 2: process payment after booking is created
// ═════════════════════════════════════════════════════════════════════════════

class _PaymentExecutor extends StatefulWidget {
  final BookingModel     booking;
  final PaymentSelection selection;

  const _PaymentExecutor({
    required this.booking,
    required this.selection,
  });

  @override
  State<_PaymentExecutor> createState() => _PaymentExecutorState();
}

class _PaymentExecutorState extends State<_PaymentExecutor>
    with SingleTickerProviderStateMixin {
  bool          _loading  = false;
  bool          _success  = false;
  bool          _polling  = false;
  PaymentModel? _payment;

  late final AnimationController _checkCtrl;
  late final Animation<double>   _checkAnim;
  StreamSubscription<PaymentModel?>? _pollSub;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 700),
    );
    _checkAnim =
        CurvedAnimation(parent: _checkCtrl, curve: Curves.elasticOut);

    // Auto-start on open
    WidgetsBinding.instance.addPostFrameCallback((_) => _submit());
  }

  @override
  void dispose() {
    _checkCtrl.dispose();
    _pollSub?.cancel();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!mounted) return;
    setState(() => _loading = true);

    try {
      final payment = await PaymentService.createPayment(
        booking:  widget.booking,
        method:   widget.selection.method,
        currency: widget.selection.currency,
      );

      if (!mounted) return;
      setState(() {
        _payment = payment;
        _loading = false;
      });

      if (widget.selection.method == PaymentMethod.cash) {
        _showSuccess(payment);
      } else {
        _startPolling(payment.id);
        setState(() => _polling = true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError(e.toString());
    }
  }

  void _startPolling(String paymentId) {
    _pollSub = PaymentService.paymentStream(paymentId).listen((p) {
      if (p == null || !mounted) return;
      if (p.status == PaymentStatus.completed) {
        _pollSub?.cancel();
        setState(() => _polling = false);
        _showSuccess(p);
      } else if (p.status == PaymentStatus.failed) {
        _pollSub?.cancel();
        setState(() => _polling = false);
        _showError('Payment failed. Please try again.');
      }
    });
  }

  void _showSuccess(PaymentModel p) {
    if (!mounted) return;
    setState(() {
      _success = true;
      _payment = p;
    });
    _checkCtrl.forward();
    Future.delayed(const Duration(milliseconds: 3000), () {
      if (mounted) Navigator.of(context).pop(p);
    });
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:         Text(msg.replaceAll('Exception: ', '')),
      backgroundColor: AppColors.danger,
      behavior:        SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.55,
      ),
      decoration: const BoxDecoration(
        color:        AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: _success
          ? _buildSuccess()
          : _polling
          ? _buildPolling()
          : _buildLoading(),
    );
  }

  Widget _buildLoading() => const Padding(
    padding: EdgeInsets.all(48),
    child: Center(
      child: CircularProgressIndicator(
        strokeWidth: 3,
        valueColor:  AlwaysStoppedAnimation(AppColors.primary),
      ),
    ),
  );

  Widget _buildPolling() {
    final method = widget.selection.method;
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width:  56,
            height: 56,
            child:  CircularProgressIndicator(
              strokeWidth:  3,
              valueColor: AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Waiting for ${method.label}…',
            style: const TextStyle(
              fontSize:   18,
              fontWeight: FontWeight.w700,
              color:      AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(AppStrings.s("complete_the_payment_in_the_browser_or_app_36f90d8"),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 24),
          TextButton(
            onPressed: () {
              _pollSub?.cancel();
              setState(() {
                _polling = false;
                _payment = null;
              });
              Navigator.of(context).pop(null);
            },
            child: Text(AppStrings.s("cancel_payment"),
              style: TextStyle(
                  color:      AppColors.danger,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    final p = _payment!;
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: _checkAnim,
            child: Container(
              width:  82,
              height: 82,
              decoration: BoxDecoration(
                color:  AppColors.success.withOpacity(0.10),
                shape:  BoxShape.circle,
                border: Border.all(
                    color: AppColors.success.withOpacity(0.30), width: 2),
              ),
              child: const Icon(Icons.check_rounded,
                  color: AppColors.success, size: 42),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            p.method == PaymentMethod.cash
                ? 'Booking confirmed!'
                : 'Payment confirmed!',
            style: const TextStyle(
              fontSize:     22,
              fontWeight:   FontWeight.w800,
              color:        AppColors.ink,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            p.method == PaymentMethod.cash
                ? 'Pay the owner on arrival.\nYour booking is confirmed.'
                : 'Your payment of ${p.formattedAmount} was received.',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 14, color: AppColors.muted, height: 1.6),
          ),
          const SizedBox(height: 24),
          _ReceiptCard(payment: p),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Reusable sub-widgets
// ═════════════════════════════════════════════════════════════════════════════

class _AmountBanner extends StatelessWidget {
  final double amount;
  final String currency;
  const _AmountBanner({required this.amount, required this.currency});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
    decoration: BoxDecoration(
      gradient:     AppColors.gradient,
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color:      AppColors.primary.withOpacity(0.22),
          blurRadius: 18,
          offset:     const Offset(0, 5),
        ),
      ],
    ),
    child: Column(children: [
      Text(AppStrings.s("total_to_pay"),
          style: TextStyle(
              fontSize:   12,
              fontWeight: FontWeight.w600,
              color:      kWhite70)),
      const SizedBox(height: 4),
      Text(
        '${amount.toStringAsFixed(2)} $currency',
        style: const TextStyle(
          fontSize:     32,
          fontWeight:   FontWeight.w900,
          color:        kWhite,
          letterSpacing: -1,
        ),
      ),
    ]),
  );
}

class _MethodCard extends StatelessWidget {
  final PaymentMethod method;
  final bool          isSelected;
  final VoidCallback  onTap;

  const _MethodCard({
    required this.method,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = method.color;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding:  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color:        isSelected ? c.withOpacity(0.08) : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? c : AppColors.div,
            width: isSelected ? 2  : 1.5,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: c.withOpacity(0.18), blurRadius: 12)]
              : [],
        ),
        child: Row(children: [
          Container(
            width:  44,
            height: 44,
            decoration: BoxDecoration(
              color:        c.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(method.icon, color: c, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(method.label,
                    style: TextStyle(
                      fontSize:   14,
                      fontWeight: FontWeight.w700,
                      color:      isSelected ? c : AppColors.ink,
                    )),
                const SizedBox(height: 2),
                Text(method.subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color:    isSelected
                          ? c.withOpacity(0.75)
                          : AppColors.muted,
                    )),
              ],
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width:  20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? c : kTransparent,
              border: Border.all(
                color: isSelected ? c : AppColors.div,
                width: 2,
              ),
            ),
            child: isSelected
                ? const Icon(Icons.check, color: kWhite, size: 12)
                : null,
          ),
        ]),
      ),
    );
  }
}

class _PaymentInfoNote extends StatelessWidget {
  final PaymentMethod method;
  const _PaymentInfoNote({required this.method});

  String get _note {
    switch (method) {
      case PaymentMethod.cash:
        return AppStrings.s('cash_payment_note');
      case PaymentMethod.card:
        return AppStrings.s('card_payment_note');
      case PaymentMethod.paypal:
        return AppStrings.s('paypal_payment_note');
      case PaymentMethod.applePay:
        return AppStrings.s('apple_pay_note');
      case PaymentMethod.googlePay:
        return AppStrings.s('google_pay_note');
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color:        AppColors.gold.withOpacity(0.07),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.gold.withOpacity(0.22)),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded,
          size: 16, color: AppColors.gold),
      const SizedBox(width: 10),
      Expanded(
        child: Text(_note,
            style: const TextStyle(
                fontSize: 12,
                color:    AppColors.muted,
                height:   1.55)),
      ),
    ]),
  );
}

class _ReceiptCard extends StatelessWidget {
  final PaymentModel payment;
  const _ReceiptCard({required this.payment});

  @override
  Widget build(BuildContext context) {
    final m = payment.method;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color:        AppColors.bg,
        borderRadius: BorderRadius.circular(18),
        border:       Border.all(color: AppColors.div),
      ),
      child: Column(children: [
        _row(Icons.payments_rounded,     'Method', m.label,              m.color),
        const SizedBox(height: 10),
        _row(Icons.receipt_long_rounded, 'Amount', payment.formattedAmount, AppColors.primary),
        if (payment.transactionRef != null) ...[
          const SizedBox(height: 10),
          _row(Icons.tag_rounded, 'Ref', payment.transactionRef!, AppColors.muted),
        ],
        const SizedBox(height: 10),
        _row(Icons.home_work_rounded, 'Listing', payment.listingTitle, AppColors.ink),
      ]),
    );
  }

  Widget _row(IconData icon, String label, String value, Color color) =>
      Row(children: [
        Container(
          width:  28,
          height: 28,
          decoration: BoxDecoration(
              color:        color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 10),
        Text(AppStrings.s("0_0731765").replaceAll("{0}", "$label"),
            style: const TextStyle(
                fontSize:   12,
                fontWeight: FontWeight.w600,
                color:      AppColors.muted)),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize:   12,
                  fontWeight: FontWeight.w700,
                  color:      AppColors.ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ]);
}
