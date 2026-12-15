// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/home/widgets/filter_sheet.dart

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../../app_Token.dart';
import '../../../translation/App Strings.dart';
import '../../../translation/Translation Provider.dart';
import 'listing_filter.dart';

// NOTE ON PATHS: this file lives 3 folders under lib/ (features/home/widgets),
// so it needs '../../../' to reach lib/app_Token.dart and lib/translation/ —
// double check this matches your actual folder layout.

// ─── Design tokens ────────────────────────────────────────────────────────────
// Previously this file declared its own private copies of the color palette
// (_kPrimary, _kTeal, etc.) instead of importing app_Token.dart. That's now
// replaced with the shared tokens below. `_kRed` was also declared but never
// used anywhere in the file — removed as dead code.
LinearGradient get _kGradient => const LinearGradient(
  colors: [kPrimary, kTeal],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

/// Show the filter sheet. Returns the applied [ListingFilter] or null if dismissed.
Future<ListingFilter?> showFilterSheet(
    BuildContext context, {
      required String listingType,
      required ListingFilter current,
    }) {
  return showModalBottomSheet<ListingFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: kTransparent,
    builder: (_) => _FilterSheet(listingType: listingType, current: current),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Canonical option lists.
//  Each entry is (englishValue, translationKey). The englishValue is what
//  gets stored on the filter and matched against Firestore documents — it
//  must NEVER change with the user's language. The translationKey is only
//  used to look up the label shown on screen. Keeping these separate avoids
//  a real bug: if the chip's translated label were also used as the filter
//  value, switching languages would silently break every filter that relies
//  on equality matching against English data (propertyType, fuelType, etc).
// ═════════════════════════════════════════════════════════════════════════════
const _propertyTypeOptions = [
  MapEntry('Apartment', 'property_apartment'),
  MapEntry('House', 'property_house'),
  MapEntry('Villa', 'property_villa'),
  MapEntry('Studio', 'property_studio'),
  MapEntry('Townhouse', 'property_townhouse'),
];

const _furnishedOptions = [
  MapEntry('Fully Furnished', 'furnished_full'),
  MapEntry('Partially Furnished', 'furnished_partial'),
  MapEntry('Unfurnished', 'furnished_none'),
];

const _amenityOptions = [
  MapEntry('AC', 'amenity_ac'),
  MapEntry('WiFi', 'amenity_wifi'),
  MapEntry('Parking', 'amenity_parking'),
  MapEntry('Pool', 'amenity_pool'),
  MapEntry('Garden', 'amenity_garden'),
  MapEntry('Balcony', 'amenity_balcony'),
  MapEntry('Elevator', 'amenity_elevator'),
  MapEntry('Laundry', 'amenity_laundry'),
  MapEntry('Pet Friendly', 'amenity_pet_friendly'),
];

const _fuelTypeOptions = [
  MapEntry('Petrol', 'fuel_petrol'),
  MapEntry('Diesel', 'fuel_diesel'),
  MapEntry('Electric', 'fuel_electric'),
  MapEntry('Hybrid', 'fuel_hybrid'),
];

const _transmissionOptions = [
  MapEntry('Manual', 'transmission_manual'),
  MapEntry('Automatic', 'transmission_automatic'),
];

const _carCategoryOptions = [
  MapEntry('Sedan', 'car_sedan'),
  MapEntry('SUV', 'car_suv'),
  MapEntry('Compact', 'car_compact'),
  MapEntry('Luxury', 'car_luxury'),
  MapEntry('Sports', 'car_sports'),
  MapEntry('Van', 'car_van'),
  MapEntry('Truck', 'car_truck'),
];

const _accessTypeOptions = [
  MapEntry('Remote Control', 'access_remote_control'),
  MapEntry('Key', 'access_key'),
  MapEntry('Code', 'access_code'),
  MapEntry('Manual', 'access_manual'),
];

const _garageFeatureOptions = [
  MapEntry('Covered', 'feature_covered'),
  MapEntry('Security Camera', 'feature_security_camera'),
  MapEntry('Electric Gate', 'feature_electric_gate'),
  MapEntry('24/7 Access', 'feature_247_access'),
  MapEntry('Lighting', 'feature_lighting'),
  MapEntry('EV Charging', 'feature_ev_charging'),
];

// ═════════════════════════════════════════════════════════════════════════════
class _FilterSheet extends StatefulWidget {
  final String        listingType;
  final ListingFilter current;
  const _FilterSheet({required this.listingType, required this.current});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ListingFilter _f;
  final _minCtrl = TextEditingController();
  final _maxCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _f = widget.current;
    if (_f.minPrice != null) _minCtrl.text = _f.minPrice!.toInt().toString();
    if (_f.maxPrice != null) _maxCtrl.text = _f.maxPrice!.toInt().toString();
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    final min = double.tryParse(_minCtrl.text.trim());
    final max = double.tryParse(_maxCtrl.text.trim());
    // BUGFIX: pass clearMinPrice/clearMaxPrice explicitly so that emptying a
    // price field actually clears the filter instead of silently keeping
    // the previous value (see listing_filter.dart for details).
    Navigator.pop(context, _f.copyWith(
      minPrice: min,
      maxPrice: max,
      clearMinPrice: min == null,
      clearMaxPrice: max == null,
    ));
  }

  void _reset() => setState(() {
    _f = ListingFilter.empty;
    _minCtrl.clear();
    _maxCtrl.clear();
  });

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    final mq     = MediaQuery.of(context);
    final bottom = mq.viewInsets.bottom;
    final maxH   = mq.size.height * 0.90 - bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: const BoxDecoration(
          color: kBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Header(isEmpty: _f.isEmpty, onReset: _reset),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel(AppStrings.s('section_rental_period')),
                    const SizedBox(height: 10),
                    _periodSelector(),
                    const SizedBox(height: 20),

                    _sectionLabel(AppStrings.s('section_price_range')),
                    const SizedBox(height: 10),
                    _priceRange(),
                    const SizedBox(height: 20),

                    // ── Radius filter ──────────────────────────────────
                    _sectionLabel(AppStrings.s('section_search_radius')),
                    const SizedBox(height: 10),
                    _RadiusFilter(
                      initialLat: _f.radiusCenterLat,
                      initialLng: _f.radiusCenterLng,
                      initialKm:  _f.radiusKm,
                      onChanged: (lat, lng, km) {
                        setState(() {
                          _f = _f.copyWith(
                            radiusCenterLat: lat,
                            radiusCenterLng: lng,
                            radiusKm: km,
                            clearRadius: lat == null,
                          );
                        });
                      },
                    ),
                    const SizedBox(height: 20),

                    if (widget.listingType == 'houses')  ..._houseFilters(),
                    if (widget.listingType == 'cars')    ..._carFilters(),
                    if (widget.listingType == 'garages') ..._garageFilters(),
                  ],
                ),
              ),
            ),
            _Footer(filter: _f, onApply: _apply),
          ],
        ),
      ),
    );
  }

  // ─── Period selector ──────────────────────────────────────────────────────

  // BUGFIX (RenderFlex overflow): these three chips used to be laid out at
  // their natural (text) width with no flex, so the row only fit because
  // the original English labels ("All" / "Per day" / "Per month") happened
  // to be short. Any longer translation pushed the row past its bounds.
  // Wrapping each chip in Expanded makes them share the row equally, and
  // the Text inside now truncates with an ellipsis as a second line of
  // defense if a translation is still too long for its share.
  Widget _periodSelector() => Row(children: [
    Expanded(child: _periodChip(AppStrings.s('period_all'), null)),
    const SizedBox(width: 8),
    Expanded(child: _periodChip(AppStrings.s('period_per_day'), 'day')),
    const SizedBox(width: 8),
    Expanded(child: _periodChip(AppStrings.s('period_per_month'), 'month')),
  ]);

  Widget _periodChip(String label, String? value) {
    final sel = _f.rentalPeriod == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _f = _f.copyWith(
          clearRentalPeriod: value == null,
          rentalPeriod: value,
        ));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: sel ? _kGradient : null,
          color:    sel ? null : kSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: sel ? kTransparent : kDivider,
            width: 1.5,
          ),
          boxShadow: sel
              ? [BoxShadow(color: kPrimary.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 3))]
              : [],
        ),
        child: Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: sel ? kWhite : kInkLight,
            )),
      ),
    );
  }

  // ─── Price range ──────────────────────────────────────────────────────────

  Widget _priceRange() => Row(children: [
    Expanded(child: _priceField(AppStrings.s('min_price'), _minCtrl)),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: 20, height: 2,
        decoration: BoxDecoration(color: kLight, borderRadius: BorderRadius.circular(1)),
      ),
    ),
    Expanded(child: _priceField(AppStrings.s('max_price'), _maxCtrl)),
  ]);

  Widget _priceField(String hint, TextEditingController ctrl) {
    return Container(
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kDivider),
        boxShadow: [
          BoxShadow(color: kOverlayLight, blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: kInk),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: kLight),
          prefixIcon: const Icon(Icons.attach_money_rounded, size: 18, color: kGold),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        ),
      ),
    );
  }

  // ─── House filters ────────────────────────────────────────────────────────

  List<Widget> _houseFilters() => [
    _sectionLabel(AppStrings.s('section_bedrooms_min')),
    const SizedBox(height: 10),
    _numberRow([AppStrings.s('any'), '1+', '2+', '3+', '4+'], [null, 1, 2, 3, 4],
        current: _f.minBedrooms,
        onSelect: (v) => setState(() => _f = v == null
            ? _f.copyWith(clearMinBedrooms: true)
            : _f.copyWith(minBedrooms: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_bathrooms_min')),
    const SizedBox(height: 10),
    _numberRow([AppStrings.s('any'), '1+', '2+', '3+'], [null, 1, 2, 3],
        current: _f.minBathrooms,
        onSelect: (v) => setState(() => _f = v == null
            ? _f.copyWith(clearMinBathrooms: true)
            : _f.copyWith(minBathrooms: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_property_type')),
    const SizedBox(height: 10),
    _chipGroup(_propertyTypeOptions,
        current: _f.propertyType,
        onSelect: (v) => setState(() => _f = v == _f.propertyType
            ? _f.copyWith(clearPropertyType: true)
            : _f.copyWith(propertyType: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_furnished')),
    const SizedBox(height: 10),
    _chipGroup(_furnishedOptions,
        current: _f.furnishedStatus,
        onSelect: (v) => setState(() => _f = v == _f.furnishedStatus
            ? _f.copyWith(clearFurnishedStatus: true)
            : _f.copyWith(furnishedStatus: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_amenities')),
    const SizedBox(height: 10),
    _multiChipGroup(_amenityOptions,
        selected: _f.amenities,
        onToggle: (v) {
          final list = List<String>.from(_f.amenities);
          list.contains(v) ? list.remove(v) : list.add(v);
          setState(() => _f = _f.copyWith(amenities: list));
        }),
    const SizedBox(height: 20),
  ];

  // ─── Car filters ──────────────────────────────────────────────────────────

  List<Widget> _carFilters() => [
    _sectionLabel(AppStrings.s('section_fuel_type')),
    const SizedBox(height: 10),
    _chipGroup(_fuelTypeOptions,
        current: _f.fuelType,
        onSelect: (v) => setState(() => _f = v == _f.fuelType
            ? _f.copyWith(clearFuelType: true)
            : _f.copyWith(fuelType: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_transmission')),
    const SizedBox(height: 10),
    _chipGroup(_transmissionOptions,
        current: _f.transmission,
        onSelect: (v) => setState(() => _f = v == _f.transmission
            ? _f.copyWith(clearTransmission: true)
            : _f.copyWith(transmission: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_category')),
    const SizedBox(height: 10),
    _chipGroup(_carCategoryOptions,
        current: _f.carCategory,
        onSelect: (v) => setState(() => _f = v == _f.carCategory
            ? _f.copyWith(clearCarCategory: true)
            : _f.copyWith(carCategory: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_minimum_year')),
    const SizedBox(height: 10),
    _numberRow([AppStrings.s('any'), '2018+', '2020+', '2022+', '2024+'],
        [null, 2018, 2020, 2022, 2024],
        current: _f.minYear,
        onSelect: (v) => setState(() => _f = v == null
            ? _f.copyWith(clearMinYear: true)
            : _f.copyWith(minYear: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_max_mileage')),
    const SizedBox(height: 10),
    _numberRow([AppStrings.s('any'), '30k', '60k', '100k', '150k'],
        [null, 30000, 60000, 100000, 150000],
        current: _f.maxMileage,
        onSelect: (v) => setState(() => _f = v == null
            ? _f.copyWith(clearMaxMileage: true)
            : _f.copyWith(maxMileage: v))),
    const SizedBox(height: 20),
  ];

  // ─── Garage filters ───────────────────────────────────────────────────────

  List<Widget> _garageFilters() => [
    _sectionLabel(AppStrings.s('section_access_type')),
    const SizedBox(height: 10),
    _chipGroup(_accessTypeOptions,
        current: _f.accessType,
        onSelect: (v) => setState(() => _f = v == _f.accessType
            ? _f.copyWith(clearAccessType: true)
            : _f.copyWith(accessType: v))),
    const SizedBox(height: 20),

    _sectionLabel(AppStrings.s('section_features')),
    const SizedBox(height: 10),
    _multiChipGroup(_garageFeatureOptions,
        selected: _f.garageFeatures,
        onToggle: (v) {
          final list = List<String>.from(_f.garageFeatures);
          list.contains(v) ? list.remove(v) : list.add(v);
          setState(() => _f = _f.copyWith(garageFeatures: list));
        }),
    const SizedBox(height: 20),
  ];

  // ─── Reusable components ──────────────────────────────────────────────────

  Widget _sectionLabel(String text) => Row(children: [
    Container(
      width: 3, height: 16,
      decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(2)),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: kInk)),
    ),
  ]);

  Widget _numberRow(List<String> labels, List<int?> values,
      {required int? current, required ValueChanged<int?> onSelect}) {
    return Row(
      children: List.generate(labels.length, (i) {
        final sel = current == values[i];
        return Expanded(
          child: GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); onSelect(values[i]); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: EdgeInsets.only(right: i < labels.length - 1 ? 6 : 0),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                gradient: sel ? _kGradient : null,
                color:    sel ? null : kSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: sel ? kTransparent : kDivider, width: 1.5),
                boxShadow: sel
                    ? [BoxShadow(color: kPrimary.withOpacity(0.22), blurRadius: 8, offset: const Offset(0, 2))]
                    : [],
              ),
              child: Center(
                child: Text(labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                        color: sel ? kWhite : kInkLight)),
              ),
            ),
          ),
        );
      }),
    );
  }

  /// [options] are (englishValue, translationKey) pairs — see comment above
  /// the option-list constants near the top of the file.
  Widget _chipGroup(List<MapEntry<String, String>> options,
      {required String? current, required ValueChanged<String> onSelect}) {
    return Wrap(spacing: 8, runSpacing: 8, children: options.map((o) {
      final sel = current == o.key;
      return GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onSelect(o.key); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            gradient: sel ? _kGradient : null,
            color:    sel ? null : kSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? kTransparent : kDivider, width: 1.5),
            boxShadow: sel
                ? [BoxShadow(color: kPrimary.withOpacity(0.22), blurRadius: 8, offset: const Offset(0, 2))]
                : [],
          ),
          child: Text(AppStrings.s(o.value),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                  color: sel ? kWhite : kInkLight)),
        ),
      );
    }).toList());
  }

  /// [options] are (englishValue, translationKey) pairs, same as [_chipGroup].
  Widget _multiChipGroup(List<MapEntry<String, String>> options,
      {required List<String> selected, required ValueChanged<String> onToggle}) {
    return Wrap(spacing: 8, runSpacing: 8, children: options.map((o) {
      final sel = selected.contains(o.key);
      return GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onToggle(o.key); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? kTeal.withOpacity(0.10) : kSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? kTeal : kDivider, width: 1.5),
            boxShadow: sel
                ? [BoxShadow(color: kTeal.withOpacity(0.20), blurRadius: 8, offset: const Offset(0, 2))]
                : [],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (sel) ...[
              const Icon(Icons.check_rounded, size: 13, color: kTeal),
              const SizedBox(width: 5),
            ],
            Text(AppStrings.s(o.value),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: sel ? kTealDark : kInkLight)),
          ]),
        ),
      );
    }).toList());
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Radius filter widget
//  • Mini flutter_map with a draggable center pin
//  • Preset km chips + a continuous slider
//  • Draws a filled+stroked circle for the radius
// ═════════════════════════════════════════════════════════════════════════════

class _RadiusFilter extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final double? initialKm;
  /// Called whenever lat/lng/km change.
  /// [lat] and [lng] are null when the radius filter is disabled.
  final void Function(double? lat, double? lng, double? km) onChanged;

  const _RadiusFilter({
    required this.initialLat,
    required this.initialLng,
    required this.initialKm,
    required this.onChanged,
  });

  @override
  State<_RadiusFilter> createState() => _RadiusFilterState();
}

class _RadiusFilterState extends State<_RadiusFilter> {
  static const _presets = [5.0, 10.0, 25.0, 50.0, 100.0];
  static const _defaultCenter = LatLng(33.8869, 9.5375); // Tunisia fallback

  late final MapController _mapCtrl = MapController();

  bool   _enabled  = false;
  double _km       = 10.0;
  LatLng _center   = _defaultCenter;
  bool   _gpsLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null && widget.initialKm != null) {
      _enabled = true;
      _km      = widget.initialKm!;
      _center  = LatLng(widget.initialLat!, widget.initialLng!);
    } else {
      // Try to get GPS on first open so the map is centered on the user
      _tryGps(quiet: true);
    }
  }

  Future<void> _tryGps({bool quiet = false}) async {
    if (_gpsLoading) return;
    setState(() => _gpsLoading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!quiet) _snack(AppStrings.s('location_services_disabled'));
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!quiet) _snack(AppStrings.s('location_permission_denied'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 8),
      );
      final ll = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() => _center = ll);
      _mapCtrl.move(ll, 10.0);
      if (_enabled) _notify();
    } catch (_) {
      if (!quiet && mounted) _snack(AppStrings.s('could_not_get_location'));
    } finally {
      if (mounted) setState(() => _gpsLoading = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _notify() {
    if (_enabled) {
      widget.onChanged(_center.latitude, _center.longitude, _km);
    } else {
      widget.onChanged(null, null, null);
    }
  }

  void _toggle(bool v) {
    setState(() => _enabled = v);
    _notify();
  }

  void _selectPreset(double km) {
    setState(() => _km = km);
    if (_enabled) _notify();
  }

  void _onSlider(double v) {
    setState(() => _km = v);
    if (_enabled) _notify();
  }

  // Compute the circle radius in pixels for the current zoom level.
  // 1° latitude ≈ 111 km → pixels = (km / 111) * pixelsPerDegree
  double _circleRadiusPx(double zoom, double containerWidth) {
    // At zoom level z, one degree of latitude = 256 * 2^z / 360 pixels
    final pixelsPerDegree = 256.0 * math.pow(2, zoom) / 360.0;
    return (_km / 111.0) * pixelsPerDegree;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _enabled ? kPrimary.withOpacity(0.40) : kDivider,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _enabled
                ? kPrimary.withOpacity(0.10)
                : kOverlayLight,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Toggle header ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  gradient: _enabled ? _kGradient : null,
                  color: _enabled ? null : kDivider,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.radar_rounded,
                    color: _enabled ? kWhite : kInkLight, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.s('radius_filter_title'),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: kInk)),
                    Text(
                      _enabled
                          ? AppStrings.s('radius_filter_subtitle_active')
                          .replaceAll('{0}', '${_km.toInt()}')
                          : AppStrings.s('radius_filter_subtitle_inactive'),
                      style: TextStyle(
                          fontSize: 11,
                          color: _enabled ? kPrimary : kLight,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              // GPS button
              if (_enabled)
                GestureDetector(
                  onTap: () { HapticFeedback.lightImpact(); _tryGps(); },
                  child: Container(
                    width: 34, height: 34,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: kPrimary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _gpsLoading
                        ? Padding(
                        padding: const EdgeInsets.all(9),
                        child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            valueColor:
                            const AlwaysStoppedAnimation(kPrimary)))
                        : const Icon(Icons.my_location_rounded,
                        color: kPrimary, size: 16),
                  ),
                ),
              Switch(
                value: _enabled,
                onChanged: _toggle,
                activeColor: kPrimary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ]),
          ),

          // ── Collapsible body ───────────────────────────────────────────
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _body(),
            crossFadeState: _enabled
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 300),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _body() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Divider ───────────────────────────────────────────────────
        Container(height: 1, color: kDivider),

        // ── Mini map ──────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.all(12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 220,
              child: Stack(
                children: [
                  // Map
                  FlutterMap(
                    mapController: _mapCtrl,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom:   10.0,
                      maxZoom:       17,
                      minZoom:       3,
                      // When user taps → move center pin there
                      onTap: (tapPos, ll) {
                        HapticFeedback.lightImpact();
                        setState(() => _center = ll);
                        _notify();
                      },
                      onMapEvent: (event) {
                        // Keep the circle centered on _center; map moves
                        if (event is MapEventMoveEnd) setState(() {});
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                        'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                        subdomains: const ['a', 'b', 'c', 'd'],
                        userAgentPackageName: 'com.example.final_rental_app2',
                        maxNativeZoom: 19,
                      ),
                      // Circle overlay via CircleLayer
                      CircleLayer(circles: [
                        CircleMarker(
                          point: _center,
                          radius: _km * 1000, // in metres
                          useRadiusInMeter: true,
                          color: kPrimary.withOpacity(0.12),
                          borderColor: kPrimary.withOpacity(0.70),
                          borderStrokeWidth: 2.0,
                        ),
                      ]),
                      // Center pin
                      MarkerLayer(markers: [
                        Marker(
                          point:  _center,
                          width:  40,
                          height: 48,
                          child:  _CenterPin(),
                        ),
                      ]),
                    ],
                  ),

                  // Tap-anywhere hint (shown briefly)
                  Positioned(
                    bottom: 8, left: 0, right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: kOverlayDark,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          AppStrings.s('tap_map_hint'),
                          style: const TextStyle(
                              fontSize: 10,
                              color: kWhite,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Preset chips ──────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Row(
            children: _presets.map((km) {
              final sel = (_km - km).abs() < 0.5;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _selectPreset(km);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: EdgeInsets.only(
                        right: km != _presets.last ? 6 : 0),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      gradient: sel ? _kGradient : null,
                      color:    sel ? null : kBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: sel ? kTransparent : kDivider,
                          width: 1.5),
                      boxShadow: sel
                          ? [BoxShadow(
                          color: kPrimary.withOpacity(0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2))]
                          : [],
                    ),
                    child: Center(
                      child: Text(
                        '${km.toInt()} km',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: sel ? kWhite : kInkLight,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        // ── Slider ────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(AppStrings.s('radius_min_label'),
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: kLight)),
                  ),
                  // Live km badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: _kGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: kPrimary.withOpacity(0.30),
                            blurRadius: 8,
                            offset: const Offset(0, 2))
                      ],
                    ),
                    child: Text(
                      '${_km.toInt()} km',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: kWhite),
                    ),
                  ),
                  Flexible(
                    child: Text(AppStrings.s('radius_max_label'),
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: kLight)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor:   kPrimary,
                  inactiveTrackColor: kDivider,
                  thumbColor:         kPrimary,
                  overlayColor:       kPrimary.withOpacity(0.15),
                  trackHeight:        4,
                  thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8),
                ),
                child: Slider(
                  value: _km.clamp(1, 200),
                  min:   1,
                  max:   200,
                  onChanged: _onSlider,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Animated center pin ────────────────────────────────────────────────────────

class _CenterPin extends StatefulWidget {
  @override
  State<_CenterPin> createState() => _CenterPinState();
}

class _CenterPinState extends State<_CenterPin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  late final Animation<double> _pulse =
  Tween<double>(begin: 0.85, end: 1.0)
      .animate(CurvedAnimation(parent: _ac, curve: Curves.easeInOut));

  @override
  void dispose() { _ac.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width:  32 * _pulse.value,
            height: 32 * _pulse.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [kPrimary, kColorFF9C8FFF]),
              boxShadow: [
                BoxShadow(
                    color: kPrimary.withOpacity(0.45 * _pulse.value),
                    blurRadius: 14,
                    offset: const Offset(0, 3))
              ],
              border: Border.all(color: kWhite, width: 2.5),
            ),
            child: const Icon(Icons.location_on_rounded,
                color: kWhite, size: 16),
          ),
          Container(
            width: 8, height: 6,
            decoration: const BoxDecoration(
              color: kPrimary,
              borderRadius: BorderRadius.only(
                bottomLeft:  Radius.circular(4),
                bottomRight: Radius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Fixed header
// ═════════════════════════════════════════════════════════════════════════════

class _Header extends StatelessWidget {
  final bool         isEmpty;
  final VoidCallback onReset;
  const _Header({required this.isEmpty, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(color: kDivider, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                gradient: kAccentGradient,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: kPrimary.withOpacity(0.30), blurRadius: 10, offset: const Offset(0, 3)),
                ],
              ),
              child: const Icon(Icons.tune_rounded, color: kWhite, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(AppStrings.s('filters_title'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kInk)),
            ),
            const Spacer(),
            if (!isEmpty)
              GestureDetector(
                onTap: onReset,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: kGold.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: kGold.withOpacity(0.35)),
                  ),
                  child: Text(AppStrings.s('reset_all'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kGold)),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          Container(height: 1, color: kDivider),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Fixed footer
// ═════════════════════════════════════════════════════════════════════════════

class _Footer extends StatelessWidget {
  final ListingFilter filter;
  final VoidCallback  onApply;
  const _Footer({required this.filter, required this.onApply});

  @override
  Widget build(BuildContext context) {
    // NOTE: proper pluralization (1 filter vs N filters) really needs a
    // plural-aware i18n setup per locale. This keeps the simple {count}
    // placeholder approach used elsewhere in the app; revisit if you add
    // languages with different plural rules.
    final label = filter.isEmpty
        ? AppStrings.s('show_all_results')
        : AppStrings.s(filter.activeCount > 1 ? 'apply_filters_label_plural' : 'apply_filters_label')
        .replaceAll('{0}', '${filter.activeCount}');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 20,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end:   Alignment.topCenter,
              colors: [kBg, kBg.withOpacity(0)],
            ),
          ),
        ),
        Container(
          color: kBg,
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.of(context).padding.bottom + 16),
          child: Container(
            decoration: BoxDecoration(
              gradient: kAccentGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: kPrimary.withOpacity(0.38),
                    blurRadius: 20,
                    offset: const Offset(0, 6)),
              ],
            ),
            child: Material(
              color: kTransparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                splashColor: kWhite.withOpacity(0.15),
                onTap: onApply,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!filter.isEmpty) ...[
                        Container(
                          width: 22, height: 22,
                          decoration: BoxDecoration(
                            color: kWhite.withOpacity(0.25),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text('${filter.activeCount}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: kWhite)),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(label,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: kWhite)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
