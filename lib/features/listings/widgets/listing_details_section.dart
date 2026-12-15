// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';

import '../../../translation/App Strings.dart';
// ─── Brand tokens (unified) ───────────────────────────────────────────────────
const _kPrimary  = kPrimary;
const _kTeal     = kTeal;
const _kGold     = kGold;
const _kInk      = kInk;
const _kInkLight = kInkLight;
const _kBg       = kColorFFF6F5FF;
const _kDivider  = kDivider;

const LinearGradient _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.topLeft,
  end:   Alignment.bottomRight,
);

/// Shows type-specific detail tiles for a listing.
class ListingDetailsSection extends StatelessWidget {
  final Map<String, dynamic> listingData;
  final String listingType;

  const ListingDetailsSection({
    Key? key,
    required this.listingData,
    required this.listingType,
  }) : super(key: key);

  String _fmt(int n) => n
      .toString()
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  String _fmtDate(dynamic ts) {
    if (ts == null) return 'Not specified';
    try {
      final d = ts.toDate() as DateTime;
      return '${d.day.toString().padLeft(2, '0')}/'
          '${d.month.toString().padLeft(2, '0')}/'
          '${d.year}';
    } catch (_) { return ts.toString(); }
  }

  String _str(String key, [String fallback = '—']) {
    final v = listingData[key];
    if (v == null) return fallback;
    final s = v.toString().trim();
    return s.isEmpty ? fallback : s;
  }

  @override
  Widget build(BuildContext context) {
    switch (listingType) {
      case 'houses':
        return _HouseDetails(data: listingData, fmt: _fmt, fmtDate: _fmtDate, str: _str);
      case 'cars':
        return _CarDetails(data: listingData, fmt: _fmt, str: _str);
      default:
        return _GarageDetails(data: listingData, str: _str);
    }
  }
}

// ─── House ────────────────────────────────────────────────────────────────────

class _HouseDetails extends StatelessWidget {
  final Map<String, dynamic> data;
  final String Function(int) fmt;
  final String Function(dynamic) fmtDate;
  final String Function(String, [String]) str;

  const _HouseDetails({
    required this.data,
    required this.fmt,
    required this.fmtDate,
    required this.str,
  });

  @override
  Widget build(BuildContext context) {
    final sqft  = data['squareFeet'];
    final floor = data['floorNumber'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data['propertyType'] != null) ...[
          _DetailItem(
            icon: Icons.home_work_rounded,
            label: AppStrings.s("section_property_type"),
            value: str('propertyType'),
            accentColor: _kPrimary,
          ),
          const SizedBox(height: 10),
        ],

        _DetailRow(children: [
          _DetailItem(icon: Icons.bed_rounded,      label: AppStrings.s("bedrooms"),  value: str('bedrooms'),  accentColor: _kPrimary),
          _DetailItem(icon: Icons.bathroom_rounded, label: AppStrings.s("bathrooms"), value: str('bathrooms'), accentColor: _kTeal),
        ]),
        const SizedBox(height: 10),

        _DetailRow(children: [
          _DetailItem(
            icon: Icons.square_foot_rounded,
            label: AppStrings.s("area"),
            value: sqft != null ? '${fmt((sqft as num).toInt())} m²' : '—',
            accentColor: _kGold,
          ),
          if (floor != null)
            _DetailItem(icon: Icons.stairs_rounded, label: AppStrings.s("floor"), value: '$floor', accentColor: _kPrimary)
          else
            const SizedBox.shrink(),
        ]),

        if (data['furnishedStatus'] != null) ...[
          const SizedBox(height: 10),
          _DetailItem(
            icon: Icons.weekend_rounded,
            label: AppStrings.s("section_furnished"),
            value: str('furnishedStatus'),
            accentColor: _kTeal,
          ),
        ],

        if (data['isRoommateListing'] == true) ...[
          const SizedBox(height: 10),
          _RoommateBanner(data: data),
        ],



        if (data['rue'] != null && (data['rue'] as String).isNotEmpty) ...[
          const SizedBox(height: 10),
          _DetailItem(
            icon: Icons.signpost_rounded,
            label: AppStrings.s("street"),
            value: str('rue'),
            accentColor: _kPrimary,
          ),
        ],
      ],
    );
  }
}

// ─── Car ──────────────────────────────────────────────────────────────────────

class _CarDetails extends StatelessWidget {
  final Map<String, dynamic> data;
  final String Function(int) fmt;
  final String Function(String, [String]) str;

  const _CarDetails({required this.data, required this.fmt, required this.str});

  @override
  Widget build(BuildContext context) {
    final mileage = data['mileage'];
    final year    = data['year'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailItem(
          icon: Icons.directions_car_rounded,
          label: AppStrings.s("make_model_3178d9b"),
          value: str('makeModel'),
          accentColor: _kPrimary,
        ),

        if (data['category'] != null) ...[
          const SizedBox(height: 10),
          _DetailItem(
            icon: Icons.category_rounded,
            label: AppStrings.s("section_category"),
            value: str('category'),
            accentColor: _kTeal,
          ),
        ],

        const SizedBox(height: 10),
        _DetailRow(children: [
          _DetailItem(
            icon: Icons.calendar_today_rounded,
            label: AppStrings.s("year"),
            value: year != null ? '${(year as num).toInt()}' : '—',
            accentColor: _kGold,
          ),
          _DetailItem(
            icon: Icons.speed_rounded,
            label: AppStrings.s("mileage"),
            value: mileage != null ? '${fmt((mileage as num).toInt())} km' : '—',
            accentColor: _kPrimary,
          ),
        ]),

        const SizedBox(height: 10),
        _DetailRow(children: [
          _DetailItem(icon: Icons.local_gas_station_rounded, label: AppStrings.s("fuel"),         value: str('fuelType'),     accentColor: _kTeal),
          _DetailItem(icon: Icons.settings_rounded,          label: AppStrings.s("section_transmission"), value: str('transmission'), accentColor: _kGold),
        ]),

        if (data['color'] != null || data['seats'] != null) ...[
          const SizedBox(height: 10),
          _DetailRow(children: [
            if (data['color'] != null)
              _DetailItem(icon: Icons.palette_rounded, label: AppStrings.s("color"), value: str('color'), accentColor: _kPrimary)
            else
              const SizedBox.shrink(),
            if (data['seats'] != null)
              _DetailItem(
                icon: Icons.airline_seat_recline_normal_rounded,
                label: AppStrings.s("seats"),
                value: '${(data['seats'] as num).toInt()}',
                accentColor: _kTeal,
              )
            else
              const SizedBox.shrink(),
          ]),
        ],

        if (data['pickupAddress'] != null &&
            (data['pickupAddress'] as String).isNotEmpty) ...[
          const SizedBox(height: 10),
          _DetailItem(
            icon: Icons.location_on_rounded,
            label: AppStrings.s("pickup_address"),
            value: str('pickupAddress'),
            accentColor: _kGold,
          ),
        ],
      ],
    );
  }
}

// ─── Garage ───────────────────────────────────────────────────────────────────

class _GarageDetails extends StatelessWidget {
  final Map<String, dynamic> data;
  final String Function(String, [String]) str;

  const _GarageDetails({required this.data, required this.str});

  @override
  Widget build(BuildContext context) {
    final capacity = data['capacity'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailRow(children: [
          _DetailItem(icon: Icons.straighten_rounded, label: AppStrings.s("size"), value: str('size'), accentColor: _kPrimary),
          if (capacity != null)
            _DetailItem(
              icon: Icons.garage_rounded,
              label: AppStrings.s("capacity"),
              value: '${(capacity as num).toInt()} ${capacity == 1 ? 'car' : 'cars'}',
              accentColor: _kTeal,
            )
          else
            const SizedBox.shrink(),
        ]),

        if (data['accessType'] != null) ...[
          const SizedBox(height: 10),
          _DetailItem(
            icon: Icons.vpn_key_rounded,
            label: AppStrings.s("access"),
            value: str('accessType'),
            accentColor: _kGold,
          ),
        ],
      ],
    );
  }
}

// ─── Shared primitives ────────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  final List<Widget> children;
  const _DetailRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: children[0]),
          if (children.length > 1) ...[
            const SizedBox(width: 10),
            Expanded(child: children[1]),
          ],
        ],
      ),
    );
  }
}
// ─── Roommate banner ──────────────────────────────────────────────────────────

class _RoommateBanner extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RoommateBanner({required this.data});

  @override
  Widget build(BuildContext context) {
    final occupants = data['currentOccupants'] as Map<String, dynamic>?;
    final male   = (occupants?['male']   as num?)?.toInt() ?? 0;
    final female = (occupants?['female'] as num?)?.toInt() ?? 0;
    final total  = (occupants?['total']  as num?)?.toInt() ?? (male + female);
    final preferred = (data['preferredRoommateGender'] as String?) ?? 'Any';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_kPrimary.withOpacity(0.08), _kTeal.withOpacity(0.06)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kPrimary.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: _kGradient,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.people_alt_rounded,
                    size: 15, color: kWhite),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(AppStrings.s("roommate_wanted_e00137f"),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _kInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _RoommateStat(
                  icon: Icons.male_rounded,
                  label: AppStrings.s("males"),
                  value: '$male',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RoommateStat(
                  icon: Icons.female_rounded,
                  label: AppStrings.s("females"),
                  value: '$female',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RoommateStat(
                  icon: Icons.groups_rounded,
                  label: AppStrings.s("total_b25928c"),
                  value: '$total',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              const Icon(Icons.diversity_3_rounded, size: 14, color: _kInkLight),
              Text(AppStrings.s("looking_for"),
                style: TextStyle(fontSize: 12.5, color: _kInkLight, fontWeight: FontWeight.w500),
              ),
              Text(
                preferred,
                style: const TextStyle(fontSize: 12.5, color: _kInk, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoommateStat extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _RoommateStat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kDivider),
      ),
      child: Column(
        children: [
          Icon(icon, size: 14, color: _kPrimary),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _kInk)),
          Text(label,
              style: const TextStyle(fontSize: 9.5, color: _kInkLight, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Stat tile — icon color cycles through brand palette via [accentColor].
class _DetailItem extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   value;
  final Color    accentColor;

  const _DetailItem({
    required this.icon,
    required this.label,
    required this.value,
    this.accentColor = _kPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kDivider),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _kInkLight,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
