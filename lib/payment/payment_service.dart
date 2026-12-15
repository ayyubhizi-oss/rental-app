// lib/features/payments/payment_service.dart
//
// ════════════════════════════════════════════════════════════════════════════
//  PaymentService — international payment support
//
//  Cash      → creates a payment doc with status=pending. Owner marks it
//              completed inside the app after receiving the cash.
//
//  Card      → calls your backend to create a Stripe PaymentIntent, opens
//              Stripe's hosted checkout page (or native SDK sheet), then
//              polls Firestore for the webhook callback.
//
//  PayPal    → calls your backend to create a PayPal order, opens the
//              PayPal approval URL, polls for webhook confirmation.
//
//  Apple Pay / Google Pay → handled via Stripe's native payment sheet
//              (flutter_stripe package) — no redirect needed.
//
//  ─────────────────────────────────────────────────────────────────────────
//  BACKEND SETUP  (Firebase Cloud Function or any server)
//  ─────────────────────────────────────────────────────────────────────────
//  You need a server to:
//    • Create payment sessions (keeps secret keys off the device)
//    • Receive gateway webhooks and update Firestore status
//    • Send push notifications on status changes
//
//  Stripe docs  : https://stripe.com/docs
//  PayPal docs  : https://developer.paypal.com/docs/checkout
//
//  Replace _kBackendBase with your deployed Cloud Function URL.
// ════════════════════════════════════════════════════════════════════════════

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../features/listings/booking/booking model.dart';
import '../features/listings/booking/booking_service.dart';
import 'payment_model.dart';

import '../translation/App Strings.dart';
class PaymentService {
  PaymentService._();

  static final _db = FirebaseFirestore.instance;

  // ══════════════════════════════════════════════════════════════════════════
  //  1.  Create a payment record and kick off the gateway flow
  //      Call this BEFORE creating the booking (payment-first flow) or after.
  // ══════════════════════════════════════════════════════════════════════════

  static Future<PaymentModel> createPayment({
    required BookingModel booking,
    required PaymentMethod method,
    /// ISO 4217 currency code resolved by your app (e.g. "USD", "EUR", "TND").
    required String currency,
  }) async {
    if (method.isOnline) {
      throw UnsupportedError(
        'Online payments are unavailable until a secure payment backend is configured.',
      );
    }

    final now = DateTime.now();

    // Build the initial model without an id
    final payment = PaymentModel(
      id:           '',
      bookingId:    booking.id,
      listingId:    booking.listingId,
      listingTitle: booking.listingTitle,
      payerId:      booking.renterId,
      payerName:    booking.renterName,
      payerEmail:   booking.renterEmail,
      receiverId:   booking.ownerId,
      receiverName: booking.ownerName,
      amount:       booking.totalPrice,
      currency:     currency,
      method:       method,
      status:       PaymentStatus.pending,
      createdAt:    now,
    );

    // Write to Firestore atomically
    final ref = _db.collection('payments').doc();
    final data = payment.toMap()..['bookingId'] = booking.id;

    final batch = _db.batch()
    // master record
      ..set(ref, data)
    // payment metadata on the booking doc
      ..update(
        _db.collection('bookings').doc(booking.id),
        {
          'paymentId':     ref.id,
          'paymentMethod': method.value,
          'paymentStatus': PaymentStatus.pending.value,
        },
      )
    // mirror under payer's profile for quick per-user queries
      ..set(
        _db.collection('users').doc(booking.renterId)
            .collection('payments').doc(ref.id),
        {'paymentId': ref.id, 'createdAt': FieldValue.serverTimestamp()},
      );

    await batch.commit();

    final savedPayment = payment.copyWith(id: ref.id);

    return savedPayment;
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  2.  Mark cash payment as completed  (owner action inside the app)
  // ══════════════════════════════════════════════════════════════════════════

  static Future<void> markCashReceived(PaymentModel payment) async {
    if (payment.method != PaymentMethod.cash) return;

    await _updateStatus(
      paymentId:   payment.id,
      bookingId:   payment.bookingId,
      status:      PaymentStatus.completed,
      completedAt: DateTime.now(),
    );

    _ff(BookingServiceNotify.notifyUser(
      toUserId: payment.payerId,
      title:    AppStrings.s("payment_confirmed"),
      body:     'Your cash payment for "${payment.listingTitle}" has been received.',
      data: {
        'type':      'payment_received',
        'paymentId': payment.id,
        'bookingId': payment.bookingId,
      },
    ));
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  3.  Webhook handler — called from your Cloud Function after the gateway
  //      confirms the payment. The CF writes to Firestore; the app listens
  //      via paymentStream() and reacts automatically.
  // ══════════════════════════════════════════════════════════════════════════

  static Future<void> handleWebhookConfirmation({
    required String paymentId,
    required String transactionRef,
  }) async {
    final doc = await _db.collection('payments').doc(paymentId).get();
    if (!doc.exists) return;
    final payment = PaymentModel.fromDoc(doc);

    await _updateStatus(
      paymentId:      paymentId,
      bookingId:      payment.bookingId,
      status:         PaymentStatus.completed,
      transactionRef: transactionRef,
      completedAt:    DateTime.now(),
    );

    _ff(BookingServiceNotify.notifyUser(
      toUserId: payment.payerId,
      title:    AppStrings.s("payment_successful"),
      body:     '"${payment.listingTitle}" — ${payment.formattedAmount} paid.',
      data: {'type': 'payment_completed', 'paymentId': paymentId},
    ));
    _ff(BookingServiceNotify.notifyUser(
      toUserId: payment.receiverId,
      title:    AppStrings.s("payment_received"),
      body:     '${payment.payerName} paid ${payment.formattedAmount} for "${payment.listingTitle}".',
      data: {'type': 'payment_received', 'paymentId': paymentId},
    ));
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  4.  Streams
  // ══════════════════════════════════════════════════════════════════════════

  static Stream<PaymentModel?> paymentStream(String paymentId) =>
      _db.collection('payments').doc(paymentId).snapshots().map(
            (s) => s.exists ? PaymentModel.fromDoc(s) : null,
      );

  static Stream<List<PaymentModel>> payerPaymentsStream(String payerId) =>
      _db
          .collection('payments')
          .where('payerId', isEqualTo: payerId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) => s.docs.map(PaymentModel.fromDoc).toList());

  static Stream<List<PaymentModel>> receiverPaymentsStream(String receiverId) =>
      _db
          .collection('payments')
          .where('receiverId', isEqualTo: receiverId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) => s.docs.map(PaymentModel.fromDoc).toList());

  static Stream<PaymentModel?> bookingPaymentStream(String bookingId) =>
      _db
          .collection('payments')
          .where('bookingId', isEqualTo: bookingId)
          .limit(1)
          .snapshots()
          .map((s) => s.docs.isEmpty ? null : PaymentModel.fromDoc(s.docs.first));

  // ══════════════════════════════════════════════════════════════════════════
  //  Private helpers
  // ══════════════════════════════════════════════════════════════════════════

  static Future<void> _updateStatus({
    required String        paymentId,
    required String        bookingId,
    required PaymentStatus status,
    String?                transactionRef,
    DateTime?              completedAt,
  }) async {
    final update = <String, dynamic>{
      'status':    status.value,
      'updatedAt': FieldValue.serverTimestamp(),
      if (transactionRef != null) 'transactionRef': transactionRef,
      if (completedAt    != null) 'completedAt': Timestamp.fromDate(completedAt),
    };

    await (_db.batch()
      ..update(_db.collection('payments').doc(paymentId), update)
      ..update(
        _db.collection('bookings').doc(bookingId),
        {'paymentStatus': status.value},
      ))
        .commit();
  }

  static void _ff(Future<void> f) =>
      f.catchError((e) => debugPrint('[Payment] fire-and-forget: $e'));
}

// ─── Notification helper (avoids touching booking_service.dart) ───────────────

class BookingServiceNotify {
  static Future<void> notifyUser({
    required String               toUserId,
    required String               title,
    required String               body,
    required Map<String, dynamic> data,
  }) =>
      PushNotificationService.push(
        toUserId: toUserId,
        title:    title,
        body:     body,
        data:     data,
      );
}
