// ignore_for_file: deprecated_member_use

import 'package:final_rental_app2/app_Token.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../app_Token.dart';
import '../../translation/App Strings.dart';
import '../../translation/Translation Provider.dart';
import '../listings/detailpage.dart'; // ← direct import, same as home screen

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({Key? key}) : super(key: key);

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  List<Map<String, dynamic>> favoriteListings = [];
  bool isLoading = true;
  Set<String> favorites = {};

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadFavorites();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeIn),
    );
    _fadeController.forward();
  }

  Future<void> _loadFavorites() async {
    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Navigator.pushReplacementNamed(context, '/login');
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!userDoc.exists || userDoc.data()?['favorites'] == null) {
        setState(() => isLoading = false);
        return;
      }

      final favoriteIds = List<String>.from(userDoc['favorites']);
      favorites = favoriteIds.toSet();

      if (favoriteIds.isEmpty) {
        setState(() {
          favoriteListings = [];
          isLoading = false;
        });
        return;
      }

      favoriteListings.clear();
      final collections = ['houses', 'cars', 'garages'];

      for (String collection in collections) {
        try {
          final batches = _createBatches(favoriteIds, 10);
          for (var batch in batches) {
            final snapshot = await FirebaseFirestore.instance
                .collection(collection)
                .where(FieldPath.documentId, whereIn: batch)
                .get();

            for (var doc in snapshot.docs) {
              if (doc.exists) {
                final data = doc.data();
                data['id'] = doc.id;
                data['type'] = collection;
                favoriteListings.add(data);
              }
            }
          }
        } catch (e) {
          debugPrint('Error loading $collection favorites: $e');
        }
      }

      setState(() => isLoading = false);
    } catch (e) {
      debugPrint('Error loading favorites: $e');
      setState(() => isLoading = false);
      _showToast(AppStrings.s('failed_load_favorites'), isError: true);
    }
  }

  List<List<String>> _createBatches(List<String> items, int batchSize) {
    List<List<String>> batches = [];
    for (int i = 0; i < items.length; i += batchSize) {
      batches.add(
        items.sublist(
            i, i + batchSize > items.length ? items.length : i + batchSize),
      );
    }
    return batches;
  }

  Future<void> _toggleFavorite(String listingId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (!mounted) return;

    final wasFavorite = favorites.contains(listingId);

    // BUGFIX: the old version removed the item from `favoriteListings`
    // optimistically, but if the Firestore write failed it only put the id
    // back into the `favorites` set — the actual listing data was already
    // gone from `favoriteListings` with no way to get it back, so the card
    // silently vanished from the grid even though the unfavorite failed.
    // We now keep a copy of the removed listing so it can be restored.
    Map<String, dynamic>? removedListing;

    setState(() {
      if (wasFavorite) {
        favorites.remove(listingId);
        removedListing = favoriteListings.firstWhere(
              (listing) => listing['id'] == listingId,
          orElse: () => <String, dynamic>{},
        );
        favoriteListings.removeWhere((listing) => listing['id'] == listingId);
      } else {
        favorites.add(listingId);
      }
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'favorites': favorites.toList()});

      _showToast(
        wasFavorite
            ? AppStrings.s('removed_from_favorites')
            : AppStrings.s('added_to_favorites'),
        isError: false,
      );
    } catch (e) {
      debugPrint('Error updating favorites: $e');
      if (!mounted) return;
      setState(() {
        if (wasFavorite) {
          // Restore both the id and the listing card we removed above.
          favorites.add(listingId);
          if (removedListing != null && removedListing!.isNotEmpty) {
            favoriteListings.add(removedListing!);
          }
        } else {
          favorites.remove(listingId);
        }
      });
      _showToast(AppStrings.s('failed_update_favorites'), isError: true);
    }
  }

  // ─── Navigate to detail page (same way as home screen) ───────────────────
  void _navigateToDetail(String listingId, String type) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListingDetailPage(
          listingId: listingId,
          listingType: type,
        ),
      ),
    ).then((_) {
      if (mounted) _loadFavorites(); // refresh after coming back
    });
  }

  void _showToast(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: kWhite,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? kError : kSuccess,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Human-readable, translatable label for a listing's collection type.
  /// BUGFIX: this used to be `type.substring(0, type.length - 1).toUpperCase()`
  /// — stripping the trailing 's' off 'houses'/'cars'/'garages'. It happened
  /// to work for these three specific English words, but it was fragile (an
  /// easy break if a collection name ever changed) and impossible to
  /// localize, since it manipulated the raw Firestore collection name
  /// instead of looking up a translated label.
  String _typeLabel(String type) {
    switch (type) {
      case 'houses':
        return AppStrings.s('type_house');
      case 'cars':
        return AppStrings.s('type_car');
      case 'garages':
        return AppStrings.s('type_garage');
      default:
        return type.toUpperCase();
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    return Scaffold(
      backgroundColor: kBg,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: CustomScrollView(
          slivers: [
            _buildAppBar(),
            SliverToBoxAdapter(
              child: isLoading
                  ? _buildLoadingState()
                  : favoriteListings.isEmpty
                  ? _buildEmptyState()
                  : _buildFavoritesList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: kTransparent,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: kAccentGradient,
        ),
        child: FlexibleSpaceBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.favorite, color: kWhite, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  AppStrings.s('favorites'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                ),
              ),
              if (!isLoading && favoriteListings.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: kWhite.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${favoriteListings.length}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
          centerTitle: true,
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: kWhite),
        onPressed: () => Navigator.pop(context),
      ),
    );
  }

  Widget _buildLoadingState() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: kBg,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: kPrimary.withOpacity(0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(kPrimary),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppStrings.s('loading_favorites'),
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: kInkLight),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (context, value, child) =>
                  Transform.scale(scale: value, child: child),
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    kError.withOpacity(0.2),
                    kPink.withOpacity(0.2),
                  ]),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.favorite_border_rounded,
                    size: 60, color: kError),
              ),
            ),
            const SizedBox(height: 24),
            Text(AppStrings.s('no_favorites_yet'),
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: kInk)),
            const SizedBox(height: 12),
            Text(
              AppStrings.s('no_favorites_desc'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: kInkLight, height: 1.5),
            ),
            const SizedBox(height: 32),
            Container(
              decoration: BoxDecoration(
                gradient: kAccentGradient,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: kPrimary.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: kTransparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(context),
                  child: const Padding(
                    padding:
                    EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.explore_rounded,
                            color: kWhite, size: 20),
                        SizedBox(width: 8),
                        _StartExploringLabel(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavoritesList() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.75,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: favoriteListings.length,
            itemBuilder: (context, index) =>
                _buildListingCard(favoriteListings[index]),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildListingCard(Map<String, dynamic> listing) {
    final type = listing['type'] as String;
    final isFavorite = favorites.contains(listing['id']);

    return GestureDetector(
      onTap: () => _navigateToDetail(listing['id'], type),
      child: Container(
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: kBlack.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                    child: listing['images'] != null &&
                        (listing['images'] as List).isNotEmpty
                        ? Image.network(
                      listing['images'][0],
                      width: double.infinity,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: kSurfaceDark,
                          child: const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(kPrimary),
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) =>
                          Container(
                            color: kSurfaceDark,
                            child: const Icon(Icons.image_not_supported_outlined,
                                size: 40, color: kLight),
                          ),
                    )
                        : Container(
                      color: kSurfaceDark,
                      child: const Icon(Icons.image_not_supported_outlined,
                          size: 40, color: kLight),
                    ),
                  ),
                  // Gradient overlay
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            kTransparent,
                            kBlack.withOpacity(0.7),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Price badge
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: kAccentGradient,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${_formatPrice(listing['price'])}/${listing['rentalPeriod'] == 'day' ? AppStrings.s('per_day_short') : AppStrings.s('per_month_short')}',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: kWhite),
                      ),
                    ),
                  ),
                  // Favorite button
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _toggleFavorite(listing['id']);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: kSurface.withOpacity(0.95),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: kBlack.withOpacity(0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          isFavorite
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 18,
                          color: isFavorite ? kError : kInkLight,
                        ),
                      ),
                    ),
                  ),
                  // Type badge
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: kBlack.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            type == 'houses'
                                ? Icons.home_rounded
                                : type == 'cars'
                                ? Icons.directions_car_rounded
                                : Icons.warehouse_rounded,
                            size: 12,
                            color: kWhite,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _typeLabel(type),
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: kWhite),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Title + location
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing['title'] ?? AppStrings.s('no_title'),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: kInk),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          size: 14, color: kLight),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          listing['city'] ?? AppStrings.s('unknown_city'),
                          style: const TextStyle(
                              fontSize: 12,
                              color: kInkLight,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPrice(dynamic price) {
    if (price == null) return '0';
    int priceInt;
    if (price is String) {
      priceInt = int.tryParse(price) ?? 0;
    } else if (price is int) {
      priceInt = price;
    } else if (price is double) {
      priceInt = price.toInt();
    } else {
      priceInt = 0;
    }
    return _formatNumber(priceInt);
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
    );
  }
}

/// Small helper so `start_exploring` can stay a `const` Text everywhere else
/// in the empty-state button while still resolving through AppStrings at
/// build time (AppStrings.s() isn't a const function).
class _StartExploringLabel extends StatelessWidget {
  const _StartExploringLabel();

  @override
  Widget build(BuildContext context) {
    return Text(
      AppStrings.s('start_exploring'),
      style: const TextStyle(
          fontSize: 15, fontWeight: FontWeight.w700, color: kWhite),
    );
  }
}
