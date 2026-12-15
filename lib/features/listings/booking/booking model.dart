import 'package:final_rental_app2/app_Token.dart';
// lib/features/bookings/booking_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ─── Status ───────────────────────────────────────────────────────────────────

enum BookingStatus { pending, confirmed, cancelled }

extension BookingStatusX on BookingStatus {
  String get value {
    switch (this) {
      case BookingStatus.pending:
        return 'pending';
      case BookingStatus.confirmed:
        return 'confirmed';
      case BookingStatus.cancelled:
        return 'cancelled';
    }
  }

  String get label {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case BookingStatus.pending:
        return AppColors.gold;
      case BookingStatus.confirmed:
        return AppColors.success;
      case BookingStatus.cancelled:
        return AppColors.danger;
    }
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.pending:
        return Icons.schedule_rounded;
      case BookingStatus.confirmed:
        return Icons.check_circle_rounded;
      case BookingStatus.cancelled:
        return Icons.cancel_rounded;
    }
  }

  static BookingStatus fromString(String? s) {
    switch (s) {
      case 'confirmed':
        return BookingStatus.confirmed;
      case 'cancelled':
        return BookingStatus.cancelled;
      default:
        return BookingStatus.pending;
    }
  }
}

// ─── App-wide design tokens ───────────────────────────────────────────────────

abstract class AppColors {
  static const primary = kPrimary;
  static const teal = kTeal;
  static const gold = kGold;
  static const ink = kInk;
  static const muted = kInkLight;
  static const bg = kBg;
  static const div = kDivider;
  static const success = kSuccess;
  static const danger = kError;
  static const white = kWhite;
  static const gradient = kAccentGradient;
}

// ─── Rental period ────────────────────────────────────────────────────────────

enum RentalPeriod { day, month }

extension RentalPeriodX on RentalPeriod {
  String get value => this == RentalPeriod.day ? 'day' : 'month';
  String get label => this == RentalPeriod.day ? 'day' : 'month';
  String get labelPlural => this == RentalPeriod.day ? 'days' : 'months';

  static RentalPeriod fromString(String? s) =>
      s == 'month' ? RentalPeriod.month : RentalPeriod.day;
}

// ─── Model ────────────────────────────────────────────────────────────────────

class BookingModel {
  final String id;
  final String listingId;
  final String listingType;
  final String listingTitle;
  final String? listingImage;
  final double pricePerUnit;
  final String currency;
  final RentalPeriod rentalPeriod;
  final String? paymentMethod;
  final String? renterMessage;
  final String ownerId;
  final String? ownerEmail;
  final String ownerName;

  final String renterId;
  final String renterName;
  final String renterEmail;
  final String renterPhone;
  final String? contractPath;

  final DateTime startDate;
  final DateTime endDate;
  final int units;
  final double totalPrice;
  final BookingStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? ownerPhone;

  const BookingModel({
    required this.id,
    required this.listingId,
    required this.listingType,
    required this.listingTitle,
    this.listingImage,
    required this.pricePerUnit,
    this.currency = 'TND',
    required this.rentalPeriod,
    required this.ownerId,
    this.ownerEmail,
    required this.ownerName,
    required this.renterId,
    required this.renterName,
    required this.renterEmail,
    required this.renterPhone,
    required this.startDate,
    required this.endDate,
    required this.units,
    required this.totalPrice,
    required this.status,
    required this.createdAt,
    this.updatedAt,
    this.paymentMethod,
    this.renterMessage,
    this.contractPath,
    this.ownerPhone,
  });

  // ── Computed ──────────────────────────────────────────────────────────────

  bool get isMonthly => rentalPeriod == RentalPeriod.month;
  String get unitLabel => rentalPeriod.label;
  String get unitLabelPlural => rentalPeriod.labelPlural;
  String get durationLabel =>
      '$units ${units == 1 ? unitLabel : unitLabelPlural}';

  String get formattedStartDate => _fmt(startDate);
  String get formattedEndDate => _fmt(endDate);

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/'
      '${d.year}';

  // ── Firestore ─────────────────────────────────────────────────────────────

  factory BookingModel.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;

    DateTime safeDate(String key) {
      final v = d[key];
      return v is Timestamp ? v.toDate() : DateTime.now();
    }

    return BookingModel(
      id: doc.id,
      listingId: d['listingId'] as String? ?? '',
      listingType: d['listingType'] as String? ?? '',
      listingTitle: d['listingTitle'] as String? ?? '',
      listingImage: d['listingImage'] as String?,
      pricePerUnit: (d['pricePerUnit'] as num?)?.toDouble() ?? 0,
      currency: d['currency'] as String? ?? 'TND',
      rentalPeriod: RentalPeriodX.fromString(d['rentalPeriod'] as String?),
      ownerId: d['ownerId'] as String? ?? '',
      ownerEmail: d['ownerEmail'] as String?,
      ownerName: d['ownerName'] as String? ?? 'Owner',
      renterId: d['renterId'] as String? ?? '',
      renterName: d['renterName'] as String? ?? '',
      renterEmail: d['renterEmail'] as String? ?? '',
      renterPhone: d['renterPhone'] as String? ?? '',
      startDate: safeDate('startDate'),
      endDate: safeDate('endDate'),
      units: (d['units'] as num?)?.toInt() ?? 1,
      totalPrice: (d['totalPrice'] as num?)?.toDouble() ?? 0,
      status: BookingStatusX.fromString(d['status'] as String?),
      createdAt: safeDate('createdAt'),
      updatedAt: d['updatedAt'] is Timestamp
          ? (d['updatedAt'] as Timestamp).toDate()
          : null,
      paymentMethod: d['paymentMethod'] as String?, // ← ADD THIS
      renterMessage: d['renterMessage'] as String?,
      contractPath: d['contractPath'] as String?,
      ownerPhone: d['ownerPhone'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'listingId': listingId,
    'listingType': listingType,
    'listingTitle': listingTitle,
    if (listingImage != null) 'listingImage': listingImage,
    'pricePerUnit': pricePerUnit,
    'currency': currency,
    'rentalPeriod': rentalPeriod.value,
    'ownerId': ownerId,
    if (ownerEmail != null) 'ownerEmail': ownerEmail,
    'ownerName': ownerName,
    'renterId': renterId,
    'renterName': renterName,
    'renterEmail': renterEmail,
    'renterPhone': renterPhone,
    'startDate': Timestamp.fromDate(startDate),
    'endDate': Timestamp.fromDate(endDate),
    'units': units,
    'totalPrice': totalPrice,
    'status': status.value,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
    if (paymentMethod != null) 'paymentMethod': paymentMethod, // ← ADD THIS
    if (renterMessage != null && renterMessage!.isNotEmpty)
      'renterMessage': renterMessage,
    if (ownerPhone != null) 'ownerPhone': ownerPhone,
  };

  BookingModel copyWith({
    String? id,
    BookingStatus? status,
    DateTime? updatedAt,
    String? paymentMethod,
    String? renterMessage,
    String? contractPath,
    String? ownerPhone,
  }) => BookingModel(
    id: id ?? this.id,
    listingId: listingId,
    listingType: listingType,
    listingTitle: listingTitle,
    listingImage: listingImage,
    pricePerUnit: pricePerUnit,
    currency: currency,
    rentalPeriod: rentalPeriod,
    ownerId: ownerId,
    ownerEmail: ownerEmail,
    ownerName: ownerName,
    renterId: renterId,
    renterName: renterName,
    renterEmail: renterEmail,
    renterPhone: renterPhone,
    startDate: startDate,
    endDate: endDate,
    units: units,
    totalPrice: totalPrice,
    status: status ?? this.status,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    paymentMethod: paymentMethod ?? this.paymentMethod, // ← ADD THIS
    renterMessage: renterMessage ?? this.renterMessage,
    contractPath: contractPath ?? this.contractPath,
    ownerPhone: ownerPhone ?? this.ownerPhone,
  );
}
