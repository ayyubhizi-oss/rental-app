// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:final_rental_app2/app_Token.dart';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:latlong2/latlong.dart';
import 'booking/booking_sheet.dart';
import 'booking/bookinglist_page.dart';
import 'widgets/listing_image_gallery.dart';
import 'widgets/listing_details_section.dart';
import 'widgets/similar_listings.dart';
import '../chat/chatpage.dart';
import 'editing_page.dart';
import 'dart:ui' as ui;

import '../../translation/App Strings.dart';
// ─── Brand design tokens ──────────────────────────────────────────────────────
class _D {
  static const primary   = kPrimary;
  static const teal      = kTeal;
  static const gold      = kGold;
  static const bg        = kColorFFF6F5FF;
  static const surface   = kWhite;
  static const ink       = kInk;
  static const inkLight  = kInkLight;
  static const positive  = kColorFF2D7A4F;
  static const danger    = kColorFFD94F4F;
  static const divider   = kDivider;
  static const call      = kColorFF25A244;

  static const gradient = LinearGradient(
    colors: [primary, teal],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  static const gradientDiag = LinearGradient(
    colors: [kColorFF8B84FF, primary, kColorFF5A8EFF],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class ListingDetailPage extends StatefulWidget {
  final String listingId;
  final String listingType;

  const ListingDetailPage({
    Key? key,
    required this.listingId,
    required this.listingType,
  }) : super(key: key);

  @override
  State<ListingDetailPage> createState() => _ListingDetailPageState();
}

class _ListingDetailPageState extends State<ListingDetailPage>
    with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  final ScrollController _scrollController = ScrollController();
  final PageController   _pageController   = PageController();

  Map<String, dynamic>? listingData;
  List<Map<String, dynamic>> similarListings = [];
  bool isLoading         = true;
  bool isFavorite        = false;
  bool isOwner           = false;
  bool _showFAB          = false;
  int  currentImageIndex = 0;
  bool _descExpanded     = false;
  bool _isOpeningChat    = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _fadeAnim  = CurvedAnimation(
        parent: _entranceController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(
        parent: _entranceController, curve: Curves.easeOutCubic));

    _loadListingData();
    _incrementViewCount();
    _scrollController.addListener(() {
      final show = _scrollController.offset > 300;
      if (show != _showFAB) setState(() => _showFAB = show);
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _scrollController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  /// Returns the display address string stored in Firestore.
  String get _displayAddress {
    if (listingData == null) return '';
    final addr  = listingData!['address']?.toString().trim() ?? '';
    final city  = listingData!['city']?.toString().trim() ?? '';
    final state = listingData!['state']?.toString().trim() ?? '';
    if (addr.isNotEmpty) return addr;
    return [city, state].where((s) => s.isNotEmpty).join(', ');
  }

  /// Returns true when exact GPS coordinates were saved with this listing.
  bool get _hasCoords {
    return listingData?['latitude'] != null &&
        listingData?['longitude'] != null;
  }

  double? get _lat => (listingData?['latitude'] as num?)?.toDouble();
  double? get _lng => (listingData?['longitude'] as num?)?.toDouble();

  // ─── Data ─────────────────────────────────────────────────────────────────

  Future<void> _loadListingData() async {
    setState(() => isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId)
          .get();
      if (!doc.exists) {
        if (mounted) {
          _toast('Listing not found', error: true);
          Navigator.pop(context);
        }
        return;
      }
      final data = Map<String, dynamic>.from(doc.data()!);
      data['id'] = doc.id;

      bool owner = false, fav = false;
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        owner = data['userId'] == user.uid;
        final uDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (uDoc.exists && uDoc.data()?['favorites'] != null) {
          fav = List<String>.from(uDoc['favorites'])
              .contains(widget.listingId);
        }
      }
      await _loadSimilar(data['city'] as String? ?? '', doc.id);
      if (!mounted) return;
      setState(() {
        listingData = data;
        isOwner     = owner;
        isFavorite  = fav;
        isLoading   = false;
      });
      _entranceController.forward();
    } catch (e) {
      debugPrint('Error loading listing: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _loadSimilar(String city, String id) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection(widget.listingType)
          .where('city', isEqualTo: city)
          .orderBy('createdAt', descending: true)
          .limit(10)
          .get();
      if (!mounted) return;
      setState(() {
        similarListings = snap.docs
            .where((d) => d.id != id)
            .map((d) => {'id': d.id, ...d.data()})
            .take(6)
            .toList();
      });
    } catch (_) {}
  }
  Future<void> _incrementViewCount() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      // Anonymous visitors can't be de-duplicated reliably, so we don't
      // count them at all rather than let repeated anonymous opens inflate
      // the number.
      if (user == null) return;

      final listingRef = FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId);
      final viewerRef = listingRef.collection('viewers').doc(user.uid);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final listingSnap = await tx.get(listingRef);
        if (!listingSnap.exists) return;

        // Don't count the owner viewing their own listing
        if (listingSnap.data()?['userId'] == user.uid) return;

        // Already counted this user before — don't count again
        final viewerSnap = await tx.get(viewerRef);
        if (viewerSnap.exists) return;

        tx.set(viewerRef, {'viewedAt': FieldValue.serverTimestamp()});
        tx.update(listingRef, {'views': FieldValue.increment(1)});
      });
    } catch (e) {
      debugPrint('_incrementViewCount error: $e');
    }
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _openBookingSheet() async {
    if (listingData == null) return;
    final result = await showBookingSheet(
      context,
      listingData: listingData!,
      listingType: widget.listingType,
      listingId:   widget.listingId,
    );
    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          Icon(Icons.check_circle_outline, color: kWhite, size: 18),
          SizedBox(width: 10),
          Text(AppStrings.s("booking_request_sent"),
              style: TextStyle(fontWeight: FontWeight.w600)),
        ]),
        backgroundColor: _D.positive,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        margin: const EdgeInsets.only(bottom: 90, left: 16, right: 16),
      ));
    }
  }

  Future<void> _toggleFavorite() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.pushNamed(context, '/login',
          arguments: {'redirectRoute': '/home'});
      return;
    }
    HapticFeedback.mediumImpact();
    final prev = isFavorite;
    setState(() => isFavorite = !isFavorite);
    try {
      final ref =
      FirebaseFirestore.instance.collection('users').doc(user.uid);
      final doc = await ref.get();
      final favs = doc.exists && doc.data()?['favorites'] != null
          ? List<String>.from(doc['favorites'])
          : <String>[];
      isFavorite
          ? favs.add(widget.listingId)
          : favs.remove(widget.listingId);
      await ref.set({'favorites': favs}, SetOptions(merge: true));
      await FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId)
          .update(
          {'favoriteCount': FieldValue.increment(isFavorite ? 1 : -1)});
      _toast(isFavorite ? 'Saved to favorites' : 'Removed from favorites');
    } catch (_) {
      if (mounted) setState(() => isFavorite = prev);
      _toast('Could not update favorites. Please try again.', error: true);
    }
  }

  Future<void> _shareListing() async {
    HapticFeedback.lightImpact();
    if (listingData == null) return;
    try {
      final price  = listingData!['price']?.toInt() ?? 0;
      final period = listingData!['rentalPeriod'] == 'day' ? 'day' : 'mo';
      await Share.share(
        '${listingData!['title']}\n\$${_fmt(price)}/$period\n📍 $_displayAddress',
        subject: listingData!['title'] as String?,
      );
    } catch (_) {}
  }

  Future<void> _callOwner() async {
    final phone = listingData?['phone']
        ?.toString()
        .replaceAll(RegExp(r'[^\d+]'), '');
    if (phone == null || phone.isEmpty) {
      _toast('Phone number not available', error: true);
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        _toast('Cannot make calls on this device', error: true);
      }
    } catch (_) {
      _toast('Failed to open dialer', error: true);
    }
  }

  Future<void> _openInAppMessage() async {
    if (!mounted || _isOpeningChat) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.pushNamed(context, '/login',
          arguments: {'redirectRoute': '/home'});
      return;
    }
    final data = listingData;
    if (data == null) return;

    String? nonEmptyString(Object? value) {
      if (value is! String || value.trim().isEmpty) return null;
      return value.trim();
    }

    final ownerId = nonEmptyString(data['userId']);
    if (ownerId == null || ownerId.contains('/') || ownerId == user.uid) {
      _toast(AppStrings.s('invalid_chat_recipient'), error: true);
      return;
    }
    final listingTitle = nonEmptyString(data['title']);
    String? listingImage;
    final images = data['images'];
    if (images is List) {
      for (final image in images) {
        listingImage = nonEmptyString(image);
        if (listingImage != null) break;
      }
    }
    final listingMetadata = <String, dynamic>{
      'listingId': widget.listingId,
      'listingTitle': listingTitle,
      'listingImage': listingImage,
    };

    _isOpeningChat = true;
    HapticFeedback.mediumImpact();
    try {
      final chats = FirebaseFirestore.instance.collection('chats');
      final snapshot = await chats
          .where('participants', arrayContains: user.uid)
          .get();
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return;
      }

      final matches = snapshot.docs.where((doc) {
        final chat = doc.data();
        final participants = chat['participants'];
        return chat['isDeleting'] != true &&
            participants is List &&
            participants.length == 2 &&
            participants.every((id) => id is String && id.trim().isNotEmpty) &&
            participants.toSet().length == 2 &&
            participants.contains(user.uid) &&
            participants.contains(ownerId);
      }).toList();

      int activityTime(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        final chat = doc.data();
        final lastMessageTime = chat['lastMessageTime'];
        final createdAt = chat['createdAt'];
        return lastMessageTime is Timestamp
            ? lastMessageTime.millisecondsSinceEpoch
            : createdAt is Timestamp
                ? createdAt.millisecondsSinceEpoch
                : 0;
      }

      // Legacy duplicates remain usable; consistently reopen the most recent.
      matches.sort((a, b) {
        final byTime = activityTime(b).compareTo(activityTime(a));
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
      final DocumentReference<Map<String, dynamic>> chatRef;
      if (matches.isNotEmpty) {
        chatRef = matches.first.reference;
        // Metadata can sync in the background when opening a cached chat offline.
        // update() cannot recreate a conversation that was deleted meanwhile.
        unawaited(chatRef.update(listingMetadata).catchError((Object error) {
          debugPrint('Error saving chat listing context: $error');
        }));
      } else {
        chatRef = await chats.add({
          'participants': [user.uid, ownerId],
          'lastMessage': '',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'unreadCount_${user.uid}': 0,
          'unreadCount_$ownerId': 0,
          ...listingMetadata,
        });
      }

      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(
            chatId: chatRef.id,
            otherUserId: ownerId,
            otherUserName:
                nonEmptyString(data['userName']) ?? AppStrings.s('guest_user'),
            otherUserAvatar: nonEmptyString(data['userAvatar']),
            listingId: widget.listingId,
            listingTitle: listingTitle,
            listingImage: listingImage,
          ),
        ),
      );
    } catch (error) {
      debugPrint('Error opening chat: $error');
      if (mounted && FirebaseAuth.instance.currentUser?.uid == user.uid) {
        _toast(AppStrings.s('failed_open_chat'), error: true);
      }
    } finally {
      _isOpeningChat = false;
    }
  }

  /// Opens Google Maps.
  /// Priority 1: exact GPS coordinates (lat/lng) → pinpoint marker.
  /// Priority 2: display address string → text search.
  Future<void> _openMap() async {
    if (listingData == null) return;

    Uri uri;
    if (_hasCoords) {
      // Exact pin at stored coordinates
      uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1'
              '&query=${_lat!.toStringAsFixed(6)},${_lng!.toStringAsFixed(6)}');
    } else {
      // Fall back to address text search
      final q = _displayAddress.isNotEmpty
          ? _displayAddress
          : '${listingData!['city']}, ${listingData!['state']}';
      uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1'
              '&query=${Uri.encodeComponent(q)}');
    }

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  Future<void> _editListing() async {
    HapticFeedback.mediumImpact();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditListingPage(
          listingId:   widget.listingId,
          listingType: widget.listingType,
          listingData: listingData!,
        ),
      ),
    );
    if (result == true) {
      await _loadListingData();
      _toast('Listing updated');
    }
  }

  Future<void> _deleteListing() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDeleteDialog(),
    );
    if (confirmed != true) return;
    HapticFeedback.heavyImpact();
    try {
      final images = listingData!['images'];
      if (images != null) {
        for (final url in List<String>.from(images as List)) {
          try {
            await FirebaseStorage.instance.refFromURL(url).delete();
          } catch (_) {}
        }
      }
      await FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId)
          .delete();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      _toast('Failed to delete', error: true);
    }
  }

  Future<void> _toggleStatus() async {
    HapticFeedback.mediumImpact();
    final isActive = listingData!['isActive'] as bool? ?? true;
    try {
      await FirebaseFirestore.instance
          .collection(widget.listingType)
          .doc(widget.listingId)
          .update({'isActive': !isActive});
      setState(() => listingData!['isActive'] = !isActive);
      _toast(!isActive ? 'Listing activated' : 'Listing deactivated');
    } catch (_) {}
  }

  Future<void> _viewStats() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: kTransparent,
      isScrollControlled: true,
      builder: (_) => _StatsSheet(
        views:      listingData!['views']         as int? ?? 0,
        favorites:  listingData!['favoriteCount'] as int? ?? 0,
        messages:   listingData!['messageCount']  as int? ?? 0,
        listedAt:   listingData!['createdAt'],
        getTimeAgo: _timeAgo,
      ),
    );
  }

  Future<void> _reportListing() async {
    final reasons = [
      'Inappropriate content',
      'Misleading information',
      'Duplicate listing',
      'Scam or fraud',
      'Wrong category',
      'Other',
    ];
    String? selected;
    final ctrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          title: Text(AppStrings.s("report_listing"),
              style: TextStyle(fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ...reasons.map((r) => RadioListTile<String>(
                title: Text(r,
                    style: const TextStyle(fontSize: 14)),
                value: r,
                groupValue: selected,
                activeColor: _D.primary,
                onChanged: (v) => set(() => selected = v),
              )),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: AppStrings.s("additional_details_optional"),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: _D.primary, width: 1.5),
                  ),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppStrings.s("cancel"),
                  style: TextStyle(color: _D.inkLight)),
            ),
            ElevatedButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: _D.danger,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(AppStrings.s("report"),
                  style: TextStyle(color: kWhite)),
            ),
          ],
        ),
      ),
    );
    if (result != true || selected == null) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance.collection('reports').add({
        'listingId':   widget.listingId,
        'listingType': widget.listingType,
        'reportedBy':  user.uid,
        'reason':      selected,
        'details':     ctrl.text.trim(),
        'createdAt':   FieldValue.serverTimestamp(),
        'status':      'pending',
      });
      _toast('Report submitted');
    } catch (_) {}
  }

  void _openImageGallery(int index) {
    showDialog(
      context: context,
      barrierColor: kBlack,
      builder: (_) => FullScreenImageGallery(
        images:       listingData!['images'] as List,
        initialIndex: index,
      ),
    );
  }

  void _showMoreOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kTransparent,
      builder: (_) => _OptionsSheet(
        isOwner:  isOwner,
        isActive: listingData!['isActive'] as bool? ?? true,
        onEdit:   () { Navigator.pop(context); _editListing(); },
        onToggle: () { Navigator.pop(context); _toggleStatus(); },
        onStats:  () { Navigator.pop(context); _viewStats(); },
        onDelete: () { Navigator.pop(context); _deleteListing(); },
        onReport: () { Navigator.pop(context); _reportListing(); },
      ),
    );
  }

  // ─── Utility helpers ──────────────────────────────────────────────────────

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Icon(
          error ? Icons.error_outline : Icons.check_circle_outline,
          color: kWhite,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
            child: Text(msg,
                style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
      backgroundColor: error ? _D.danger : _D.positive,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 2),
      margin: const EdgeInsets.only(bottom: 90, left: 16, right: 16),
    ));
  }

  String _fmt(int n) => n.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  String _timeAgo(dynamic ts) {
    if (ts == null) return 'Recently';
    try {
      final d    = (ts as dynamic).toDate() as DateTime;
      final diff = DateTime.now().difference(d);
      if (diff.inDays > 30)  return '${(diff.inDays / 30).floor()}mo ago';
      if (diff.inDays > 0)   return '${diff.inDays}d ago';
      if (diff.inHours > 0)  return '${diff.inHours}h ago';
      return 'Just now';
    } catch (_) {
      return 'Recently';
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _D.bg,
      extendBodyBehindAppBar: true,
      body: isLoading
          ? _buildSkeleton()
          : RefreshIndicator(
        onRefresh: _loadListingData,
        color: _D.primary,
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            _buildSliverAppBar(),
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(children: [
                    _buildHeroCard(),
                    _buildQuickStats(),
                    _buildDetailsCard(),
                    _buildDescriptionCard(),
                    _buildLocationCard(),
                    if (widget.listingType == 'houses') ...[
                      _buildTagsCard('Amenities',
                          listingData!['amenities'] as List? ?? []),
                      _buildUtilitiesCard(
                          listingData!['utilities'] as List? ?? []),
                    ],
                    if (widget.listingType == 'garages')
                      _buildTagsCard('Features',
                          listingData!['features'] as List? ?? []),
                    if (isOwner)
                      ListingBookingsSection(
                        listingType: widget.listingType,
                        listingId:   widget.listingId,
                        onSeeAll: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookingsListPage(
                              listingId:    widget.listingId,
                              listingTitle:
                              listingData?['title'] as String?,
                            ),
                          ),
                        ),
                      ),
                    if (similarListings.isNotEmpty)
                      SimilarListings(
                        listings:    similarListings,
                        city:        listingData!['city'] as String? ?? '',
                        listingType: widget.listingType,
                      ),
                    const SizedBox(height: 120),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _showFAB ? _buildFAB() : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: !isLoading ? _buildBottomBar() : null,
    );
  }

  // ─── Sliver app bar ───────────────────────────────────────────────────────

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 380,
      pinned: true,
      elevation: 0,
      backgroundColor: _D.bg,
      leading: _circleBtn(Icons.arrow_back_rounded,
              () { HapticFeedback.lightImpact(); Navigator.pop(context); }),
      actions: [
        if (!isOwner) _circleBtn(Icons.share_rounded, _shareListing),
        if (!isOwner)
          _circleBtn(
            isFavorite ? Icons.bookmark : Icons.bookmark_border_rounded,
            _toggleFavorite,
            color: isFavorite ? _D.gold : null,
          ),
        _circleBtn(Icons.more_vert_rounded, _showMoreOptions),
        const SizedBox(width: 4),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: listingData != null
            ? ListingImageGallery(
          images:            listingData!['images'] as List? ?? [],
          currentImageIndex: currentImageIndex,
          pageController:    _pageController,
          onPageChanged:
              (i) => setState(() => currentImageIndex = i),
          onImageTap: _openImageGallery,
        )
            : Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              _D.primary.withOpacity(0.1),
              _D.teal.withOpacity(0.08),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Material(
        color: kWhite.withOpacity(0.92),
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: _D.primary.withOpacity(0.15),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () { HapticFeedback.lightImpact(); onTap(); },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 20, color: color ?? _D.ink),
          ),
        ),
      ),
    );
  }

  // ─── Hero card ────────────────────────────────────────────────────────────

  Widget _buildHeroCard() {
    final price  = listingData!['price']?.toInt() as int? ?? 0;
    final period = listingData!['rentalPeriod'] == 'day' ? 'day' : 'mo';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _D.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: _D.primary.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 5)),
        ],
      ),
      child:
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
          _typePill(),
          if (isOwner) _pill('Your listing', _D.primary, kWhite),
          if (!(listingData!['isActive'] as bool? ?? true))
            _pill('Inactive', _D.danger, kWhite),
        ]),
        const SizedBox(height: 14),
        Text(
          listingData!['title'] as String? ?? '',
          style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: _D.ink,
              height: 1.25,
              letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Icon(Icons.location_on_rounded, size: 14, color: _D.primary),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayAddress,
                  style: const TextStyle(
                      fontSize: 13,
                      color: _D.inkLight,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 3),
                Text(_timeAgo(listingData!['createdAt']),
                    style: const TextStyle(fontSize: 12, color: _D.inkLight)),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 18),
        Container(height: 1, color: _D.divider),
        const SizedBox(height: 18),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.s("rental_price"),
                style: const TextStyle(
                    fontSize: 11,
                    color: _D.inkLight,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
            ShaderMask(
              shaderCallback: (bounds) =>
                  _D.gradient.createShader(bounds),
              child: RichText(
                softWrap: true,
                text: TextSpan(children: [
                  TextSpan(
                    text: '\$${_fmt(price)}',
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: kWhite,
                        letterSpacing: -1.2),
                  ),
                  TextSpan(text: AppStrings.s("0_2774362").replaceAll("{0}", "$period"),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: kWhite),
                  ),
                ]),
              ),
            ),
            _availableBadge(),
              ],
            ),
          ],
        ),
      ]),
    );
  }

  Widget _typePill() {
    final t    = widget.listingType;
    final icon = t == 'houses'
        ? Icons.home_rounded
        : t == 'cars'
        ? Icons.directions_car_rounded
        : Icons.garage_rounded;
    final label = t.substring(0, t.length - 1).toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: _D.gradient,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
              color: _D.primary.withOpacity(0.25),
              blurRadius: 10,
              offset: const Offset(0, 3))
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: kWhite),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: kWhite,
                letterSpacing: 0.8)),
      ]),
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  Widget _availableBadge() {
    final mode = listingData!['availabilityMode'] as String? ?? 'now';
    final rawDate = listingData!['availabilityDate'];

    DateTime? availDate;
    if (rawDate != null) {
      try {
        availDate = (rawDate as dynamic).toDate() as DateTime;
      } catch (_) {}
    }

    final isAvailableNow = mode != 'scheduled' ||
        availDate == null ||
        !availDate.isAfter(DateTime.now());

    if (isAvailableNow) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _D.positive.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _D.positive.withOpacity(0.25)),
        ),
        child: Row(children: [
          Icon(Icons.circle, size: 8, color: _D.positive),
          const SizedBox(width: 6),
          Flexible(child: Text(AppStrings.s("available_now"),
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _D.positive))),
        ]),
      );
    }

    // Scheduled for a future date
    final dateLabel = '${availDate!.day.toString().padLeft(2, '0')}/'
        '${availDate.month.toString().padLeft(2, '0')}/'
        '${availDate.year}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _D.gold.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _D.gold.withOpacity(0.25)),
      ),
      child: Row(children: [
        const Icon(Icons.schedule_rounded, size: 13, color: _D.gold),
        const SizedBox(width: 6),
        Flexible(child: Text(AppStrings.s("from_0").replaceAll("{0}", "$dateLabel"),
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _D.gold))),
      ]),
    );
  }

  // ─── Quick stats ──────────────────────────────────────────────────────────

  Widget _buildQuickStats() {
    final views    = listingData!['views']         as int? ?? 0;
    final favCount = listingData!['favoriteCount'] as int? ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(children: [
        _statChip(Icons.visibility_outlined, '$views views', _D.primary),
        const SizedBox(width: 8),
        _statChip(
            Icons.bookmark_border_rounded, '$favCount saved', _D.teal),
        const SizedBox(width: 8),
        _statChip(Icons.phone_outlined,
            listingData!['phone'] as String? ?? '—', _D.gold),
      ]),
    );
  }

  Widget _statChip(IconData icon, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: _D.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _D.divider),
          boxShadow: [
            BoxShadow(color: color.withOpacity(0.05), blurRadius: 8)
          ],
        ),
        child: Column(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _D.inkLight),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }

  // ─── Details card ─────────────────────────────────────────────────────────

  Widget _buildDetailsCard() {
    return _card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel('Details'),
            const SizedBox(height: 16),
            ListingDetailsSection(
                listingData: listingData!,
                listingType: widget.listingType),
          ]),
    );
  }

  // ─── Description card ─────────────────────────────────────────────────────

  Widget _buildDescriptionCard() {
    final text = listingData!['description'] as String? ?? '';
    final long = text.length > 200;
    return _card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel('Description'),
            const SizedBox(height: 12),
            Text(
              !_descExpanded && long ? '${text.substring(0, 200)}…' : text,
              style: TextStyle(
                  fontSize: 14.5,
                  color: _D.inkLight,
                  height: 1.7,
                  letterSpacing: 0.1),
            ),
            if (long) ...[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () =>
                    setState(() => _descExpanded = !_descExpanded),
                child: ShaderMask(
                  shaderCallback: (b) => _D.gradient.createShader(b),
                  child: Text(
                    _descExpanded ? 'Show less' : 'Read more',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: kWhite),
                  ),
                ),
              ),
            ],
          ]),
    );
  }

  // ─── Location card ────────────────────────────────────────────────────────
  /// Tapping opens Google Maps.
  /// If exact coordinates were saved → pinpoint marker.
  /// Otherwise → text search using display address.

  Widget _buildLocationCard() {
    final addr = _displayAddress;

    LatLng? coords;
    if (_hasCoords) {
      coords = LatLng(_lat!, _lng!);
    } else {
      final m = RegExp(r'(-?\d+\.?\d*)\s*,\s*(-?\d+\.?\d*)')
          .firstMatch(listingData?['address']?.toString().trim() ?? '');
      if (m != null) {
        final la = double.tryParse(m.group(1)!);
        final ln = double.tryParse(m.group(2)!);
        if (la != null && ln != null) coords = LatLng(la, ln);
      }
    }

    return _card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Location'),
          const SizedBox(height: 14),

          GestureDetector(
            onTap: _openMap,
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _D.divider, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: _D.primary.withOpacity(0.10),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // ── Flutter map (same tiles as MapScreen) ────────────
                    if (coords != null)
                      FlutterMap(
                        options: MapOptions(
                          initialCenter: coords,
                          initialZoom: 15.0,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                            'https://{s}.basemaps.cartocdn.com/rastertiles/light_all/{z}/{x}/{y}{r}.png',
                            subdomains: const ['a', 'b', 'c', 'd'],
                            userAgentPackageName: 'com.example.final_rental_app2',
                            maxNativeZoom: 19,
                          ),
                          MarkerLayer(markers: [
                            Marker(
                              point: coords,
                              width: 48,
                              height: 56,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      gradient: _D.gradient,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: kWhite, width: 2.5),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _D.primary.withOpacity(0.5),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(Icons.location_on_rounded,
                                        color: kWhite, size: 18),
                                  ),
                                  CustomPaint(
                                    size: const Size(10, 7),
                                    painter: _PinTailPainter(_D.primary),
                                  ),
                                ],
                              ),
                            ),
                          ]),
                        ],
                      )
                    else
                      _mapFallback(addr),

                    // ── Tap overlay (blocks map gestures, triggers _openMap) ──
                    Positioned.fill(
                      child: Material(
                        color: kTransparent,
                        child: InkWell(onTap: _openMap),
                      ),
                    ),

                    // ── Bottom gradient + "Open Maps" pill ───────────────
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 30, 12, 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                kTransparent,
                                kBlack.withOpacity(0.52),
                              ],
                            ),
                          ),
                          child: Row(children: [
                            const Icon(Icons.location_on_rounded,
                                color: kWhite, size: 13),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                addr.isNotEmpty ? addr : 'Tap to open map',
                                style: const TextStyle(
                                  color: kWhite,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: kWhite.withOpacity(0.20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: kWhite.withOpacity(0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.open_in_new_rounded,
                                      color: kWhite, size: 11),
                                  SizedBox(width: 5),
                                  Text(AppStrings.s("open_maps"),
                                      style: TextStyle(
                                          color: kWhite,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapFallback(String addr) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _D.primary.withOpacity(0.08),
            _D.teal.withOpacity(0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: _D.gradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _D.primary.withOpacity(0.30),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.location_on_rounded,
                color: kWhite, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            addr.isNotEmpty ? addr : 'Location unavailable',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _D.inkLight),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(AppStrings.s("tap_to_open_in_google_maps"),
              style: TextStyle(
                  fontSize: 11,
                  color: _D.primary.withOpacity(0.7),
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
  // ─── Tags card ────────────────────────────────────────────────────────────

  Widget _buildTagsCard(String title, List items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return _card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel(title),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items
                  .map((item) => Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _D.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: _D.primary.withOpacity(0.20)),
                ),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded,
                          size: 13, color: _D.primary),
                      const SizedBox(width: 5),
                      Text(item.toString(),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _D.primary)),
                    ]),
              ))
                  .toList(),
            ),
          ]),
    );
  }

  // ─── Utilities card ───────────────────────────────────────────────────────

  Widget _buildUtilitiesCard(List items) {
    if (items.isEmpty) return const SizedBox.shrink();
    const colors = <String, Color>{
      'water': kColorFF2196F3, 'electricity': kColorFFFFC107,
      'internet': kSuccess, 'gas': kColorFFFF5722,
    };
    const icons = <String, IconData>{
      'water': Icons.water_drop_outlined, 'electricity': Icons.bolt_rounded,
      'internet': Icons.wifi_rounded, 'gas': Icons.local_fire_department_rounded,
    };
    return _card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel('Utilities included'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((u) {
                final key = u.toString().toLowerCase();
                final c   = colors[key] ?? _D.primary;
                final ic  = icons[key]  ?? Icons.check_rounded;
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.withOpacity(0.25)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(ic, size: 14, color: c),
                    const SizedBox(width: 5),
                    Text(u.toString(),
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c)),
                  ]),
                );
              }).toList(),
            ),
          ]),
    );
  }

  // ─── Card + section label helpers ────────────────────────────────────────

  Widget _card({required Widget child, EdgeInsets? margin}) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _D.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: _D.primary.withOpacity(0.05),
              blurRadius: 14,
              offset: const Offset(0, 4))
        ],
      ),
      child: child,
    );
  }

  Widget _sectionLabel(String text) {
    return Row(children: [
      Container(
        width: 3,
        height: 18,
        decoration: BoxDecoration(
            gradient: _D.gradient, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 10),
      Text(text,
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _D.ink,
              letterSpacing: -0.2)),
    ]);
  }

  // ─── Bottom bar ───────────────────────────────────────────────────────────

  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: _D.surface,
        boxShadow: [
          BoxShadow(
              color: _D.primary.withOpacity(0.08),
              blurRadius: 24,
              offset: const Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: isOwner
              ? Row(children: [
            _gradientBtn('Edit', Icons.edit_rounded, _editListing),
            const SizedBox(width: 12),
            _outlineBtn(
                'Stats', Icons.bar_chart_rounded, _viewStats, _D.gold),
          ])
              : Row(children: [
            _outlineBtn('Call', Icons.phone_rounded, _callOwner, _D.call),
            const SizedBox(width: 10),
            _outlineBtn('Chat', Icons.chat_bubble_outline_rounded,
                _openInAppMessage, _D.primary),
            const SizedBox(width: 10),
            _gradientBtn(
                'Book', Icons.calendar_month_rounded, _openBookingSheet),
          ]),
        ),
      ),
    );
  }

  Widget _gradientBtn(String label, IconData icon, VoidCallback onTap) {
    return Expanded(
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: _D.gradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: _D.primary.withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(0, 5))
          ],
        ),
        child: Material(
          color: kTransparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: kWhite.withOpacity(0.15),
            onTap: () { HapticFeedback.mediumImpact(); onTap(); },
            child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: kWhite, size: 18),
                  const SizedBox(width: 8),
                  Text(label,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kWhite)),
                ]),
          ),
        ),
      ),
    );
  }

  Widget _outlineBtn(
      String label, IconData icon, VoidCallback onTap, Color color) {
    return Expanded(
      child: SizedBox(
        height: 52,
        child: Material(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () { HapticFeedback.mediumImpact(); onTap(); },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: color.withOpacity(0.4), width: 1.5),
              ),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color, size: 18),
                    const SizedBox(width: 8),
                    Text(label,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  ]),
            ),
          ),
        ),
      ),
    );
  }

  // ─── FAB ──────────────────────────────────────────────────────────────────

  Widget _buildFAB() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _fabBtn(
        Icons.arrow_upward_rounded,
            () => _scrollController.animateTo(0,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic),
        color: _D.primary,
      ),
      if (!isOwner) ...[
        const SizedBox(height: 10),
        _fabBtn(Icons.share_rounded, _shareListing, color: _D.teal),
        const SizedBox(height: 10),
        _fabBtn(
          isFavorite ? Icons.bookmark : Icons.bookmark_border_rounded,
          _toggleFavorite,
          color: isFavorite ? _D.gold : _D.ink,
          filled: isFavorite,
        ),
      ],
    ]);
  }

  Widget _fabBtn(IconData icon, VoidCallback onTap,
      {Color? color, bool filled = false}) {
    return Material(
      color: filled ? (color ?? _D.primary) : _D.surface,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: (color ?? _D.primary).withOpacity(0.25),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () { HapticFeedback.lightImpact(); onTap(); },
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Icon(icon,
              size: 20,
              color: filled ? kWhite : (color ?? _D.ink)),
        ),
      ),
    );
  }

  // ─── Skeleton ─────────────────────────────────────────────────────────────

  Widget _buildSkeleton() {
    return CustomScrollView(slivers: [
      SliverAppBar(
        expandedHeight: 380,
        backgroundColor: _D.divider,
        leading: _circleBtn(
            Icons.arrow_back_rounded, () => Navigator.pop(context)),
        flexibleSpace: FlexibleSpaceBar(
          background: _shimmer(Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                _D.primary.withOpacity(0.10),
                _D.teal.withOpacity(0.08),
              ]),
            ),
          )),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            _shimmer(Container(
                height: 180,
                decoration: BoxDecoration(
                    color: _D.divider,
                    borderRadius: BorderRadius.circular(22)))),
            const SizedBox(height: 12),
            _shimmer(Container(
                height: 80,
                decoration: BoxDecoration(
                    color: _D.divider,
                    borderRadius: BorderRadius.circular(16)))),
            const SizedBox(height: 12),
            _shimmer(Container(
                height: 120,
                decoration: BoxDecoration(
                    color: _D.divider,
                    borderRadius: BorderRadius.circular(16)))),
          ]),
        ),
      ),
    ]);
  }

  Widget _shimmer(Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.4, end: 0.8),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOut,
      onEnd: () { if (mounted && isLoading) setState(() {}); },
      builder: (_, v, w) => Opacity(opacity: v, child: w),
      child: child,
    );
  }
}

// ─── Confirm delete dialog ────────────────────────────────────────────────────

class _ConfirmDeleteDialog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: _D.danger.withOpacity(0.1), shape: BoxShape.circle),
          child: const Icon(Icons.delete_forever_rounded,
              color: _D.danger, size: 22),
        ),
        const SizedBox(width: 12),
        Text(AppStrings.s("delete_listing"),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ]),
      content: Text(AppStrings.s("this_action_cannot_be_undone"),
          style: TextStyle(fontSize: 14, height: 1.5, color: _D.inkLight)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppStrings.s("cancel"),
              style: TextStyle(color: _D.inkLight)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: _D.danger,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            padding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: Text(AppStrings.s("delete"),
              style: TextStyle(fontWeight: FontWeight.w700, color: kWhite)),
        ),
      ],
    );
  }
}

// ─── Stats sheet ──────────────────────────────────────────────────────────────

class _StatsSheet extends StatelessWidget {
  final int views, favorites, messages;
  final dynamic listedAt;
  final String Function(dynamic) getTimeAgo;

  const _StatsSheet({
    required this.views,
    required this.favorites,
    required this.messages,
    required this.listedAt,
    required this.getTimeAgo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: const EdgeInsets.all(24),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: _D.divider,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Text(AppStrings.s("statistics"),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _D.ink)),
          const SizedBox(height: 4),
              Text(AppStrings.s('ui_listed_ago')
                      .replaceAll('{0}', getTimeAgo(listedAt)),
              style:
              const TextStyle(fontSize: 13, color: _D.inkLight)),
          const SizedBox(height: 24),
          _StatRow(
              icon: Icons.visibility_outlined,
              label: AppStrings.s("total_views"),
              value: '$views',
              color: _D.primary),
          const SizedBox(height: 12),
          _StatRow(
              icon: Icons.bookmark_border_rounded,
              label: AppStrings.s("times_saved"),
              value: '$favorites',
              color: _D.gold),
          const SizedBox(height: 12),
          _StatRow(
              icon: Icons.chat_bubble_outline_rounded,
              label: AppStrings.s("messages"),
              value: '$messages',
              color: _D.teal),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _D.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _D.divider),
            ),
            child: Row(children: [
              Text(AppStrings.s("engagement_rate"),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _D.ink)),
              const Spacer(),
              ShaderMask(
                shaderCallback: (b) => _D.gradient.createShader(b),
                child: Text(
                  views > 0
                      ? '${((favorites + messages) / views * 100).toStringAsFixed(1)}%'
                      : '0%',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: kWhite),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;

  const _StatRow(
      {required this.icon,
        required this.label,
        required this.value,
        required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Text(label,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _D.ink)),
        const Spacer(),
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: int.tryParse(value) ?? 0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Text(AppStrings.s("0").replaceAll("{0}", "$v"),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: color)),
        ),
      ]),
    );
  }
}

// ─── Options sheet ────────────────────────────────────────────────────────────

class _OptionsSheet extends StatelessWidget {
  final bool isOwner, isActive;
  final VoidCallback onEdit, onToggle, onStats, onDelete, onReport;

  const _OptionsSheet({
    required this.isOwner,
    required this.isActive,
    required this.onEdit,
    required this.onToggle,
    required this.onStats,
    required this.onDelete,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Center(
            child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: _D.divider,
                    borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 16),
          if (isOwner) ...[
            _tile(context, Icons.edit_rounded, 'Edit listing', onEdit),
            _tile(
              context,
              isActive
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
              isActive ? 'Deactivate' : 'Activate',
              onToggle,
            ),
            _tile(context, Icons.bar_chart_rounded, 'View statistics',
                onStats),
            _tile(context, Icons.delete_outline_rounded, 'Delete listing',
                onDelete,
                danger: true),
          ] else
            _tile(context, Icons.flag_outlined, 'Report listing', onReport,
                danger: true),
          _tile(context, Icons.close_rounded, 'Cancel',
                  () => Navigator.pop(context)),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext ctx, IconData icon, String label,
      VoidCallback onTap,
      {bool danger = false}) {
    final color = danger ? _D.danger : _D.ink;
    return ListTile(
      leading: Icon(icon, color: color, size: 22),
      title: Text(label,
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: color)),
      onTap: onTap,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
    );
  }
}
class _PinTailPainter extends CustomPainter {
  final Color pinColor;
  _PinTailPainter(this.pinColor);

  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path,
        Paint()..color = pinColor..style = PaintingStyle.fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = kWhite.withOpacity(0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _PinTailPainter old) =>
      old.pinColor != pinColor;
}
