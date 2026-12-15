// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/listings/widgets/basic_info_step.dart

import 'package:flutter/material.dart';
import 'listing_form_fields.dart';

import '../../../../translation/App Strings.dart';
// ─── tokens (match listing_form_fields.dart) ──────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kBorder  = kDivider;
const _kMuted   = kColorFF8B87A8;
const _kInk     = kInk;

class BasicInfoStep extends StatelessWidget {
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final TextEditingController priceController;
  final TextEditingController phoneController;
  final GlobalKey<PhoneFieldState> phoneFieldKey;
  final TextEditingController rueController;
  final String  listingType;
  final String  rentalPeriod;
  final ValueChanged<String> onRentalPeriodChanged;
  final String? userCity, userState, userCountry, userCountryCode;
  final String  selectedCurrency;
  final ValueChanged<String> onCurrencyChanged;
  final double? pickedLat, pickedLng;
  final String? pickedAddress;
  final void Function(double lat, double lng, String addr, String streetName, String countryCode) onLocationPicked;
  const BasicInfoStep({
    Key? key,
    required this.titleController,
    required this.descriptionController,
    required this.priceController,
    required this.phoneController,
    required this.phoneFieldKey,
    required this.rueController,
    required this.listingType,
    required this.rentalPeriod,
    required this.onRentalPeriodChanged,
    required this.userCity,
    required this.userState,
    required this.userCountry,
    required this.userCountryCode,
    required this.selectedCurrency,
    required this.onCurrencyChanged,
    required this.pickedLat,
    required this.pickedLng,
    required this.pickedAddress,
    required this.onLocationPicked,
  }) : super(key: key);

  bool get _rueRequired => listingType == 'houses' || listingType == 'cars';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionTitle('Basic Information', icon: Icons.edit_note_rounded),
        const SizedBox(height: 24),

        // Title
        ListingTextField(
          controller: titleController,
          label: AppStrings.s("listing_title"),
          hint:  AppStrings.s("e_g_cozy_2br_apartment_in_city_center"),
          icon:  Icons.title_rounded,
        ),
        const SizedBox(height: 16),

        // Description
        ListingTextField(
          controller: descriptionController,
          label:    AppStrings.s("description"),
          hint:     AppStrings.s("describe_what_makes_your_listing_special"),
          icon:     Icons.description_rounded,
          maxLines: 4,
        ),
        const SizedBox(height: 20),

        _Divider(label: AppStrings.s("location"), icon: Icons.map_rounded),
        const SizedBox(height: 14),

        // ── MAP PICKER ────────────────────────────────────────────────────
        // FIX-2: Opens map → GPS auto-drops pin immediately
        // FIX-3: streetName returned → pre-fills rueController below
        // FIX-1: pickedAddress is always a human string from Nominatim
        MapLocationPicker(
          pickedLat:     pickedLat,
          pickedLng:     pickedLng,
          pickedAddress: pickedAddress,
          onLocationPicked: (lat, lng, addr, streetName, countryCode) {
            onLocationPicked(lat, lng, addr, streetName, countryCode);
            if (streetName.isNotEmpty && rueController.text.trim().isEmpty) {
              rueController.text = streetName;
            }
          },
        ),
        const SizedBox(height: 16),

        // ── STREET / RUE ──────────────────────────────────────────────────
        // FIX-3: This is now auto-filled by the map callback above.
        // User can still edit it freely.
        ListingTextField(
          controller: rueController,
          label:    _rueRequired ? 'Street Name (Rue)' : 'Street Name (Rue)',
          hint:     AppStrings.s("e_g_rue_ibn_khaldoun"),
          icon:     Icons.signpost_rounded,
          optional: !_rueRequired,
        ),
        const SizedBox(height: 16),

        // City badge (read-only, from profile)
        LocationDisplayCard(
          city:    userCity,
          state:   userState,
          country: userCountry,
        ),
        const SizedBox(height: 20),

        _Divider(label: AppStrings.s("pricing"), icon: Icons.payments_rounded),
        const SizedBox(height: 14),

        // Price + currency
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: ListingTextField(
              controller:   priceController,
              label:        AppStrings.s("price"),
              hint:         AppStrings.s("0_b6589fc"),
              icon:         Icons.payments_rounded,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 21),
            child: CurrencySelector(
              initialCurrencyCode: selectedCurrency,
              onCurrencyChanged:   onCurrencyChanged,
            ),
          ),
        ]),
        const SizedBox(height: 12),

        RentalPeriodSelector(value: rentalPeriod, onChanged: onRentalPeriodChanged),
        const SizedBox(height: 20),

        _Divider(label: AppStrings.s("contact"), icon: Icons.phone_rounded),
        const SizedBox(height: 14),

        PhoneField(
          key: ValueKey('phone_${userCountryCode ?? 'TN'}'),
          controller: phoneController,
          defaultCountryCode: userCountryCode ?? 'TN',
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  final String label; final IconData icon;
  const _Divider({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
          color: _kPrimary.withOpacity(0.10),
          borderRadius: BorderRadius.circular(7)),
      child: Icon(icon, size: 13, color: _kPrimary),
    ),
    const SizedBox(width: 8),
    Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
        color: _kPrimary, letterSpacing: 0.4)),
    const SizedBox(width: 10),
    Expanded(child: Container(height: 1, color: _kBorder)),
  ]);
}