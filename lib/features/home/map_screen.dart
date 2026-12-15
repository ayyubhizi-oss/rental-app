// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';
// lib/features/map/map_screen.dart

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';

import '../listings/detailpage.dart';
import 'location_search.dart';

import '../../translation/App Strings.dart';
// ─────────────────────────────────────────────────────────────────────────────
//  Design tokens
// ─────────────────────────────────────────────────────────────────────────────

const _purple = kPrimary;
const _teal   = kTeal;
const _orange = kColorFFFF6B6B;
const _bg     = kBg;
const _ink    = kColorFF1A1D2E;
const _muted  = kColorFF8A94A6;
const _border = kColorFFEEF0F6;

Color    _accentOf(String t) => t == 'houses' ? _purple : t == 'cars' ? _teal : _orange;
IconData _iconOf(String t)   => t == 'houses' ? Icons.home_rounded : t == 'cars' ? Icons.directions_car_rounded : Icons.garage_rounded;
String   _labelOf(String t)  => t[0].toUpperCase() + t.substring(1);

// ─────────────────────────────────────────────────────────────────────────────
//  Models
// ─────────────────────────────────────────────────────────────────────────────

class _MarkerData {
  final String id;
  final String type;
  final Map<String, dynamic> data;
  final LatLng pos;
  const _MarkerData({
    required this.id,
    required this.type,
    required this.data,
    required this.pos,
  });
}

class _Cluster {
  final LatLng pos;
  final List<_MarkerData> items;
  bool get isSingle => items.length == 1;
  _MarkerData get single => items.first;
  _Cluster(this.pos, this.items);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Grid-based clustering
// ─────────────────────────────────────────────────────────────────────────────

List<_Cluster> _buildClusters(List<_MarkerData> markers, double zoom) {
  if (markers.isEmpty) return [];

  if (zoom >= 14) {
    return markers.map((m) => _Cluster(m.pos, [m])).toList();
  }

  final cellSize = 0.5 / math.pow(2, (zoom - 6).clamp(0, 14));

  final Map<String, List<_MarkerData>> grid = {};
  for (final m in markers) {
    final col = (m.pos.longitude / cellSize).floor();
    final row = (m.pos.latitude  / cellSize).floor();
    grid.putIfAbsent('$col:$row', () => []).add(m);
  }

  return grid.values.map((items) {
    final lat = items.map((m) => m.pos.latitude ).reduce((a, b) => a + b) / items.length;
    final lng = items.map((m) => m.pos.longitude).reduce((a, b) => a + b) / items.length;
    return _Cluster(LatLng(lat, lng), items);
  }).toList();
}

// ─────────────────────────────────────────────────────────────────────────────
//  MapScreen
// ─────────────────────────────────────────────────────────────────────────────

class MapScreen extends StatefulWidget {
  const MapScreen({Key? key}) : super(key: key);
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  final MapController _map = MapController();

  // ── Data ──────────────────────────────────────────────────────────────────
  List<_MarkerData> _all = [];
  bool _loading    = true;
  bool _gpsLoading = false;
  String _error    = '';

  // ── Filter / clustering ───────────────────────────────────────────────────
  String _typeFilter = 'all';
  LocationSuggestion? _locationFilter;
  List<_Cluster> _clusters = [];
  LatLng _center      = const LatLng(33.8869, 9.5375);
  double _currentZoom = 10.0;

  // ── Selected marker ───────────────────────────────────────────────────────
  _MarkerData? _selected;

  // ── Search ────────────────────────────────────────────────────────────────
  final TextEditingController _searchCtrl  = TextEditingController();
  final FocusNode             _searchFocus = FocusNode();
  bool                        _searchLoading   = false;
  List<LocationSuggestion>    _suggestions     = [];
  bool                        _showSuggestions = false;
  Timer?                      _debounce;
  int                         _searchRequestId = 0;

  // ── Firestore pagination ──────────────────────────────────────────────────
  final Map<String, DocumentSnapshot?> _cursors = {
    'houses': null, 'cars': null, 'garages': null,
  };
  final Map<String, bool> _hasMore = {
    'houses': true, 'cars': true, 'garages': true,
  };

  // ── Derived counts ────────────────────────────────────────────────────────
  int _countAll     = 0;
  int _countHouses  = 0;
  int _countCars    = 0;
  int _countGarages = 0;

  // ── Animations ────────────────────────────────────────────────────────────
  late final AnimationController _cardAC = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<Offset> _cardSlide =
  Tween<Offset>(begin: const Offset(0, 1.8), end: Offset.zero)
      .animate(CurvedAnimation(parent: _cardAC, curve: Curves.easeOutQuart));
  late final Animation<double> _cardFade =
  CurvedAnimation(parent: _cardAC, curve: Curves.easeOut);
  late final Animation<double> _cardScale =
  Tween<double>(begin: 0.94, end: 1.0)
      .animate(CurvedAnimation(parent: _cardAC, curve: Curves.easeOutBack));

  late final AnimationController _pulseAC = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 850))
    ..repeat(reverse: true);
  late final Animation<double> _pulse =
  Tween<double>(begin: 0.6, end: 1.0)
      .animate(CurvedAnimation(parent: _pulseAC, curve: Curves.easeInOut));

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _fetchAll();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSavedCenter());
    _searchFocus.addListener(_onSearchFocusChange);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cardAC.dispose();
    _pulseAC.dispose();
    _searchCtrl.dispose();
    _searchFocus
      ..removeListener(_onSearchFocusChange)
      ..dispose();
    super.dispose();
  }

  void _onSearchFocusChange() {
    if (!_searchFocus.hasFocus) setState(() => _showSuggestions = false);
  }

  // ── GPS ───────────────────────────────────────────────────────────────────

  Future<void> _goToMyLocation() async {
    if (_gpsLoading) return;
    setState(() => _gpsLoading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showSnack('Location services are disabled.', isError: true);
        return;
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (perm == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
        _showSnack('Location permission denied.', isError: true);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 10),
      );
      final ll = LatLng(pos.latitude, pos.longitude);
      _map.move(ll, 13.0);
      setState(() => _center = ll);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('latitude',  pos.latitude);
      await prefs.setDouble('longitude', pos.longitude);
      HapticFeedback.mediumImpact();
    } on LocationServiceDisabledException {
      _showSnack('Location services are off.', isError: true);
    } catch (e) {
      _showSnack('Could not get location. Try again.', isError: true);
      debugPrint('GPS error: $e');
    } finally {
      if (mounted) setState(() => _gpsLoading = false);
    }
  }

  // ── Restore saved center ──────────────────────────────────────────────────

  Future<void> _restoreSavedCenter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble('latitude');
      final lng = prefs.getDouble('longitude');
      if (lat != null && lng != null) {
        _moveTo(LatLng(lat, lng), 12.0);
        return;
      }
      final city = prefs.getString('city')?.trim();
      if (city != null && city.isNotEmpty) await _lookupCityCoords(city);
    } catch (e) {
      debugPrint('restoreSavedCenter: $e');
    }
  }

  Future<void> _lookupCityCoords(String city) async {
    try {
      final uri = Uri.parse(
        'https://secure.geonames.org/searchJSON'
            '?q=${Uri.encodeComponent(city)}&maxRows=1&username=ayoub4hizi',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return;
      final geonames =
      (jsonDecode(resp.body) as Map<String, dynamic>)['geonames'] as List?;
      if (geonames == null || geonames.isEmpty) return;
      final lat = double.tryParse(geonames[0]['lat'].toString());
      final lng = double.tryParse(geonames[0]['lng'].toString());
      if (lat != null && lng != null) _moveTo(LatLng(lat, lng), 12.0);
    } catch (e) {
      debugPrint('City lookup failed: $e');
    }
  }

  void _moveTo(LatLng ll, double zoom) {
    if (!mounted) return;
    setState(() => _center = ll);
    _map.move(ll, zoom);
  }

  // ── Search / suggestions ──────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final requestId = ++_searchRequestId;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _clearLocationFilter();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400),
        () => _fetchSuggestions(trimmed, requestId));
  }

  Future<void> _fetchSuggestions(String query, int requestId) async {
    if (!mounted || requestId != _searchRequestId) return;
    setState(() {
      _searchLoading = true;
      _suggestions = [];
      _showSuggestions = false;
    });
    try {
      final results = await LocationSearchService.search(query);
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _suggestions     = results;
        _showSuggestions = results.isNotEmpty;
        _searchLoading   = false;
      });
    } catch (e) {
      debugPrint('Suggestion fetch failed: $e');
      if (mounted && requestId == _searchRequestId) {
        setState(() => _searchLoading = false);
      }
    }
  }

  void _onSuggestionSelected(LocationSuggestion s) {
    HapticFeedback.lightImpact();
    _searchRequestId++;
    _debounce?.cancel();
    _searchFocus.unfocus();
    _searchCtrl.text = s.displayName;
    _map.move(LatLng(s.lat, s.lng), s.zoom);

    setState(() {
      _locationFilter  = s;
      _showSuggestions = false;
      _suggestions     = [];
      _searchLoading   = false;
    });
    _rebuildClusters();
  }

  void _clearLocationFilter() {
    _searchRequestId++;
    setState(() {
      _locationFilter  = null;
      _showSuggestions = false;
      _suggestions     = [];
      _searchLoading   = false;
    });
    _rebuildClusters();
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    _searchFocus.unfocus();
    _clearLocationFilter();
  }

  // ── Firestore ─────────────────────────────────────────────────────────────

  Future<void> _fetchAll({bool refresh = false}) async {
    if (!mounted) return;
    if (refresh) {
      _cursors.updateAll((_, __) => null);
      _hasMore.updateAll((_, __) => true);
      _all = [];
    }
    setState(() { _loading = true; _error = ''; });

    final results = await Future.wait(
      ['houses', 'cars', 'garages'].map(_fetchCollection),
    );
    final fresh = results.expand((r) => r).toList();

    if (!mounted) return;
    setState(() {
      _all     = refresh ? fresh : [..._all, ...fresh];
      _loading = false;
    });
    _rebuildClusters();
  }

  Future<List<_MarkerData>> _fetchCollection(String type) async {
    if (!_hasMore[type]!) return [];
    final list = <_MarkerData>[];
    try {
      Query q = FirebaseFirestore.instance
          .collection(type)
          .orderBy('createdAt', descending: true)
          .limit(200);
      if (_cursors[type] != null) q = q.startAfterDocument(_cursors[type]!);

      final snap = await q.get();
      if (snap.docs.isEmpty) { _hasMore[type] = false; return []; }
      _cursors[type] = snap.docs.last;
      _hasMore[type] = snap.docs.length == 200;

      for (final doc in snap.docs) {
        final d = {...doc.data() as Map<String, dynamic>, 'id': doc.id};

        // ── FIX: read latitude/longitude fields saved by AddListingPage ──
        final pos = _parseCoordsFromFields(d);
        if (pos == null) continue;

        list.add(_MarkerData(id: doc.id, type: type, data: d, pos: pos));
      }
    } catch (e) {
      debugPrint('Firestore fetch $type: $e');
      if (mounted) {
        setState(() => _error = 'Could not load $type listings.');
        _showSnack('Could not load $type listings.', isError: true);
      }
    }
    return list;
  }

  // ── FIXED: read dedicated lat/lng fields; fallback to parsing address ──────
  // AddListingPage saves 'latitude' and 'longitude' as separate num fields.
  // The old _parseCoords tried to extract coords from the human-readable
  // 'address' string — that never matched, so no markers ever appeared.
  LatLng? _parseCoordsFromFields(Map<String, dynamic> d) {
    // Primary path: dedicated numeric fields (set by AddListingPage)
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

    // Fallback: try parsing "lat,lng" from address string (legacy data)
    final raw = d['address'] as String?;
    if (raw == null || raw.trim().isEmpty) return null;
    final m =
    RegExp(r'(-?\d+\.?\d*)\s*,\s*(-?\d+\.?\d*)').firstMatch(raw.trim());
    if (m == null) return null;
    final lat2 = double.tryParse(m.group(1)!);
    final lng2 = double.tryParse(m.group(2)!);
    if (lat2 == null || lng2 == null) return null;
    if (lat2 < -90 || lat2 > 90 || lng2 < -180 || lng2 > 180) return null;
    return LatLng(lat2, lng2);
  }

  // ── Clustering ────────────────────────────────────────────────────────────

  List<_MarkerData> get _visibleMarkers {
    var base = _typeFilter == 'all'
        ? _all
        : _all.where((m) => m.type == _typeFilter).toList();
    if (_locationFilter != null) {
      base = base.where((marker) =>
          _locationFilter!.matchesListing(marker.data)).toList();
    }
    return base;
  }

  int _countFor(String type) {
    var base = type == 'all'
        ? _all
        : _all.where((m) => m.type == type).toList();
    if (_locationFilter != null) {
      base = base.where((marker) =>
          _locationFilter!.matchesListing(marker.data)).toList();
    }
    return base.length;
  }

  void _rebuildClusters() {
    final visible = _visibleMarkers;
    setState(() {
      _clusters     = _buildClusters(visible, _currentZoom);
      _countAll     = _countFor('all');
      _countHouses  = _countFor('houses');
      _countCars    = _countFor('cars');
      _countGarages = _countFor('garages');
    });
  }

  void _onMapEvent(MapEvent event) {
    if (event is MapEventMoveEnd || event is MapEventScrollWheelZoom) {
      final newZoom = _map.camera.zoom;
      if ((newZoom - _currentZoom).abs() > 0.25) {
        _currentZoom = newZoom;
        _rebuildClusters();
      }
    }
  }

  void _expandCluster(_Cluster c) =>
      _map.move(c.pos, (_currentZoom + 2.5).clamp(0, 19).toDouble());

  // ── Selection ─────────────────────────────────────────────────────────────

  void _selectMarker(_MarkerData m) {
    HapticFeedback.lightImpact();
    setState(() => _selected = m);
    _cardAC.forward(from: 0);
    _map.move(m.pos, _currentZoom < 14 ? 14.5 : _currentZoom);
  }

  void _dismissCard() {
    _cardAC.reverse().then((_) {
      if (mounted) setState(() => _selected = null);
    });
  }

  void _openDetail() {
    if (_selected == null) return;
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      _slideRoute(
          ListingDetailPage(listingId: _selected!.id, listingType: _selected!.type)),
    );
  }

  void _showSnack(String msg, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          Icon(isError ? Icons.error_outline : Icons.check_circle_outline,
              color: kWhite, size: 18),
          const SizedBox(width: 10),
          Expanded(
              child: Text(msg,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
        backgroundColor:
        isError ? kColorFFE53935 : kColorFF43A047,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final mq             = MediaQuery.of(context);
    final top            = mq.padding.top;
    final bottom         = mq.padding.bottom;
    const topOverlayH    = 44.0 + 52.0 + 44.0 + 36.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          children: [
            // ── Map ───────────────────────────────────────────────────────
            Positioned.fill(
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom:   _currentZoom,
                  maxZoom:       19,
                  onMapEvent:    _onMapEvent,
                  onTap: (_, __) {
                    if (_selected != null) _dismissCard();
                    if (_showSuggestions) {
                      setState(() => _showSuggestions = false);
                      _searchFocus.unfocus();
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                    subdomains: const ['a', 'b', 'c', 'd'],
                    userAgentPackageName: 'com.example.final_rental_app2',
                    maxNativeZoom: 19,
                    errorTileCallback: (tile, error, stackTrace) =>
                        debugPrint('Tile error: $error'),
                  ),
                  MarkerLayer(
                    markers: _clusters.map((c) {
                      if (c.isSingle) {
                        final m   = c.single;
                        final sel = _selected?.id == m.id;
                        return Marker(
                          point:  m.pos,
                          width:  sel ? 56 : 42,
                          height: sel ? 64 : 50,
                          child: _Pin(
                            icon:  _iconOf(m.type),
                            color: _accentOf(m.type),
                            sel:   sel,
                            onTap: () => _selectMarker(m),
                          ),
                        );
                      }
                      return Marker(
                        point:  c.pos,
                        width:  60,
                        height: 60,
                        child: _ClusterBubble(
                          count: c.items.length,
                          types: c.items.map((m) => m.type).toSet(),
                          onTap: () => _expandCluster(c),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            // ── Top scrim ─────────────────────────────────────────────────
            Positioned(
              top: 0, left: 0, right: 0,
              height: top + topOverlayH,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin:  Alignment.topCenter,
                      end:    Alignment.bottomCenter,
                      colors: [
                        _bg.withOpacity(0.97),
                        _bg.withOpacity(0.85),
                        _bg.withOpacity(0.35),
                        kTransparent,
                      ],
                      stops: const [0.0, 0.5, 0.82, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // ── Row 1: Back + Count badge + Refresh ───────────────────────
            Positioned(
              top: top + 10, left: 16, right: 16,
              child: Row(children: [
                _Btn(
                    icon:  Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context)),
                const SizedBox(width: 10),
                Expanded(
                  child: _CountBadge(
                    shown:          _visibleMarkers.length,
                    total:          _all.length,
                    locationFilter: _locationFilter,
                  ),
                ),
                const SizedBox(width: 10),
                _Btn(
                  icon:     Icons.refresh_rounded,
                  onTap:    () => _fetchAll(refresh: true),
                  spinning: _loading,
                ),
              ]),
            ),

            // ── Row 2: Search bar ─────────────────────────────────────────
            Positioned(
              top: top + 64, left: 16, right: 16,
              child: _SearchBar(
                controller: _searchCtrl,
                focusNode:  _searchFocus,
                isLoading:  _searchLoading,
                isFiltered: _locationFilter != null,
                onChanged:  _onSearchChanged,
                onClear:    _clearSearch,
              ),
            ),

            // ── Suggestions dropdown ──────────────────────────────────────
            if (_showSuggestions && _suggestions.isNotEmpty)
              Positioned(
                top: top + 120, left: 16, right: 16,
                child: _SuggestionsList(
                  suggestions: _suggestions,
                  onSelected:  _onSuggestionSelected,
                ),
              ),

            // ── Row 3: Filter chips ───────────────────────────────────────
            if (!_showSuggestions)
              Positioned(
                top: top + 124, left: 0, right: 0,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    _Chip(
                      label:  AppStrings.s("period_all"),
                      icon:   Icons.layers_rounded,
                      color:  _purple,
                      active: _typeFilter == 'all',
                      count:  _countAll,
                      onTap:  () {
                        setState(() => _typeFilter = 'all');
                        _rebuildClusters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label:  AppStrings.s("tab_houses"),
                      icon:   Icons.home_rounded,
                      color:  _purple,
                      active: _typeFilter == 'houses',
                      count:  _countHouses,
                      onTap:  () {
                        setState(() => _typeFilter = 'houses');
                        _rebuildClusters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label:  AppStrings.s("tab_cars"),
                      icon:   Icons.directions_car_rounded,
                      color:  _teal,
                      active: _typeFilter == 'cars',
                      count:  _countCars,
                      onTap:  () {
                        setState(() => _typeFilter = 'cars');
                        _rebuildClusters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label:  AppStrings.s("tab_garages"),
                      icon:   Icons.garage_rounded,
                      color:  _orange,
                      active: _typeFilter == 'garages',
                      count:  _countGarages,
                      onTap:  () {
                        setState(() => _typeFilter = 'garages');
                        _rebuildClusters();
                      },
                    ),
                  ]),
                ),
              ),

            // ── Right-side zoom + GPS controls ────────────────────────────
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve:    Curves.easeOutCubic,
              right:    16,
              bottom:   (_selected != null ? 225 : 30) + bottom,
              child: Column(children: [
                _Btn(
                    icon:  Icons.add_rounded,
                    onTap: () =>
                        _map.move(_map.camera.center, _map.camera.zoom + 1)),
                const SizedBox(height: 8),
                _Btn(
                    icon:  Icons.remove_rounded,
                    onTap: () =>
                        _map.move(_map.camera.center, _map.camera.zoom - 1)),
                const SizedBox(height: 8),
                _Btn(
                  icon:        Icons.my_location_rounded,
                  onTap:       _goToMyLocation,
                  spinning:    _gpsLoading,
                  activeColor: _purple,
                ),
              ]),
            ),

            // ── Loading pill ──────────────────────────────────────────────
            if (_loading)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: FadeTransition(
                      opacity: _pulse,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 14),
                        decoration: BoxDecoration(
                          color:         kWhite,
                          borderRadius:  BorderRadius.circular(50),
                          boxShadow: [
                            BoxShadow(
                                color:     _purple.withOpacity(0.15),
                                blurRadius: 24,
                                offset:    const Offset(0, 8)),
                            BoxShadow(
                                color:     kBlack.withOpacity(0.06),
                                blurRadius: 8),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                  valueColor:
                                  AlwaysStoppedAnimation(_purple)),
                            ),
                            const SizedBox(width: 12),
                            Text(AppStrings.s("loading_listings"),
                                style: TextStyle(
                                    fontSize:   13,
                                    fontWeight: FontWeight.w600,
                                    color:      _ink)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // ── Bottom listing card ───────────────────────────────────────
            if (_selected != null)
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: SlideTransition(
                  position: _cardSlide,
                  child: FadeTransition(
                    opacity: _cardFade,
                    child: ScaleTransition(
                      scale:     _cardScale,
                      alignment: Alignment.bottomCenter,
                      child: _Card(
                        marker:     _selected!,
                        accent:     _accentOf(_selected!.type),
                        icon:       _iconOf(_selected!.type),
                        onClose:    _dismissCard,
                        onDetails:  _openDetail,
                        safeBottom: bottom,
                      ),
                    ),
                  ),
                ),
              ),

            // ── Map attribution ───────────────────────────────────────────
            Positioned(
              bottom: bottom + 10, left: 10,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity:  _selected != null ? 0.0 : 0.85,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color:        kWhite.withOpacity(0.82),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(AppStrings.s("cartodb"),
                      style: TextStyle(fontSize: 9, color: _muted)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Search bar
// ─────────────────────────────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode             focusNode;
  final bool                  isLoading;
  final bool                  isFiltered;
  final ValueChanged<String>  onChanged;
  final VoidCallback          onClear;

  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.isLoading,
    required this.isFiltered,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color:        kWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFiltered ? _purple.withOpacity(0.45) : _border,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
              color:     kBlack.withOpacity(0.08),
              blurRadius: 18,
              offset:    const Offset(0, 4)),
          if (isFiltered)
            BoxShadow(color: _purple.withOpacity(0.12), blurRadius: 12),
        ],
      ),
      child: Row(children: [
        const SizedBox(width: 14),
        Icon(Icons.search_rounded,
            color: isFiltered ? _purple : _muted, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: controller,
            focusNode:  focusNode,
            onChanged:  onChanged,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: _ink),
            decoration: InputDecoration(
              hintText:       AppStrings.s("search_city_state_or_country"),
              hintStyle: TextStyle(
                  color:      _muted,
                  fontSize:   13,
                  fontWeight: FontWeight.w500),
              border:         InputBorder.none,
              isDense:        true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        if (isLoading)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 16, height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(_purple)),
            ),
          )
        else if (controller.text.isNotEmpty)
          GestureDetector(
            onTap: onClear,
            child: Container(
              margin:  const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isFiltered
                    ? _purple.withOpacity(0.12)
                    : kGrey100,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close_rounded,
                  size:  14,
                  color: isFiltered ? _purple : _muted),
            ),
          ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Suggestions dropdown
// ─────────────────────────────────────────────────────────────────────────────

class _SuggestionsList extends StatelessWidget {
  final List<LocationSuggestion>        suggestions;
  final ValueChanged<LocationSuggestion> onSelected;

  const _SuggestionsList(
      {required this.suggestions, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:        kWhite,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: _border, width: 1.5),
        boxShadow: [
          BoxShadow(
              color:      kBlack.withOpacity(0.10),
              blurRadius: 24,
              offset:     const Offset(0, 8)),
          BoxShadow(
              color:      _purple.withOpacity(0.06),
              blurRadius: 8),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: suggestions.asMap().entries.map((entry) {
            final i      = entry.key;
            final s      = entry.value;
            final isLast = i == suggestions.length - 1;

            final IconData icon;
            if (s.zoom <= 6.0)      icon = Icons.public_rounded;
            else if (s.zoom <= 9.0) icon = Icons.map_rounded;
            else                    icon = Icons.location_city_rounded;

            return InkWell(
              onTap: () => onSelected(s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color:        _purple.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(icon, color: _purple, size: 16),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.displayName,
                          style: const TextStyle(
                              fontSize:   13,
                              fontWeight: FontWeight.w600,
                              color:      _ink),
                        ),
                      ),
                      const Icon(Icons.north_west_rounded,
                          size: 13, color: _muted),
                    ]),
                  ),
                  if (!isLast)
                    Divider(
                        height: 1,
                        thickness: 1,
                        color: _border,
                        indent: 58),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cluster bubble
// ─────────────────────────────────────────────────────────────────────────────

class _ClusterBubble extends StatefulWidget {
  final int        count;
  final Set<String> types;
  final VoidCallback onTap;
  const _ClusterBubble(
      {required this.count, required this.types, required this.onTap});
  @override
  State<_ClusterBubble> createState() => _ClusterBubbleState();
}

class _ClusterBubbleState extends State<_ClusterBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat(reverse: true);
  late final Animation<double> _ring =
  Tween<double>(begin: 0.80, end: 1.0)
      .animate(CurvedAnimation(parent: _ac, curve: Curves.easeInOut));

  @override
  void dispose() { _ac.dispose(); super.dispose(); }

  Color get _color {
    if (widget.types.contains('houses')) return _purple;
    if (widget.types.contains('cars'))   return _teal;
    return _orange;
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.count < 10 ? 44.0 : widget.count < 50 ? 50.0 : 56.0;
    return GestureDetector(
      onTap:     widget.onTap,
      behavior:  HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _ring,
        builder: (_, __) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width:  size * _ring.value * 1.45,
              height: size * _ring.value * 1.45,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:  _color.withOpacity(0.08 * _ring.value),
                border: Border.all(
                    color: _color.withOpacity(0.18), width: 1),
              ),
            ),
            Container(
              width: size * 1.18, height: size * 1.18,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _color.withOpacity(0.14)),
            ),
            Container(
              width: size, height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Color.lerp(_color, kWhite, 0.25)!,
                    _color,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                      color:      _color.withOpacity(0.40),
                      blurRadius: 14,
                      offset:     const Offset(0, 4)),
                ],
              ),
              child: Center(
                child: Text(
                  widget.count > 999 ? '999+' : '${widget.count}',
                  style: const TextStyle(
                      color:      kWhite,
                      fontSize:   14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Single pin
// ─────────────────────────────────────────────────────────────────────────────

class _Pin extends StatefulWidget {
  final IconData     icon;
  final Color        color;
  final bool         sel;
  final VoidCallback onTap;
  const _Pin(
      {required this.icon,
        required this.color,
        required this.sel,
        required this.onTap});
  @override
  State<_Pin> createState() => _PinState();
}

class _PinState extends State<_Pin> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);
  late final Animation<double> _halo =
  Tween<double>(begin: 0.82, end: 1.0)
      .animate(CurvedAnimation(parent: _ac, curve: Curves.easeInOut));

  @override
  void dispose() { _ac.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:    widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _halo,
        builder: (_, __) => Stack(
          alignment:    Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            if (widget.sel)
              Positioned(
                top: -4, left: 0, right: 0,
                child: Center(
                  child: Container(
                    width:  56 * _halo.value,
                    height: 56 * _halo.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color
                          .withOpacity(0.10 * _halo.value),
                      border: Border.all(
                          color: widget.color.withOpacity(0.22),
                          width: 1.5),
                    ),
                  ),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 230),
                  curve:    Curves.easeOutBack,
                  width:    widget.sel ? 36 : 28,
                  height:   widget.sel ? 36 : 28,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        widget.color,
                        Color.lerp(widget.color, kWhite, 0.22)!,
                      ],
                      begin: Alignment.topLeft,
                      end:   Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: kWhite,
                        width: widget.sel ? 2.5 : 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: widget.color
                            .withOpacity(widget.sel ? 0.55 : 0.30),
                        blurRadius: widget.sel ? 18 : 10,
                        offset:     const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(widget.icon,
                      color: kWhite,
                      size:  widget.sel ? 18 : 13),
                ),
                SizedBox(
                  width:  widget.sel ? 10 : 8,
                  height: widget.sel ? 8  : 6,
                  child:  CustomPaint(
                      painter: _TailPainter(widget.color)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Tail painter
// ─────────────────────────────────────────────────────────────────────────────

class _TailPainter extends CustomPainter {
  final Color color;
  _TailPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(
        path, Paint()..color = color..style = PaintingStyle.fill);
    canvas.drawPath(
      path,
      Paint()
        ..color       = kWhite.withOpacity(0.30)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
//  Count badge
// ─────────────────────────────────────────────────────────────────────────────

class _CountBadge extends StatelessWidget {
  final int             shown, total;
  final LocationSuggestion? locationFilter;
  const _CountBadge(
      {required this.shown,
        required this.total,
        this.locationFilter});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: _cardDecor(),
      child: Row(children: [
        Container(
          width: 30, height: 30,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              _purple.withOpacity(0.15),
              _teal.withOpacity(0.12),
            ]),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.map_rounded, color: _purple, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize:       MainAxisSize.min,
            children: [
              Text(
                '$shown listing${shown == 1 ? '' : 's'}',
                style: const TextStyle(
                    fontSize:   13,
                    fontWeight: FontWeight.w800,
                    color:      _ink,
                    letterSpacing: -0.1),
              ),
              Text(
                locationFilter != null
                    ? 'in "${locationFilter!.label}"'
                    : 'of $total loaded',
                style: const TextStyle(
                    fontSize:   10,
                    fontWeight: FontWeight.w500,
                    color:      _muted),
              ),
            ],
          ),
        ),
        if (locationFilter != null)
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color:        _purple.withOpacity(0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(AppStrings.s("filtered"),
                style: TextStyle(
                    fontSize:   9,
                    fontWeight: FontWeight.w800,
                    color:      _purple)),
          ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Icon button
// ─────────────────────────────────────────────────────────────────────────────

class _Btn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;
  final bool         spinning;
  final Color?       activeColor;
  const _Btn(
      {required this.icon,
        required this.onTap,
        this.spinning = false,
        this.activeColor});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44, height: 44,
        decoration: _cardDecor(radius: 14),
        child: spinning
            ? Padding(
          padding: const EdgeInsets.all(12),
          child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(_purple)),
        )
            : Icon(icon, color: activeColor ?? _ink, size: 19),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Filter chip
// ─────────────────────────────────────────────────────────────────────────────

class _Chip extends StatelessWidget {
  final String       label;
  final IconData     icon;
  final Color        color;
  final bool         active;
  final int          count;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.icon,
    required this.color,
    required this.active,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve:    Curves.easeOut,
        padding:  const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color:        active ? color : kWhite,
          borderRadius: BorderRadius.circular(32),
          boxShadow: active
              ? [
            BoxShadow(
                color:      color.withOpacity(0.32),
                blurRadius: 14,
                offset:     const Offset(0, 4))
          ]
              : [
            BoxShadow(
                color:      kBlack.withOpacity(0.07),
                blurRadius: 10,
                offset:     const Offset(0, 3))
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size:  14,
                color: active ? kWhite : color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize:   12,
                    fontWeight: FontWeight.w700,
                    color:      active ? kWhite : _ink)),
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding:  const EdgeInsets.symmetric(
                  horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: active
                    ? kWhite.withOpacity(0.25)
                    : color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(AppStrings.s("0").replaceAll("{0}", "$count"),
                style: TextStyle(
                    fontSize:   10,
                    fontWeight: FontWeight.w800,
                    color:      active ? kWhite : color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Bottom listing card
// ─────────────────────────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final _MarkerData  marker;
  final Color        accent;
  final IconData     icon;
  final VoidCallback onClose, onDetails;
  final double       safeBottom;

  const _Card({
    required this.marker,
    required this.accent,
    required this.icon,
    required this.onClose,
    required this.onDetails,
    required this.safeBottom,
  });

  @override
  Widget build(BuildContext context) {
    final d      = marker.data;
    final images = d['images'] as List? ?? [];
    final title  = d['title']  as String? ?? 'No title';
    final city   = d['city']   as String? ?? '';
    final sym    = d['currencySymbol'] ?? d['currency'] ?? '\$';
    final price  = (d['price'] as num?)?.toInt() ?? 0;
    final period = d['rentalPeriod'] == 'day' ? '/day' : '/mo';

    return Container(
      margin: EdgeInsets.fromLTRB(14, 0, 14, 18 + safeBottom),
      decoration: BoxDecoration(
        color:        kWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color:      kBlack.withOpacity(0.10),
              blurRadius: 28,
              offset:     const Offset(0, -4)),
          BoxShadow(
              color:      accent.withOpacity(0.08),
              blurRadius: 20,
              offset:     const Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                  color:        _border,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      width: 100, height: 110,
                      child: images.isNotEmpty
                          ? Image.network(
                        images[0] as String,
                        fit:          BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _placeholder(accent, icon),
                      )
                          : _placeholder(accent, icon),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment:  MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color:        accent.withOpacity(0.09),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 10, color: accent),
                              const SizedBox(width: 4),
                              Text(_labelOf(marker.type),
                                  style: TextStyle(
                                      fontSize:   10,
                                      fontWeight: FontWeight.w700,
                                      color:      accent)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(title,
                            style: const TextStyle(
                                fontSize:   15,
                                fontWeight: FontWeight.w800,
                                color:      _ink,
                                height:     1.25,
                                letterSpacing: -0.2)),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 2,
                          runSpacing: 2,
                          children: [
                            Text(AppStrings.s("0_1").replaceAll("{1}", "$price").replaceAll("{0}", "$sym"),
                                style: TextStyle(
                                    fontSize:   20,
                                    fontWeight: FontWeight.w900,
                                    color:      accent,
                                    letterSpacing: -0.6)),
                            Padding(
                              padding:
                              const EdgeInsets.only(bottom: 2),
                              child: Text(period,
                                  style: TextStyle(
                                      fontSize:   11,
                                      fontWeight: FontWeight.w600,
                                      color: accent.withOpacity(0.7))),
                            ),
                          ],
                        ),
                        if (city.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Row(children: [
                            const Icon(Icons.location_on_rounded,
                                size: 11, color: _muted),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(city,
                                  style: const TextStyle(
                                      fontSize:   11,
                                      color:      _muted,
                                      fontWeight: FontWeight.w500)),
                            ),
                          ]),
                        ],
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: onClose,
                    child: Container(
                      margin:  const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color:  _bg,
                        shape:  BoxShape.circle,
                        border: Border.all(color: _border),
                      ),
                      child: const Icon(Icons.close_rounded,
                          size: 13, color: _muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding:
            const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 1,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [
                  kTransparent,
                  _border,
                  _border,
                  kTransparent
                ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: GestureDetector(
              onTap: onDetails,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent,
                      Color.lerp(accent, _teal, 0.3)!,
                    ],
                    begin: Alignment.centerLeft,
                    end:   Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color:      accent.withOpacity(0.35),
                        blurRadius: 16,
                        offset:     const Offset(0, 6)),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.open_in_new_rounded,
                        color: kWhite, size: 16),
                    SizedBox(width: 8),
                    Text(AppStrings.s("view_full_details"),
                        style: TextStyle(
                            fontSize:   14,
                            fontWeight: FontWeight.w800,
                            color:      kWhite,
                            letterSpacing: 0.2)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(Color accent, IconData icon) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          accent.withOpacity(0.08),
          accent.withOpacity(0.15),
        ],
        begin: Alignment.topLeft,
        end:   Alignment.bottomRight,
      ),
    ),
    child: Icon(icon, color: accent.withOpacity(0.38), size: 32),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

BoxDecoration _cardDecor({double radius = 16}) => BoxDecoration(
  color:        kWhite,
  borderRadius: BorderRadius.circular(radius),
  boxShadow: [
    BoxShadow(
        color:      kBlack.withOpacity(0.07),
        blurRadius: 18,
        offset:     const Offset(0, 4)),
    BoxShadow(
        color:      kBlack.withOpacity(0.04),
        blurRadius: 4,
        offset:     const Offset(0, 1)),
  ],
);

PageRouteBuilder _slideRoute(Widget page) => PageRouteBuilder(
  pageBuilder: (_, __, ___) => page,
  transitionDuration: const Duration(milliseconds: 380),
  transitionsBuilder: (_, anim, __, child) => SlideTransition(
    position: Tween<Offset>(
        begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
        CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
    child: FadeTransition(opacity: anim, child: child),
  ),
);
