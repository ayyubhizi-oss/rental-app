// lib/features/bookings/contract_service.dart

import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../features/listings/booking/booking model.dart';

import '../translation/App Strings.dart';

const _maxPrivateContractBytes = 900 * 1024;

// ── Palette (mirrors app colours) ─────────────────────────────────────────────
final _violet = PdfColor.fromHex('#6C63FF');
final _teal = PdfColor.fromHex('#4ECDC4');
final _gold = PdfColor.fromHex('#D4A853');
final _ink = PdfColor.fromHex('#1A1830');
final _muted = PdfColor.fromHex('#8B87A8');
final _bg = PdfColor.fromHex('#F6F5FF');
final _border = PdfColor.fromHex('#EAE8F5');
final _success = PdfColor.fromHex('#10B981');
final _danger = PdfColor.fromHex('#EF4444');

class ContractService {
  ContractService._();

  // ── Generate and save a participant-only Firestore contract ───────────────
  static Future<String> generateAndUpload({
    required BookingModel booking,
    required Map<String, dynamic> listingData,
  }) async {
    final pdfBytes = await _buildPdf(
      booking: booking,
      listingData: listingData,
    );
    if (pdfBytes.length > _maxPrivateContractBytes) {
      throw StateError(
        'The generated contract is too large for the free private Firestore '
        'storage limit (${_maxPrivateContractBytes ~/ 1024} KB).',
      );
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null ||
        (currentUser.uid != booking.ownerId &&
            currentUser.uid != booking.renterId)) {
      throw StateError('Only a booking participant can create its contract.');
    }

    final bookingRef = FirebaseFirestore.instance
        .collection('bookings')
        .doc(booking.id);
    final batch = FirebaseFirestore.instance.batch()
      ..set(bookingRef.collection('private_contracts').doc('current'), {
        'pdf': Blob(pdfBytes),
        'contentType': 'application/pdf',
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..update(bookingRef, {
        'contractPath': 'private_contracts/current',
        // Stop the app from using the old public Cloudinary URL.
        'contractUrl': FieldValue.delete(),
      });
    await batch.commit();

    return 'private_contracts/current';
  }

  // ── Return bytes only to an authenticated booking participant ──────────────
  static Future<Uint8List?> getContractBytes(String bookingId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw StateError('Sign in to view this contract.');
    final bookingRef = FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId);
    final booking = await bookingRef.get();
    final data = booking.data();
    if (data == null ||
        (data['ownerId'] != currentUser.uid &&
            data['renterId'] != currentUser.uid)) {
      throw StateError('You do not have access to this contract.');
    }
    final contract = await bookingRef
        .collection('private_contracts')
        .doc('current')
        .get();
    final pdf = contract.data()?['pdf'];
    if (pdf is! Blob) return null;
    return pdf.bytes;
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  PDF builder
  // ══════════════════════════════════════════════════════════════════════════
  static Future<Uint8List> _buildPdf({
    required BookingModel booking,
    required Map<String, dynamic> listingData,
  }) async {
    final pdf = pw.Document();

    // ── Listing fields ────────────────────────────────────────────────────
    final listingType = booking.listingType; // 'houses' | 'cars' | 'garages'
    final title = booking.listingTitle;
    final address = listingData['address'] as String? ?? '—';
    final street = listingData['street'] as String? ?? '—';
    final city = listingData['city'] as String? ?? '—';
    final stateVal = listingData['state'] as String? ?? '';
    final country = listingData['country'] as String? ?? '—';
    final currency = listingData['currency'] as String? ?? 'TND';
    final currencySymbol = listingData['currencySymbol'] as String? ?? currency;
    final ownerPhone = listingData['phone'] as String? ?? '—';
    final description = listingData['description'] as String? ?? '—';

    // ── House-specific ────────────────────────────────────────────────────
    final propertyType = listingData['propertyType'] as String?;
    final furnished = listingData['furnishedStatus'] as String?;
    final bedrooms = listingData['bedrooms'] as int?;
    final bathrooms = listingData['bathrooms'] as int?;
    final squareFeet = listingData['squareFeet'] as int?;
    final floorNumber = listingData['floorNumber'] as int?;
    final amenities = (listingData['amenities'] as List?)?.cast<String>() ?? [];
    final utilities = (listingData['utilities'] as List?)?.cast<String>() ?? [];

    // ── Car-specific ──────────────────────────────────────────────────────
    final makeModel = listingData['makeModel'] as String?;
    final carYear = listingData['year'] as int?;
    final mileage = listingData['mileage'] as int?;
    final seats = listingData['seats'] as int?;
    final carCategory = listingData['category'] as String?;
    final carColor = listingData['color'] as String?;
    final fuelType = listingData['fuelType'] as String?;
    final transmission = listingData['transmission'] as String?;

    // ── Garage-specific ───────────────────────────────────────────────────
    final garageSize = listingData['size'] as String?;
    final capacity = listingData['capacity'] as int?;
    final accessType = listingData['accessType'] as String?;
    final garageFeatures =
        (listingData['features'] as List?)?.cast<String>() ?? [];

    // ── Booking fields ────────────────────────────────────────────────────
    final isMonthly = booking.rentalPeriod == RentalPeriod.month;
    final shortId = booking.id
        .substring(0, booking.id.length.clamp(0, 8))
        .toUpperCase();

    // ── Duration label depending on type ─────────────────────────────────
    //  • Daily  → list every day: "01/05/2025, 02/05/2025, 03/05/2025 …"
    //  • Monthly → "Starting 01/05/2025 (1 month)"
    final String durationDetail;
    if (isMonthly) {
      durationDetail =
          'Starting ${_fmtDate(booking.startDate)} '
          '(${booking.durationLabel})';
    } else {
      // Build list of each day in range
      final days = <String>[];
      var cursor = booking.startDate;
      while (!cursor.isAfter(booking.endDate)) {
        days.add(_fmtDate(cursor));
        cursor = cursor.add(const Duration(days: 1));
      }
      durationDetail = days.join('  ·  ');
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 44, vertical: 40),
        header: (_) => _buildHeader(shortId, booking.createdAt),
        footer: (ctx) => _buildFooter(ctx),
        build: (pw.Context ctx) => [
          pw.SizedBox(height: 8),

          // ── Status badge ────────────────────────────────────────────────
          _statusBadge(booking.status),

          pw.SizedBox(height: 20),

          // ════════════════════════════════════════════════════════════════
          //  SECTION 1 — Listing details
          // ════════════════════════════════════════════════════════════════
          _sectionTitle('1. LISTING DETAILS', _violet),
          _infoCard([
            _row('Title', title),
            _row('Type', _typeLabel(listingType)),
            _row('Description', description),
            _row(
              'Address',
              [
                street,
                address,
                city,
                stateVal,
                country,
              ].where((s) => s.isNotEmpty && s != '—').join(', '),
            ),
            _row('City', '$city${stateVal.isNotEmpty ? ', $stateVal' : ''}'),
            _row('Country', country),
          ]),

          pw.SizedBox(height: 14),

          // ── Type-specific listing details ────────────────────────────
          if (listingType == 'houses') ...[
            _sectionTitle('2. PROPERTY DETAILS', _teal),
            _infoCard([
              if (propertyType != null) _row('Property Type', propertyType),
              if (furnished != null) _row('Furnished', furnished),
              if (bedrooms != null) _row('Bedrooms', '$bedrooms'),
              if (bathrooms != null) _row('Bathrooms', '$bathrooms'),
              if (squareFeet != null) _row('Area', '$squareFeet m²'),
              if (floorNumber != null) _row('Floor', '$floorNumber'),
              if (amenities.isNotEmpty) _row('Amenities', amenities.join(', ')),
              if (utilities.isNotEmpty) _row('Utilities', utilities.join(', ')),
            ]),
            pw.SizedBox(height: 14),
          ],

          if (listingType == 'cars') ...[
            _sectionTitle('2. VEHICLE DETAILS', _teal),
            _infoCard([
              if (makeModel != null) _row('Make / Model', makeModel),
              if (carYear != null) _row('Year', '$carYear'),
              if (mileage != null) _row('Mileage', '$mileage km'),
              if (seats != null) _row('Seats', '$seats'),
              if (carCategory != null) _row('Category', carCategory!),
              if (carColor != null) _row('Color', carColor!),
              if (fuelType != null) _row('Fuel', fuelType!),
              if (transmission != null) _row('Transmission', transmission!),
            ]),
            pw.SizedBox(height: 14),
          ],

          if (listingType == 'garages') ...[
            _sectionTitle('2. GARAGE DETAILS', _teal),
            _infoCard([
              if (garageSize != null) _row('Size', garageSize!),
              if (capacity != null) _row('Capacity', '$capacity vehicles'),
              if (accessType != null) _row('Access', accessType!),
              if (garageFeatures.isNotEmpty)
                _row('Features', garageFeatures.join(', ')),
            ]),
            pw.SizedBox(height: 14),
          ],

          // ════════════════════════════════════════════════════════════════
          //  SECTION 3 — Rental terms
          // ════════════════════════════════════════════════════════════════
          _sectionTitle('3. RENTAL TERMS', _gold),
          _infoCard([
            _row('Rental Period', isMonthly ? 'Monthly' : 'Daily'),
            _row('Duration', booking.durationLabel),
            _row('Rental Dates', durationDetail), // ← days list or start month
            if (!isMonthly) ...[
              _row('Check-in', _fmtDate(booking.startDate)),
              _row('Check-out', _fmtDate(booking.endDate)),
            ],
            _row(
              'Price / ${booking.rentalPeriod.label}',
              '$currencySymbol ${booking.pricePerUnit.toStringAsFixed(2)}',
            ),
            _row(
              'Total Amount',
              '$currencySymbol ${booking.totalPrice.toStringAsFixed(2)}',
            ),
            _row('Payment Method', _paymentLabel(booking.paymentMethod)),
            _row('Booking Status', booking.status.label),
            _row('Booking ID', '#$shortId'),
          ]),

          pw.SizedBox(height: 14),

          // ════════════════════════════════════════════════════════════════
          //  SECTION 4 — Owner
          // ════════════════════════════════════════════════════════════════
          _sectionTitle('4. OWNER (LESSOR)', _violet),
          _infoCard([
            _row('Full Name', booking.ownerName),
            _row('Email', booking.ownerEmail ?? '—'),
            _row('Phone', ownerPhone),
          ]),

          pw.SizedBox(height: 14),

          // ════════════════════════════════════════════════════════════════
          //  SECTION 5 — Renter
          // ════════════════════════════════════════════════════════════════
          _sectionTitle('5. RENTER (LESSEE)', _violet),
          _infoCard([
            _row('Full Name', booking.renterName),
            _row('Email', booking.renterEmail),
            _row('Phone', booking.renterPhone),
            if (booking.renterMessage != null &&
                booking.renterMessage!.isNotEmpty)
              _row('Note to owner', booking.renterMessage!),
          ]),

          pw.SizedBox(height: 20),

          // ════════════════════════════════════════════════════════════════
          //  SECTION 6 — Terms & Conditions
          // ════════════════════════════════════════════════════════════════
          _sectionTitle('6. TERMS & CONDITIONS', _muted),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _bg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _clause(
                  '1. AGREEMENT',
                  'By completing payment through this platform, both the '
                      'owner (lessor) and the renter (lessee) confirm their '
                      'acceptance of all terms stated in this contract.',
                ),
                _clause(
                  '2. PAYMENT',
                  'The total rental amount of '
                      '$currencySymbol ${booking.totalPrice.toStringAsFixed(2)} '
                      'is due as agreed. Late payment may result in cancellation '
                      'of the rental agreement.',
                ),
                _clause(
                  '3. CANCELLATION',
                  'Cancellations must be communicated through the platform. '
                      'Refund eligibility depends on the cancellation policy '
                      'agreed between both parties at time of booking.',
                ),
                _clause(
                  '4. CARE & LIABILITY',
                  'The renter agrees to use the rental property/vehicle/space '
                      'responsibly and return it in the same condition as received. '
                      'The renter is liable for any damage caused during the '
                      'rental period beyond normal wear and tear.',
                ),
                _clause(
                  '5. EARLY TERMINATION',
                  'Early termination by the renter does not entitle a refund '
                      'of unused days unless otherwise agreed in writing by '
                      'the owner.',
                ),
                _clause(
                  '6. GOVERNING LAW',
                  'This agreement is governed by the laws of $country. '
                      'Any disputes shall be resolved through mutual agreement '
                      'or, failing that, through the appropriate legal channels '
                      'in $city.',
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 28),

          // ════════════════════════════════════════════════════════════════
          //  Signature blocks
          // ════════════════════════════════════════════════════════════════
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signatureBlock(
                'Owner / Lessor',
                booking.ownerName,
                booking.ownerEmail ?? '',
                ownerPhone,
              ),
              _signatureBlock(
                'Renter / Lessee',
                booking.renterName,
                booking.renterEmail,
                booking.renterPhone,
              ),
            ],
          ),

          pw.SizedBox(height: 20),

          // Digital acceptance note
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: pw.BoxDecoration(
              color: _success.shade(0.93),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              children: [
                pw.Text(
                  AppStrings.s("text"),
                  style: pw.TextStyle(
                    color: _success,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    AppStrings.s(
                      "this_contract_was_digitally_accepted_by_bo_a28757c",
                    ).replaceAll('{0}', _fmtDate(DateTime.now())),
                    style: pw.TextStyle(fontSize: 9, color: _success),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  Page Header & Footer
  // ══════════════════════════════════════════════════════════════════════════

  static pw.Widget _buildHeader(String shortId, DateTime createdAt) =>
      pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 10),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  AppStrings.s("rental_agreement"),
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: _violet,
                  ),
                ),
                pw.Text(
                  AppStrings.s("contract_0").replaceAll("{0}", "$shortId"),
                  style: pw.TextStyle(fontSize: 10, color: _muted),
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  AppStrings.s(
                    'ui_issued_on',
                  ).replaceAll('{0}', _fmtDate(createdAt)),
                  style: pw.TextStyle(fontSize: 9, color: _muted),
                ),
                pw.Text(
                  AppStrings.s(
                    'ui_generated_on',
                  ).replaceAll('{0}', _fmtDate(DateTime.now())),
                  style: pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
          ],
        ),
      );

  static pw.Widget _buildFooter(pw.Context ctx) => pw.Container(
    padding: const pw.EdgeInsets.only(top: 8),
    decoration: pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _border, width: 0.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          AppStrings.s("rental_platform_confidential"),
          style: pw.TextStyle(fontSize: 8, color: _muted),
        ),
        pw.Text(
          AppStrings.s('ui_page_of')
              .replaceAll('{0}', '${ctx.pageNumber}')
              .replaceAll('{1}', '${ctx.pagesCount}'),
          style: pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ],
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  //  Reusable widgets
  // ══════════════════════════════════════════════════════════════════════════

  static pw.Widget _statusBadge(BookingStatus status) {
    final color = status == BookingStatus.confirmed
        ? _success
        : status == BookingStatus.cancelled
        ? _danger
        : _gold;
    final label = status.label.toUpperCase();
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: pw.BoxDecoration(
          color: color.shade(0.90),
          borderRadius: pw.BorderRadius.circular(20),
          border: pw.Border.all(color: color.shade(0.70)),
        ),
        child: pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: color,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }

  static pw.Widget _sectionTitle(String text, PdfColor color) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Row(
      children: [
        pw.Container(
          width: 3,
          height: 14,
          decoration: pw.BoxDecoration(
            color: color,
            borderRadius: pw.BorderRadius.circular(2),
          ),
        ),
        pw.SizedBox(width: 7),
        pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: color,
            letterSpacing: 1.2,
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(child: pw.Divider(color: _border, thickness: 0.5)),
      ],
    ),
  );

  static pw.Widget _infoCard(List<pw.Widget> rows) => pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: _bg,
      borderRadius: pw.BorderRadius.circular(6),
      border: pw.Border.all(color: _border),
    ),
    child: pw.Column(children: rows),
  );

  static pw.Widget _row(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 5),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 120,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10,
              color: _muted,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.Text(
          AppStrings.s("text_056d08f"),
          style: pw.TextStyle(fontSize: 10, color: _muted),
        ),
        pw.Expanded(
          child: pw.Text(value, style: pw.TextStyle(fontSize: 10, color: _ink)),
        ),
      ],
    ),
  );

  static pw.Widget _clause(String title, String body) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(
            text: AppStrings.s("0_e397a3d").replaceAll("{0}", "$title"),
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.TextSpan(
            text: body,
            style: pw.TextStyle(fontSize: 9, color: _muted, lineSpacing: 3),
          ),
        ],
      ),
    ),
  );

  static pw.Widget _signatureBlock(
    String role,
    String name,
    String email,
    String phone,
  ) => pw.Container(
    width: 220,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          role,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: _violet,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          name,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        pw.Text(email, style: pw.TextStyle(fontSize: 9, color: _muted)),
        pw.Text(phone, style: pw.TextStyle(fontSize: 9, color: _muted)),
        pw.SizedBox(height: 20),
        // Signature line
        pw.Container(
          height: 1,
          decoration: pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(
                color: _violet,
                width: 0.8,
                style: pw.BorderStyle.dashed,
              ),
            ),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          AppStrings.s(
            'ui_signature_date',
          ).replaceAll('{0}', _fmtDate(DateTime.now())),
          style: pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ],
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  //  Helpers
  // ══════════════════════════════════════════════════════════════════════════

  static String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/'
      '${d.year}';

  static String _typeLabel(String type) {
    switch (type) {
      case 'houses':
        return 'Residential Property';
      case 'cars':
        return 'Vehicle';
      case 'garages':
        return 'Garage / Parking Space';
      default:
        return type;
    }
  }

  static String _paymentLabel(String? method) {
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
