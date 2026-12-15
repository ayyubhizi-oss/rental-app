// lib/features/bookings/booking_service.dart
//
// ═══════════════════════════════════════════════════════
//  NOTIFICATIONS — OneSignal device subscriptions + Firestore inbox
// ═══════════════════════════════════════════════════════
//  Setup:
//  1. Create account at onesignal.com (free, no card needed)
//  2. New App → Android + iOS → Flutter SDK
//  3. Put the public App ID in _kAppId; keep any REST key on a trusted backend
//  4. pubspec.yaml:  onesignal_flutter: ^5.1.2
//  5. main():        await PushNotificationService.init();
//  6. After login:   await PushNotificationService.setUser(uid);
//  7. After logout:  await PushNotificationService.clearUser();
//
//  IMPORTANT — call setUser for already-logged-in users in main.dart:
//    final user = FirebaseAuth.instance.currentUser;
//    if (user != null) await PushNotificationService.setUser(user.uid);

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../payment/ContratService.dart' show ContractService;
import 'booking model.dart';

import '../../../translation/App Strings.dart';

// The OneSignal App ID is public. The REST API key must live in a trusted
// backend secret; it must never be bundled into this client app.
const _kAppId = 'YOUR_ONESIGNAL_APP_ID';

// ═════════════════════════════════════════════════════════════════════════════
//  PushNotificationService
// ═════════════════════════════════════════════════════════════════════════════

class PushNotificationService {
  PushNotificationService._();

  static Future<void> init() async {
    try {
      // Catch credential problems at startup in debug mode
      assert(
        _kAppId.length == 36 && _kAppId.split('-').length == 5,
        '[Push] App ID looks wrong!\n'
        '  Expected: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx (36 chars, 4 dashes)\n'
        '  Got:      "$_kAppId" (length ${_kAppId.length})\n'
        '  Fix: retype the value — do NOT paste from a browser.',
      );

      OneSignal.initialize(_kAppId);
      OneSignal.Notifications.addForegroundWillDisplayListener(
        (event) => event.notification.display(),
      );
      debugPrint(
        '[Push] initialized — App ID: $_kAppId (${_kAppId.length} chars)',
      );
    } catch (e) {
      debugPrint('[Push] init error: $e');
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await OneSignal.Notifications.requestPermission(true);
    } catch (e) {
      debugPrint('[Push] permission request error: $e');
      return false;
    }
  }

  /// Applies the notification switch for this device. Enabling asks for the
  /// OS permission; disabling opts this subscription out of OneSignal.
  static Future<bool> setEnabled(bool enabled) async {
    try {
      if (!enabled) {
        OneSignal.User.pushSubscription.optOut();
        return true;
      }

      if (!await requestPermission()) return false;
      OneSignal.User.pushSubscription.optIn();
      return true;
    } catch (e) {
      debugPrint('[Push] Could not update subscription: $e');
      return false;
    }
  }

  // Player ID is not available immediately after OneSignal.login().
  // Strategy:
  //  1. Observer fires when the ID arrives asynchronously
  //  2. Immediate attempt works if ID is cached from a previous session
  //  3. 800 ms retry covers the typical registration window
  static Future<void> setUser(String uid) async {
    try {
      OneSignal.login(uid);
    } catch (e) {
      debugPrint('[Push] setUser error: $e');
    }
  }

  static Future<void> clearUser() async {
    try {
      OneSignal.logout();
    } catch (e) {
      debugPrint('[Push] clearUser error: $e');
    }
  }

  /// Sends a real device push + writes an in-app notification doc.
  static Future<void> push({
    required String toUserId,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('sendNotification').call({
        'toUserId': toUserId,
        'title': title,
        'body': body,
        'data': data,
      });
    } catch (e) {
      debugPrint('[Push] server notification failed: $e');
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  BookingService
// ═════════════════════════════════════════════════════════════════════════════

class BookingService {
  BookingService._();

  static final _db = FirebaseFirestore.instance;

  // ── Create ────────────────────────────────────────────────────────────────

  static Future<BookingModel> createBooking(BookingModel booking) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null || currentUserId != booking.renterId) {
      throw StateError('Sign in as the renter before creating a booking.');
    }
    if (booking.ownerId == booking.renterId ||
        !booking.startDate.isBefore(booking.endDate)) {
      throw StateError('The booking dates or participants are invalid.');
    }

    final ref = _db.collection('bookings').doc();
    final mirrorRef = _db
        .collection(booking.listingType)
        .doc(booking.listingId)
        .collection('bookings')
        .doc(ref.id);

    final batch = _db.batch()
      ..set(ref, booking.toMap())
      ..set(mirrorRef, _mirrorData(booking, ref.id));
    await batch.commit();

    final saved = booking.copyWith(id: ref.id);

    _ff(
      PushNotificationService.push(
        toUserId: booking.ownerId,
        title: AppStrings.s("new_booking_request"),
        body:
            (booking.renterMessage != null && booking.renterMessage!.isNotEmpty)
            ? '${booking.renterName} wants to rent "${booking.listingTitle}" — "${booking.renterMessage}"'
            : '${booking.renterName} wants to rent "${booking.listingTitle}"',
        data: {
          'type': 'new_booking',
          'bookingId': ref.id,
          'listingId': booking.listingId,
        },
      ),
    );

    _ff(
      PushNotificationService.push(
        toUserId: booking.renterId,
        title: AppStrings.s("request_sent"),
        body: '"${booking.listingTitle}" — waiting for owner approval.',
        data: {'type': 'booking_sent', 'bookingId': ref.id},
      ),
    );

    if (booking.ownerEmail?.isNotEmpty == true) {
      _ff(_mailtoOwner(saved));
    }

    return saved;
  }

  // ── Update status ─────────────────────────────────────────────────────────

  static Future<void> updateStatus(
    BookingModel booking,
    BookingStatus newStatus,
  ) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null ||
        (currentUserId != booking.ownerId &&
            currentUserId != booking.renterId) ||
        (newStatus == BookingStatus.confirmed &&
            currentUserId != booking.ownerId)) {
      throw StateError('You are not allowed to update this booking.');
    }

    final update = {
      'status': newStatus.value,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final bookingRef = _db.collection('bookings').doc(booking.id);
    final mirrorRef = _db
        .collection(booking.listingType)
        .doc(booking.listingId)
        .collection('bookings')
        .doc(booking.id);

    if (newStatus == BookingStatus.confirmed) {
      await FirebaseFunctions.instance.httpsCallable('confirmBooking').call({
        'bookingId': booking.id,
      });
    } else {
      await _db.runTransaction((transaction) async {
        final current = await transaction.get(bookingRef);
        final mirror = await transaction.get(mirrorRef);
        final data = current.data();
        if (data == null ||
            !mirror.exists ||
            (data['ownerId'] != currentUserId &&
                data['renterId'] != currentUserId) ||
            BookingStatusX.fromString(data['status'] as String?) !=
                BookingStatus.pending) {
          throw StateError(
            'Only a booking participant can cancel a pending request.',
          );
        }
        transaction.update(bookingRef, update);
        transaction.update(mirrorRef, update);
      });
    }

    // ── If confirmed AND renter already chose cash → generate contract now
    // ── If confirmed AND renter chose online method → wait for markPaid()
    if (newStatus == BookingStatus.confirmed) {
      final isCash = booking.paymentMethod == 'cash';
      if (isCash) {
        _ff(
          _generateContract(booking.copyWith(status: BookingStatus.confirmed)),
        );
      }
    }

    final confirmed = newStatus == BookingStatus.confirmed;

    _ff(
      PushNotificationService.push(
        toUserId: !confirmed && currentUserId == booking.renterId
            ? booking.ownerId
            : booking.renterId,
        title: confirmed ? '🎉 Booking Accepted!' : '❌ Booking Cancelled',
        body: confirmed
            ? booking.paymentMethod == 'cash'
                  ? 'Your booking for "${booking.listingTitle}" was accepted. Your contract is being prepared.'
                  : 'Your booking for "${booking.listingTitle}" was accepted. Open the app to pay and get your contract.'
            : currentUserId == booking.renterId
            ? 'The renter cancelled the booking request for "${booking.listingTitle}".'
            : 'Your booking request for "${booking.listingTitle}" was declined.',
        data: {
          'type': 'booking_status',
          'bookingId': booking.id,
          'status': newStatus.value,
        },
      ),
    );

    if (booking.renterEmail.isNotEmpty && currentUserId != booking.renterId) {
      _ff(_mailtoRenter(booking.copyWith(status: newStatus)));
    }
  }

  static Future<void> markPaid(
    BookingModel booking,
    String paymentMethod,
  ) async {
    await _db.collection('bookings').doc(booking.id).update({
      'paymentMethod': paymentMethod,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Online payment confirmed → NOW generate contract
    _ff(_generateContract(booking.copyWith(paymentMethod: paymentMethod)));
  }

  static Future<void> _generateContract(BookingModel booking) async {
    try {
      // Fetch listing data to include in the contract
      final listingDoc = await _db
          .collection(booking.listingType)
          .doc(booking.listingId)
          .get();
      final listingData = listingDoc.data() ?? {};

      await ContractService.generateAndUpload(
        booking: booking,
        listingData: listingData,
      );

      // Notify both parties the contract is ready
      _ff(
        PushNotificationService.push(
          toUserId: booking.renterId,
          title: AppStrings.s("your_contract_is_ready"),
          body:
              'Your rental contract for "${booking.listingTitle}" '
              'is available. Open the app to view it.',
          data: {'type': 'contract_ready', 'bookingId': booking.id},
        ),
      );
      _ff(
        PushNotificationService.push(
          toUserId: booking.ownerId,
          title: AppStrings.s("contract_generated"),
          body:
              'The rental contract for "${booking.listingTitle}" '
              'is available to download.',
          data: {'type': 'contract_ready', 'bookingId': booking.id},
        ),
      );
    } catch (e) {
      debugPrint('[Contract] generation failed: $e');
    }
  }
  // ── Streams ───────────────────────────────────────────────────────────────

  static Stream<List<BookingModel>> listingBookingsStream(
    String listingType,
    String listingId,
  ) => _db
      .collection('bookings')
      .where('listingId', isEqualTo: listingId)
      .where('ownerId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(BookingModel.fromDoc).toList());

  static Stream<List<BookingModel>> ownerBookingsStream(String ownerId) => _db
      .collection('bookings')
      .where('ownerId', isEqualTo: ownerId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(BookingModel.fromDoc).toList());

  static Stream<List<BookingModel>> renterBookingsStream(String renterId) => _db
      .collection('bookings')
      .where('renterId', isEqualTo: renterId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(BookingModel.fromDoc).toList());

  // ── Notification streams ──────────────────────────────────────────────────

  static Stream<List<Map<String, dynamic>>> notificationsStream(
    String userId,
  ) => _db
      .collection('users')
      .doc(userId)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .limit(30)
      .snapshots()
      .map(
        (s) => s.docs
            .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
            .toList(),
      );

  static Stream<int> unreadCountStream(String userId) => _db
      .collection('users')
      .doc(userId)
      .collection('notifications')
      .where('read', isEqualTo: false)
      .snapshots()
      .map((s) => s.docs.length);

  static Future<void> markAllRead(String userId) async {
    final snap = await _db
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .get();
    if (snap.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  // ── Blocked dates (owner-defined unavailability) ──────────────────────────

  static Stream<List<DateRange>> blockedDatesStream(
    String listingType,
    String listingId,
  ) => _db
      .collection('listings_blocked')
      .where('listingId', isEqualTo: listingId)
      .where('listingType', isEqualTo: listingType)
      .snapshots()
      .map(
        (s) => s.docs.map((d) {
          final data = d.data();
          return DateRange(
            id: d.id,
            start: (data['start'] as Timestamp).toDate(),
            end: (data['end'] as Timestamp).toDate(),
          );
        }).toList(),
      );

  static Future<void> addBlockedDates({
    required String listingId,
    required String listingType,
    required DateTime start,
    required DateTime end,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || !start.isBefore(end)) {
      throw StateError('Sign in and choose a valid date range.');
    }
    final listingRef = _db.collection(listingType).doc(listingId);
    final lockRef = _reservationRef(listingType, listingId);
    final blockedRef = _db.collection('listings_blocked').doc();
    await _db.runTransaction((transaction) async {
      final listing = await transaction.get(listingRef);
      final lock = await transaction.get(lockRef);
      if (listing.data()?['userId'] != uid) {
        throw StateError('Only the listing owner can block dates.');
      }
      bool overlaps(DateTime otherStart, DateTime otherEnd) =>
          start.isBefore(otherEnd) && end.isAfter(otherStart);
      final rawReservations = lock.data()?['reservations'];
      if (rawReservations is List) {
        for (final item in rawReservations) {
          if (item is Map &&
              overlaps(
                (item['start'] as Timestamp).toDate(),
                (item['end'] as Timestamp).toDate(),
              ))
            throw StateError('These dates overlap a confirmed booking.');
        }
      }
      final blockedRanges = <Map<String, dynamic>>[];
      final rawBlocked = lock.data()?['blockedRanges'];
      if (rawBlocked is List) {
        for (final item in rawBlocked) {
          if (item is Map) blockedRanges.add(Map<String, dynamic>.from(item));
        }
      }
      if (blockedRanges.any(
        (range) => overlaps(
          (range['start'] as Timestamp).toDate(),
          (range['end'] as Timestamp).toDate(),
        ),
      )) {
        throw StateError('These dates are already blocked.');
      }
      blockedRanges.add({
        'id': blockedRef.id,
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
      });
      transaction.set(lockRef, {
        'listingId': listingId,
        'listingType': listingType,
        'blockedRanges': blockedRanges,
      }, SetOptions(merge: true));
      transaction.set(blockedRef, {
        'listingId': listingId,
        'listingType': listingType,
        'ownerId': uid,
        'kind': 'owner_block',
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
      });
    });
  }

  static Future<void> removeBlockedDates(String blockedId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in to remove blocked dates.');
    final blockedRef = _db.collection('listings_blocked').doc(blockedId);
    await _db.runTransaction((transaction) async {
      final blocked = await transaction.get(blockedRef);
      final data = blocked.data();
      if (data == null ||
          data['ownerId'] != uid ||
          data['kind'] != 'owner_block') {
        throw StateError('Only the listing owner can remove these dates.');
      }
      final lockRef = _reservationRef(
        data['listingType'] as String,
        data['listingId'] as String,
      );
      final lock = await transaction.get(lockRef);
      final ranges = <Map<String, dynamic>>[];
      final raw = lock.data()?['blockedRanges'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map && item['id'] != blockedId) {
            ranges.add(Map<String, dynamic>.from(item));
          }
        }
      }
      transaction.set(lockRef, {
        'listingId': data['listingId'],
        'listingType': data['listingType'],
        'blockedRanges': ranges,
      }, SetOptions(merge: true));
      transaction.delete(blockedRef);
    });
  }

  // ── Conflict check ────────────────────────────────────────────────────────

  static Future<bool> hasConflict({
    required String listingType,
    required String listingId,
    required DateTime start,
    required DateTime end,
  }) async {
    final ranges = await fetchUnavailableDates(listingType, listingId);
    return ranges.any((range) => range.overlaps(start, end));
  }

  static DocumentReference<Map<String, dynamic>> _reservationRef(
    String listingType,
    String listingId,
  ) => _db.collection('listing_reservations').doc('${listingType}_$listingId');

  static Future<List<DateRange>> fetchUnavailableDates(
    String listingType,
    String listingId,
  ) async {
    try {
      final availability = await FirebaseFunctions.instance
          .httpsCallable('getUnavailableDates')
          .call({'listingType': listingType, 'listingId': listingId});
      final ranges = (availability.data as Map)['ranges'] as List? ?? const [];
      return [
        for (final value in ranges)
          if (value is Map)
            DateRange(
              id: value['id'] as String?,
              start: DateTime.fromMillisecondsSinceEpoch(
                (value['start'] as num).toInt(),
              ),
              end: DateTime.fromMillisecondsSinceEpoch(
                (value['end'] as num).toInt(),
              ),
            ),
      ];
    } on FirebaseFunctionsException catch (error) {
      // Keep date displays useful on local builds before callable functions
      // have been deployed. This read-only fallback never reads booking PII.
      if (error.code != 'not-found' && error.code != 'unavailable') rethrow;
      return _fetchUnavailableDatesFromFirestore(listingType, listingId);
    }
  }

  static Future<List<DateRange>> _fetchUnavailableDatesFromFirestore(
    String listingType,
    String listingId,
  ) async {
    final legacyLockRef = _db.collection('listing_reservations').doc(listingId);
    final reads = await Future.wait([
      _reservationRef(listingType, listingId).get(),
      if (legacyLockRef.path != _reservationRef(listingType, listingId).path)
        legacyLockRef.get(),
      _db
          .collection('listings_blocked')
          .where('listingId', isEqualTo: listingId)
          .where('listingType', isEqualTo: listingType)
          .get(),
    ]);

    final ranges = <DateRange>[];
    for (final result in reads) {
      if (result is DocumentSnapshot<Map<String, dynamic>>) {
        final data = result.data();
        final reservations = data?['reservations'];
        final blocks = data?['blockedRanges'];
        final reservationRanges = reservations is List
            ? reservations
            : const [];
        final blockedRanges = blocks is List ? blocks : const [];
        for (final range in [...reservationRanges, ...blockedRanges]) {
          if (range is! Map ||
              range['start'] is! Timestamp ||
              range['end'] is! Timestamp)
            continue;
          ranges.add(
            DateRange(
              id: range['id'] as String?,
              start: (range['start'] as Timestamp).toDate(),
              end: (range['end'] as Timestamp).toDate(),
            ),
          );
        }
      } else if (result is QuerySnapshot<Map<String, dynamic>>) {
        ranges.addAll(
          result.docs.map(
            (doc) => DateRange(
              id: doc.id,
              start: (doc['start'] as Timestamp).toDate(),
              end: (doc['end'] as Timestamp).toDate(),
            ),
          ),
        );
      }
    }
    return ranges;
  }

  // ── mailto helpers ────────────────────────────────────────────────────────
  //
  //  Using Uri() constructor instead of Uri.parse() + manual encoding.
  //  Flutter's Uri() handles encoding automatically and avoids the
  //  "component name is null" warning caused by double-encoding.
  //
  //  The "component name is null" log line is NOT an error — it just means
  //  Android found no app registered as the default mail handler.
  //  Push notifications and in-app notifications are unaffected.

  static Future<void> _mailtoOwner(BookingModel b) async {
    if (b.ownerEmail == null || b.ownerEmail!.isEmpty) return;
    try {
      final uri = Uri(
        scheme: 'mailto',
        path: b.ownerEmail,
        queryParameters: {
          'subject': 'New Booking — ${b.listingTitle}',
          'body':
              'Hi ${b.ownerName},\n\n'
              'New booking request for "${b.listingTitle}".\n\n'
              'Renter : ${b.renterName}\n'
              'Phone  : ${b.renterPhone}\n'
              'Email  : ${b.renterEmail}\n\n'
              'Dates  : ${b.formattedStartDate} → ${b.formattedEndDate}\n'
              'Period : ${b.durationLabel}\n'
              'Total  : ${b.totalPrice.toStringAsFixed(2)} ${b.currency}\n\n'
              'Open the app to confirm or decline.',
        },
      );
      final ok = await canLaunchUrl(uri);
      debugPrint('[Mail] canLaunch mailto (owner): $ok');
      if (ok) await launchUrl(uri);
    } catch (e) {
      debugPrint('[Booking] _mailtoOwner: $e');
    }
  }

  static Future<void> _mailtoRenter(BookingModel b) async {
    if (b.renterEmail.isEmpty) return;
    try {
      final statusStr = b.status == BookingStatus.confirmed
          ? 'CONFIRMED ✓'
          : 'DECLINED ✗';
      final uri = Uri(
        scheme: 'mailto',
        path: b.renterEmail,
        queryParameters: {
          'subject': 'Booking $statusStr — ${b.listingTitle}',
          'body':
              'Hi ${b.renterName},\n\n'
              'Status  : $statusStr\n\n'
              '"${b.listingTitle}"\n'
              '${b.formattedStartDate} → ${b.formattedEndDate}\n'
              '${b.durationLabel} · ${b.totalPrice.toStringAsFixed(2)} ${b.currency}\n\n'
              'Owner      : ${b.ownerName}\n'
              'Booking ID : ${b.id}',
        },
      );
      final ok = await canLaunchUrl(uri);
      debugPrint('[Mail] canLaunch mailto (renter): $ok');
      if (ok) await launchUrl(uri);
    } catch (e) {
      debugPrint('[Booking] _mailtoRenter: $e');
    }
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  static Map<String, dynamic> _mirrorData(BookingModel b, String id) => {
    'bookingId': id,
    'listingId': b.listingId,
    'listingType': b.listingType,
    'ownerId': b.ownerId,
    'renterId': b.renterId,
    'renterName': b.renterName,
    'renterEmail': b.renterEmail,
    'renterPhone': b.renterPhone,
    'startDate': Timestamp.fromDate(b.startDate),
    'endDate': Timestamp.fromDate(b.endDate),
    'units': b.units,
    'totalPrice': b.totalPrice,
    'currency': b.currency,
    'status': b.status.value,
    'createdAt': FieldValue.serverTimestamp(),
  };

  static void _ff(Future<void> future) =>
      future.catchError((e) => debugPrint('[Booking] fire-and-forget: $e'));
}

// ─── DateRange helper ─────────────────────────────────────────────────────────

class DateRange {
  final String? id;
  final DateTime start;
  final DateTime end;

  const DateRange({this.id, required this.start, required this.end});

  bool overlaps(DateTime s, DateTime e) => s.isBefore(end) && e.isAfter(start);

  bool containsDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(DateTime(start.year, start.month, start.day)) &&
        d.isBefore(DateTime(end.year, end.month, end.day));
  }
}
