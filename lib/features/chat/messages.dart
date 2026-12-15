import 'dart:async';

import 'package:final_rental_app2/app_Token.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import '../../translation/App Strings.dart';
import '../../translation/Translation Provider.dart';
import 'chatpage.dart';

class ConversationsListPage extends StatefulWidget {
  const ConversationsListPage({super.key});

  @override
  State<ConversationsListPage> createState() => _ConversationsListPageState();
}

class _ConversationsListPageState extends State<ConversationsListPage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _currentUserId;
  late final StreamSubscription<User?> _authSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _conversationsSubscription;
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _profileSubscriptions = {};
  final Map<String, Map<String, dynamic>> _profiles = {};
  final Set<String> _loadingProfiles = {};
  final Set<String> _deletingChats = {};
  String? _deleteConfirmationChatId;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _conversations = [];
  bool _isLoadingConversations = true;
  Object? _conversationsError;

  String _getCorsProxyUrl(String imageUrl) {
    if (kIsWeb) {
      return 'https://corsproxy.io/?${Uri.encodeComponent(imageUrl)}';
    }
    return imageUrl;
  }

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid;
    _listenToConversations();
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted || _currentUserId == user?.uid) return;
      _conversationsSubscription?.cancel();
      _conversationsSubscription = null;
      _clearProfiles();
      setState(() {
        _currentUserId = user?.uid;
        _conversations = [];
        _conversationsError = null;
        _isLoadingConversations = true;
        _searchController.clear();
        _searchQuery = '';
      });
      _listenToConversations();
    });
  }

  void _listenToConversations() {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return;
    _conversationsSubscription?.cancel();
    late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>>
    subscription;
    subscription = FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .snapshots()
        .listen(
          (snapshot) {
            if (!mounted || _conversationsSubscription != subscription) return;
            final conversations =
                snapshot.docs
                    .where((chat) => _otherUserId(chat.data()).isNotEmpty)
                    .toList()
                  ..sort((a, b) {
                    final timeComparison = _conversationTime(
                      b.data(),
                    ).compareTo(_conversationTime(a.data()));
                    return timeComparison != 0
                        ? timeComparison
                        : a.id.compareTo(b.id);
                  });
            _syncProfiles(
              conversations.map((chat) => _otherUserId(chat.data())).toSet(),
            );
            setState(() {
              _conversations = conversations;
              _isLoadingConversations = false;
              _conversationsError = null;
            });
          },
          onError: (Object error) {
            if (!mounted || _conversationsSubscription != subscription) return;
            debugPrint('Error loading conversations: $error');
            setState(() {
              _isLoadingConversations = false;
              _conversationsError = error;
            });
          },
        );
    _conversationsSubscription = subscription;
  }

  String _otherUserId(Map<String, dynamic> chatData) {
    final participants = chatData['participants'];
    if (participants is! List ||
        participants.length != 2 ||
        !participants.contains(_currentUserId) ||
        participants[0] == participants[1] ||
        participants.any(
          (participant) =>
              participant is! String ||
              participant.trim().isEmpty ||
              participant.contains('/'),
        )) {
      return '';
    }
    for (final participant in participants) {
      if (participant is String &&
          participant.isNotEmpty &&
          participant != _currentUserId) {
        return participant;
      }
    }
    return '';
  }

  int _conversationTime(Map<String, dynamic> chatData) {
    final time = chatData['lastMessageTime'];
    final createdAt = chatData['createdAt'];
    if (time is Timestamp) return time.millisecondsSinceEpoch;
    if (createdAt is Timestamp) return createdAt.millisecondsSinceEpoch;
    return 0;
  }

  void _syncProfiles(Set<String> userIds) {
    for (final userId in _profileSubscriptions.keys.toList()) {
      if (userIds.contains(userId)) continue;
      _profileSubscriptions.remove(userId)?.cancel();
      _profiles.remove(userId);
      _loadingProfiles.remove(userId);
    }
    for (final userId in userIds) {
      if (_profileSubscriptions.containsKey(userId)) continue;
      _loadingProfiles.add(userId);
      late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>
      subscription;
      subscription = FirebaseFirestore.instance
          .collection('publicProfiles')
          .doc(userId)
          .snapshots()
          .listen(
            (snapshot) {
              if (!mounted || _profileSubscriptions[userId] != subscription) {
                return;
              }
              setState(() {
                _profiles[userId] = snapshot.data() ?? {};
                _loadingProfiles.remove(userId);
              });
            },
            onError: (Object error) {
              if (!mounted || _profileSubscriptions[userId] != subscription) {
                return;
              }
              debugPrint('Error loading public profile: $error');
              setState(() => _loadingProfiles.remove(userId));
            },
          );
      _profileSubscriptions[userId] = subscription;
    }
  }

  void _clearProfiles() {
    for (final subscription in _profileSubscriptions.values) {
      subscription.cancel();
    }
    _profileSubscriptions.clear();
    _profiles.clear();
    _loadingProfiles.clear();
  }

  String? _nonEmptyString(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _userName(String userId) {
    return _nonEmptyString(_profiles[userId]?['name']) ??
        AppStrings.s('unknown_user');
  }

  void _retryConversations() {
    _clearProfiles();
    setState(() {
      _isLoadingConversations = true;
      _conversationsError = null;
    });
    _listenToConversations();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _fadeController.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _slideController.forward();
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _conversationsSubscription?.cancel();
    _clearProfiles();
    _fadeController.dispose();
    _slideController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.first.isEmpty) return '?';
    return parts
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
  }

  String _getTimeAgo(Timestamp timestamp) {
    final now = DateTime.now();
    final date = timestamp.toDate();
    final difference = now.difference(date);
    if (difference.isNegative) return AppStrings.s('just_now');

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return AppStrings.s('just_now');
        }
        return '${difference.inMinutes}m';
      }
      return '${difference.inHours}h';
    } else if (difference.inDays == 1) {
      return AppStrings.s('yesterday');
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  void _showToast(String message, {required bool isError}) {
    if (!mounted) return;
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showConversationOptions(String chatId, String otherUserName) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kTransparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              _buildOptionTile(
                icon: Icons.block_rounded,
                label: '${AppStrings.s('block')} $otherUserName',
                onTap: () {
                  Navigator.pop(context);
                  _showToast(
                    AppStrings.s('block_feature_coming_soon'),
                    isError: false,
                  );
                },
              ),
              const Divider(height: 1, color: kDivider),
              _buildOptionTile(
                icon: Icons.flag_rounded,
                label: '${AppStrings.s('report')} $otherUserName',
                onTap: () {
                  Navigator.pop(context);
                  _showToast(
                    AppStrings.s('report_feature_coming_soon'),
                    isError: false,
                  );
                },
              ),
              const Divider(height: 1, color: kDivider),
              _buildOptionTile(
                icon: Icons.delete_outline_rounded,
                label: AppStrings.s('delete_conversation'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteConversation(chatId);
                },
                isDestructive: true,
              ),
              const Divider(height: 1, color: kDivider),
              _buildOptionTile(
                icon: Icons.cancel_rounded,
                label: AppStrings.s('cancel'),
                onTap: () => Navigator.pop(context),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteConversation(String chatId) async {
    final currentUserId = _currentUserId;
    if (currentUserId == null ||
        _deleteConfirmationChatId != null ||
        _deletingChats.contains(chatId)) {
      return;
    }
    _deleteConfirmationChatId = chatId;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppStrings.s('delete_conversation')),
          content: Text(AppStrings.s('delete_conversation_confirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppStrings.s('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: kError),
              child: Text(AppStrings.s('delete_conversation')),
            ),
          ],
        ),
      );
    } finally {
      _deleteConfirmationChatId = null;
    }
    if (confirmed != true || !mounted || currentUserId != _currentUserId) {
      return;
    }

    setState(() => _deletingChats.add(chatId));
    final chatRef = FirebaseFirestore.instance.collection('chats').doc(chatId);
    bool isLocked = false;
    try {
      // Stop other clients from adding messages while the subcollection is
      // being cleared; deleting a Firestore parent does not cascade.
      await chatRef.update({'isDeleting': true});
      isLocked = true;
      final messages = chatRef.collection('messages');
      while (true) {
        final page = await messages
            .limit(400)
            .get(const GetOptions(source: Source.server));
        if (page.docs.isEmpty) break;
        final batch = FirebaseFirestore.instance.batch();
        for (final message in page.docs) {
          batch.delete(message.reference);
        }
        await batch.commit();
      }
      await chatRef.delete();
      if (currentUserId == _currentUserId) {
        _showToast(AppStrings.s('conversation_deleted'), isError: false);
      }
    } catch (error) {
      debugPrint('Error deleting conversation: $error');
      // Keep the shared deletion lock until cleanup completes. Another
      // participant may still be deleting, and a new send must not race the
      // final empty query and parent deletion. The row exposes an explicit
      // retry to clear remaining pages after an interrupted cleanup.
      if (currentUserId == _currentUserId) {
        _showToast(
          AppStrings.s(
            isLocked ? 'deletion_incomplete' : 'failed_delete_conversation',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _deletingChats.remove(chatId));
    }
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: Icon(icon, color: isDestructive ? kError : kPrimary),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: isDestructive ? kError : kInk,
        ),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    if (_currentUserId == null) {
      return Scaffold(
        backgroundColor: kBg,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      kPrimary.withValues(alpha: 0.2),
                      kTeal.withValues(alpha: 0.2),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 60,
                  color: kPrimary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppStrings.s('please_login'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppStrings.s('login_to_view_messages'),
                style: const TextStyle(fontSize: 15, color: kInkLight),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: kBg,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverAppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: kWhite),
                  onPressed: () => Navigator.pop(context),
                ),
                expandedHeight: 200,
                floating: true,
                pinned: true,
                elevation: 0,
                backgroundColor: kTransparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: _buildHeader(),
                  collapseMode: CollapseMode.pin,
                ),
              ),
            ];
          },
          body: SlideTransition(
            position: _slideAnimation,
            child: _buildConversationsList(_currentUserId!),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(gradient: kAccentGradient),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Flexible has to be Row's direct child, so it wraps the
                  // TweenAnimationBuilder itself rather than the Text deep
                  // inside its `child:` slot (Flexible/Expanded only work
                  // as an immediate child of a Row/Column/Flex).
                  Flexible(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOut,
                      builder: (context, value, child) {
                        return Transform.translate(
                          offset: Offset(0, 20 * (1 - value)),
                          child: Opacity(opacity: value, child: child),
                        );
                      },
                      child: Text(
                        AppStrings.s('messages_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: kWhite,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 1000),
                    curve: Curves.elasticOut,
                    builder: (context, value, child) {
                      return Transform.scale(scale: value, child: child);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: kWhite.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: kWhite.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                      ),
                      child: Material(
                        color: kTransparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _showToast(
                              AppStrings.s(
                                'new_conversation_feature_coming_soon',
                              ),
                              isError: false,
                            );
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(
                              Icons.edit_rounded,
                              color: kWhite,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildSearchBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: kBlack.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: AppStrings.s('search_conversations'),
            hintStyle: const TextStyle(color: kLight, fontSize: 15),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: kLight,
              size: 22,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close, size: 20, color: kLight),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
          ),
          onChanged: (value) {
            setState(() => _searchQuery = value.trim().toLowerCase());
          },
        ),
      ),
    );
  }

  Widget _buildConversationsList(String currentUserId) {
    if (_isLoadingConversations) return _buildLoadingSkeleton();
    if (_conversationsError != null) return _buildErrorState();
    if (_conversations.isEmpty) return _buildEmptyState();

    final conversations = _conversations.where((chat) {
      return _searchQuery.isEmpty ||
          _userName(
            _otherUserId(chat.data()),
          ).toLowerCase().contains(_searchQuery);
    }).toList();
    if (conversations.isEmpty) {
      if (_loadingProfiles.isNotEmpty) return _buildLoadingSkeleton();
      return _buildNoSearchResults();
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: conversations.length,
      itemBuilder: (context, index) {
        final chat = conversations[index];
        final chatData = chat.data();
        final otherUserId = _otherUserId(chatData);
        final userData = _profiles[otherUserId] ?? {};
        final lastMessageTime = chatData['lastMessageTime'];
        final unread = chatData['unreadCount_$currentUserId'];
        final isDeleting =
            chatData['isDeleting'] == true || _deletingChats.contains(chat.id);

        return _buildConversationCard(
          key: ValueKey(chat.id),
          chatId: chat.id,
          userName: _userName(otherUserId),
          userAvatar:
              _nonEmptyString(userData['avatar']) ??
              _nonEmptyString(userData['photoUrl']),
          lastMessage: _nonEmptyString(chatData['lastMessage']) ?? '',
          lastMessageTime: lastMessageTime is Timestamp
              ? lastMessageTime
              : null,
          unreadCount: unread is num && unread.isFinite && unread > 0
              ? unread.toInt()
              : 0,
          index: index,
          otherUserId: otherUserId,
          isDeleting: isDeleting,
          isLocallyDeleting: _deletingChats.contains(chat.id),
          listingId: _nonEmptyString(chatData['listingId']),
          listingTitle: _nonEmptyString(chatData['listingTitle']),
          listingImage: _nonEmptyString(chatData['listingImage']),
        );
      },
    );
  }

  Widget _buildNoSearchResults() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Text(
          AppStrings.s('no_results_found'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, color: kInkLight),
        ),
      ),
    );
  }

  Widget _buildConversationCard({
    required Key key,
    required String chatId,
    required String userName,
    String? userAvatar,
    required String lastMessage,
    required Timestamp? lastMessageTime,
    required int unreadCount,
    required int index,
    required String otherUserId,
    required bool isDeleting,
    required bool isLocallyDeleting,
    String? listingId,
    String? listingTitle,
    String? listingImage,
  }) {
    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(50 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: kOverlayLight,
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: kTransparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: isDeleting
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatPage(
                          chatId: chatId,
                          otherUserId: otherUserId,
                          otherUserName: userName,
                          otherUserAvatar: userAvatar,
                          listingId: listingId,
                          listingTitle: listingTitle,
                          listingImage: listingImage,
                        ),
                      ),
                    );
                  },
            onLongPress: () {
              if (_deletingChats.contains(chatId)) return;
              HapticFeedback.mediumImpact();
              _showConversationOptions(chatId, userName);
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Avatar
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: kAccentGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: kPrimary.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: userAvatar != null
                        ? ClipOval(
                            child: Image.network(
                              _getCorsProxyUrl(userAvatar),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildAvatarInitials(userName);
                              },
                            ),
                          )
                        : _buildAvatarInitials(userName),
                  ),
                  const SizedBox(width: 16),
                  // Content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                userName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: kInk,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              lastMessageTime != null
                                  ? _getTimeAgo(lastMessageTime)
                                  : '',
                              style: TextStyle(
                                fontSize: 12,
                                color: unreadCount > 0 ? kPrimary : kLight,
                                fontWeight: unreadCount > 0
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                lastMessage,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: unreadCount > 0 ? kInk : kInkLight,
                                  fontWeight: unreadCount > 0
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isLocallyDeleting) ...[
                              const SizedBox(width: 8),
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: kPrimary,
                                ),
                              ),
                            ] else if (isDeleting) ...[
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => _deleteConversation(chatId),
                                child: Text(AppStrings.s('retry')),
                              ),
                            ] else if (unreadCount > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: kAccentGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  unreadCount > 99 ? '99+' : '$unreadCount',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: kWhite,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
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

  Widget _buildAvatarInitials(String userName) {
    return Center(
      child: Text(
        _getInitials(userName),
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: kWhite,
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 8,
      itemBuilder: (context, index) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.3, end: 1.0),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
          builder: (context, value, child) {
            return Opacity(
              opacity: value,
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: kSurface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: kSurfaceDark,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 16,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: kSurfaceDark,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 14,
                            width: 200,
                            decoration: BoxDecoration(
                              color: kSurfaceDark,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (context, value, child) {
                return Transform.scale(scale: value, child: child);
              },
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      kPrimary.withValues(alpha: 0.2),
                      kTeal.withValues(alpha: 0.2),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 60,
                  color: kPrimary,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppStrings.s('no_conversations'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppStrings.s('start_from_listing'),
              style: const TextStyle(fontSize: 15, color: kInkLight),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: kErrorBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 60,
                color: kError,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppStrings.s('something_went_wrong'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: kInk,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppStrings.s('something_went_wrong_load'),
              style: const TextStyle(fontSize: 15, color: kInkLight),
            ),
            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: _retryConversations,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(AppStrings.s('retry')),
            ),
          ],
        ),
      ),
    );
  }
}
