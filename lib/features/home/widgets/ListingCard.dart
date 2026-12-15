// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../app_Token.dart';
import '../../../translation/App Strings.dart';
import '../../../translation/Translation Provider.dart';
import '../app_constants.dart';

// ─── Local design tokens ───────────────────────────────────────────────────
// Colors come from app_Token.dart (kPrimary, kTeal, kInk, ...).
//
// BUGFIX: the garage accent used to be a private `_kGarageAccent =
// kColorFFFF6B6B` (red) instead of app_Token.dart's `kGarage`
// (gold, 0xFFD4A853) — the token file already defines house/car/garage
// category colors (kHouse, kCar, kGarage) and this card just wasn't using
// the garage one. Removed the private constant and switched to kGarage.

// Canonical-value → translation-key maps, matching the ones in
// filter_sheet.dart. propertyType/accessType are enum-like values chosen
// from the filter sheet and stored in English in Firestore — translating
// them for display (without touching the stored value) keeps this card
// consistent across languages instead of always showing the English word.
const _propertyTypeKeys = {
  'Apartment': 'property_apartment',
  'House': 'property_house',
  'Villa': 'property_villa',
  'Studio': 'property_studio',
  'Townhouse': 'property_townhouse',
};
const _accessTypeKeys = {
  'Remote Control': 'access_remote_control',
  'Key': 'access_key',
  'Code': 'access_code',
  'Manual': 'access_manual',
};

// ═════════════════════════════════════════════════════════════════════════════
//  ListingCard — photo (or map) card + a redesigned, "professional" info block
// ═════════════════════════════════════════════════════════════════════════════

class ListingCard extends StatefulWidget {
  final Map<String, dynamic> listing;
  final String               type;
  final bool                 isFavorite;
  final VoidCallback         onTap;
  final VoidCallback         onFavoriteTap;

  /// Optional — if provided, adds a way to jump to the full MapScreen
  /// (e.g. long-press the mini map, or you can wire it to a button of
  /// your own). The toggle itself works with or without this.
  final VoidCallback?        onOpenFullMap;

  const ListingCard({
    Key? key,
    required this.listing,
    required this.type,
    required this.isFavorite,
    required this.onTap,
    required this.onFavoriteTap,
    this.onOpenFullMap,
  }) : super(key: key);

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  final PageController _pageCtrl = PageController();
  int  _page     = 0;
  bool _showMap  = false;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync:           this,
      duration:        const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 220),
      lowerBound:      0.97,
      upperBound:      1.0,
      value:           1.0,
    );
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  // ── Address / coord helpers ────────────────────────────────────────────────

  static final _coordRx = RegExp(r'^-?\d+\.\d+\s*,\s*-?\d+\.\d+$');
  static bool _isCoord(String? v) =>
      v != null && _coordRx.hasMatch(v.trim());

  static String _resolveStreet(Map<String, dynamic> l) {
    for (final key in const ['rue', 'street', 'address']) {
      final v = (l[key] as String?)?.trim();
      if (v != null && v.isNotEmpty && !_isCoord(v)) return v;
    }
    final city = (l['city'] as String?)?.trim();
    return (city != null && city.isNotEmpty) ? city : AppStrings.s('unknown_location');
  }

  static String _fmtNumber(num n) => n
      .toInt()
      .toString()
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  static bool _isNew(dynamic ts) {
    if (ts == null) return false;
    try {
      return DateTime.now().difference(ts.toDate() as DateTime).inHours < 24;
    } catch (_) {
      return false;
    }
  }

  /// "3d ago" style label built from the listing's createdAt Timestamp.
  /// Returns '' if there's no usable timestamp, so callers can just check
  /// .isEmpty and skip rendering the row entirely.
  static String _postedLabel(dynamic ts) {
    if (ts == null) return '';
    DateTime? dt;
    try {
      dt = ts.toDate() as DateTime;
    } catch (_) {
      return '';
    }
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return AppStrings.s('time_just_now');
    if (diff.inMinutes < 60) return AppStrings.s('time_minutes_ago').replaceAll('{0}', '${diff.inMinutes}');
    if (diff.inHours < 24) return AppStrings.s('time_hours_ago').replaceAll('{0}', '${diff.inHours}');
    if (diff.inDays < 7) return AppStrings.s('time_days_ago').replaceAll('{0}', '${diff.inDays}');
    if (diff.inDays < 30) return AppStrings.s('time_weeks_ago').replaceAll('{0}', '${(diff.inDays / 7).floor()}');
    if (diff.inDays < 365) return AppStrings.s('time_months_ago').replaceAll('{0}', '${(diff.inDays / 30).floor()}');
    return AppStrings.s('time_years_ago').replaceAll('{0}', '${(diff.inDays / 365).floor()}');
  }

  /// Same logic as MapScreen._parseCoordsFromFields — dedicated lat/lng
  /// fields first, falls back to "lat,lng" parsed out of the address string.
  static LatLng? _parseLatLng(Map<String, dynamic> d) {
    final rawLat = d['latitude'];
    final rawLng = d['longitude'];
    if (rawLat != null && rawLng != null) {
      final lat = (rawLat as num?)?.toDouble();
      final lng = (rawLng as num?)?.toDouble();
      if (lat != null && lng != null) {
        if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
        return LatLng(lat, lng);
      }
    }
    final raw = d['address'] as String?;
    if (raw == null || raw.trim().isEmpty) return null;
    final m = RegExp(r'(-?\d+\.?\d*)\s*,\s*(-?\d+\.?\d*)').firstMatch(raw.trim());
    if (m == null) return null;
    final lat2 = double.tryParse(m.group(1)!);
    final lng2 = double.tryParse(m.group(2)!);
    if (lat2 == null || lng2 == null) return null;
    if (lat2 < -90 || lat2 > 90 || lng2 < -180 || lng2 > 180) return null;
    return LatLng(lat2, lng2);
  }

  void _toggleMap() {
    HapticFeedback.lightImpact();
    setState(() => _showMap = !_showMap);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    final l          = widget.listing;
    final images     = (l['images'] as List?)?.whereType<String>().toList() ?? [];
    final hasImage   = images.isNotEmpty;
    final isNew      = _isNew(l['createdAt']);
    final symbol     = l['currencySymbol'] ?? l['currency'] ?? '\$';
    final price      = (l['price'] as num?) ?? 0;
    final origPrice  = l['originalPrice'] as num?;
    final hasDiscount = origPrice != null && origPrice > price;
    final period     = l['rentalPeriod'] == 'day' ? AppStrings.s('per_day_short') : AppStrings.s('per_month_short');
    final street     = _resolveStreet(l);
    final city       = (l['city'] as String?)?.trim() ?? '';
    final showCity   = city.isNotEmpty && city.toLowerCase() != street.toLowerCase();
    final freeCancel = l['freeCancellation'] == true;
    final rating     = (l['rating'] as num?)?.toDouble();
    final posted     = _postedLabel(l['createdAt']);
    final latLng     = _parseLatLng(l);
    final accent     = _accentOf(widget.type);
    final isRoommate = widget.type == 'houses' && l['isRoommateListing'] == true;
    return GestureDetector(
      onTapDown:   (_) { _pressCtrl.reverse(); HapticFeedback.selectionClick(); },
      onTapUp:     (_) { _pressCtrl.forward(); widget.onTap(); },
      onTapCancel: ()  { _pressCtrl.forward(); },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── THE CARD: photo (or map) ONLY, this is the only shadowed box ──
          ScaleTransition(
            scale: _pressCtrl,
            child: Hero(
              tag: 'listing_${l['id']}',
              child: Container(
                decoration: BoxDecoration(
                  color:        kSurface,
                  borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
                  boxShadow: [
                    BoxShadow(color: kBlack.withOpacity(0.06), blurRadius: 18, offset: const Offset(0, 5)),
                    BoxShadow(color: kBlack.withOpacity(0.03), blurRadius: 5,  offset: const Offset(0, 2)),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: _PhotoOrMapSection(
                  images:        images,
                  hasImage:      hasImage,
                  isNew:         isNew,
                  isFavorite:    widget.isFavorite,
                  onFavTap:      widget.onFavoriteTap,
                  pageCtrl:      _pageCtrl,
                  currentPage:   _page,
                  onPageChanged: (i) => setState(() => _page = i),
                  showMap:       _showMap,
                  onToggleMap:   _toggleMap,
                  latLng:        latLng,
                  accent:        accent,
                ),
              ),
            ),
          ),

          // ── Description block — redesigned, un-boxed, editorial layout ──
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Eyebrow row: category chip · city, rating, NEW badge
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _CategoryChip(label: _typeLabel(l, widget.type), color: accent),
                    if (rating != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 14, color: kGold),
                          const SizedBox(width: 2),
                          Text(
                            rating.toStringAsFixed(1),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kInk),
                          ),
                        ],
                      ),
                    if (isNew) const _NewPill(),
                    if (isRoommate) const _RoommatePill(),
                  ],
                ),
                if (showCity) ...[
                  const SizedBox(height: 5),
                  Text(
                    city,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: kInkLight),
                  ),
                ],


                const SizedBox(height: 8),

                // Title
                Text(
                  l['title'] as String? ?? AppStrings.s('no_title'),
                  style: const TextStyle(
                    fontSize:      16.5,
                    fontWeight:    FontWeight.w800,
                    color:         kInk,
                    letterSpacing: -0.3,
                    height:        1.2,
                  ),
                ),
                const SizedBox(height: 4),

                // Location, with icon + how long ago it was listed
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.place_rounded, size: 13, color: kLight),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        street,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: kInkLight),
                      ),
                    ),
                  ],
                ),
                if (posted.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 11, color: kLight),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          posted,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: kLight),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),

                // Price — a soft primary-tinted pill so it reads as the
                // clear focal point of the card, plus the crossed-out
                // original price beside it when discounted.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _PricePill(symbol: symbol.toString(), price: price, period: period),
                    if (hasDiscount) ...[
                      Text(
                        '$symbol${_fmtNumber(origPrice)}',
                        style: const TextStyle(
                          fontSize:       12.5,
                          fontWeight:     FontWeight.w600,
                          color:          kLight,
                          decoration:     TextDecoration.lineThrough,
                          decorationColor: kLight,
                        ),
                      ),
                    ],
                  ],
                ),

                if (hasDiscount || freeCancel) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6, runSpacing: 6,
                    children: [
                      if (hasDiscount)
                      // BUGFIX: these two tags were hardcoded in French
                      // ("Réduction séjour prolongée" / "Annulation
                      // gratuite") while every other default string in
                      // the app defaults to English — meaning non-French
                      // users always saw French here regardless of
                      // their selected language. Now routed through
                      // AppStrings like everything else.
                        _Tag(
                          label: AppStrings.s('discount_extended_stay'),
                          icon:  Icons.local_offer_rounded,
                          tone:  _TagTone.positive,
                        ),
                      if (freeCancel)
                        _Tag(
                          label: AppStrings.s('free_cancellation'),
                          icon:  Icons.event_available_rounded,
                          tone:  _TagTone.neutral,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _labelOf(String t) => t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  static Color  _accentOf(String t) => t == 'houses' ? kHouse : t == 'cars' ? kCar : kGarage;

  /// The chip should read the listing's *specific* type — "Apartment",
  /// "Toyota Corolla", "Remote Control" — rather than the generic
  /// category ("Houses"/"Cars"/"Garages"), falling back to the category
  /// label only if that field is missing.
  ///
  /// BUGFIX: propertyType/accessType are canonical English values chosen
  /// in the filter sheet and stored as-is in Firestore. Previously this
  /// just displayed that raw English value verbatim regardless of the
  /// user's language. Now it's looked up through the same
  /// value→translation-key maps used by filter_sheet.dart, falling back to
  /// the raw value only if it doesn't match a known option (e.g. legacy
  /// data). makeModel (car) is free text / a proper noun and is left as-is.
  static String _typeLabel(Map<String, dynamic> l, String type) {
    switch (type) {
      case 'houses':
        final v = (l['propertyType'] as String?)?.trim();
        if (v == null || v.isEmpty) return AppStrings.s('type_house');
        final key = _propertyTypeKeys[v];
        return key != null ? AppStrings.s(key) : v;
      case 'cars':
        final v = (l['makeModel'] as String?)?.trim();
        return (v != null && v.isNotEmpty) ? v : AppStrings.s('type_car');
      case 'garages':
        final v = (l['accessType'] as String?)?.trim();
        if (v == null || v.isEmpty) return AppStrings.s('type_garage');
        final key = _accessTypeKeys[v];
        return key != null ? AppStrings.s(key) : v;
      default:
        return _labelOf(type);
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  _PhotoOrMapSection — swipeable photos, or a static map peek
// ═════════════════════════════════════════════════════════════════════════════

class _PhotoOrMapSection extends StatelessWidget {
  final List<String>     images;
  final bool              hasImage;
  final bool              isNew;
  final bool              isFavorite;
  final VoidCallback      onFavTap;
  final PageController    pageCtrl;
  final int               currentPage;
  final ValueChanged<int> onPageChanged;
  final bool              showMap;
  final VoidCallback      onToggleMap;
  final LatLng?           latLng;
  final Color             accent;

  const _PhotoOrMapSection({
    required this.images,
    required this.hasImage,
    required this.isNew,
    required this.isFavorite,
    required this.onFavTap,
    required this.pageCtrl,
    required this.currentPage,
    required this.onPageChanged,
    required this.showMap,
    required this.onToggleMap,
    required this.latLng,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final count       = hasImage ? images.length : 1;
    final canShowMap  = latLng != null;

    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Crossfade between the photo carousel and the static map
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: (showMap && canShowMap)
                ? _StaticMapPeek(key: const ValueKey('map'), center: latLng!, accent: accent)
                : KeyedSubtree(
              key: const ValueKey('photos'),
              child: hasImage
                  ? PageView.builder(
                controller:    pageCtrl,
                itemCount:     count,
                onPageChanged: onPageChanged,
                itemBuilder: (_, i) => Image.network(
                  images[i],
                  fit:            BoxFit.cover,
                  cacheWidth:     640,
                  filterQuality:  FilterQuality.medium,
                  loadingBuilder: (_, child, prog) =>
                  prog == null ? child : const _ShimmerBox(),
                  errorBuilder:   (_, __, ___) => const _PhotoPlaceholder(),
                ),
              )
                  : const _PhotoPlaceholder(),
            ),
          ),

          // Top scrim (legibility for heart/badge) — hidden while on map
          if (!showMap)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin:  Alignment.topCenter,
                    end:    Alignment.bottomCenter,
                    colors: [kColor33000000, kTransparent, kColor40000000],
                    stops:  [0.0, 0.3, 1.0],
                  ),
                ),
              ),
            ),

          if (isNew && !showMap)
            const Positioned(top: 10, left: 10, child: _NewBadge()),

          Positioned(
            top: 10, right: 10,
            child: _FavButton(isFavorite: isFavorite, onTap: onFavTap, onMap: showMap),
          ),

          if (!showMap && count > 1)
            Positioned(
              bottom: 10,
              left: 0,
              right: canShowMap ? 46 : 0,
              child: Center(child: _DotsIndicator(count: count, current: currentPage)),
            ),

          // Map / photo toggle button — bottom right
          if (canShowMap)
            Positioned(
              bottom: 10, right: 10,
              child: _ToggleButton(showingMap: showMap, onTap: onToggleMap, latLng: latLng),
            ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Static, non-interactive map peek — replaces the photo when toggled
// ═════════════════════════════════════════════════════════════════════════════

class _StaticMapPeek extends StatelessWidget {
  final LatLng center;
  final Color  accent;
  const _StaticMapPeek({super.key, required this.center, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom:   15.2,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            TileLayer(
              urlTemplate:
              'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
              subdomains: const ['a', 'b', 'c', 'd'],
              userAgentPackageName: 'com.example.final_rental_app2',
              maxNativeZoom: 19,
            ),
            MarkerLayer(markers: [
              Marker(
                point:  center,
                width:  40,
                height: 40,
                child: Container(
                  decoration: BoxDecoration(
                    color: kInk,
                    shape: BoxShape.circle,
                    border: Border.all(color: kWhite, width: 2.5),
                    boxShadow: [BoxShadow(color: kBlack.withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))],
                  ),
                  child: const Icon(Icons.home_rounded, color: kWhite, size: 18),
                ),
              ),
            ]),
          ],
        ),
        // Attribution, bottom-left — kept in English/unlocalized on purpose:
        // map tile attributions are a usage-terms requirement of the tile
        // provider, not app UI copy, so they shouldn't be translated.
        Positioned(
          bottom: 6, left: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: kSurface.withOpacity(0.85), borderRadius: BorderRadius.circular(4)),
            child: Text(AppStrings.s("cartodb"), style: TextStyle(fontSize: 8, color: kInkLight)),
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Toggle button — swaps icon depending on current mode
// ═════════════════════════════════════════════════════════════════════════════

class _ToggleButton extends StatelessWidget {
  final bool         showingMap;
  final VoidCallback onTap;
  final LatLng?      latLng;
  const _ToggleButton({required this.showingMap, required this.onTap, this.latLng});

  @override
  Widget build(BuildContext context) {
    // When we're on the photo view and have coordinates, show a tiny live
    // map thumbnail behind a location pin instead of a plain white square —
    // it previews what tapping the button will open.
    final showMapPreview = !showingMap && latLng != null;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 34, height: 34,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(9),
          boxShadow: [BoxShadow(color: kBlack.withOpacity(0.20), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: showMapPreview
            ? Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: latLng!,
                  initialZoom: 14,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                    subdomains: const ['a', 'b', 'c', 'd'],
                    userAgentPackageName: 'com.example.final_rental_app2',
                    maxNativeZoom: 19,
                  ),
                ],
              ),
            ),
            // Darken slightly so the white pin stays legible over
            // whatever the tile colors happen to be at this spot.
            Container(color: kBlack.withOpacity(0.16)),
            const Center(
              child: Icon(Icons.location_on_outlined, size: 18, color: kWhite),
            ),
          ],
        )
            : Icon(
          showingMap ? Icons.photo_library_rounded : Icons.location_on_outlined,
          size: 17,
          color: kPrimary,
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Dots indicator
// ═════════════════════════════════════════════════════════════════════════════

class _DotsIndicator extends StatelessWidget {
  final int count;
  final int current;
  const _DotsIndicator({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    final visible = count > 8 ? 8 : count;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(visible, (i) {
        final active = i == current.clamp(0, visible - 1);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          width:  active ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: kWhite.withOpacity(active ? 0.95 : 0.5),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Tag chip — now with a leading icon for quicker scanning
// ═════════════════════════════════════════════════════════════════════════════

enum _TagTone { positive, neutral }

class _Tag extends StatelessWidget {
  final String   label;
  final IconData icon;
  final _TagTone tone;
  const _Tag({required this.label, required this.icon, required this.tone});

  @override
  Widget build(BuildContext context) {
    final isPositive = tone == _TagTone.positive;
    final fg = isPositive ? kSuccess : kInkLight;
    final bg = isPositive ? kSuccessBg : kSurfaceDark;
    // Wrap (not Row), so a longer translation just grows the chip / wraps
    // to the next line instead of overflowing.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  NEW badge (on-photo, top-left)
// ═════════════════════════════════════════════════════════════════════════════

class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: kSuccess,
      borderRadius: BorderRadius.circular(100),
      boxShadow: [BoxShadow(color: kSuccess.withOpacity(0.45), blurRadius: 8, offset: const Offset(0, 2))],
    ),
    // .toUpperCase() applied to the translated word instead of hardcoding
    // "NEW", so the all-caps badge style works the same regardless of
    // language.
    child: Text(AppStrings.s('new_label').toUpperCase(),
        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: kWhite, letterSpacing: 0.8)),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Category chip (eyebrow row) — tinted with the listing type's accent color
// ═════════════════════════════════════════════════════════════════════════════

class _CategoryChip extends StatelessWidget {
  final String label;
  final Color  color;
  const _CategoryChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
    decoration: BoxDecoration(
      color: color.withOpacity(0.11),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label.toUpperCase(),
      style: TextStyle(
        fontSize:      10,
        fontWeight:    FontWeight.w800,
        color:         color,
        letterSpacing: 0.5,
      ),
    ),
  );
}


// ═════════════════════════════════════════════════════════════════════════════
//  Roommate pill (inline, eyebrow row) — shown only for houses flagged
//  isRoommateListing == true
// ═════════════════════════════════════════════════════════════════════════════

class _RoommatePill extends StatelessWidget {
  const _RoommatePill();

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 2,
    children: [
      const Icon(Icons.people_alt_rounded, size: 12, color: kPrimary),
      Text(
        AppStrings.s('roommate_wanted'),
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: kPrimary),
      ),
    ],
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Price pill — the focal point of the card, tinted with the brand primary
// ═════════════════════════════════════════════════════════════════════════════

class _PricePill extends StatelessWidget {
  final String symbol;
  final num    price;
  final String period;
  const _PricePill({required this.symbol, required this.price, required this.period});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: kPrimary.withOpacity(0.09),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 3,
      children: [
        Text(
          '$symbol${_ListingCardState._fmtNumber(price)}',
          style: const TextStyle(
            fontSize:      AppConstants.priceTextSize,
            fontWeight:    FontWeight.w900,
            color:         kPrimary,
            height:        1,
            letterSpacing: -0.2,
          ),
        ),
        Text(
          period,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: kPrimary.withOpacity(0.65)),
        ),
      ],
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  NEW pill (inline, in the eyebrow row of the description block)
// ═════════════════════════════════════════════════════════════════════════════

class _NewPill extends StatelessWidget {
  const _NewPill();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.auto_awesome_rounded, size: 12, color: kSuccess),
      const SizedBox(width: 2),
      Text(AppStrings.s('new_label'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: kSuccess)),
    ],
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Favourite button
// ═════════════════════════════════════════════════════════════════════════════

// No app_Token.dart equivalent exists for this Airbnb-style favorite-heart
// red (it's deliberately distinct from the app's kError), so it's kept as
// one named constant instead of two duplicated literals. Worth adding a
// `kFavorite` token if you want this fully centralized.
const _kFavoriteRed = kColorFFFF385C;

class _FavButton extends StatelessWidget {
  final bool         isFavorite;
  final VoidCallback onTap;
  final bool         onMap; // when true, on light map tiles → needs a dark icon/backing
  const _FavButton({required this.isFavorite, required this.onTap, this.onMap = false});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () { HapticFeedback.lightImpact(); onTap(); },
    behavior: HitTestBehavior.opaque,
    child: onMap
        ? Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: kSurface,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: kBlack.withOpacity(0.18), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Icon(
        isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 16,
        color: isFavorite ? _kFavoriteRed : kInkLight,
      ),
    )
        : AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
      child: Icon(
        isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        key:   ValueKey(isFavorite),
        size:  24,
        color: isFavorite ? _kFavoriteRed : kWhite,
        shadows: const [Shadow(color: kBlack45, blurRadius: 6, offset: Offset(0, 1))],
      ),
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
//  Placeholder & shimmer
// ═════════════════════════════════════════════════════════════════════════════

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: kSurfaceDark,
    child: Center(child: Icon(Icons.image_not_supported_outlined, size: 38, color: kLight)),
  );
}

class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox();

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
    _anim = Tween<double>(begin: -1.5, end: 1.5).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _anim,
    builder: (_, __) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment(_anim.value - 1, 0),
          end:    Alignment(_anim.value + 1, 0),
          colors: [kSurfaceDark, kBg, kSurfaceDark],
        ),
      ),
    ),
  );
}
