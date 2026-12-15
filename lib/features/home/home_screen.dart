// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:async';

import 'package:final_rental_app2/features/home/widgets/ListingCard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import '../../location/Locationsetupscreen.dart';
import '../../translation/App Strings.dart';
import '../../translation/Translation Provider.dart';
import '../profile/profile_page.dart';
import '../listings/detailpage.dart';
import 'app_constants.dart';
import 'filter/filter.dart';
import 'filter/listing_filter.dart';
import 'map_screen.dart';
import 'location_search.dart';
import 'widgets/home_header.dart';
import 'widgets/home_bottom_nav.dart';
import 'widgets/ad_banner_card.dart';
import 'widgets/ad_manager.dart';
import '../chat/messages.dart';

/// How broadly the home feed searches around the user's saved location.
enum LocationScope { city, state, country }

class HomePage extends StatefulWidget {
  final String country;
  final String state;
  final String city;

  const HomePage({
    Key? key,
    required this.country,
    required this.state,
    required this.city,
  }) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  // ── Controllers ───────────────────────────────────────────────────────────
  late final TabController _tabController;
  late final AnimationController _fadeController;
  late final AnimationController _slideController;
  late final AnimationController _fabController;
  late final AnimationController _shimmerController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fabScaleAnimation;
  late final Animation<double> _fabRotationAnimation;
  late final Animation<double> _shimmerAnimation;

  // ── User / state ──────────────────────────────────────────────────────────
  String? userCity;
  String? userState;
  String? userCountry;
  int _selectedNavIndex = 0;
  bool _showBackToTop = false;
  int _lastTabIndex = 0;
  // ── Search ────────────────────────────────────────────────────────────────
  String _locationQuery = '';
  LocationSuggestion? _selectedLocation;

  // ── Location scope (city / state / country) ─────────────────────────────
  LocationScope _scope = LocationScope.city;

  String _scopeValue() {
    switch (_scope) {
      case LocationScope.city:
        return userCity ?? '';
      case LocationScope.state:
        return userState ?? '';
      case LocationScope.country:
        return userCountry ?? '';
    }
  }

  // ── Chrome (header / bottom-nav) visibility ─────────────────────────────
  // Facebook/Airbnb-style: hide header + bottom nav on scroll down,
  // show them again on scroll up (or when the list is back at the top).
  // While hidden, a floating "Carte" (map) pill button appears instead.
  bool _chromeVisible = true;
  double _lastScrollOffset = 0;
  static const double _scrollHideThreshold = 6;

  // Outer scroll controller for back-to-top detection

  final Map<String, ListingFilter> _filters = {
    'houses': ListingFilter.empty,
    'cars': ListingFilter.empty,
    'garages': ListingFilter.empty,
  };

  // ── Pagination ────────────────────────────────────────────────────────────
  final Map<String, QueryDocumentSnapshot?> lastDocuments = {
    'houses': null,
    'cars': null,
    'garages': null,
  };
  final Map<String, List<Map<String, dynamic>>> allListings = {
    'houses': [],
    'cars': [],
    'garages': [],
  };
  final Map<String, bool> isLoading = {
    'houses': false,
    'cars': false,
    'garages': false,
  };
  final Map<String, bool> hasMore = {
    'houses': true,
    'cars': true,
    'garages': true,
  };
  final Map<String, ScrollController> scrollControllers = {
    'houses': ScrollController(),
    'cars': ScrollController(),
    'garages': ScrollController(),
  };
  final Map<String, int> _totalCounts = {'houses': 0, 'cars': 0, 'garages': 0};
  Set<String> favorites = {};
  final Set<String> _favoritingInFlight = {};

  // ── Combined + filtered caches ────────────────────────────────────────────
  final Map<String, List<Map<String, dynamic>>?> _filteredCache = {
    'houses': null,
    'cars': null,
    'garages': null,
  };

  // ── Tab helpers ───────────────────────────────────────────────────────────
  static const _types = ['houses', 'cars', 'garages'];
  static const _tabIcons = [
    Icons.home_rounded,
    Icons.directions_car_rounded,
    Icons.warehouse_rounded,
  ];
  String get _currentType => _types[_tabController.index];

  /// Plural, translated category label ("Houses" / "Cars" / "Garages").
  static String _pluralTypeLabel(String type) {
    switch (type) {
      case 'houses':
        return AppStrings.s('tab_houses');
      case 'cars':
        return AppStrings.s('tab_cars');
      default:
        return AppStrings.s('tab_garages');
    }
  }

  /// Singular, translated category label ("House" / "Car" / "Garage").
  /// BUGFIX: this replaces the old `type.substring(0, type.length - 1)`
  /// hack used in the empty state ("houses" → "house" by chopping the
  /// trailing 's'). It happened to work for these three specific English
  /// collection names but couldn't be translated and would silently break
  /// if a collection name ever changed.
  static String _singularTypeLabel(String type) {
    switch (type) {
      case 'houses':
        return AppStrings.s('type_house');
      case 'cars':
        return AppStrings.s('type_car');
      default:
        return AppStrings.s('type_garage');
    }
  }

  Future<void> _loadTotalCount(String type) async {
    try {
      Query base = FirebaseFirestore.instance.collection(type);

      if (_locationQuery.isNotEmpty) {
        // No server-side text search on 'city'+'state'+'country' combined,
        // so for a free-text query we fall back to filtered.length instead
        // (see _sectionHeader below) — count() can't do the fuzzy match.
        return;
      }

      switch (_scope) {
        case LocationScope.city:
          base = base.where('city', isEqualTo: userCity);
          break;
        case LocationScope.state:
          base = base.where('state', isEqualTo: userState);
          break;
        case LocationScope.country:
          base = base.where('country', isEqualTo: userCountry);
          break;
      }
      // Keep it consistent with the empty-state filter: only count active listings.
      base = base.where('isActive', isNotEqualTo: false);

      final agg = await base.count().get();
      if (!mounted) return;
      setState(() => _totalCounts[type] = agg.count ?? 0);
    } catch (e) {
      debugPrint('Error loading total count for $type: $e');
    }
  }

  Future<void> _loadAllTotalCounts() async {
    await Future.wait(_types.map(_loadTotalCount));
  }

  Future<void> _loadInitialListings() async {
    await Future.wait(_types.map(_loadMoreListings));
    unawaited(_loadAllTotalCounts());
  }
  // ─── Lifecycle ────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _setupScrollListeners();
    _initializeData();
    AdManager.instance.loadInterstitial();
  }

  void _initAnimations() {
    _tabController = TabController(length: 3, vsync: this);

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _fabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fabScaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fabController, curve: Curves.elasticOut),
    );
    _fabRotationAnimation = Tween<double>(
      begin: 0.0,
      end: 0.125,
    ).animate(CurvedAnimation(parent: _fabController, curve: Curves.easeInOut));

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _shimmerAnimation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _slideController.forward();
    });
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) _fabController.forward();
    });

    _lastTabIndex = _tabController.index;
    _tabController.addListener(() {
      if (_tabController.index == _lastTabIndex) return;
      _lastTabIndex = _tabController.index;
      // Reset scroll tracking for the newly-selected tab and make sure
      // the chrome is visible again when switching tabs — avoids the
      // header/nav staying hidden just because the previous tab was
      // scrolled down.
      _lastScrollOffset = 0;
      _chromeVisible = true;
      if (mounted) setState(() {});
      _fabController.reverse().then((_) {
        if (mounted) _fabController.forward();
      });
    });
  }

  // Per-type scroll listeners, kept so we can remove exactly the ones we
  // added (previously one of the two listeners was never removed in
  // dispose(), and both were hard-wired to _currentType instead of the
  // controller that actually fired).
  final Map<String, VoidCallback> _scrollListeners = {};

  void _setupScrollListeners() {
    for (final type in _types) {
      void listener() => _onScrollFor(type);
      _scrollListeners[type] = listener;
      scrollControllers[type]!.addListener(listener);
    }
  }

  void _onScrollFor(String type) {
    final ctrl = scrollControllers[type]!;
    if (!ctrl.hasClients) return;

    // Infinite-scroll pagination — tied to whichever controller fired,
    // not whatever tab happens to be selected.
    if (ctrl.position.pixels >= ctrl.position.maxScrollExtent - 200) {
      _loadMoreListings(type);
    }

    // Chrome show/hide + back-to-top only matter for the tab currently
    // on screen.
    if (type == _currentType) {
      final offset = ctrl.offset;
      final delta = offset - _lastScrollOffset;

      if (offset <= 0) {
        // Always show the chrome once the user is back at the top.
        if (!_chromeVisible && mounted) setState(() => _chromeVisible = true);
      } else if (delta > _scrollHideThreshold && _chromeVisible) {
        // Scrolling down past the threshold → hide header + bottom nav,
        // reveal the floating map button.
        if (mounted) setState(() => _chromeVisible = false);
      } else if (delta < -_scrollHideThreshold && !_chromeVisible) {
        // Scrolling up past the threshold → bring the chrome back.
        if (mounted) setState(() => _chromeVisible = true);
      }
      _lastScrollOffset = offset;

      final show = ctrl.offset > 400;
      if (show != _showBackToTop && mounted)
        setState(() => _showBackToTop = show);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _fabController.dispose();
    _shimmerController.dispose();

    for (final entry in scrollControllers.entries) {
      final listener = _scrollListeners[entry.key];
      if (listener != null) entry.value.removeListener(listener);
      entry.value.dispose();
    }
    super.dispose();
  }

  // ─── Data ─────────────────────────────────────────────────────────────────

  Future<void> _initializeData() async {
    await _loadUserLocation();
    if (userCity != null) {
      await Future.wait([_loadFavorites(), _loadInitialListings()]);
    }
  }

  Future<void> _loadUserLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final city = prefs.getString('city');
    final state = prefs.getString('state');
    final country = prefs.getString('country');

    if (city == null || state == null || country == null) {
      if (mounted) Navigator.pushReplacementNamed(context, '/location-setup');
      return;
    }
    if (mounted) {
      setState(() {
        userCity = city;
        userState = state;
        userCountry = country;
      });
    }
  }

  Future<void> _loadFavorites() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && doc.data()?['favorites'] != null && mounted) {
        setState(() => favorites = Set<String>.from(doc['favorites'] as List));
      }
    } catch (e) {
      debugPrint('Error loading favorites: $e');
    }
  }

  int _searchRequestId = 0;

  Future<void> _refreshListings() async {
    final requestId = ++_searchRequestId;
    if (mounted) {
      setState(() {
        for (final t in _types) {
          allListings[t] = [];
          lastDocuments[t] = null;
          hasMore[t] = true;
          isLoading[t] = false;
          _filteredCache[t] = null;
        }
      });
    }
    await _loadInitialListings();
    if (requestId != _searchRequestId)
      return; // a newer search superseded this one
    if (mounted) _showToast(AppStrings.s('listings_updated'), isError: false);
  }

  Future<void> _loadMoreListings(String type) async {
    if (isLoading[type]! || !hasMore[type]!) return;
    final requestId = _searchRequestId;
    if (mounted) setState(() => isLoading[type] = true);

    try {
      Query q;
      if (_locationQuery.isNotEmpty) {
        q = FirebaseFirestore.instance
            .collection(type)
            .orderBy('createdAt', descending: true)
            .limit(200);
        if (lastDocuments[type] != null) {
          q = q.startAfterDocument(lastDocuments[type]!);
        }
      } else {
        // Scoped to city (default), or widened to state/country when the
        // user picks that from the location-scope sheet.
        Query base = FirebaseFirestore.instance.collection(type);
        switch (_scope) {
          case LocationScope.city:
            base = base.where('city', isEqualTo: userCity);
            break;
          case LocationScope.state:
            base = base.where('state', isEqualTo: userState);
            break;
          case LocationScope.country:
            base = base.where('country', isEqualTo: userCountry);
            break;
        }
        q = base.orderBy('createdAt', descending: true).limit(10);
        if (lastDocuments[type] != null) {
          q = q.startAfterDocument(lastDocuments[type]!);
        }
      }

      final snap = await q.get();
      if (requestId != _searchRequestId) return; // stale response, discard

      if (snap.docs.isEmpty) {
        if (mounted) setState(() => hasMore[type] = false);
        return;
      }

      final fresh = snap.docs
          .map((d) => {'id': d.id, ...d.data() as Map<String, dynamic>})
          .toList();

      if (mounted) {
        setState(() {
          allListings[type]!.addAll(fresh);
          lastDocuments[type] = snap.docs.last;
          hasMore[type] =
              snap.docs.length == (_locationQuery.isNotEmpty ? 200 : 10);
          _filteredCache[type] = null;
        });
      }
    } catch (e) {
      debugPrint('Error loading $type: $e');
      if (requestId == _searchRequestId)
        _showToast(AppStrings.s('failed_load_listings'), isError: true);
    } finally {
      if (mounted && requestId == _searchRequestId) {
        final continueLocationSearch =
            _locationQuery.isNotEmpty &&
            hasMore[type]! &&
            _getFiltered(type).isEmpty;
        setState(() => isLoading[type] = false);
        // Empty search states can have no listing cards to scroll through.
        // Keep paging until a match is found or the query is exhausted.
        if (continueLocationSearch) {
          scheduleMicrotask(() => _loadMoreListings(type));
        }
      }
    }
  }

  // ─── Scroll ───────────────────────────────────────────────────────────────

  void _scrollToTop() {
    scrollControllers[_currentType]!.animateTo(
      0,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
    );
  }

  // ─── Favorites ────────────────────────────────────────────────────────────

  void _toggleFavorite(String listingId) async {
    // Guard against double-taps firing two concurrent writes for the
    // same listing (previously nothing stopped a rapid double-tap from
    // racing itself and leaving favorites in an inconsistent state).
    if (listingId.isEmpty || _favoritingInFlight.contains(listingId)) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.pushNamed(
        context,
        '/login',
        arguments: {'redirectRoute': '/home'},
      );
      return;
    }
    final wasAdded = !favorites.contains(listingId);
    setState(() {
      _favoritingInFlight.add(listingId);
      wasAdded ? favorites.add(listingId) : favorites.remove(listingId);
    });
    try {
      // set(..., merge: true) instead of update(): update() throws if the
      // user's Firestore doc doesn't exist yet (e.g. a brand-new account
      // that never got a profile doc created), which silently broke
      // favoriting for those users.
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'favorites': favorites.toList(),
      }, SetOptions(merge: true));
      if (mounted) {
        _showToast(
          wasAdded
              ? AppStrings.s('added_to_favorites')
              : AppStrings.s('removed_from_favorites'),
          isError: false,
        );
      }
    } catch (e) {
      // mounted check added — this runs after an await, so the widget may
      // have been disposed (user navigated away) by the time it resolves.
      if (mounted) {
        setState(
          () =>
              wasAdded ? favorites.remove(listingId) : favorites.add(listingId),
        );
        _showToast(AppStrings.s('failed_update_favorites'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _favoritingInFlight.remove(listingId));
    }
  }

  // ─── Navigation ───────────────────────────────────────────────────────────

  void _handleNavItemTap(int index) {
    HapticFeedback.lightImpact();

    if (index == 0) {
      setState(() => _selectedNavIndex = 0);
      _scrollToTop();
      return;
    }
    if (index == 1) {
      setState(() => _selectedNavIndex = 1);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MapScreen()),
      ).then((_) {
        if (mounted) setState(() => _selectedNavIndex = 0);
      });
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    Widget Function() builder;
    switch (index) {
      case 2:
        builder = () => ConversationsListPage();
        break;
      default:
        builder = () => ProfilePage();
        break;
    }

    if (user == null) {
      Navigator.pushNamed(
        context,
        '/login',
        arguments: {'redirectRoute': null},
      ).then((_) {
        if (!mounted) return;
        if (FirebaseAuth.instance.currentUser != null) {
          setState(() => _selectedNavIndex = index);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => builder()),
          ).then((_) {
            if (mounted) setState(() => _selectedNavIndex = 0);
          });
        }
      });
    } else {
      setState(() => _selectedNavIndex = index);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => builder()),
      ).then((_) {
        if (mounted) setState(() => _selectedNavIndex = 0);
      });
    }
  }

  void _handleAddButtonTap() {
    HapticFeedback.mediumImpact();
    final user = FirebaseAuth.instance.currentUser;
    final type = _currentType;
    if (user == null) {
      Navigator.pushNamed(
        context,
        '/login',
        arguments: {
          'redirectRoute': '/add-listing',
          'redirectArguments': {'type': type},
        },
      );
    } else {
      Navigator.pushNamed(
        context,
        '/add-listing',
        arguments: {'type': type},
      ).then((_) {
        if (mounted) _refreshListings();
      });
    }
  }

  void _navigateToDetail(String listingId, String type) {
    if (listingId.isEmpty) return;
    HapticFeedback.lightImpact();
    AdManager.instance.onDetailPageOpened(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ListingDetailPage(listingId: listingId, listingType: type),
      ),
    ).then((_) {
      if (mounted) _loadFavorites();
    });
  }

  void _openFilter() async {
    final type = _currentType;
    final result = await showFilterSheet(
      context,
      listingType: type,
      current: _filters[type]!,
    );
    if (result != null && mounted) {
      setState(() {
        _filters[type] = result;
        _filteredCache[type] = null;
      });
    }
  }

  void _showChangeLocationDialog() {
    showDialog(
      context: context,
      builder: (_) => ChangeLocationDialog(
        userCity: userCity,
        userState: userState,
        onConfirm: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => LocationSetupScreen()),
          ).then((_) async {
            if (!mounted) return;
            await _loadUserLocation();
            if (userCity != null) {
              setState(() {
                for (final t in _types) {
                  allListings[t] = [];
                  lastDocuments[t] = null;
                  hasMore[t] = true;
                  _filteredCache[t] = null;
                }
              });
              await _loadInitialListings();
            }
          });
        },
      ),
    );
  }

  // ─── Location scope (city / state / country) ─────────────────────────────

  void _setScope(LocationScope scope) {
    if (scope == _scope) return;
    setState(() {
      _scope = scope;
      for (final t in _types) {
        allListings[t] = [];
        lastDocuments[t] = null;
        hasMore[t] = true;
        _filteredCache[t] = null;
      }
    });
    _loadInitialListings();
  }

  void _showScopePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kTransparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kInkLight.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              AppStrings.s('browse_listings_in'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 8),
            _scopeOption(
              LocationScope.city,
              userCity ?? '',
              Icons.location_city_rounded,
            ),
            _scopeOption(
              LocationScope.state,
              userState ?? '',
              Icons.map_rounded,
            ),
            _scopeOption(
              LocationScope.country,
              userCountry ?? '',
              Icons.public_rounded,
            ),
            const Divider(height: 28),
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () {
                Navigator.pop(context);
                _showChangeLocationDialog();
              },
              leading: const Icon(
                Icons.edit_location_alt_rounded,
                color: kPrimary,
              ),
              title: Text(
                AppStrings.s('change_city'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: kInk,
                ),
              ),
            ),
            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }

  Widget _scopeOption(LocationScope scope, String label, IconData icon) {
    final selected = _scope == scope;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () {
        Navigator.pop(context);
        _setScope(scope);
      },
      leading: Icon(icon, color: selected ? kPrimary : kInkLight),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? kPrimary : kInk,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_rounded, color: kPrimary)
          : null,
    );
  }

  // ─── Filtering ────────────────────────────────────────────────────────────

  List<Map<String, dynamic>> _getFiltered(String type) {
    _filteredCache[type] ??= _applyFilters(allListings[type]!, type);
    return _filteredCache[type]!;
  }

  List<Map<String, dynamic>> _applyFilters(
    List<Map<String, dynamic>> src,
    String type,
  ) {
    var result = src;

    // 0. Hide inactive listings. A listing is considered active unless
    // its `isActive` field is explicitly `false` — this keeps older
    // listings (created before this field existed) visible by default.
    result = result.where((l) => l['isActive'] != false).toList();

    // 1. Location filter (set by HomeHeader search)
    if (_selectedLocation != null) {
      result = result.where(_selectedLocation!.matchesListing).toList();
    }

    // 2. Advanced ListingFilter (price, radius, amenities…)
    final filter = _filters[type]!;
    if (!filter.isEmpty) {
      result = result.where((l) {
        final lat = (l['latitude'] as num?)?.toDouble();
        final lng = (l['longitude'] as num?)?.toDouble();
        return filter.matches(l, lat: lat, lng: lng);
      }).toList();
    }

    return result;
  }

  // ─── Toast ────────────────────────────────────────────────────────────────

  void _showToast(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: kWhite,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: isError ? kError : kSuccess,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
        ),
      );
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  // Total height of the header block (search/location row + tabs row).
  // Used both to position the AnimatedPositioned header overlay and to
  // pad the top of each list so content starts below it.
  double _headerHeight(MediaQueryData mq) => mq.padding.top + 58 + 64;

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    final mq = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: kBg,
      body: Stack(
        children: [
          // ── Listings (full-bleed; header floats above it) ───────────────
          Positioned.fill(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: TabBarView(
                  controller: _tabController,
                  children: _types
                      .map((t) => _buildListingsView(t, mq))
                      .toList(),
                ),
              ),
            ),
          ),

          // ── Header (search/location + tabs) — hides on scroll down ─────
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            top: _chromeVisible ? 0 : -_headerHeight(mq),
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _chromeVisible ? 1 : 0,
              child: _buildHeaderBar(mq),
            ),
          ),

          // ── Back-to-top FAB ──────────────────────────────────────────────
          if (_showBackToTop)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOut,
              bottom: mq.padding.bottom + (_chromeVisible ? 90 : 24),
              right: 20,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 300),
                curve: Curves.elasticOut,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: FloatingActionButton(
                  mini: true,
                  onPressed: _scrollToTop,
                  backgroundColor: kSurface,
                  elevation: 4,
                  child: const Icon(
                    Icons.arrow_upward_rounded,
                    color: kPrimary,
                  ),
                ),
              ),
            ),

          // ── Bottom nav bar — hides on scroll down ───────────────────────
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            left: 0,
            right: 0,
            bottom: _chromeVisible ? 0 : -140,
            child: HomeBottomNavBar(
              selectedIndex: _selectedNavIndex,
              userState: userState,
              fabScaleAnimation: _fabScaleAnimation,
              fabRotationAnimation: _fabRotationAnimation,
              onNavItemTap: _handleNavItemTap,
              onAddTap: _handleAddButtonTap,
            ),
          ),

          // ── Floating "Carte" (map) pill — Airbnb-style, shows while
          //    the header/nav are hidden ─────────────────────────────────
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            left: 0,
            right: 0,
            bottom: _chromeVisible ? -70 : mq.padding.bottom + 20,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _chromeVisible ? 0 : 1,
              child: Center(child: _buildFloatingMapButton()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBar(MediaQueryData mq) {
    return Container(
      color: kBg,
      child: Column(
        children: [
          SizedBox(height: mq.padding.top),
          // ── header row ─────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: HomeHeader(
                userCity: userCity,
                userState: userState,
                // Tapping the city/location name now opens the scope
                // picker (city / state / country) instead of jumping
                // straight to "change my location". Changing the actual
                // saved location is still one tap away from inside that
                // sheet.
                onLocationTap: _showScopePicker,
                onFilterTap: _openFilter,
                activeFilterCount: _filters[_currentType]!.activeCount,
                onLocationSelected: (location) {
                  final query = location?.displayName ?? '';
                  if (location?.displayName == _selectedLocation?.displayName)
                    return;
                  setState(() {
                    _selectedLocation = location;
                    _locationQuery = query;
                    for (final t in _types) _filteredCache[t] = null;
                  });
                  _refreshListings();
                },
            ),
          ),
          // ── tabs ───────────────────────────────────────────────
          _buildTabs(),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          _tab(AppStrings.s('tab_houses'), Icons.home_rounded, 0),
          const SizedBox(width: 10),
          _tab(AppStrings.s('tab_cars'), Icons.directions_car_rounded, 1),
          const SizedBox(width: 10),
          _tab(AppStrings.s('tab_garages'), Icons.warehouse_rounded, 2),
        ],
      ),
    );
  }

  Widget _tab(String label, IconData icon, int index) {
    final sel = _tabController.index == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => _tabController.animateTo(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeInOut,
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: sel ? kPrimary : kSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: sel ? kPrimary : kPrimary.withOpacity(0.12),
              width: 1,
            ),
            boxShadow: sel
                ? [
                    BoxShadow(
                      color: kPrimary.withOpacity(0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: sel ? kWhite : kLight),
              const SizedBox(width: 5),
              // Tabs expand vertically when a translation wraps to more
              // than one line, instead of clipping the label in a fixed row.
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sel ? kWhite : kInkLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Floating map button ────────────────────────────────────────────────

  Widget _buildFloatingMapButton() {
    return Material(
      color: kTransparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MapScreen()),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          decoration: BoxDecoration(
            color: kInk,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: kBlack.withOpacity(0.35),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_rounded, color: kWhite, size: 18),
              const SizedBox(width: 8),
              // BUGFIX: was hardcoded French ('Carte') while every other
              // default string in the app is English — non-French users
              // always saw French here. Now routed through AppStrings.
              Text(
                AppStrings.s('map_button_label'),
                style: const TextStyle(
                  color: kWhite,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Listings view ────────────────────────────────────────────────────────

  Widget _buildListingsView(String type, MediaQueryData mq) {
    final filtered = _getFiltered(type);
    final title = _locationQuery.isNotEmpty
        ? AppStrings.s('results_for_query').replaceAll('{0}', _locationQuery)
        : AppStrings.s('listings_in_city').replaceAll('{0}', _scopeValue());

    final count = _locationQuery.isNotEmpty
        ? filtered.length
        : _totalCounts[type]!;
    final loading = isLoading[type]!;
    final adCount = filtered.isEmpty ? 0 : (filtered.length - 1) ~/ 5;
    final feedItemCount = filtered.length + adCount;
    final showLoadingFooter = loading && filtered.isNotEmpty;
    final skeletonCount = loading && filtered.isEmpty ? 4 : 0;

    return RefreshIndicator(
      onRefresh: _refreshListings,
      color: kPrimary,
      backgroundColor: kSurface,
      displacement: 40,
      strokeWidth: 3,
      child: (filtered.isEmpty && !isLoading[type]!)
          ? _buildEmptyState(type, mq)
          : ListView.builder(
              controller: scrollControllers[type],
              // Top padding matches the header height so content starts right
              // below it when the header is visible (it floats as an overlay
              // now instead of pushing the body down via Scaffold.appBar).
              padding: EdgeInsets.fromLTRB(
                16,
                _headerHeight(mq) + 16,
                16,
                mq.padding.bottom + 120,
              ),
              itemCount:
                  2 +
                  feedItemCount +
                  (showLoadingFooter ? 1 : 0) +
                  skeletonCount,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _sectionHeader(
                    title,
                    _tabIcons[_types.indexOf(type)],
                    count,
                  );
                }
                if (index == 1) return const SizedBox(height: 16);

                final slot = index - 2;
                if (slot < feedItemCount) {
                  // Keep the same ad cadence while creating cards only as they enter
                  // the viewport instead of allocating widgets for the whole feed.
                  if (slot > 0 && slot % 6 == 5) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: AdBannerCard(),
                    );
                  }

                  final listingIndex = slot - ((slot + 1) ~/ 6);
                  final listing = filtered[listingIndex];
                  final id = listing['id'] as String? ?? '';
                  return Padding(
                    key: ValueKey('listing_${type}_$id'),
                    padding: const EdgeInsets.only(bottom: 20),
                    child: ListingCard(
                      key: ValueKey('listing_card_${type}_$id'),
                      listing: listing,
                      type: type,
                      isFavorite: id.isNotEmpty && favorites.contains(id),
                      onTap: () => _navigateToDetail(id, type),
                      onFavoriteTap: () => _toggleFavorite(id),
                    ),
                  );
                }

                if (showLoadingFooter) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(kPrimary),
                      ),
                    ),
                  );
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: _skeletonCard(),
                );
              },
            ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, int count) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [kPrimary.withOpacity(0.15), kTeal.withOpacity(0.15)],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: kPrimary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
        ),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: kPrimary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              AppStrings.s("0").replaceAll("{0}", "$count"),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: kPrimary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ─── Skeleton ─────────────────────────────────────────────────────────────

  Widget _skeletonCard() {
    return AnimatedBuilder(
      animation: _shimmerAnimation,
      builder: (_, __) => Container(
        height: AppConstants.listingCardHeight,
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
          boxShadow: [
            BoxShadow(
              color: kOverlayLight,
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppConstants.cardBorderRadius),
                ),
                child: Stack(
                  children: [
                    Container(color: kSurfaceDark),
                    Transform.translate(
                      offset: Offset(_shimmerAnimation.value * 200, 0),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [kSurfaceDark, kBg, kSurfaceDark],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _shimmerBox(double.infinity, 16),
                    _shimmerBox(160, 13),
                    _shimmerBox(100, 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shimmerBox(double w, double h) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: kSurfaceDark,
      borderRadius: BorderRadius.circular(4),
    ),
  );

  // ─── Empty state ──────────────────────────────────────────────────────────

  Widget _buildEmptyState(String type, MediaQueryData mq) {
    final icon = _tabIcons[_types.indexOf(type)];
    final searching = _locationQuery.isNotEmpty;
    final pluralType = _pluralTypeLabel(type);
    final singularType = _singularTypeLabel(type);

    return ListView(
      controller: scrollControllers[type],
      padding: EdgeInsets.fromLTRB(
        40,
        _headerHeight(mq) + 24,
        40,
        mq.padding.bottom + 120,
      ),
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 800),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [kPrimary.withOpacity(0.2), kTeal.withOpacity(0.2)],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 60, color: kPrimary),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          searching
              ? AppStrings.s(
                  'no_results_for_query',
                ).replaceAll('{0}', _locationQuery)
              // BUGFIX: was `'No ${label}s in $userCity'` where label came
              // from `type.substring(0, type.length - 1)` — the same
              // fragile, untranslatable pluralization hack fixed in
              // FavoritesPage. Now uses the translated plural category
              // label directly instead of hand-rolling an "s" suffix.
              : AppStrings.s('no_listings_in_city')
                    .replaceAll('{0}', pluralType)
                    .replaceAll('{1}', _scopeValue()),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: kInk,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          searching
              ? AppStrings.s('try_different_location')
              : AppStrings.s(
                  'be_first_to_list',
                ).replaceAll('{0}', singularType),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: kInkLight, height: 1.5),
        ),
        const SizedBox(height: 32),
        if (!searching)
          // BUGFIX (overflow guard): these two buttons used to sit in a
          // plain Row(mainAxisAlignment: center) with neither wrapped in
          // Expanded/Flexible. Both are sized to their own text, so two
          // longer translations side by side (e.g. "Ajouter une
          // annonce" + "Changer de ville") could overflow the row on a
          // narrow phone. Switched to a Wrap so it degrades to two
          // stacked rows instead of throwing a RenderFlex overflow.
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              _emptyBtn(
                AppStrings.s('add_listing'),
                Icons.add_circle_outline,
                true,
                0,
                () {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user == null) {
                    Navigator.pushNamed(
                      context,
                      '/login',
                      arguments: {
                        'redirectRoute': '/add-listing',
                        'redirectArguments': {'type': type},
                      },
                    );
                  } else {
                    Navigator.pushNamed(
                      context,
                      '/add-listing',
                      arguments: {'type': type},
                    ).then((_) {
                      if (mounted) _refreshListings();
                    });
                  }
                },
              ),
              _emptyBtn(
                AppStrings.s('change_city'),
                Icons.location_on_outlined,
                false,
                1,
                _showChangeLocationDialog,
              ),
            ],
          ),
      ],
    );
  }

  Widget _emptyBtn(
    String label,
    IconData icon,
    bool primary,
    int idx,
    VoidCallback onTap,
  ) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 1200 + idx * 200),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        decoration: BoxDecoration(
          gradient: primary ? kAccentGradient : null,
          color: primary ? null : kSurface,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: primary ? kPrimary.withOpacity(0.3) : kOverlayLight,
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: kTransparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: primary ? kWhite : kPrimary),
                  const SizedBox(width: 8),
                  // Defensive: caps how wide a single button's label can
                  // grow before truncating, on top of the Wrap fix above.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: primary ? kWhite : kPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
