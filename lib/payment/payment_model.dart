import 'package:final_rental_app2/app_Token.dart';
// lib/features/payments/payment_model.dart
//
// ════════════════════════════════════════════════════════════════════════════
//  PaymentModel — international payment support
//  Methods:  cash | card (Stripe) | paypal | apple_pay | google_pay
// ════════════════════════════════════════════════════════════════════════════

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../translation/App Strings.dart';

// ─── PaymentMethod ────────────────────────────────────────────────────────────

enum PaymentMethod { cash, card, paypal, applePay, googlePay }

extension PaymentMethodX on PaymentMethod {
  String get value {
    switch (this) {
      case PaymentMethod.cash:      return 'cash';
      case PaymentMethod.card:      return 'card';
      case PaymentMethod.paypal:    return 'paypal';
      case PaymentMethod.applePay:  return 'apple_pay';
      case PaymentMethod.googlePay: return 'google_pay';
    }
  }

  String get label {
    switch (this) {
      case PaymentMethod.cash:      return AppStrings.s('cash_on_arrival');
      case PaymentMethod.card:      return AppStrings.s('credit_debit_card');
      case PaymentMethod.paypal:    return AppStrings.s('paypal');
      case PaymentMethod.applePay:  return AppStrings.s('apple_pay');
      case PaymentMethod.googlePay: return AppStrings.s('google_pay');
    }
  }

  String get shortLabel {
    switch (this) {
      case PaymentMethod.cash:      return AppStrings.s('cash');
      case PaymentMethod.card:      return AppStrings.s('card');
      case PaymentMethod.paypal:    return AppStrings.s('paypal');
      case PaymentMethod.applePay:  return AppStrings.s('apple_pay');
      case PaymentMethod.googlePay: return AppStrings.s('google_pay');
    }
  }

  String get subtitle {
    switch (this) {
      case PaymentMethod.cash:
        return AppStrings.s('pay_directly_to_owner');
      case PaymentMethod.card:
        return AppStrings.s('cards_secured_by_stripe');
      case PaymentMethod.paypal:
        return AppStrings.s('fast_paypal_checkout');
      case PaymentMethod.applePay:
        return AppStrings.s('one_tap_apple_pay');
      case PaymentMethod.googlePay:
        return AppStrings.s('one_tap_google_pay');
    }
  }

  Color get color {
    switch (this) {
      case PaymentMethod.cash:      return kSuccess;
      case PaymentMethod.card:      return kPrimary;
      case PaymentMethod.paypal:    return kColorFF009CDE; // paypal blue
      case PaymentMethod.applePay:  return kBlack;
      case PaymentMethod.googlePay: return kInfo;
    }
  }

  Color get bgColor    => color.withOpacity(0.09);
  Color get borderColor => color.withOpacity(0.28);

  IconData get icon {
    switch (this) {
      case PaymentMethod.cash:      return Icons.payments_rounded;
      case PaymentMethod.card:      return Icons.credit_card_rounded;
      case PaymentMethod.paypal:    return Icons.account_balance_wallet_rounded;
      case PaymentMethod.applePay:  return Icons.phone_iphone_rounded;
      case PaymentMethod.googlePay: return Icons.g_mobiledata_rounded;
    }
  }

  /// Whether this method requires redirecting to an external payment page.
  bool get isOnline => this != PaymentMethod.cash;

  /// Whether this is a native wallet that uses the device payment sheet.
  bool get isNativeWallet =>
      this == PaymentMethod.applePay || this == PaymentMethod.googlePay;

  static PaymentMethod fromString(String? s) {
    switch (s) {
      case 'card':       return PaymentMethod.card;
      case 'paypal':     return PaymentMethod.paypal;
      case 'apple_pay':  return PaymentMethod.applePay;
      case 'google_pay': return PaymentMethod.googlePay;
      default:           return PaymentMethod.cash;
    }
  }
}

// ─── PaymentStatus ────────────────────────────────────────────────────────────

enum PaymentStatus { pending, completed, failed, refunded }

extension PaymentStatusX on PaymentStatus {
  String get value {
    switch (this) {
      case PaymentStatus.pending:   return 'pending';
      case PaymentStatus.completed: return 'completed';
      case PaymentStatus.failed:    return 'failed';
      case PaymentStatus.refunded:  return 'refunded';
    }
  }

  String get label {
    switch (this) {
      case PaymentStatus.pending:   return AppStrings.s('payment_pending');
      case PaymentStatus.completed: return AppStrings.s('payment_completed');
      case PaymentStatus.failed:    return AppStrings.s('payment_failed');
      case PaymentStatus.refunded:  return AppStrings.s('payment_refunded');
    }
  }

  Color get color {
    switch (this) {
      case PaymentStatus.pending:   return kGold;
      case PaymentStatus.completed: return kSuccess;
      case PaymentStatus.failed:    return kError;
      case PaymentStatus.refunded:  return kTeal;
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentStatus.pending:   return Icons.hourglass_top_rounded;
      case PaymentStatus.completed: return Icons.check_circle_rounded;
      case PaymentStatus.failed:    return Icons.cancel_rounded;
      case PaymentStatus.refunded:  return Icons.replay_rounded;
    }
  }

  static PaymentStatus fromString(String? s) {
    switch (s) {
      case 'completed': return PaymentStatus.completed;
      case 'failed':    return PaymentStatus.failed;
      case 'refunded':  return PaymentStatus.refunded;
      default:          return PaymentStatus.pending;
    }
  }
}

// ─── PaymentModel ─────────────────────────────────────────────────────────────

class PaymentModel {
  final String        id;
  final String        bookingId;
  final String        listingId;
  final String        listingTitle;

  final String        payerId;
  final String        payerName;
  final String        payerEmail;

  final String        receiverId;
  final String        receiverName;

  final double        amount;

  /// ISO 4217 currency code, e.g. "USD", "EUR", "TND", "GBP"
  final String        currency;

  final PaymentMethod method;
  final PaymentStatus status;

  /// External transaction reference returned by the payment gateway.
  final String?       transactionRef;

  final DateTime      createdAt;
  final DateTime?     completedAt;
  final String?       note;

  const PaymentModel({
    required this.id,
    required this.bookingId,
    required this.listingId,
    required this.listingTitle,
    required this.payerId,
    required this.payerName,
    required this.payerEmail,
    required this.receiverId,
    required this.receiverName,
    required this.amount,
    required this.currency,
    required this.method,
    required this.status,
    this.transactionRef,
    required this.createdAt,
    this.completedAt,
    this.note,
  });

  // ── Computed ──────────────────────────────────────────────────────────────

  bool get isOnline    => method.isOnline;
  bool get isPending   => status == PaymentStatus.pending;
  bool get isCompleted => status == PaymentStatus.completed;

  String get formattedAmount => '${amount.toStringAsFixed(2)} $currency';
  String get methodAndStatus => '${method.shortLabel} · ${status.label}';

  // ── Firestore ─────────────────────────────────────────────────────────────

  factory PaymentModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;

    DateTime safeDate(String key) {
      final v = d[key];
      return v is Timestamp ? v.toDate() : DateTime.now();
    }

    return PaymentModel(
      id:             doc.id,
      bookingId:      d['bookingId']      as String? ?? '',
      listingId:      d['listingId']      as String? ?? '',
      listingTitle:   d['listingTitle']   as String? ?? '',
      payerId:        d['payerId']        as String? ?? '',
      payerName:      d['payerName']      as String? ?? '',
      payerEmail:     d['payerEmail']     as String? ?? '',
      receiverId:     d['receiverId']     as String? ?? '',
      receiverName:   d['receiverName']   as String? ?? '',
      amount:         (d['amount']        as num?)?.toDouble() ?? 0,
      currency:       d['currency']       as String? ?? 'USD',
      method:         PaymentMethodX.fromString(d['method']  as String?),
      status:         PaymentStatusX.fromString(d['status']  as String?),
      transactionRef: d['transactionRef'] as String?,
      createdAt:      safeDate('createdAt'),
      completedAt:    d['completedAt'] is Timestamp
          ? (d['completedAt'] as Timestamp).toDate()
          : null,
      note:           d['note'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'bookingId':    bookingId,
    'listingId':    listingId,
    'listingTitle': listingTitle,
    'payerId':      payerId,
    'payerName':    payerName,
    'payerEmail':   payerEmail,
    'receiverId':   receiverId,
    'receiverName': receiverName,
    'amount':       amount,
    'currency':     currency,
    'method':       method.value,
    'status':       status.value,
    if (transactionRef != null) 'transactionRef': transactionRef,
    'createdAt':    FieldValue.serverTimestamp(),
    if (completedAt != null)
      'completedAt': Timestamp.fromDate(completedAt!),
    if (note != null) 'note': note,
  };

  // FIX: original copyWith() ignored the passed `status` argument
  PaymentModel copyWith({
    String?        id,
    PaymentStatus? status,
    String?        transactionRef,
    DateTime?      completedAt,
    String?        note,
  }) =>
      PaymentModel(
        id:             id             ?? this.id,
        bookingId:      bookingId,
        listingId:      listingId,
        listingTitle:   listingTitle,
        payerId:        payerId,
        payerName:      payerName,
        payerEmail:     payerEmail,
        receiverId:     receiverId,
        receiverName:   receiverName,
        amount:         amount,
        currency:       currency,
        method:         method,
        status:         status         ?? this.status,       // ← BUG FIXED
        transactionRef: transactionRef ?? this.transactionRef,
        createdAt:      createdAt,
        completedAt:    completedAt    ?? this.completedAt,
        note:           note           ?? this.note,
      );
}
