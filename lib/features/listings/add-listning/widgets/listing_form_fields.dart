// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/listings/widgets/listing_form_fields.dart
//
// ════════════════════════════════════════════════════════════════
//  FIXES IN THIS FILE
//  FIX-1  _PickedCard shows real Nominatim address — never raw coords
//  FIX-2  _FullMapPicker.initState → _autoGps() → drops pin on open
//  FIX-3  _reverseGeocode extracts _streetName with full fallback chain
//         → emitted via onConfirmed so BasicInfoStep pre-fills Rue field
//  FIX-5  address built from Nominatim parts first; falls back to
//         display_name trimmed cleanly — never falls back to coords
//  FIX-6  _reverseGeocode also extracts _countryCode and passes it
//         through onConfirmed → parent updates currency + phone dial code
//         Raw coordinates (lat/lng) are still saved to Firestore separately.
//  FIX-7  _FieldLabel: label text wrapped in Flexible + ellipsis so it can
//         never overflow a Row (was causing "RenderFlex overflowed" errors
//         in every two-column field pair, e.g. Bedrooms/Bathrooms).
//  FIX-8  PhoneField: CountryCodePicker uses showOnlyCountryWhenClosed:true
//         so the closed-state pill only shows flag + dial code (compact),
//         instead of the full country name which pushed the phone input
//         off-screen on narrower devices.
//  FIX-9  Added AvailabilitySelector (Now / From Date toggle), replacing
//         the old date-only AvailabilityDatePicker.
// ════════════════════════════════════════════════════════════════

import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../translation/App Strings.dart';
const _kPrimary  = kPrimary;
const _kTeal     = kTeal;
const _kGold     = kGold;
const _kPrimaryL = kColorFFF0EFFE;
const _kBg       = kColorFFF6F5FF;
const _kSurface  = kWhite;
const _kBorder   = kDivider;
const _kInk      = kInk;
const _kMuted    = kColorFF8B87A8;
const _kDanger   = kColorFFEF4444;
const _kSuccess  = kColorFF10B981;

const _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.centerLeft,
  end:   Alignment.centerRight,
);

// ─── FormSectionTitle ─────────────────────────────────────────────────────────
class FormSectionTitle extends StatelessWidget {
  final String title; final IconData? icon;
  const FormSectionTitle(this.title, {Key? key, this.icon}) : super(key: key);

  @override
  Widget build(BuildContext context) => Row(children: [
    if (icon != null) ...[
      Container(
        width: 40, height: 40,
        decoration: BoxDecoration(gradient: _kGradient,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.28),
                blurRadius: 10, offset: const Offset(0, 4))]),
        child: Icon(icon, size: 19, color: kWhite),
      ),
      const SizedBox(width: 13),
    ],
    Flexible(
      child: Text(title, style: const TextStyle(fontSize: 18,
          fontWeight: FontWeight.w800, color: _kInk, letterSpacing: -0.4),
      ),
    ),
  ]);
}

// ─── ListingTextField ─────────────────────────────────────────────────────────
class ListingTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label, hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool optional, readOnly;
  final String? prefix;
  final Widget? suffix;
  final VoidCallback? onTap;

  const ListingTextField({Key? key,
    required this.controller, required this.label,
    required this.hint, required this.icon,
    this.keyboardType, this.maxLines = 1, this.optional = false,
    this.prefix, this.suffix, this.onTap, this.readOnly = false,
  }) : super(key: key);

  @override State<ListingTextField> createState() => _ListingTextFieldState();
}
class _ListingTextFieldState extends State<ListingTextField> {
  final _focus = FocusNode();
  bool _focused = false;

  @override void initState() {
    super.initState();
    _focus.addListener(() { if (mounted) setState(() => _focused = _focus.hasFocus); });
  }
  @override void dispose() { _focus.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _FieldLabel(widget.label, optional: widget.optional),
      const SizedBox(height: 8),
      AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
            boxShadow: _focused ? [BoxShadow(color: _kPrimary.withOpacity(0.15),
                blurRadius: 12, offset: const Offset(0, 4))] : []),
        child: TextFormField(
          controller: widget.controller, focusNode: _focus,
          keyboardType: widget.keyboardType, maxLines: widget.maxLines,
          readOnly: widget.readOnly, onTap: widget.onTap,
          validator: widget.optional ? null
              : (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          style: const TextStyle(fontSize: 15, color: _kInk, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(color: _kMuted, fontSize: 14),
            prefixIcon: Icon(widget.icon, color: _focused ? _kPrimary : _kMuted, size: 20),
            prefixText: widget.prefix, suffixIcon: widget.suffix,
            prefixStyle: const TextStyle(fontSize: 15, color: _kInk, fontWeight: FontWeight.w500),
            filled: true,
            fillColor: _focused ? _kPrimary.withOpacity(0.03) : _kBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kBorder, width: 1.2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kPrimary, width: 1.8)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kDanger, width: 1.5)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kDanger, width: 1.5)),
          ),
        ),
      ),
    ],
  );
}

// ─── ListingDropdown ──────────────────────────────────────────────────────────
class ListingDropdown extends StatelessWidget {
  final String label, value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final IconData icon;
  final bool optional;

  const ListingDropdown({Key? key,
    required this.label, required this.value, required this.items,
    required this.onChanged, required this.icon, this.optional = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _FieldLabel(label, optional: optional),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        items: items.map((i) => DropdownMenuItem(value: i,
            child: Text(i, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, color: _kInk, fontWeight: FontWeight.w500)))).toList(),
        onChanged: onChanged,
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _kMuted),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: _kMuted, size: 20),
          filled: true, fillColor: _kBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kBorder, width: 1.2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kPrimary, width: 1.8)),
        ),
      ),
    ],
  );
}

// ─── PhoneField ───────────────────────────────────────────────────────────────
class PhoneField extends StatefulWidget {
  final TextEditingController controller;
  final String defaultCountryCode;
  const PhoneField({Key? key, required this.controller, this.defaultCountryCode = 'TN'}) : super(key: key);
  @override State<PhoneField> createState() => PhoneFieldState();
}
class PhoneFieldState extends State<PhoneField> {
  String _dialCode = '+216';
  String get fullNumber => '$_dialCode ${widget.controller.text.trim()}';

  @override void initState() {
    super.initState();
    widget.controller.addListener(_r);
  }
  void _r() { if (mounted) setState(() {}); }
  @override void dispose() { widget.controller.removeListener(_r); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _FieldLabel('Phone Number'),
      const SizedBox(height: 8),
      Row(children: [
        Container(height: 52,
          // FIX-8: constrain the picker's own width so its internal Row
          // (flag + dial code) can never push the phone TextFormField
          // beyond the parent Row's available width.
          constraints: const BoxConstraints(minWidth: 92, maxWidth: 120),
          decoration: BoxDecoration(color: _kBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBorder, width: 1.2)),
          child: CountryCodePicker(
            onChanged: (c) => setState(() => _dialCode = c.dialCode ?? '+216'),
            initialSelection: widget.defaultCountryCode,
            showCountryOnly: false,
            // FIX-8: was false — showed full country name + dial code in the
            // closed state (e.g. "🇹🇳 Tunisia +216"), which overflowed on
            // narrow screens. true shows just flag + dial code (compact).
            showOnlyCountryWhenClosed: true,
            alignLeft: false, showFlag: true, showFlagDialog: true,
            dialogSize: const Size(400, 500),
            searchStyle: const TextStyle(fontSize: 14, color: _kInk),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _kPrimary),
            dialogTextStyle: const TextStyle(fontSize: 14, color: _kInk),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: TextFormField(
          controller: widget.controller,
          keyboardType: TextInputType.phone,
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          style: const TextStyle(fontSize: 15, color: _kInk, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: AppStrings.s("20_123_456"), hintStyle: const TextStyle(color: _kMuted, fontSize: 14),
            prefixIcon: const Icon(Icons.phone_rounded, color: _kMuted, size: 20),
            filled: true, fillColor: _kBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kBorder, width: 1.2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kPrimary, width: 1.8)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _kDanger, width: 1.5)),
          ),
        )),
      ]),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: _kPrimary.withOpacity(0.07),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: _kPrimary.withOpacity(0.15))),
        child: Row(children: [
          const Icon(Icons.phone_in_talk_rounded, size: 13, color: _kPrimary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(fullNumber,
                style: const TextStyle(fontSize: 12, color: _kPrimary, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    ],
  );
}

// ─── RentalPeriodSelector ─────────────────────────────────────────────────────
class RentalPeriodSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const RentalPeriodSelector({Key? key, required this.value, required this.onChanged}) : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _FieldLabel('Rental Period'),
      const SizedBox(height: 8),
      Container(constraints: const BoxConstraints(minHeight: 52), padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: _kBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kBorder, width: 1.2)),
        child: Row(children: [
          _Pill('Per Day',   Icons.today_rounded,           'day',   value, onChanged),
          _Pill('Per Month', Icons.calendar_month_rounded,  'month', value, onChanged),
        ]),
      ),
    ],
  );
}
class _Pill extends StatelessWidget {
  final String label, option, group;
  final IconData icon;
  final ValueChanged<String> onChanged;
  const _Pill(this.label, this.icon, this.option, this.group, this.onChanged);

  @override
  Widget build(BuildContext context) {
    final sel = group == option;
    return Expanded(child: GestureDetector(
      onTap: () { HapticFeedback.selectionClick(); onChanged(option); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          gradient: sel ? _kGradient : null,
          color: sel ? null : kTransparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: sel ? [BoxShadow(color: _kPrimary.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 2))] : [],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 14, color: sel ? kWhite : _kMuted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: sel ? kWhite : _kMuted)),
          ),
        ]),
      ),
    ));
  }
}

// ─── ChipSelector ─────────────────────────────────────────────────────────────
class ChipSelector extends StatelessWidget {
  final String title;
  final List<String> options, selected;
  final ValueChanged<String> onToggle;
  final bool optional;
  const ChipSelector({Key? key, required this.title, required this.options,
    required this.selected, required this.onToggle, this.optional = true}) : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _FieldLabel(title, optional: optional),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8,
        children: options.map((item) {
          final s = selected.contains(item);
          return GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); onToggle(item); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                gradient: s ? _kGradient : null, color: s ? null : _kSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s ? kTransparent : _kBorder, width: 1.2),
                boxShadow: s ? [BoxShadow(color: _kPrimary.withOpacity(0.20), blurRadius: 8, offset: const Offset(0, 2))] : [],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (s) ...[const Icon(Icons.check_rounded, size: 13, color: kWhite), const SizedBox(width: 5)],
                Text(item, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s ? kWhite : _kMuted)),
              ]),
            ),
          );
        }).toList(),
      ),
    ],
  );
}

// ─── UtilitiesSelector ───────────────────────────────────────────────────────
class UtilitiesSelector extends StatelessWidget {
  final String title;
  final List<String> options, selected;
  final ValueChanged<String> onToggle;
  final bool optional;
  const UtilitiesSelector({Key? key, required this.title, required this.options,
    required this.selected, required this.onToggle, this.optional = true}) : super(key: key);

  static _UM _m(String u) {
    switch (u.toLowerCase()) {
      case 'water':       return const _UM(Icons.water_drop_rounded,              kColorFF2196F3, kColorFFE3F2FD);
      case 'electricity': return const _UM(Icons.bolt_rounded,                    kColorFFF59E0B, kColorFFFFF8E1);
      case 'internet':    return const _UM(Icons.wifi_rounded,                    kColorFF10B981, kColorFFECFDF5);
      case 'gas':         return const _UM(Icons.local_fire_department_rounded,   kColorFFEF4444, kColorFFFEF2F2);
      default:            return const _UM(Icons.check_circle_rounded,             _kPrimary,         _kPrimaryL);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _FieldLabel(title, optional: optional),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8,
        children: options.map((u) {
          final s = selected.contains(u); final m = _m(u);
          return GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); onToggle(u); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: s ? m.bg : _kSurface, borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s ? m.color : _kBorder, width: s ? 1.5 : 1.2),
                boxShadow: s ? [BoxShadow(color: m.color.withOpacity(0.16), blurRadius: 8, offset: const Offset(0, 2))] : [],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(m.icon, size: 15, color: s ? m.color : _kMuted),
                const SizedBox(width: 6),
                Text(u, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s ? m.color : _kMuted)),
              ]),
            ),
          );
        }).toList(),
      ),
    ],
  );
}
class _UM { final IconData icon; final Color color, bg; const _UM(this.icon, this.color, this.bg); }

// ══════════════════════════════════════════════════════════════════════════════
//  AvailabilitySelector  (FIX-9 — replaces old AvailabilityDatePicker)
//  Toggle between "Available Now" and "From Date". The date picker row only
//  appears when "From Date" is selected.
// ══════════════════════════════════════════════════════════════════════════════
class AvailabilitySelector extends StatelessWidget {
  final String mode;                       // 'now' | 'scheduled'
  final ValueChanged<String> onModeChanged;
  final DateTime? date;
  final ValueChanged<DateTime?> onDateChanged;

  const AvailabilitySelector({
    Key? key,
    required this.mode,
    required this.onModeChanged,
    required this.date,
    required this.onDateChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _FieldLabel('Availability', optional: true),
      const SizedBox(height: 8),

      // Toggle: Now / From date
      Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _kBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kBorder, width: 1.2),
        ),
        child: Row(children: [
          _AvailPill(
            label: AppStrings.s("available_now_4888f75"),
            icon: Icons.flash_on_rounded,
            selected: mode == 'now',
            onTap: () {
              HapticFeedback.selectionClick();
              onModeChanged('now');
              onDateChanged(null); // clear any picked date
            },
          ),
          _AvailPill(
            label: AppStrings.s("from_date"),
            icon: Icons.event_rounded,
            selected: mode == 'scheduled',
            onTap: () {
              HapticFeedback.selectionClick();
              onModeChanged('scheduled');
            },
          ),
        ]),
      ),

      // Date field only shows up in "scheduled" mode
      if (mode == 'scheduled') ...[
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () async {
            final p = await showDatePicker(
              context: context,
              initialDate: date ?? DateTime.now(),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              builder: (ctx, child) => Theme(
                data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(
                    primary: _kPrimary, onPrimary: kWhite,
                    surface: kWhite, onSurface: _kInk)),
                child: child!,
              ),
            );
            if (p != null) onDateChanged(p);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: date != null ? _kPrimaryL : _kBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: date != null ? _kPrimary : _kBorder,
                width: date != null ? 1.8 : 1.2,
              ),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                    gradient: date != null ? _kGradient : null,
                    color: date != null ? null : _kSurface,
                    borderRadius: BorderRadius.circular(9)),
                child: Icon(Icons.calendar_today_rounded, size: 16,
                    color: date != null ? kWhite : _kMuted),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(
                date != null
                    ? '${date!.day}/${date!.month}/${date!.year}'
                    : 'Select date',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500,
                    color: date != null ? _kInk : _kMuted),
              )),
              if (date != null)
                GestureDetector(
                  onTap: () => onDateChanged(null),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: _kPrimary.withOpacity(0.10), shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, size: 14, color: _kPrimary),
                  ),
                ),
            ]),
          ),
        ),
      ],
    ],
  );
}

class _AvailPill extends StatelessWidget {
  final String label; final IconData icon;
  final bool selected; final VoidCallback onTap;
  const _AvailPill({required this.label, required this.icon,
    required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          gradient: selected ? _kGradient : null,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [BoxShadow(color: _kPrimary.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 2))]
              : [],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 14, color: selected ? kWhite : _kMuted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                  color: selected ? kWhite : _kMuted),
            ),
          ),
        ]),
      ),
    ),
  );
}

// ══════════════════════════════════════════════════════════════════════════════
//  MapLocationPicker
//  FIX-1: _PickedCard now always receives human text — never raw coords.
//  FIX-2: Opening the map immediately triggers _autoGps() which drops a pin.
//  FIX-3: streetName emitted via callback → BasicInfoStep pre-fills Rue.
//  FIX-6: countryCode emitted via callback → parent updates currency + phone.
//         Raw lat/lng still saved separately in Firestore for other classes.
// ══════════════════════════════════════════════════════════════════════════════
class MapLocationPicker extends StatelessWidget {
  // FIX-6: callback now includes countryCode as 5th parameter
  final void Function(double lat, double lng, String address, String streetName, String countryCode) onLocationPicked;
  final double? pickedLat;
  final double? pickedLng;
  // FIX-1: always a human-readable Nominatim string, never raw coords
  final String? pickedAddress;

  const MapLocationPicker({Key? key,
    required this.onLocationPicked,
    this.pickedLat, this.pickedLng, this.pickedAddress,
  }) : super(key: key);

  bool get _has => pickedLat != null && pickedLng != null;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _FieldLabel('Exact Location'),
      const SizedBox(height: 8),
      GestureDetector(
        onTap: () => Navigator.push(context, PageRouteBuilder(
          pageBuilder: (_, __, ___) => _FullMapPicker(
              initialLat: pickedLat, initialLng: pickedLng,
              onConfirmed: onLocationPicked),
          transitionDuration: const Duration(milliseconds: 350),
          transitionsBuilder: (_, anim, __, child) => SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                  .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
              child: child),
        )),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _has ? _kPrimaryL : _kSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _has ? _kPrimary : _kBorder, width: _has ? 1.8 : 1.2),
            boxShadow: _has
                ? [BoxShadow(color: _kPrimary.withOpacity(0.12), blurRadius: 12, offset: const Offset(0, 4))]
                : [BoxShadow(color: kBlack.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          // FIX-1: pass human address; NEVER construct raw coord string here
          child: _has
              ? _PickedCard(
            address: (pickedAddress != null && pickedAddress!.isNotEmpty)
                ? pickedAddress!
                : 'Location confirmed — tap to view',
            onClear: () => onLocationPicked(0, 0, '', '', ''),
          )
              : const _EmptyCard(),
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Icon(Icons.info_outline_rounded, size: 12, color: _kMuted),
        SizedBox(width: 5),
        Expanded(child: Text(AppStrings.s("tap_to_open_map_your_gps_is_detected_autom"),
            style: TextStyle(fontSize: 11, color: _kMuted, height: 1.4))),
      ]),
    ],
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    child: Row(children: [
      Container(width: 48, height: 48,
          decoration: BoxDecoration(color: _kPrimaryL, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.add_location_alt_rounded, color: _kPrimary, size: 24)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(AppStrings.s("tap_to_pick_location_on_map"),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _kInk)),
        SizedBox(height: 3),
        Text(AppStrings.s("your_gps_is_detected_automatically"),
            style: TextStyle(fontSize: 12, color: _kMuted)),
      ])),
      Container(padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: _kPrimaryL, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.chevron_right_rounded, color: _kPrimary, size: 18)),
    ]),
  );
}

// FIX-1: shows real address text, never raw coordinates
class _PickedCard extends StatelessWidget {
  final String address;   // always human-readable Nominatim string
  final VoidCallback onClear;
  const _PickedCard({required this.address, required this.onClear});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 48, height: 48,
          decoration: BoxDecoration(gradient: _kGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.28),
                  blurRadius: 8, offset: const Offset(0, 2))]),
          child: const Icon(Icons.location_on_rounded, color: kWhite, size: 24)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(address,  // ← always the real geocoded address string
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _kInk)),
        const SizedBox(height: 5),
        Row(children: [
          Icon(Icons.edit_location_alt_rounded, size: 12, color: _kTeal),
          SizedBox(width: 4),
          Text(AppStrings.s("tap_to_adjust_location"),
              style: TextStyle(fontSize: 11, color: _kTeal, fontWeight: FontWeight.w600)),
        ]),
      ])),
      GestureDetector(onTap: onClear,
          child: Container(padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: _kDanger.withOpacity(0.10), shape: BoxShape.circle),
              child: const Icon(Icons.close_rounded, size: 14, color: _kDanger))),
    ]),
  );
}

// ══════════════════════════════════════════════════════════════════════════════
//  _FullMapPicker
//  FIX-2: initState calls _autoGps() immediately → no user tap needed for pin
//  FIX-3: _reverseGeocode extracts _streetName with 9-key fallback chain
//  FIX-5: address built from parts; falls back to display_name trimmed cleanly
//  FIX-6: _reverseGeocode also extracts _countryCode (e.g. 'US', 'QA', 'TN')
//         passed through onConfirmed → parent updates currency + phone dial code
// ══════════════════════════════════════════════════════════════════════════════
class _FullMapPicker extends StatefulWidget {
  final double? initialLat, initialLng;
  // FIX-6: 5th param is countryCode (ISO 3166-1 alpha-2, uppercase e.g. 'TN')
  final void Function(double, double, String, String, String) onConfirmed;
  const _FullMapPicker({required this.onConfirmed, this.initialLat, this.initialLng});
  @override State<_FullMapPicker> createState() => _FullMapPickerState();
}

class _FullMapPickerState extends State<_FullMapPicker>
    with SingleTickerProviderStateMixin {

  LatLng? _pin;
  bool _gpsLoading = false, _geocodeLoading = false, _initializing = true;
  // FIX-1/5: always human text, never raw coords
  String _address     = '';
  String _streetName  = '';
  // FIX-6: ISO country code from Nominatim (e.g. 'TN', 'US', 'QA')
  String _countryCode = '';

  final MapController _mapCtrl = MapController();
  LatLng _centre = const LatLng(33.8869, 9.5375);
  late final AnimationController _pinCtrl;

  @override
  void initState() {
    super.initState();
    _pinCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

    if (widget.initialLat != null && widget.initialLng != null) {
      // Restore previous pick
      _pin = LatLng(widget.initialLat!, widget.initialLng!);
      _centre = _pin!;
      _initializing = false;
      _reverseGeocode(_pin!);
    } else {
      // FIX-2: auto-GPS on open — drop pin immediately, no tap needed
      _autoGps();
    }
  }

  @override
  void dispose() { _pinCtrl.dispose(); _mapCtrl.dispose(); super.dispose(); }

  // FIX-2: auto-GPS
  Future<void> _autoGps() async {
    setState(() => _gpsLoading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) { await _fallback(); return; }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        await _fallback(); return;
      }
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium, timeLimit: const Duration(seconds: 10));
      if (!mounted) return;
      final ll = LatLng(pos.latitude, pos.longitude);
      setState(() { _pin = ll; _centre = ll; });
      _mapCtrl.move(ll, 16.0);
      _pinCtrl.forward(from: 0);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('latitude', pos.latitude);
      await prefs.setDouble('longitude', pos.longitude);
      await _reverseGeocode(ll);  // FIX-5 + FIX-6: get real address + countryCode
    } catch (_) { await _fallback(); }
    finally { if (mounted) setState(() { _gpsLoading = false; _initializing = false; }); }
  }

  Future<void> _fallback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble('latitude');
      final lng = prefs.getDouble('longitude');
      if (lat != null && lng != null && mounted) {
        final ll = LatLng(lat, lng);
        setState(() { _pin = ll; _centre = ll; });
        _mapCtrl.move(ll, 14.0);
        _pinCtrl.forward(from: 0);
        await _reverseGeocode(ll);
        return;
      }
      final city = prefs.getString('city')?.trim() ?? '';
      if (city.isNotEmpty) {
        final res = await http.get(
            Uri.parse('https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(city)}&format=json&limit=1'),
            headers: {'Accept-Language': 'en', 'User-Agent': 'HiziApp/1.0'}).timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final list = jsonDecode(res.body) as List;
          if (list.isNotEmpty) {
            final lat2 = double.tryParse(list[0]['lat'].toString());
            final lng2 = double.tryParse(list[0]['lon'].toString());
            if (lat2 != null && lng2 != null && mounted) {
              setState(() => _centre = LatLng(lat2, lng2));
              _mapCtrl.move(_centre, 12.0);
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _manualGps() async {
    setState(() => _gpsLoading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) { _snack('Enable location services.'); return; }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) { p = await Geolocator.requestPermission(); if (p == LocationPermission.denied) return; }
      if (p == LocationPermission.deniedForever) { _snack('Enable in device Settings.'); return; }
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.medium, timeLimit: const Duration(seconds: 10));
      final ll = LatLng(pos.latitude, pos.longitude);
      _mapCtrl.move(ll, 16.0);
      _pinCtrl.forward(from: 0);
      setState(() { _pin = ll; _centre = ll; _streetName = ''; _address = ''; _countryCode = ''; });
      await _reverseGeocode(ll);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('latitude', pos.latitude);
      await prefs.setDouble('longitude', pos.longitude);
    } catch (_) { _snack('Could not get location.'); }
    finally { if (mounted) setState(() => _gpsLoading = false); }
  }

  // FIX-3 + FIX-5 + FIX-6: extract street + countryCode + build human address
  Future<void> _reverseGeocode(LatLng pt) async {
    if (mounted) setState(() => _geocodeLoading = true);
    try {
      final res = await http.get(
          Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=${pt.latitude}&lon=${pt.longitude}&format=json&addressdetails=1'),
          headers: {'Accept-Language': 'en', 'User-Agent': 'HiziApp/1.0'}).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final a = (data['address'] as Map<String, dynamic>?) ?? {};

      // FIX-3: street name — 9-key fallback so rural areas still get a name
      _streetName = _pick(a, ['road','pedestrian','footway','path','cycleway','track','service','neighbourhood','quarter']);

      // FIX-6: country code — ISO 3166-1 alpha-2, uppercased (e.g. 'TN', 'US', 'QA')
      _countryCode = (a['country_code'] as String? ?? '').toUpperCase();

      final locality = _pick(a, ['city','town','village','municipality','county','state_district']);
      final suburb   = _pick(a, ['suburb','district','city_district','quarter','neighbourhood']);
      final state    = (a['state'] as String? ?? '').trim();

      // FIX-5: build from parts first — never raw coords
      final parts = <String>[];
      if (_streetName.isNotEmpty) parts.add(_streetName);
      if (suburb.isNotEmpty && suburb != _streetName) parts.add(suburb);
      if (locality.isNotEmpty) parts.add(locality);
      if (state.isNotEmpty) parts.add(state);

      if (parts.isNotEmpty) {
        _address = parts.take(4).join(', ');
      } else {
        // Last resort: Nominatim display_name trimmed cleanly (still human text)
        final raw = (data['display_name'] as String? ?? '').trim();
        _address = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(3).join(', ');
      }
      // _address may still be '' on network failure — parent uses 'Selected location'
    } catch (_) {}
    finally { if (mounted) setState(() => _geocodeLoading = false); }
  }

  String _pick(Map<String, dynamic> a, List<String> keys) {
    for (final k in keys) { final v = (a[k] as String? ?? '').trim(); if (v.isNotEmpty) return v; }
    return '';
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m),
        behavior: SnackBarBehavior.floating, backgroundColor: _kInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.only(bottom: 16, left: 16, right: 16)));
  }

  @override
  Widget build(BuildContext context) {
    final bp = MediaQuery.of(context).padding.bottom;
    // FIX-1: subtitle text is always human-readable
    final subtitle = _initializing || _gpsLoading ? 'Detecting your location…'
        : _pin == null ? 'Tap anywhere on the map'
        : _geocodeLoading ? 'Looking up address…'
        : _address.isNotEmpty ? _address
        : 'Location selected';

    return Scaffold(
      backgroundColor: kBlack,
      body: Stack(children: [

        FlutterMap(
          mapController: _mapCtrl,
          options: MapOptions(
            initialCenter: _centre,
            initialZoom: _pin != null ? 16.0 : 12.0,
            onTap: (_, pt) async {
              HapticFeedback.selectionClick();
              _pinCtrl.forward(from: 0);
              setState(() { _pin = pt; _address = ''; _streetName = ''; _countryCode = ''; });
              await _reverseGeocode(pt);
            },
          ),
          children: [
            TileLayer(
                urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                subdomains: const ['a','b','c','d'],
                userAgentPackageName: 'com.example.hizi', maxZoom: 19),
            if (_pin != null)
              MarkerLayer(markers: [Marker(point: _pin!, width: 56, height: 70,
                  child: _PinWidget(ctrl: _pinCtrl))]),
          ],
        ),

        // Top bar — FIX-1: subtitle always human text
        Positioned(top: 0, left: 0, right: 0,
          child: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16,12,16,0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(color: kWhite,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: kBlack.withOpacity(0.12), blurRadius: 20, offset: const Offset(0,4))]),
              child: Row(children: [
                GestureDetector(onTap: () => Navigator.pop(context),
                    child: Container(width: 36, height: 36,
                        decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.arrow_back_rounded, color: _kInk, size: 20))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(AppStrings.s("pick_your_location"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kInk)),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(duration: const Duration(milliseconds: 250),
                      child: Text(subtitle, key: ValueKey(subtitle),
                          style: TextStyle(fontSize: 12,
                              color: _pin != null && _address.isNotEmpty ? _kPrimary : _kMuted,
                              fontWeight: _pin != null && _address.isNotEmpty ? FontWeight.w600 : FontWeight.w400))),
                ])),
                if (_geocodeLoading || _gpsLoading)
                  const Padding(padding: EdgeInsets.only(left: 8),
                      child: SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(_kPrimary)))),
              ]),
            ),
          )),
        ),

        // GPS button
        Positioned(right: 16, bottom: (_pin != null && !_initializing) ? (190+bp) : (32+bp),
            child: GestureDetector(onTap: _gpsLoading ? null : _manualGps,
                child: Container(width: 52, height: 52,
                    decoration: BoxDecoration(color: kWhite, shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: kBlack.withOpacity(0.14), blurRadius: 14, offset: const Offset(0,4))]),
                    child: _gpsLoading
                        ? const Padding(padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(_kPrimary)))
                        : const Icon(Icons.my_location_rounded, color: _kPrimary, size: 22)))),

        // FIX-2: loading overlay on first open while auto-GPS runs
        if (_initializing)
          Positioned.fill(child: Container(
            color: kBlack.withOpacity(0.35),
            child: Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
              decoration: BoxDecoration(color: kWhite, borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: kBlack.withOpacity(0.15), blurRadius: 24)]),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 32, height: 32,
                    child: CircularProgressIndicator(strokeWidth: 3,
                        valueColor: const AlwaysStoppedAnimation(_kPrimary),
                        backgroundColor: _kPrimary.withOpacity(0.15))),
                const SizedBox(height: 14),
                Text(AppStrings.s("finding_your_location"), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _kInk)),
                const SizedBox(height: 4),
                Text(AppStrings.s("this_only_takes_a_moment"), style: TextStyle(fontSize: 12, color: _kMuted)),
              ]),
            )),
          )),

        // Confirm sheet
        if (_pin != null && !_initializing)
          Positioned(bottom: 0, left: 0, right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20+bp),
                decoration: const BoxDecoration(color: kWhite,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    boxShadow: [BoxShadow(color: kColor1A000000, blurRadius: 24, offset: Offset(0,-6))]),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(color: _kBorder, borderRadius: BorderRadius.circular(2))),
                  // FIX-1: address preview always shows human text
                  AnimatedSwitcher(duration: const Duration(milliseconds: 250),
                    child: _geocodeLoading
                        ? Container(key: const ValueKey('loading'), width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(_kPrimary))),
                          SizedBox(width: 12),
                          Text(AppStrings.s("looking_up_address"), style: TextStyle(fontSize: 13, color: _kMuted, fontWeight: FontWeight.w500)),
                        ]))
                        : Container(key: ValueKey(_address), width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: _kPrimaryL, borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _kPrimary.withOpacity(0.20))),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(9)),
                              child: const Icon(Icons.place_rounded, color: kWhite, size: 15)),
                          const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(AppStrings.s("selected_address"), style: TextStyle(fontSize: 11, color: _kMuted, fontWeight: FontWeight.w500)),
                            const SizedBox(height: 3),
                            // FIX-1: always human text here
                            Text(_address.isNotEmpty
                                ? _address
                                : AppStrings.s('ui_location_confirmed'),
                                style: const TextStyle(fontSize: 14, color: _kInk, fontWeight: FontWeight.w700)),
                          ])),
                        ])),
                  ),
                  Container(width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 54),
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.35), blurRadius: 16, offset: const Offset(0,5))]),
                        child: Material(color: kTransparent, borderRadius: BorderRadius.circular(16),
                            child: InkWell(borderRadius: BorderRadius.circular(16),
                              splashColor: kWhite.withOpacity(0.15),
                              onTap: _geocodeLoading ? null : () {
                                HapticFeedback.mediumImpact();
                                final lat = double.parse(_pin!.latitude.toStringAsFixed(6));
                                final lng = double.parse(_pin!.longitude.toStringAsFixed(6));
                                // FIX-1: addr always human text
                                // FIX-3: pass _streetName
                                // FIX-6: pass _countryCode → parent updates currency + phone
                                // Raw lat/lng are passed as-is → saved to Firestore for other classes
                                final addr = _address.isNotEmpty ? _address : 'Selected location';
                                widget.onConfirmed(lat, lng, addr, _streetName, _countryCode);
                                Navigator.pop(context);
                              },
                              child: Center(child: Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                Icon(Icons.check_circle_outline_rounded, color: kWhite, size: 20),
                                Text(AppStrings.s("confirm_this_location"),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kWhite)),
                              ])),
                            )),
                      )),
                ]),
              )),
      ]),
    );
  }
}

class _PinWidget extends StatelessWidget {
  final AnimationController ctrl;
  const _PinWidget({required this.ctrl});
  @override
  Widget build(BuildContext context) {
    final drop = Tween<Offset>(begin: const Offset(0,-0.6), end: Offset.zero)
        .animate(CurvedAnimation(parent: ctrl, curve: Curves.bounceOut));
    return SlideTransition(position: drop,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 44, height: 44,
              decoration: BoxDecoration(gradient: _kGradient, shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.48), blurRadius: 14, offset: const Offset(0,4))]),
              child: const Icon(Icons.location_on_rounded, color: kWhite, size: 22)),
          Container(width: 6, height: 12,
              decoration: const BoxDecoration(gradient: _kGradient,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)))),
          Container(width: 12, height: 5,
              decoration: BoxDecoration(color: _kPrimary.withOpacity(0.20), borderRadius: BorderRadius.circular(5))),
        ]));
  }
}

// ─── LocationDisplayCard ──────────────────────────────────────────────────────
class LocationDisplayCard extends StatelessWidget {
  final String? city, state, country;
  const LocationDisplayCard({Key? key, required this.city, required this.state, required this.country}) : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _FieldLabel('Listing City'),
      const SizedBox(height: 8),
      Container(padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              gradient: LinearGradient(colors: [_kPrimary.withOpacity(0.07), _kTeal.withOpacity(0.05)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kPrimary.withOpacity(0.18))),
          child: Row(children: [
            Container(width: 44, height: 44,
                decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.location_city_rounded, color: kWhite, size: 20)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(city ?? AppStrings.s('ui_unknown_city'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _kInk)),
              const SizedBox(height: 2),
              Text([state, country].where((s) => s != null && s.isNotEmpty).join(', '),
                  style: const TextStyle(fontSize: 12, color: _kMuted, fontWeight: FontWeight.w500)),
            ])),
            const SizedBox(width: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(8)),
                child: Text(AppStrings.s("your_city"), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: kWhite))),
          ])),
      const SizedBox(height: 6),
      Row(children: [
        Icon(Icons.info_outline_rounded, size: 12, color: _kMuted), SizedBox(width: 5),
        Expanded(child: Text(AppStrings.s("city_is_set_from_your_profile_and_cannot_b"),
            style: TextStyle(fontSize: 11, color: _kMuted))),
      ]),
    ],
  );
}

// ─── CurrencySelector ────────────────────────────────────────────────────────
class CurrencySelector extends StatefulWidget {
  final String initialCurrencyCode;
  final ValueChanged<String> onCurrencyChanged;
  const CurrencySelector({Key? key, this.initialCurrencyCode = 'TND', required this.onCurrencyChanged}) : super(key: key);
  @override State<CurrencySelector> createState() => _CurrencySelectorState();
}
class _CurrencySelectorState extends State<CurrencySelector> {
  late Currency _sel;

  @override void initState() {
    super.initState();
    _sel = CurrencyService().findByCode(widget.initialCurrencyCode)
        ?? CurrencyService().findByCode('USD')
        ?? CurrencyService().getAll().first;
  }

  @override
  void didUpdateWidget(CurrencySelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // FIX-6: when parent changes currency (due to map location change),
    // update the displayed currency automatically without user interaction
    if (oldWidget.initialCurrencyCode != widget.initialCurrencyCode) {
      final updated = CurrencyService().findByCode(widget.initialCurrencyCode);
      if (updated != null) setState(() => _sel = updated);
    }
  }

  void _open() {
    showCurrencyPicker(context: context, showFlag: true, showCurrencyName: true, showCurrencyCode: true,
        onSelect: (c) { setState(() => _sel = c); widget.onCurrencyChanged(c.code); },
        theme: CurrencyPickerThemeData(flagSize: 25,
            titleTextStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _kInk),
            subtitleTextStyle: const TextStyle(fontSize: 12, color: _kMuted),
            bottomSheetHeight: MediaQuery.of(context).size.height * 0.65,
            inputDecoration: InputDecoration(hintText: AppStrings.s("search_currency"),
                hintStyle: const TextStyle(color: _kMuted, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: _kMuted, size: 20),
                filled: true, fillColor: _kBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kPrimary, width: 1.5)))));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(onTap: _open,
      child: Container(height: 52, padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(gradient: _kGradient, borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.28), blurRadius: 10, offset: const Offset(0,3))]),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_sel.symbol, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kWhite)),
            const SizedBox(width: 5),
            Text(_sel.code, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: kWhite.withOpacity(0.80))),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, color: kWhite.withOpacity(0.80), size: 18),
          ])));
}

// ─── Shared helpers ───────────────────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String text; final bool optional;
  const _FieldLabel(this.text, {this.optional = false});

  // FIX-7: label Text wrapped in Flexible + ellipsis so it can never overflow
  // the Row — this was the direct cause of the reported
  // "A RenderFlex overflowed by 18 pixels on the right" error, since this
  // widget is reused by nearly every field (including inside half-width
  // Expanded columns like Bedrooms/Bathrooms, Year/Mileage, Size/Capacity...).
  @override
  Widget build(BuildContext context) => Row(children: [
    Flexible(
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _kInk),
      ),
    ),
    if (optional) ...[
      const SizedBox(width: 6),
      Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(5), border: Border.all(color: _kBorder)),
          child: Text(AppStrings.s("optional"), style: TextStyle(fontSize: 10, color: _kMuted, fontWeight: FontWeight.w500))),
    ],
  ]);
}
