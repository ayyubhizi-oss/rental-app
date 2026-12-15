// lib/features/profile/profile_page.dart
//
// ─── CHANGES ──────────────────────────────────────────────────────────────────
// • Cloudinary photos: replaced FirebaseStorage upload with Cloudinary REST API.
//   Add your cloud_name and upload_preset below.
//   No SDK needed — uses plain http.post with multipart form.
// • Info grid fix: imported from bookings_list_page (2-row layout, never clips).
// • _MyListingsBookingPanel + _MyRenterBookingsPanel: cleaned up, same API.
// • All tokens unified with the booking files.
// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart' hide AboutDialog;
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:final_rental_app2/features/profile/profile_dialogs.dart';
import 'package:final_rental_app2/features/profile/profile_header.dart';
import 'package:final_rental_app2/features/profile/profile_listings_section.dart';
import 'package:final_rental_app2/features/profile/profile_quick_actions.dart';
import 'package:final_rental_app2/features/profile/profile_stats.dart';
import 'package:final_rental_app2/features/profile/setting.dart';

import '../favorites/favorite-class.dart';
import '../listings/booking/booking model.dart';
import '../listings/booking/booking_service.dart';
import '../listings/booking/bookinglist_page.dart';
import '../listings/detailpage.dart';
import 'help_support.dart';

import '../../translation/App Strings.dart';

// ─── Cloudinary config ────────────────────────────────────────────────────────
//
//  1. Go to cloudinary.com → Settings → Upload → Upload presets
//  2. Create an UNSIGNED preset (or use an existing one)
//  3. Paste your values below
//
const _kCloudName = 'dq1ztkiqj'; // e.g. 'dxyz1234'
const _kUploadPreset = 'my_uploads'; // e.g. 'ml_default'

// ─── Design tokens ────────────────────────────────────────────────────────────

const _kPrimary = kPrimary;
const _kTeal = kTeal;
const _kGold = kGold;
const _kInk = kColorFF12101F;
const _kMuted = kColorFF8E8BAA;
const _kBg = kColorFFF4F3FF;
const _kDiv = kColorFFE6E4F8;
const _kSuccess = kColorFF27AE74;
const _kDanger = kColorFFE05050;

const _kGradient = LinearGradient(
  colors: [_kPrimary, _kTeal],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

// ═══════════════════════════════════════════════════════════════════════════════
//  ProfilePage
// ═══════════════════════════════════════════════════════════════════════════════

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with TickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final AnimationController _slideCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  final _picker = ImagePicker();

  Map<String, dynamic>? _userData;
  List<Map<String, dynamic>> _userListings = [];
  bool _isLoading = true;
  bool _isUploading = false;
  int _totalListings = 0;
  int _totalViews = 0;
  int _favoriteCount = 0;
  String? _userCity;
  String? _userState;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadUserData();
  }

  @override
  void dispose() {
    _fadeCtrl
      ..stop()
      ..dispose();
    _slideCtrl
      ..stop()
      ..dispose();
    super.dispose();
  }

  void _initAnimations() {
    _fadeCtrl = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeIn);

    _slideCtrl = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));

    _fadeCtrl.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _slideCtrl.forward();
    });
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  Future<void> _loadUserData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
        return;
      }

      final results = await Future.wait([
        FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
        SharedPreferences.getInstance(),
      ]);

      final userDoc = results[0] as DocumentSnapshot<Map<String, dynamic>>;
      final prefs = results[1] as SharedPreferences;

      Map<String, dynamic>? tempData;
      int tempFavorites = 0;
      if (userDoc.exists) {
        tempData = userDoc.data();
        tempFavorites = ((tempData?['favorites'] as List?) ?? []).length;
      }

      await _loadUserListings(user.uid);

      if (!mounted) return;
      setState(() {
        _userData = tempData;
        _favoriteCount = tempFavorites;
        _userCity = prefs.getString('city');
        _userState = prefs.getString('state');
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showToast('Failed to load some data', isError: true);
    }
  }

  Future<void> _loadUserListings(String userId) async {
    _userListings = [];
    _totalListings = 0;
    _totalViews = 0;

    final results = await Future.wait([
      _fetchCollection('houses', userId),
      _fetchCollection('cars', userId),
      _fetchCollection('garages', userId),
    ]);
    for (final items in results) _userListings.addAll(items);

    _userListings.sort((a, b) {
      final aTs = a['createdAt'] as Timestamp?;
      final bTs = b['createdAt'] as Timestamp?;
      if (aTs == null || bTs == null) return 0;
      return bTs.compareTo(aTs);
    });

    _totalListings = _userListings.length;
    _totalViews = _userListings.fold<int>(
      0,
      (s, i) => s + ((i['views'] as int?) ?? 0),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchCollection(
    String collection,
    String userId,
  ) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection(collection)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs.map((doc) {
        final d = doc.data();
        d['id'] = doc.id;
        d['type'] = collection;
        return d;
      }).toList();
    } catch (e) {
      debugPrint('Error loading $collection: $e');
      if (e.toString().contains('index')) {
        try {
          final snap = await FirebaseFirestore.instance
              .collection(collection)
              .where('userId', isEqualTo: userId)
              .get();
          final docs = snap.docs.toList()
            ..sort((a, b) {
              final aTs = a.data()['createdAt'] as Timestamp?;
              final bTs = b.data()['createdAt'] as Timestamp?;
              if (aTs == null || bTs == null) return 0;
              return bTs.compareTo(aTs);
            });
          return docs.map((doc) {
            final d = doc.data();
            d['id'] = doc.id;
            d['type'] = collection;
            return d;
          }).toList();
        } catch (_) {}
      }
      return [];
    }
  }

  // ── Cloudinary avatar upload ───────────────────────────────────────────────
  //
  //  No Firebase Storage needed. Uploads directly to Cloudinary via
  //  unsigned multipart POST, then saves the secure_url to Firestore.

  Future<void> _pickAndUploadImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (file == null) return;
      if (!mounted) return;
      setState(() => _isUploading = true);

      final user = FirebaseAuth.instance.currentUser!;
      final bytes = await file.readAsBytes();

      // ── Cloudinary multipart upload ──
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$_kCloudName/image/upload',
      );
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = _kUploadPreset
        ..fields['public_id'] = 'avatars/${user.uid}'
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: '${user.uid}.jpg',
          ),
        );

      final response = await request.send();
      final body = await response.stream.bytesToString();

      if (response.statusCode != 200) {
        throw Exception('Cloudinary error: $body');
      }

      final json = jsonDecode(body) as Map<String, dynamic>;
      // secure_url is the HTTPS Cloudinary URL — works with Image.network
      final url = json['secure_url'] as String;

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'avatar': url,
      }, SetOptions(merge: true));
      await FirebaseFirestore.instance
          .collection('publicProfiles')
          .doc(user.uid)
          .set({'avatar': url}, SetOptions(merge: true));

      if (!mounted) return;
      setState(() {
        _userData?['avatar'] = url;
        _isUploading = false;
      });
      _showToast('Profile photo updated!', isError: false);
    } catch (e) {
      debugPrint('Avatar upload error: $e');
      if (!mounted) return;
      setState(() => _isUploading = false);
      _showToast('Failed to upload photo', isError: true);
    }
  }

  // ── Other actions ──────────────────────────────────────────────────────────

  Future<void> _editProfile() async {
    final nameCtrl = TextEditingController(text: _userData?['name'] ?? '');
    final phoneCtrl = TextEditingController(text: _userData?['phone'] ?? '');
    await showDialog<bool>(
      context: context,
      builder: (_) => EditProfileDialog(
        nameController: nameCtrl,
        phoneController: phoneCtrl,
        onSave: (name, phone) async {
          final user = FirebaseAuth.instance.currentUser!;
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .set({'name': name, 'phone': phone}, SetOptions(merge: true));
          await FirebaseFirestore.instance
              .collection('publicProfiles')
              .doc(user.uid)
              .set({'name': name}, SetOptions(merge: true));
          if (user.displayName != name) {
            try {
              await user.updateDisplayName(name);
            } catch (error) {
              // Firestore is the profile source of truth; an Auth display-name
              // sync failure should not make a successfully saved profile look
              // like it failed.
              debugPrint('Could not sync Auth display name: $error');
            }
          }
          if (!mounted) return;
          setState(() {
            _userData?['name'] = name;
            _userData?['phone'] = phone;
          });
          _showToast('Profile updated!', isError: false);
        },
        onError: () => _showToast('Failed to update profile', isError: true),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const LogoutDialog(),
    );
    if (confirmed == true) {
      await PushNotificationService.clearUser();
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn().signOut(); // ✅ add this line

      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    }
  }

  void _showAbout() =>
      showDialog(context: context, builder: (_) => const AboutAppDialog());
  void _openSupport() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const HelpSupportPage()),
  );

  void _navigateToListing(Map<String, dynamic> listing) {
    final id = listing['id'] as String?;
    if (id == null) {
      _showToast('Listing unavailable', isError: true);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListingDetailPage(
          listingId: id,
          listingType: (listing['type'] as String?) ?? 'houses',
        ),
      ),
    ).then((_) {
      if (mounted) _loadUserData();
    });
  }

  void _navigateToFavorites() =>
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => FavoritesPage()),
      ).then((_) {
        if (mounted) _loadUserData();
      });

  void _showToast(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: kWhite,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: isError ? kColorFFFF5252 : kColorFF00C853,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 2),
          elevation: 4,
        ),
      );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kColorFFF4F5FB,
      body: _isLoading ? const _LoadingState() : _buildBody(),
    );
  }

  Widget _buildBody() {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return FadeTransition(
      opacity: _fadeAnim,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: SlideTransition(
              position: _slideAnim,
              child: Column(
                children: [
                  const SizedBox(height: 20),

                  ProfileHeader(
                    userData: _userData,
                    userCity: _userCity,
                    userState: _userState,
                    isUploading: _isUploading,
                    onEditProfile: _editProfile,
                    onPickImage: _pickAndUploadImage,
                  ),
                  const SizedBox(height: 16),

                  ProfileStatsSection(
                    totalListings: _totalListings,
                    totalViews: _totalViews,
                    favoriteCount: _favoriteCount,
                    onFavoritesTap: _navigateToFavorites,
                  ),
                  const SizedBox(height: 16),

                  ProfileQuickActions(
                    onSupport: _openSupport,
                    onAbout: _showAbout,
                    onLogout: _confirmLogout,
                  ),
                  const SizedBox(height: 20),

                  // My listings — owner view
                  if (uid != null && _userListings.isNotEmpty)
                    _MyListingsBookingPanel(
                      uid: uid,
                      listings: _userListings,
                      onListingTap: (listing) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookingsListPage(
                            listingId: listing['id'] as String,
                            listingTitle:
                                (listing['title'] as String?) ?? 'Bookings',
                          ),
                        ),
                      ),
                      onSeeAll: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BookingsListPage(),
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // My bookings — renter view
                  if (uid != null)
                    _MyRenterBookingsPanel(
                      uid: uid,
                      onSeeAll: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const BookingsListPage(isRenterView: true),
                        ),
                      ),
                    ),

                  const SizedBox(height: 20),

                  ProfileListingsSection(
                    listings: _userListings,
                    onListingTap: _navigateToListing,
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() => SliverAppBar(
    expandedHeight: 140,
    floating: false,
    pinned: true,
    elevation: 0,
    backgroundColor: _kPrimary,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    flexibleSpace: FlexibleSpaceBar(
      centerTitle: true,
      titlePadding: const EdgeInsets.only(bottom: 16),
      title: Text(
        AppStrings.s("my_profile"),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: kWhite,
          letterSpacing: -0.3,
        ),
      ),
      background: Container(
        decoration: const BoxDecoration(gradient: _kGradient),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: _DecorCircle(size: 160, opacity: 0.08),
            ),
            Positioned(
              left: -20,
              bottom: 20,
              child: _DecorCircle(size: 100, opacity: 0.06),
            ),
            Positioned(
              right: 60,
              bottom: -10,
              child: _DecorCircle(size: 60, opacity: 0.10),
            ),
          ],
        ),
      ),
    ),
    leading: IconButton(
      icon: const Icon(Icons.arrow_back_rounded, color: kWhite),
      onPressed: () {
        if (Navigator.canPop(context)) Navigator.pop(context);
      },
    ),
    actions: [
      IconButton(
        icon: const Icon(Icons.settings_outlined, color: kWhite),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SettingsPage()),
        ),
      ),
      const SizedBox(width: 4),
    ],
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  _MyListingsBookingPanel
// ═══════════════════════════════════════════════════════════════════════════════

class _MyListingsBookingPanel extends StatelessWidget {
  final String uid;
  final List<Map<String, dynamic>> listings;
  final void Function(Map<String, dynamic>) onListingTap;
  final VoidCallback onSeeAll;

  const _MyListingsBookingPanel({
    required this.uid,
    required this.listings,
    required this.onListingTap,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BookingModel>>(
      stream: BookingService.ownerBookingsStream(uid),
      builder: (context, snap) {
        final allOwnerBookings = snap.data ?? [];
        final Map<String, int> pendingMap = {};
        final Map<String, int> totalMap = {};
        for (final b in allOwnerBookings) {
          totalMap[b.listingId] = (totalMap[b.listingId] ?? 0) + 1;
          if (b.status == BookingStatus.pending) {
            pendingMap[b.listingId] = (pendingMap[b.listingId] ?? 0) + 1;
          }
        }
        final totalPending = pendingMap.values.fold(0, (a, b) => a + b);

        return _SectionCard(
          leftBarColor: _kDanger,
          title: AppStrings.s("listing_requests"),
          subtitle: AppStrings.s("tap_a_listing_to_manage_its_bookings"),
          badge: totalPending,
          badgeColor: _kDanger,
          seeAllLabel: 'All bookings',
          seeAllColor: _kDanger,
          onSeeAll: onSeeAll,
          child: Column(
            children: listings.map((listing) {
              final id = listing['id'] as String? ?? '';
              final title = listing['title'] as String? ?? 'Listing';
              final type = listing['type'] as String? ?? 'houses';
              final images = listing['images'] as List?;
              // Cloudinary images are just URLs — Image.network handles them
              final imgUrl = images != null && images.isNotEmpty
                  ? images[0] as String?
                  : null;
              final pending = pendingMap[id] ?? 0;
              final total = totalMap[id] ?? 0;

              return _ListingRow(
                title: title,
                type: type,
                imageUrl: imgUrl,
                pending: pending,
                totalBooked: total,
                onTap: () => onListingTap(listing),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ─── Listing row ──────────────────────────────────────────────────────────────

class _ListingRow extends StatelessWidget {
  final String title, type;
  final String? imageUrl;
  final int pending, totalBooked;
  final VoidCallback onTap;

  const _ListingRow({
    required this.title,
    required this.type,
    required this.imageUrl,
    required this.pending,
    required this.totalBooked,
    required this.onTap,
  });

  IconData _typeIcon() {
    switch (type) {
      case 'cars':
        return Icons.directions_car_rounded;
      case 'garages':
        return Icons.garage_rounded;
      default:
        return Icons.home_rounded;
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _kDiv, width: 0.5)),
      ),
      child: Row(
        children: [
          // Thumbnail — Cloudinary URL works directly with Image.network
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: imageUrl != null
                ? Image.network(
                    imageUrl!,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallback(),
                  )
                : _fallback(),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(_typeIcon(), size: 12, color: _kMuted),
                    const SizedBox(width: 4),
                    Text(
                      type[0].toUpperCase() + type.substring(1),
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                    const SizedBox(width: 8),
                    if (totalBooked > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _kPrimary.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          totalBooked == 1
                              ? AppStrings.s('ui_one_booking')
                              : AppStrings.s(
                                  'ui_bookings_count',
                                ).replaceAll('{0}', '$totalBooked'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _kPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pending > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _kDanger,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: _kDanger.withOpacity(0.3),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Text(
                    AppStrings.s("0_new").replaceAll("{0}", "$pending"),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: kWhite,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, size: 20, color: _kMuted),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _fallback() => Container(
    width: 50,
    height: 50,
    decoration: BoxDecoration(
      color: _kBg,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(_typeIcon(), color: _kMuted, size: 22),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  _MyRenterBookingsPanel
// ═══════════════════════════════════════════════════════════════════════════════

class _MyRenterBookingsPanel extends StatefulWidget {
  final String uid;
  final VoidCallback onSeeAll;
  const _MyRenterBookingsPanel({required this.uid, required this.onSeeAll});

  @override
  State<_MyRenterBookingsPanel> createState() => _MyRenterBookingsPanelState();
}

class _MyRenterBookingsPanelState extends State<_MyRenterBookingsPanel> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BookingModel>>(
      stream: BookingService.renterBookingsStream(widget.uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting)
          return const SizedBox.shrink();
        final all = snap.data ?? [];
        if (all.isEmpty) return const SizedBox.shrink();

        final Map<String, List<BookingModel>> grouped = {};
        for (final b in all)
          grouped.putIfAbsent(b.listingType, () => []).add(b);

        final displayed = _filter != null
            ? {_filter!: grouped[_filter!] ?? []}
            : grouped;

        final pendingCount = all
            .where((b) => b.status == BookingStatus.pending)
            .length;

        return _SectionCard(
          leftBarColor: _kPrimary,
          title: AppStrings.s("my_bookings"),
          subtitle: AppStrings.s("bookings_you_made_on_other_listings"),
          badge: pendingCount,
          badgeColor: _kGold,
          seeAllLabel: 'See all',
          seeAllColor: _kPrimary,
          onSeeAll: widget.onSeeAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (grouped.length > 1) ...[
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: Row(
                    children: [
                      _filterChip('All', null),
                      if (grouped.containsKey('houses'))
                        _filterChip('Houses', 'houses'),
                      if (grouped.containsKey('cars'))
                        _filterChip('Cars', 'cars'),
                      if (grouped.containsKey('garages'))
                        _filterChip('Garages', 'garages'),
                    ],
                  ),
                ),
              ],
              ...displayed.entries.expand(
                (entry) => [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                    child: Row(
                      children: [
                        Icon(_typeIcon(entry.key), size: 13, color: _kMuted),
                        const SizedBox(width: 6),
                        Text(
                          _typeLabel(entry.key),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _kMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...entry.value
                      .take(3)
                      .map(
                        (b) => _RenterBookingRow(
                          booking: b,
                          onCancelled: () => setState(() {}),
                        ),
                      ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip(String label, String? value) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _kPrimary : kWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? _kPrimary : _kDiv),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? kWhite : _kMuted,
          ),
        ),
      ),
    );
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'cars':
        return Icons.directions_car_rounded;
      case 'garages':
        return Icons.garage_rounded;
      default:
        return Icons.home_rounded;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'cars':
        return 'CARS';
      case 'garages':
        return 'GARAGES';
      default:
        return 'HOUSES';
    }
  }
}

// ─── Renter booking row ───────────────────────────────────────────────────────

class _RenterBookingRow extends StatefulWidget {
  final BookingModel booking;
  final VoidCallback onCancelled;
  const _RenterBookingRow({required this.booking, required this.onCancelled});

  @override
  State<_RenterBookingRow> createState() => _RenterBookingRowState();
}

class _RenterBookingRowState extends State<_RenterBookingRow> {
  bool _loading = false;

  Future<void> _cancel() async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await BookingService.updateStatus(
        widget.booking,
        BookingStatus.cancelled,
      );
      widget.onCancelled();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.s("failed_0").replaceAll("{0}", "$e")),
            backgroundColor: _kDanger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _statusColor(BookingStatus s) {
    switch (s) {
      case BookingStatus.pending:
        return _kGold;
      case BookingStatus.confirmed:
        return _kSuccess;
      case BookingStatus.cancelled:
        return _kDanger;
    }
  }

  String _statusHint(BookingStatus s) {
    switch (s) {
      case BookingStatus.pending:
        return 'Waiting for owner…';
      case BookingStatus.confirmed:
        return 'Owner accepted ✓';
      case BookingStatus.cancelled:
        return 'Declined or cancelled';
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final sc = _statusColor(b.status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _kDiv, width: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cloudinary image — Image.network handles it the same way
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: b.listingImage != null
                ? Image.network(
                    b.listingImage!,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _thumb(),
                  )
                : _thumb(),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.listingTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _kInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 11,
                      color: _kMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      b.ownerName,
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                // Dates — full row, no truncation
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 11,
                      color: _kMuted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${b.formattedStartDate} → ${b.formattedEndDate}',
                        style: const TextStyle(fontSize: 11, color: _kMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.payments_rounded, size: 11, color: _kGold),
                    const SizedBox(width: 4),
                    Text(
                      '${b.totalPrice.toStringAsFixed(0)} ${b.currency} · ${b.durationLabel}',
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: sc.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        b.status.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: sc,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _statusHint(b.status),
                        style: TextStyle(
                          fontSize: 10,
                          color: sc,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (b.status == BookingStatus.pending)
            _loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(_kDanger),
                    ),
                  )
                : GestureDetector(
                    onTap: _cancel,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _kDanger.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _kDanger.withOpacity(0.25)),
                      ),
                      child: Text(
                        AppStrings.s("cancel"),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _kDanger,
                        ),
                      ),
                    ),
                  ),
        ],
      ),
    );
  }

  Widget _thumb() => Container(
    width: 50,
    height: 50,
    decoration: BoxDecoration(
      color: _kBg,
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Icon(Icons.home_rounded, color: _kMuted, size: 22),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
//  _SectionCard
// ═══════════════════════════════════════════════════════════════════════════════

class _SectionCard extends StatelessWidget {
  final Color leftBarColor;
  final String title, subtitle, seeAllLabel;
  final int badge;
  final Color badgeColor, seeAllColor;
  final VoidCallback onSeeAll;
  final Widget child;

  const _SectionCard({
    required this.leftBarColor,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.badgeColor,
    required this.seeAllLabel,
    required this.seeAllColor,
    required this.onSeeAll,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
    decoration: BoxDecoration(
      color: kWhite,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _kDiv),
      boxShadow: [
        BoxShadow(
          color: _kPrimary.withOpacity(0.07),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: leftBarColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _kInk,
                            ),
                          ),
                        ),
                        if (badge > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              AppStrings.s("0").replaceAll("{0}", "$badge"),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: kWhite,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onSeeAll,
                child: Text(
                  seeAllLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: seeAllColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(height: 0.5, color: _kDiv),
        child,
      ],
    ),
  );
}

// ─── Loading state ────────────────────────────────────────────────────────────

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => Center(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOut,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.85 + 0.15 * v, child: child),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: kWhite,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _kPrimary.withOpacity(0.2),
                  blurRadius: 32,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(_kPrimary),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            AppStrings.s("loading_your_profile"),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: kGrey500,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    ),
  );
}

class _DecorCircle extends StatelessWidget {
  final double size, opacity;
  const _DecorCircle({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: kWhite.withOpacity(opacity),
      shape: BoxShape.circle,
    ),
  );
}
