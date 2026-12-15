import 'package:final_rental_app2/app_Token.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';

import '../translation/App Strings.dart';

// ─── Design Tokens ────────────────────────────────────────────────────────────
const Color _kPurple = kColorFF7C6FFF;
const Color _kTeal = kColorFF3ECFC6;
const Color _kDark = kColorFF12101E;
const Color _kDarkCard = kColorFF1C1A2E;
const Color _kSurface = kColorFFF4F3FF;
const Color _kTextDark = kColorFF12101E;
const Color _kTextMuted = kColorFF8886A0;

class LocationSetupScreen extends StatefulWidget {
  const LocationSetupScreen({super.key});

  @override
  State<LocationSetupScreen> createState() => _LocationSetupScreenState();
}

class _LocationSetupScreenState extends State<LocationSetupScreen>
    with TickerProviderStateMixin {
  String? selectedCountry;
  String? selectedState;
  String? selectedCity;
  bool isLoading = false;
  bool isAutoDetecting = false;
  bool showManualSelection = false;
  bool isLoadingData = true;
  DateTime? _lastPressedAt;

  List<Map<String, dynamic>> countries = [];
  List<Map<String, dynamic>> states = [];
  List<Map<String, dynamic>> cities = [];
  List<Map<String, dynamic>> filteredCountries = [];
  List<Map<String, dynamic>> filteredStates = [];
  List<Map<String, dynamic>> filteredCities = [];

  final TextEditingController countrySearchController = TextEditingController();
  final TextEditingController stateSearchController = TextEditingController();
  final TextEditingController citySearchController = TextEditingController();

  late AnimationController _entranceController;
  late AnimationController _pulseController;
  late AnimationController _shimmerController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _pulseAnim;
  late Animation<double> _shimmerAnim;

  // ─── Step ────────────────────────────────────────────────────────────────
  int get _currentStep {
    if (!showManualSelection && !isAutoDetecting) return 0;
    if (isAutoDetecting) return 0;
    if (selectedCountry == null ||
        selectedState == null ||
        selectedCity == null)
      return 1;
    return 2;
  }

  final String _geoUser = 'ayoub4hizi';

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: Curves.easeOutCubic,
          ),
        );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..repeat();
    _shimmerAnim = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    _entranceController.forward();
    _loadAllLocationData();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pulseController.dispose();
    _shimmerController.dispose();
    countrySearchController.dispose();
    stateSearchController.dispose();
    citySearchController.dispose();
    super.dispose();
  }

  // ─── Data loading ─────────────────────────────────────────────────────────
  Future<void> _loadAllLocationData() async {
    setState(() => isLoadingData = true);
    try {
      final res = await http.get(
        Uri.parse(
          'https://secure.geonames.org/countryInfoJSON?username=$_geoUser',
        ),
      );
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        final List<dynamic> geo = data['geonames'];
        countries =
            geo
                .map(
                  (c) => {
                    'name': c['countryName'] as String,
                    'code': c['countryCode'] as String,
                    'geonameId': c['geonameId'].toString(),
                  },
                )
                .toList()
              ..sort(
                (a, b) => (a['name'] as String).compareTo(b['name'] as String),
              );
        filteredCountries = List.from(countries);
      }
      setState(() => isLoadingData = false);
    } catch (e) {
      setState(() => isLoadingData = false);
      _showSnackBar("Failed to load location data. Check your connection.");
    }
  }

  Future<void> autoDetectLocation() async {
    setState(() => isAutoDetecting = true);
    try {
      bool svc = await Geolocator.isLocationServiceEnabled();
      if (!svc) {
        _autoFail("Location services are disabled");
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          _autoFail("Location permission denied");
          return;
        }
      }
      if (perm == LocationPermission.deniedForever) {
        _autoFail("Location permission permanently denied");
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 10));

      final res = await http
          .get(
            Uri.parse(
              'https://secure.geonames.org/findNearbyPlaceNameJSON?lat=${pos.latitude}'
              '&lng=${pos.longitude}&username=$_geoUser',
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data['geonames'] != null && (data['geonames'] as List).isNotEmpty) {
          final loc = data['geonames'][0];
          final countryCode = loc['countryCode'] as String;
          final countryName = loc['countryName'] as String;
          final adminName1 = loc['adminName1'] as String?;
          final cityName = loc['name'] as String?;

          Map<String, dynamic>? mc;
          try {
            mc = countries.firstWhere((c) => c['code'] == countryCode);
          } catch (_) {
            mc = {'name': countryName, 'code': countryCode};
          }

          setState(() {
            selectedCountry = mc!['name'] as String;
            isAutoDetecting = false;
            showManualSelection = true;
          });

          await _filterStatesByCountry(countryCode);

          if (adminName1 != null && filteredStates.isNotEmpty) {
            Map<String, dynamic>? ms;
            try {
              ms = filteredStates.firstWhere(
                (s) =>
                    (s['name'] as String).toLowerCase() ==
                    adminName1.toLowerCase(),
              );
            } catch (_) {}
            if (ms != null) {
              setState(() => selectedState = ms!['name'] as String);
              await _filterCitiesByState(ms['code'] as String, countryCode);
              if (cityName != null && filteredCities.isNotEmpty) {
                Map<String, dynamic>? mci;
                try {
                  mci = filteredCities.firstWhere(
                    (c) =>
                        (c['name'] as String).toLowerCase() ==
                        cityName.toLowerCase(),
                  );
                } catch (_) {}
                if (mci != null)
                  setState(() => selectedCity = mci!['name'] as String);
              }
            }
          }
          _showSnackBar("Location detected! Please verify.", isSuccess: true);
          return;
        }
        throw Exception("No location data");
      }
    } catch (e) {
      _autoFail("Could not detect location. Please select manually.");
    }
  }

  void _autoFail(String msg) {
    setState(() {
      isAutoDetecting = false;
      showManualSelection = true;
    });
    _showSnackBar(msg);
  }

  Future<void> _filterStatesByCountry(String cc) async {
    if (cc.isEmpty) {
      setState(() => filteredStates = []);
      return;
    }
    try {
      final res = await http.get(
        Uri.parse(
          'https://secure.geonames.org/searchJSON?country=$cc&featureCode=ADM1&maxRows=1000&username=$_geoUser',
        ),
      );
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        states =
            ((data['geonames'] ?? []) as List)
                .map(
                  (s) => {
                    'name': s['name'] as String,
                    'code': s['adminCode1'] as String? ?? '',
                    'country_code': cc,
                    'geonameId': s['geonameId'].toString(),
                  },
                )
                .toList()
              ..sort(
                (a, b) => (a['name'] as String).compareTo(b['name'] as String),
              );
        setState(() => filteredStates = List.from(states));
      }
    } catch (_) {
      _showSnackBar("Failed to load states");
    }
  }

  Future<void> _filterCitiesByState(String sc, String cc) async {
    if (sc.isEmpty || cc.isEmpty) {
      setState(() => filteredCities = []);
      return;
    }
    try {
      final res = await http.get(
        Uri.parse(
          'https://secure.geonames.org/searchJSON?country=$cc&adminCode1=$sc'
          '&featureClass=P&maxRows=1000&username=$_geoUser&orderby=population',
        ),
      );
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        cities =
            ((data['geonames'] ?? []) as List)
                .map(
                  (c) => {
                    'name': c['name'] as String,
                    'state_code': sc,
                    'country_code': cc,
                    'geonameId': c['geonameId'].toString(),
                  },
                )
                .toList()
              ..sort(
                (a, b) => (a['name'] as String).compareTo(b['name'] as String),
              );
        setState(() => filteredCities = List.from(cities));
      }
    } catch (_) {
      _showSnackBar("Failed to load cities");
    }
  }

  void _searchCountries(String q) => setState(() {
    filteredCountries = q.isEmpty
        ? List.from(countries)
        : countries
              .where(
                (c) => (c['name'] as String).toLowerCase().contains(
                  q.toLowerCase(),
                ),
              )
              .toList();
  });

  void _searchStates(String q) async {
    if (selectedCountry == null) return;
    Map<String, dynamic>? mc;
    try {
      mc = countries.firstWhere((c) => c['name'] == selectedCountry);
    } catch (_) {
      return;
    }
    final cc = mc['code'] as String;
    if (q.isEmpty) {
      await _filterStatesByCountry(cc);
      return;
    }
    setState(() {
      filteredStates = states
          .where(
            (s) =>
                s['country_code'] == cc &&
                (s['name'] as String).toLowerCase().contains(q.toLowerCase()),
          )
          .toList();
    });
  }

  void _searchCities(String q) async {
    if (selectedCountry == null || selectedState == null) return;
    Map<String, dynamic>? mc, ms;
    try {
      mc = countries.firstWhere((c) => c['name'] == selectedCountry);
    } catch (_) {
      return;
    }
    try {
      ms = filteredStates.firstWhere((s) => s['name'] == selectedState);
    } catch (_) {
      return;
    }
    final sc = ms['code'] as String;
    final cc = mc['code'] as String;
    if (q.isEmpty) {
      await _filterCitiesByState(sc, cc);
      return;
    }
    setState(() {
      filteredCities = cities
          .where(
            (c) =>
                c['state_code'] == sc &&
                (c['name'] as String).toLowerCase().contains(q.toLowerCase()),
          )
          .toList();
    });
  }

  Future<void> saveLocation() async {
    setState(() => isLoading = true);
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("country", selectedCountry!);
    await prefs.setString("state", selectedState!);
    await prefs.setString("city", selectedCity!);
    await prefs.setBool("firstTime", false);
    if (mounted) {
      Navigator.pushReplacementNamed(
        context,
        "/home",
        arguments: {
          'country': selectedCountry!,
          'state': selectedState!,
          'city': selectedCity!,
        },
      );
    }
  }

  // ─── BUILD ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;
          _showSnackBar('Press back again to exit');
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: _kDark,
        body: Stack(
          children: [
            // ── Mesh background ──────────────────────────────────────────
            _buildBackground(),

            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(
                    children: [
                      _buildHeader(),
                      Expanded(child: _buildBottomSheet()),
                    ],
                  ),
                ),
              ),
            ),

            if (isLoading) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }

  // ─── Background with mesh blobs ───────────────────────────────────────────
  Widget _buildBackground() {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kColorFF0F0D1C, kColorFF1A1530, kColorFF0E1828],
            ),
          ),
        ),
        Positioned(top: -80, left: -80, child: _blob(260, _kPurple, 0.18)),
        Positioned(top: 120, right: -60, child: _blob(200, _kTeal, 0.14)),
        Positioned(bottom: 200, left: -40, child: _blob(180, _kTeal, 0.10)),
      ],
    );
  }

  Widget _blob(double size, Color color, double opacity) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withOpacity(opacity),
    ),
  );

  // ─── Header ───────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
      child: Column(
        children: [
          // Nav row
          Row(
            children: [
              _iconBtn(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () {
                  if (showManualSelection) {
                    setState(() {
                      showManualSelection = false;
                      selectedCountry = selectedState = selectedCity = null;
                    });
                  } else {
                    final now = DateTime.now();
                    if (_lastPressedAt == null ||
                        now.difference(_lastPressedAt!) >
                            const Duration(seconds: 2)) {
                      _lastPressedAt = now;
                      _showSnackBar('Press back again to exit');
                    } else {
                      Navigator.of(context).pop();
                    }
                  }
                },
              ),
              const Spacer(),
              _buildStepIndicator(),
              const Spacer(),
              if (showManualSelection)
                _iconBtn(
                  icon: Icons.my_location_rounded,
                  accent: true,
                  onTap: () {
                    setState(() {
                      showManualSelection = false;
                      selectedCountry = selectedState = selectedCity = null;
                    });
                    autoDetectLocation();
                  },
                )
              else
                const SizedBox(width: 44),
            ],
          ),

          const SizedBox(height: 28),

          // Pulsing location orb
          ScaleTransition(
            scale: _pulseAnim,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [_kPurple, _kTeal],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _kPurple.withOpacity(0.35),
                    blurRadius: 32,
                    spreadRadius: 4,
                  ),
                  BoxShadow(
                    color: _kTeal.withOpacity(0.25),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.location_on_rounded,
                size: 46,
                color: kWhite,
              ),
            ),
          ),

          const SizedBox(height: 18),

          ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [_kPurple, _kTeal],
            ).createShader(b),
            child: Text(
              AppStrings.s("set_your_location"),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: kWhite,
                letterSpacing: -0.8,
              ),
            ),
          ),

          const SizedBox(height: 6),
          Text(
            showManualSelection
                ? 'Choose your country, region & city'
                : 'Find the best properties near you',
            style: TextStyle(
              fontSize: 14,
              color: kWhite.withOpacity(0.55),
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBtn({
    required IconData icon,
    VoidCallback? onTap,
    bool accent = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: accent ? _kTeal.withOpacity(0.18) : kWhite.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accent ? _kTeal.withOpacity(0.45) : kWhite.withOpacity(0.12),
          ),
        ),
        child: Icon(
          icon,
          size: 20,
          color: accent ? _kTeal : kWhite.withOpacity(0.85),
        ),
      ),
    );
  }

  // ─── Step Indicator ───────────────────────────────────────────────────────
  Widget _buildStepIndicator() {
    const labels = ['Detect', 'Select', 'Confirm'];
    final cur = _currentStep;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(labels.length * 2 - 1, (i) {
        if (i.isOdd) {
          final done = cur > i ~/ 2;
          return Container(
            width: 22,
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              gradient: done
                  ? const LinearGradient(colors: [_kPurple, _kTeal])
                  : null,
              color: done ? null : kWhite.withOpacity(0.18),
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }
        final idx = i ~/ 2;
        final isDone = cur > idx;
        final isAct = cur == idx;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          width: isAct ? 28 : 22,
          height: isAct ? 28 : 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: isDone || isAct
                ? const LinearGradient(
                    colors: [_kPurple, _kTeal],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isDone || isAct ? null : kWhite.withOpacity(0.12),
            boxShadow: isAct
                ? [BoxShadow(color: _kPurple.withOpacity(0.5), blurRadius: 10)]
                : null,
          ),
          child: Center(
            child: isDone
                ? const Icon(Icons.check, size: 13, color: kWhite)
                : Text(
                    '${idx + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isAct ? kWhite : kWhite.withOpacity(0.4),
                    ),
                  ),
          ),
        );
      }),
    );
  }

  // ─── Bottom Sheet ─────────────────────────────────────────────────────────
  Widget _buildBottomSheet() {
    return Container(
      decoration: const BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(32),
          topRight: Radius.circular(32),
        ),
      ),
      child: Column(
        children: [
          // Drag pill
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _kTextMuted.withOpacity(0.3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),

          if (showManualSelection) _buildManualTopBar(),

          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
              child: isLoadingData
                  ? _buildDataLoadingIndicator()
                  : showManualSelection
                  ? _buildManualContent()
                  : _buildDetectContent(),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Manual top bar ───────────────────────────────────────────────────────
  Widget _buildManualTopBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      decoration: BoxDecoration(
        color: _kSurface,
        border: Border(bottom: BorderSide(color: kGrey200)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() {
              showManualSelection = false;
              selectedCountry = selectedState = selectedCity = null;
            }),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: kWhite,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: kBlack.withOpacity(0.06), blurRadius: 8),
                ],
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 17,
                color: _kTextDark,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              AppStrings.s("your_location"),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: _kTextDark,
                letterSpacing: -0.4,
              ),
            ),
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                showManualSelection = false;
                selectedCountry = selectedState = selectedCity = null;
              });
              autoDetectLocation();
            },
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _kTeal.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kTeal.withOpacity(0.35)),
              ),
              child: const Icon(
                Icons.my_location_rounded,
                size: 20,
                color: _kTeal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Detect Content (GPS + Manual stacked, both visible) ─────────────────
  Widget _buildDetectContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),

        // ── GPS Card ──────────────────────────────────────────────────────
        _buildSectionLabel('Quick Setup'),
        const SizedBox(height: 12),
        _buildGpsCard(),

        const SizedBox(height: 20),

        // ── OR divider ────────────────────────────────────────────────────
        _buildOrDivider(),

        const SizedBox(height: 20),

        // ── Manual Card ───────────────────────────────────────────────────
        _buildSectionLabel('Manual Selection'),
        const SizedBox(height: 12),
        _buildManualCard(),

        const SizedBox(height: 24),

        // ── Info card ─────────────────────────────────────────────────────
        _buildInfoCard(),
      ],
    );
  }

  Widget _buildGpsCard() {
    return AnimatedBuilder(
      animation: _shimmerAnim,
      builder: (_, __) => GestureDetector(
        onTap: isAutoDetecting ? null : autoDetectLocation,
        child: Container(
          constraints: const BoxConstraints(minHeight: 136),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [kColorFF1A1530, kColorFF1C1D38],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: _kTeal.withOpacity(isAutoDetecting ? 0.6 : 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: _kTeal.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.hardEdge,
          child: Stack(
            children: [
              // Shimmer sweep
              if (!isAutoDetecting)
                Positioned(
                  left: _shimmerAnim.value * 160,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 80,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          kTransparent,
                          kWhite.withOpacity(0.05),
                          kTransparent,
                        ],
                      ),
                    ),
                  ),
                ),

              // Content
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_kTeal, kColorFF27A89E],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: _kTeal.withOpacity(0.4),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: isAutoDetecting
                          ? const Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation(kWhite),
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.my_location_rounded,
                              size: 32,
                              color: kWhite,
                            ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAutoDetecting
                                ? 'Detecting…'
                                : 'Use Current Location',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: kWhite,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isAutoDetecting
                                ? 'Getting your GPS position'
                                : 'Auto-detect via GPS — fastest setup',
                            style: TextStyle(
                              fontSize: 13,
                              color: kWhite.withOpacity(0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isAutoDetecting)
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _kTeal.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 20,
                          color: _kTeal,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManualCard() {
    return GestureDetector(
      onTap: () => setState(() {
        showManualSelection = true;
      }),
      child: Container(
        constraints: const BoxConstraints(minHeight: 120),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kGrey200, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _kPurple.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _kPurple.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.edit_location_alt_rounded,
                  size: 32,
                  color: _kPurple,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.s("enter_manually"),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _kTextDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      AppStrings.s("pick_country_region_city"),
                      style: TextStyle(fontSize: 13, color: _kTextMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kPurple.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 20,
                  color: _kPurple,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Manual Content ───────────────────────────────────────────────────────
  Widget _buildManualContent() {
    return Column(
      children: [
        _buildSearchableDropdown(
          label: AppStrings.s("country"),
          icon: Icons.public_rounded,
          value: selectedCountry,
          hint: AppStrings.s("search_or_select_country"),
          getItems: () =>
              filteredCountries.map((c) => c['name'] as String).toList(),
          searchController: countrySearchController,
          onSearch: _searchCountries,
          onChanged: (v) async {
            setState(() {
              selectedCountry = v;
              selectedState = selectedCity = null;
              filteredStates = filteredCities = [];
            });
            Map<String, dynamic>? mc;
            try {
              mc = countries.firstWhere((c) => c['name'] == v);
            } catch (_) {
              return;
            }
            final cc = mc['code'] as String;
            if (cc.isNotEmpty) await _filterStatesByCountry(cc);
          },
        ),
        const SizedBox(height: 14),
        _buildSearchableDropdown(
          label: AppStrings.s("state_region"),
          icon: Icons.map_rounded,
          value: selectedState,
          hint: AppStrings.s("search_or_select_state"),
          getItems: () =>
              filteredStates.map((s) => s['name'] as String).toList(),
          searchController: stateSearchController,
          onSearch: _searchStates,
          onChanged: (v) async {
            setState(() {
              selectedState = v;
              selectedCity = null;
              filteredCities = [];
            });
            Map<String, dynamic>? mc, ms;
            try {
              mc = countries.firstWhere((c) => c['name'] == selectedCountry);
            } catch (_) {
              return;
            }
            try {
              ms = filteredStates.firstWhere((s) => s['name'] == v);
            } catch (_) {
              return;
            }
            final sc = ms['code'] as String;
            final cc = mc['code'] as String;
            if (sc.isNotEmpty && cc.isNotEmpty)
              await _filterCitiesByState(sc, cc);
          },
          enabled: selectedCountry != null,
        ),
        const SizedBox(height: 14),
        _buildSearchableDropdown(
          label: AppStrings.s("city"),
          icon: Icons.location_city_rounded,
          value: selectedCity,
          hint: AppStrings.s("search_or_select_city"),
          getItems: () =>
              filteredCities.map((c) => c['name'] as String).toList(),
          searchController: citySearchController,
          onSearch: _searchCities,
          onChanged: (v) => setState(() => selectedCity = v),
          enabled: selectedState != null,
        ),
        const SizedBox(height: 22),
        _buildInfoCard(),
        const SizedBox(height: 22),
        _buildContinueButton(),
      ],
    );
  }

  // ─── Searchable Dropdown Field ────────────────────────────────────────────
  Widget _buildSearchableDropdown({
    required String label,
    required IconData icon,
    required String? value,
    required String hint,
    required List<String> Function() getItems,
    required TextEditingController searchController,
    required Function(String) onSearch,
    required Function(String?) onChanged,
    bool enabled = true,
  }) {
    final bool sel = value != null;
    return GestureDetector(
      onTap: enabled
          ? () => _showSearchableDropdown(
              context: context,
              title: label,
              getItems: getItems,
              value: value,
              searchController: searchController,
              onSearch: onSearch,
              onChanged: onChanged,
            )
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: enabled ? kWhite : kGrey50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: sel ? _kTeal : (enabled ? kGrey200 : kGrey100),
            width: sel ? 2 : 1.5,
          ),
          boxShadow: sel
              ? [
                  BoxShadow(
                    color: _kTeal.withOpacity(0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : enabled
              ? [
                  BoxShadow(
                    color: kBlack.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: sel
                    ? _kTeal.withOpacity(0.12)
                    : (enabled ? _kPurple.withOpacity(0.07) : kGrey100),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                size: 24,
                color: sel ? _kTeal : (enabled ? _kPurple : kGrey400),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                      color: sel ? _kTeal : (enabled ? _kTextMuted : kGrey400),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value ?? hint,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                      color: sel ? _kTextDark : kGrey400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: sel ? _kTeal.withOpacity(0.10) : kGrey100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 24,
                color: sel ? _kTeal : kGrey400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSearchableDropdown({
    required BuildContext context,
    required String title,
    required List<String> Function() getItems,
    required String? value,
    required TextEditingController searchController,
    required Function(String) onSearch,
    required Function(String?) onChanged,
  }) {
    searchController.clear();
    onSearch('');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kTransparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setM) {
          final items = getItems();
          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: kWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              children: [
                // Handle
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: kGrey300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),

                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 14, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.s("select_0").replaceAll("{0}", "$title"),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _kTextDark,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),

                // Search
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: TextField(
                    controller: searchController,
                    onChanged: (q) {
                      onSearch(q);
                      setM(() {});
                    },
                    decoration: InputDecoration(
                      hintText: AppStrings.s(
                        "search_0",
                      ).replaceAll("{0}", "$title"),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: _kTeal,
                      ),
                      suffixIcon: searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                searchController.clear();
                                onSearch('');
                                setM(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: kColorFFF4F3FF,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _kTeal, width: 2),
                      ),
                    ),
                  ),
                ),

                // List
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 56,
                                color: kGrey300,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                AppStrings.s("no_results_found"),
                                style: TextStyle(color: kGrey500, fontSize: 15),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: items.length,
                          itemBuilder: (_, i) {
                            final item = items[i];
                            final isSel = item == value;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 22,
                              ),
                              leading: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? _kTeal.withOpacity(0.12)
                                      : kTransparent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isSel
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  color: isSel ? _kTeal : kGrey300,
                                  size: 22,
                                ),
                              ),
                              title: Text(
                                item,
                                style: TextStyle(
                                  fontWeight: isSel
                                      ? FontWeight.w700
                                      : FontWeight.normal,
                                  color: isSel ? _kTextDark : kBlack87,
                                ),
                              ),
                              onTap: () {
                                onChanged(item);
                                Navigator.pop(ctx);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ─── Info Card ────────────────────────────────────────────────────────────
  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_kPurple.withOpacity(0.07), _kTeal.withOpacity(0.05)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kPurple.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_kPurple, _kTeal]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.security_rounded, color: kWhite, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.s("your_privacy_matters"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _kTextDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AppStrings.s("privacy_description"),
                  style: TextStyle(
                    fontSize: 12,
                    color: _kTextMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Continue Button ──────────────────────────────────────────────────────
  Widget _buildContinueButton() {
    final ok =
        selectedCountry != null &&
        selectedState != null &&
        selectedCity != null;
    return GestureDetector(
      onTap: ok ? saveLocation : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: ok
              ? const LinearGradient(
                  colors: [_kPurple, _kTeal],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          color: ok ? null : kGrey200,
          borderRadius: BorderRadius.circular(18),
          boxShadow: ok
              ? [
                  BoxShadow(
                    color: _kPurple.withOpacity(0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                AppStrings.s("continue_to_home"),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: ok ? kWhite : kGrey400,
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: 22,
                color: ok ? kWhite : kGrey400,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Loading Overlay ──────────────────────────────────────────────────────
  Widget _buildLoadingOverlay() {
    return Container(
      color: kBlack.withOpacity(0.55),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 36),
          decoration: BoxDecoration(
            color: kWhite,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(color: kBlack.withOpacity(0.25), blurRadius: 40),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_kPurple, _kTeal]),
                  shape: BoxShape.circle,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: kWhite,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppStrings.s("setting_up_location"),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _kTextDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppStrings.s("this_will_take_a_moment"),
                style: TextStyle(fontSize: 13, color: _kTextMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Data Loading Indicator ───────────────────────────────────────────────
  Widget _buildDataLoadingIndicator() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_kPurple, _kTeal]),
                shape: BoxShape.circle,
              ),
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(strokeWidth: 3, color: kWhite),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppStrings.s("loading_location_data"),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _kTextDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppStrings.s("this_may_take_a_moment"),
              style: TextStyle(fontSize: 13, color: _kTextMuted),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String t) => Text(
    t,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: _kTextDark,
      letterSpacing: -0.4,
    ),
  );

  Widget _buildOrDivider() => Row(
    children: [
      Expanded(child: Divider(color: kGrey300)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          AppStrings.s("or"),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: kGrey400,
            letterSpacing: 1,
          ),
        ),
      ),
      Expanded(child: Divider(color: kGrey300)),
    ],
  );

  void _showSnackBar(String msg, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isSuccess ? Icons.check_circle_rounded : Icons.info_rounded,
              color: kWhite,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isSuccess ? _kTeal : _kDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
