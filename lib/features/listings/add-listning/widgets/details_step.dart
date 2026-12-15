// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/listings/widgets/details_step.dart

import 'package:flutter/material.dart';
import 'listing_form_fields.dart';

import '../../../../translation/App Strings.dart';
// ═══════════════════════════════════════════════════════════════════════════════
//  DetailsStep  — all property-type details (house / car / garage)
// ═══════════════════════════════════════════════════════════════════════════════

class DetailsStep extends StatelessWidget {
  final String type;
  final String availabilityMode;
  final ValueChanged<String> onAvailabilityModeChanged;
  // ── House ──────────────────────────────────────────────────────────────────
  final String propertyType;
  final ValueChanged<String?> onPropertyTypeChanged;
  final String furnishedStatus;
  final ValueChanged<String?> onFurnishedStatusChanged;
  final TextEditingController bedroomsController;
  final TextEditingController bathroomsController;
  final TextEditingController squareFeetController;
  final TextEditingController floorNumberController;
  final DateTime? availabilityDate;
  final ValueChanged<DateTime?> onAvailabilityDateChanged;
  final List<String> selectedAmenities;
  final ValueChanged<String> onAmenityToggle;
  final List<String> selectedUtilities;
  final ValueChanged<String> onUtilityToggle;

  // ── House / Roommate ─────────────────────────────────────────────────────
  final bool isRoommateListing;
  final ValueChanged<bool> onRoommateListingChanged;
  final TextEditingController maleOccupantsController;
  final TextEditingController femaleOccupantsController;
  final String preferredRoommateGender; // 'Male' | 'Female' | 'Any'
  final ValueChanged<String?> onPreferredRoommateGenderChanged;

  // ── Car ────────────────────────────────────────────────────────────────────
  final TextEditingController makeModelController;
  final TextEditingController yearController;
  final TextEditingController mileageController;
  final TextEditingController seatsController;
  final String carCategory;
  final ValueChanged<String?> onCarCategoryChanged;
  final String carColor;
  final ValueChanged<String?> onCarColorChanged;
  final String fuelType;
  final ValueChanged<String?> onFuelTypeChanged;
  final String transmission;
  final ValueChanged<String?> onTransmissionChanged;

  // ── Garage ─────────────────────────────────────────────────────────────────
  final TextEditingController sizeController;
  final TextEditingController capacityController;
  final String garageAccessType;
  final ValueChanged<String?> onGarageAccessTypeChanged;
  final List<String> selectedGarageFeatures;
  final ValueChanged<String> onGarageFeatureToggle;
  final List<String> selectedGarageUtilities;
  final ValueChanged<String> onGarageUtilityToggle;

  const DetailsStep({
    Key? key,
    required this.type,
    // House
    required this.propertyType,
    required this.onPropertyTypeChanged,
    required this.furnishedStatus,
    required this.onFurnishedStatusChanged,
    required this.bedroomsController,
    required this.bathroomsController,
    required this.squareFeetController,
    required this.floorNumberController,
    required this.availabilityDate,
    required this.onAvailabilityDateChanged,
    required this.selectedAmenities,
    required this.onAmenityToggle,
    required this.selectedUtilities,
    required this.onUtilityToggle,
    // House / Roommate
    required this.isRoommateListing,
    required this.onRoommateListingChanged,
    required this.maleOccupantsController,
    required this.femaleOccupantsController,
    required this.preferredRoommateGender,
    required this.onPreferredRoommateGenderChanged,
    // Car
    required this.makeModelController,
    required this.yearController,
    required this.mileageController,
    required this.seatsController,
    required this.carCategory,
    required this.onCarCategoryChanged,
    required this.carColor,
    required this.onCarColorChanged,
    required this.fuelType,
    required this.onFuelTypeChanged,
    required this.transmission,
    required this.onTransmissionChanged,
    // Garage
    required this.sizeController,
    required this.capacityController,
    required this.garageAccessType,
    required this.onGarageAccessTypeChanged,
    required this.selectedGarageFeatures,
    required this.onGarageFeatureToggle,
    required this.selectedGarageUtilities,
    required this.onGarageUtilityToggle,
    required this.availabilityMode,
    required this.onAvailabilityModeChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (type == 'houses') return _HouseDetails(widget: this);
    if (type == 'cars')   return _CarDetails(widget: this);
    return _GarageDetails(widget: this);
  }
}

// ─── Colour tokens used only in this file ─────────────────────────────────────
const _kPrimary = kPrimary;
const _kTeal    = kTeal;
const _kBorder  = kDivider;
const _kBg      = kColorFFF6F5FF;
const _kMuted   = kColorFF8B87A8;
const _kInk     = kInk;

// ═══════════════════════════════════════════════════════════════════════════════
//  House details
// ═══════════════════════════════════════════════════════════════════════════════

class _HouseDetails extends StatelessWidget {
  final DetailsStep widget;
  const _HouseDetails({required this.widget});

  static const _amenities = [
    'Parking', 'Pool', 'Garden', 'Balcony', 'Pet Friendly',
    'AC', 'Heating', 'Laundry', 'WiFi', 'Elevator',
  ];
  static const _utilities = ['Water', 'Electricity', 'Internet', 'Gas'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionTitle('House Details',
            icon: Icons.home_rounded),
        const SizedBox(height: 8),
        const _InfoBanner(
          text: 'All fields below are optional — add what you know.',
        ),
        const SizedBox(height: 20),

        // Property type
        ListingDropdown(
          label:    AppStrings.s("property_type"),
          value:    widget.propertyType,
          items:    const [
            'Apartment', 'House', 'Villa', 'Studio', 'Townhouse', 'Room'
          ],
          onChanged: widget.onPropertyTypeChanged,
          icon:     Icons.home_work_rounded,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Bedrooms + Bathrooms
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingTextField(
            controller:  widget.bedroomsController,
            label:       AppStrings.s("bedrooms"),
            hint:        AppStrings.s("e_g_2"),
            icon:        Icons.bed_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingTextField(
            controller:  widget.bathroomsController,
            label:       AppStrings.s("bathrooms"),
            hint:        AppStrings.s("e_g_1"),
            icon:        Icons.bathroom_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
        ]),
        const SizedBox(height: 16),

        // Area + Floor
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: ListingTextField(
            controller:  widget.squareFeetController,
            label:       AppStrings.s("area_m"),
            hint:        AppStrings.s("e_g_90"),
            icon:        Icons.square_foot_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingTextField(
            controller:  widget.floorNumberController,
            label:       AppStrings.s("floor"),
            hint:        AppStrings.s("e_g_3"),
            icon:        Icons.stairs_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
        ]),
        const SizedBox(height: 16),

        // Furnished status
        ListingDropdown(
          label:    AppStrings.s("furnished_status"),
          value:    widget.furnishedStatus,
          items:    const [
            'Fully Furnished', 'Partially Furnished', 'Unfurnished'
          ],
          onChanged: widget.onFurnishedStatusChanged,
          icon:     Icons.weekend_rounded,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Availability date
        AvailabilitySelector(
          mode:         widget.availabilityMode,
          onModeChanged: widget.onAvailabilityModeChanged,
          date:         widget.availabilityDate,
          onDateChanged: widget.onAvailabilityDateChanged,
        ),
        const SizedBox(height: 16),

        // ── Roommate section (houses only) ──────────────────────────────────
        _RoommateSection(widget: widget),
        const SizedBox(height: 16),

        // Utilities
        UtilitiesSelector(
          title:    AppStrings.s("utilities_included"),
          options:  _utilities,
          selected: widget.selectedUtilities,
          onToggle: widget.onUtilityToggle,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Amenities
        ChipSelector(
          title:    AppStrings.s("section_amenities"),
          options:  _amenities,
          selected: widget.selectedAmenities,
          onToggle: widget.onAmenityToggle,
          optional: true,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Roommate section — houses only
// ═══════════════════════════════════════════════════════════════════════════════

class _RoommateSection extends StatelessWidget {
  final DetailsStep widget;
  const _RoommateSection({required this.widget});

  @override
  Widget build(BuildContext context) {
    final isOn = widget.isRoommateListing;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isOn ? _kBg : kWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isOn ? _kPrimary.withOpacity(0.3) : _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.people_alt_rounded,
                  size: 18, color: isOn ? _kPrimary : _kMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(AppStrings.s("looking_for_a_roommate"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _kInk,
                  ),
                ),
              ),
              Switch(
                value: isOn,
                activeColor: _kPrimary,
                onChanged: widget.onRoommateListingChanged,
              ),
            ],
          ),
          if (isOn) ...[
            const SizedBox(height: 4),
            Text(AppStrings.s("tell_renters_who_already_lives_there_and_w"),
              style: TextStyle(fontSize: 12, color: _kMuted, height: 1.4),
            ),
            const SizedBox(height: 16),

            // Current occupants
            Text(AppStrings.s("current_occupants"),
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600, color: _kInk)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: ListingTextField(
                controller:  widget.maleOccupantsController,
                label:       AppStrings.s("males"),
                hint:        AppStrings.s("0_b6589fc"),
                icon:        Icons.male_rounded,
                keyboardType: TextInputType.number,
                optional:    true,
              )),
              const SizedBox(width: 12),
              Expanded(child: ListingTextField(
                controller:  widget.femaleOccupantsController,
                label:       AppStrings.s("females"),
                hint:        AppStrings.s("0_b6589fc"),
                icon:        Icons.female_rounded,
                keyboardType: TextInputType.number,
                optional:    true,
              )),
            ]),
            const SizedBox(height: 16),

            // Preferred roommate gender
            ListingDropdown(
              label:    AppStrings.s("preferred_roommate"),
              value:    widget.preferredRoommateGender,
              items:    const ['Male', 'Female', 'Any'],
              onChanged: widget.onPreferredRoommateGenderChanged,
              icon:     Icons.diversity_3_rounded,
              optional: true,
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Car details
// ═══════════════════════════════════════════════════════════════════════════════

class _CarDetails extends StatelessWidget {
  final DetailsStep widget;
  const _CarDetails({required this.widget});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionTitle('Car Details',
            icon: Icons.directions_car_rounded),
        const SizedBox(height: 8),
        const _InfoBanner(
          text: 'Only Make & Model and Seats are required. '
              'Everything else is optional.',
        ),
        const SizedBox(height: 20),

        // Make & Model — REQUIRED
        ListingTextField(
          controller: widget.makeModelController,
          label:      AppStrings.s("make_model"),
          hint:       AppStrings.s("e_g_toyota_camry"),
          icon:       Icons.directions_car_rounded,
        ),
        const SizedBox(height: 16),

        // Category
        ListingDropdown(
          label:    AppStrings.s("section_category"),
          value:    widget.carCategory,
          items:    const [
            'Sedan', 'SUV', 'Truck', 'Compact',
            'Luxury', 'Sports', 'Van'
          ],
          onChanged: widget.onCarCategoryChanged,
          icon:     Icons.category_rounded,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Year + Mileage
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingTextField(
            controller:  widget.yearController,
            label:       AppStrings.s("year"),
            hint:        AppStrings.s("2024"),
            icon:        Icons.calendar_today_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingTextField(
            controller:  widget.mileageController,
            label:       AppStrings.s("mileage_km"),
            hint:        AppStrings.s("0_b6589fc"),
            icon:        Icons.speed_rounded,
            keyboardType: TextInputType.number,
            optional:    true,
          )),
        ]),
        const SizedBox(height: 16),

        // Color + Seats (seats required)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingDropdown(
            label:    AppStrings.s("color"),
            value:    widget.carColor,
            items:    const [
              'Black', 'White', 'Silver', 'Gray',
              'Red', 'Blue', 'Green', 'Yellow', 'Other'
            ],
            onChanged: widget.onCarColorChanged,
            icon:     Icons.palette_rounded,
            optional: true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingTextField(
            controller:  widget.seatsController,
            label:       AppStrings.s("seats"),
            hint:        AppStrings.s("5"),
            icon:        Icons.airline_seat_recline_normal_rounded,
            keyboardType: TextInputType.number,
          )),
        ]),
        const SizedBox(height: 16),

        // Fuel + Transmission
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingDropdown(
            label:    AppStrings.s("fuel_type"),
            value:    widget.fuelType,
            items:    const ['Petrol', 'Diesel', 'Electric', 'Hybrid'],
            onChanged: widget.onFuelTypeChanged,
            icon:     Icons.local_gas_station_rounded,
            optional: true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingDropdown(
            label:    AppStrings.s("section_transmission"),
            value:    widget.transmission,
            items:    const ['Manual', 'Automatic'],
            onChanged: widget.onTransmissionChanged,
            icon:     Icons.settings_rounded,
            optional: true,
          )),
        ]),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Garage details
// ═══════════════════════════════════════════════════════════════════════════════

class _GarageDetails extends StatelessWidget {
  final DetailsStep widget;
  const _GarageDetails({required this.widget});

  static const _features = [
    'Covered', 'Security Camera', 'Electric Gate',
    '24/7 Access', 'Lighting', 'EV Charging',
  ];
  static const _utilities = ['Water', 'Electricity', 'Gas'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormSectionTitle('Garage Details',
            icon: Icons.garage_rounded),
        const SizedBox(height: 8),
        const _InfoBanner(
          text: 'Only Capacity is required. '
              'Everything else is optional.',
        ),
        const SizedBox(height: 20),

        // Size + Capacity (capacity required)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingTextField(
            controller: widget.sizeController,
            label:      AppStrings.s("size"),
            hint:       AppStrings.s("e_g_20x10_ft"),
            icon:       Icons.straighten_rounded,
            optional:   true,
          )),
          const SizedBox(width: 12),
          Expanded(child: ListingTextField(
            controller:  widget.capacityController,
            label:       AppStrings.s("capacity_cars"),
            hint:        AppStrings.s("1"),
            icon:        Icons.garage_rounded,
            keyboardType: TextInputType.number,
          )),
        ]),
        const SizedBox(height: 16),

        // Access type
        ListingDropdown(
          label:    AppStrings.s("access_type"),
          value:    widget.garageAccessType,
          items:    const ['Remote Control', 'Key', 'Code', 'Manual'],
          onChanged: widget.onGarageAccessTypeChanged,
          icon:     Icons.vpn_key_rounded,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Utilities
        UtilitiesSelector(
          title:    AppStrings.s("available_utilities"),
          options:  _utilities,
          selected: widget.selectedGarageUtilities,
          onToggle: widget.onGarageUtilityToggle,
          optional: true,
        ),
        const SizedBox(height: 16),

        // Features
        ChipSelector(
          title:    AppStrings.s("section_features"),
          options:  _features,
          selected: widget.selectedGarageFeatures,
          onToggle: widget.onGarageFeatureToggle,
          optional: true,
        ),
      ],
    );
  }
}

// ─── Info banner ──────────────────────────────────────────────────────────────

class _InfoBanner extends StatelessWidget {
  final String text;
  const _InfoBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          _kPrimary.withOpacity(0.07),
          _kTeal.withOpacity(0.05),
        ]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kPrimary.withOpacity(0.15)),
      ),
      child: Row(children: [
        const Icon(Icons.info_outline_rounded,
            size: 15, color: _kPrimary),
        const SizedBox(width: 9),
        Expanded(child: Text(text,
            style: const TextStyle(
              fontSize: 12, color: _kPrimary,
              fontWeight: FontWeight.w500, height: 1.4,
            ))),
      ]),
    );
  }
}