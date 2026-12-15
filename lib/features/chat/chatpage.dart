import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'dart:convert';

import '../../app_Token.dart';
import '../../translation/App Strings.dart';
import '../../translation/Translation Provider.dart';
import '../listings/booking/booking_service.dart';
import 'chat_repository.dart';

class ChatPage extends StatefulWidget {
  final String chatId;
  final String otherUserId;
  final String otherUserName;
  final String? otherUserAvatar;
  final String? listingId;
  final String? listingTitle;
  final String? listingImage;

  const ChatPage({
    super.key,
    required this.chatId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatar,
    this.listingId,
    this.listingTitle,
    this.listingImage,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final FocusNode _messageFocusNode = FocusNode();
  late final ChatRepository _repository;
  late final DocumentReference<Map<String, dynamic>> _chatRef;
  late final Query<Map<String, dynamic>> _messagesQuery;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _messagesStream;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _chatStream;
  late final String? _chatUserId;
  StreamSubscription<User?>? _authSubscription;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _latestMessages = [];
  final Set<String> _deletingMessages = {};

  bool _isTyping = false;
  bool _isSending = false;
  bool _isUploadingImage = false;
  bool _isAppActive = true;
  bool _isReading = false;
  bool _readAgain = false;
  bool _optionsOpen = false;
  String? _replyToMessage;
  String? _replyText;
  String? _replySenderId;
  String? _lastMessageId;
  DateTime? _otherTypingUntil;
  Timer? _typingExpiryTimer;
  Future<void> _typingWrites = Future<void>.value();
  String? _senderNameUserId;
  Future<String>? _senderNameFuture;
  DateTime? _lastTypingWrite;
  http.Client? _imageUploadClient;
  String? _pendingImageUrl;

  String _getCorsProxyUrl(String imageUrl) {
    if (kIsWeb) {
      return 'https://corsproxy.io/?${Uri.encodeComponent(imageUrl)}';
    }
    return imageUrl;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isAppActive =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final firestore = FirebaseFirestore.instance;
    _chatUserId = FirebaseAuth.instance.currentUser?.uid;
    _repository = ChatRepository(firestore);
    _chatRef = firestore.collection('chats').doc(widget.chatId);
    _messagesQuery = _chatRef.collection('messages').orderBy('timestamp');
    _messagesStream = _messagesQuery.snapshots(includeMetadataChanges: true);
    _chatStream = _chatRef.snapshots();
    _initAnimations();
    _messageController.addListener(_onTyping);
    _typingExpiryTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          _otherTypingUntil != null &&
          !DateTime.now().isBefore(_otherTypingUntil!)) {
        setState(() => _otherTypingUntil = null);
      }
    });
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;
      setState(() {
        if (user?.uid != _chatUserId) {
          _latestMessages = [];
          _lastMessageId = null;
          _pendingImageUrl = null;
          _clearReply();
          _messageController.clear();
          _messageFocusNode.unfocus();
          _imageUploadClient?.close();
          _typingDebounce?.cancel();
          _isTyping = false;
          _otherTypingUntil = null;
        } else {
          _messagesStream = _messagesQuery.snapshots(
            includeMetadataChanges: true,
          );
          _chatStream = _chatRef.snapshots();
        }
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleReadReceipts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    if (_isAppActive) {
      _scheduleReadReceipts();
    } else {
      _typingDebounce?.cancel();
      _isTyping = false;
      unawaited(_updateTypingStatus(false));
    }
  }

  bool get _isCorrectAccount =>
      _chatUserId != null &&
      FirebaseAuth.instance.currentUser?.uid == _chatUserId;

  bool get _canReadMessages =>
      mounted &&
      _isAppActive &&
      _isCorrectAccount &&
      ((ModalRoute.of(context)?.isCurrent ?? false) || _optionsOpen);

  void _scheduleReadReceipts() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_canReadMessages) unawaited(_markMessagesAsRead());
    });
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
    _fadeController.forward();
  }

  Timer? _typingDebounce;
  void _onTyping() {
    _typingDebounce?.cancel();
    final hasText = _messageController.text.trim().isNotEmpty;
    if (!hasText || !_isAppActive) {
      if (_isTyping) {
        _isTyping = false;
        unawaited(_updateTypingStatus(false));
      }
      return;
    }

    final now = DateTime.now();
    if (!_isTyping ||
        _lastTypingWrite == null ||
        now.difference(_lastTypingWrite!) >= const Duration(seconds: 2)) {
      _lastTypingWrite = now;
      unawaited(_updateTypingStatus(true));
    }
    _isTyping = true;

    _typingDebounce = Timer(const Duration(seconds: 2), () {
      if (mounted && _isTyping) {
        _isTyping = false;
        unawaited(_updateTypingStatus(false));
      }
    });
  }

  Future<void> _updateTypingStatus(bool isTyping) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.uid != _chatUserId) {
      return Future<void>.value();
    }
    final chatRef = FirebaseFirestore.instance
        .collection('chats')
        .doc(widget.chatId);
    // Serialize writes so an earlier true cannot arrive after the final false.
    _typingWrites = _typingWrites.then((_) async {
      if (FirebaseAuth.instance.currentUser?.uid != currentUser.uid) return;
      try {
        await chatRef.update({
          'typing_${currentUser.uid}': isTyping,
          'typingUpdatedAt_${currentUser.uid}': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Error updating typing status: $e');
      }
    });
    return _typingWrites;
  }

  Future<void> _markMessagesAsRead() async {
    if (!_canReadMessages) return;
    if (_isReading) {
      _readAgain = true;
      return;
    }
    _isReading = true;
    try {
      do {
        _readAgain = false;
        final userId = FirebaseAuth.instance.currentUser?.uid;
        if (userId == null || !_canReadMessages) break;
        final unreadIds = _latestMessages
            .where((message) {
              final data = message.data();
              return data['senderId'] == widget.otherUserId &&
                  data['isRead'] != true;
            })
            .map((message) => message.id)
            .toList();
        if (unreadIds.isEmpty) break;
        await _repository.markMessagesAsRead(
          chatId: widget.chatId,
          readerId: userId,
          messageIds: unreadIds,
        );
      } while (_readAgain && _canReadMessages);
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    } finally {
      _isReading = false;
    }
  }

  Future<String> _senderNameFor(User user) {
    if (_senderNameUserId != user.uid || _senderNameFuture == null) {
      _senderNameUserId = user.uid;
      _senderNameFuture = () async {
        try {
          final profile = await FirebaseFirestore.instance
              .collection('publicProfiles')
              .doc(user.uid)
              .get();
          final name = profile.data()?['name'];
          if (name is String && name.trim().isNotEmpty) return name.trim();
        } catch (e) {
          debugPrint('Unable to load chat sender name: $e');
        }
        return user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : AppStrings.s('guest_user');
      }();
    }
    return _senderNameFuture!;
  }

  Future<void> _sendMessage({
    String? imageUrl,
    TextEditingValue? draft,
    String? replyTo,
    Map<String, dynamic>? replyPreview,
  }) async {
    if (!mounted || _isSending || (_isUploadingImage && imageUrl == null)) {
      return;
    }
    final sentDraft = draft ?? _messageController.value;
    final text = sentDraft.text.trim();
    final sentImageUrl = imageUrl ?? _pendingImageUrl;
    if (text.isEmpty && sentImageUrl == null) return;
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.uid != _chatUserId) {
      _showToast(AppStrings.s('failed_send_message'), isError: true);
      return;
    }
    final sentReply = draft == null ? _replyToMessage : replyTo;
    final sentReplyPreview = draft == null
        ? _currentReplyPreview
        : replyPreview;

    setState(() => _isSending = true);
    try {
      await _repository.sendMessage(
        chatId: widget.chatId,
        senderId: currentUser.uid,
        recipientId: widget.otherUserId,
        text: text,
        imageUrl: sentImageUrl,
        replyTo: sentReply,
        replyPreview: sentReplyPreview,
      );
      unawaited(_sendNotification(currentUser, text, sentImageUrl));
      if (!mounted) return;
      // Keep any new draft the user typed while the write was in flight.
      if (_messageController.text == sentDraft.text) _messageController.clear();
      setState(() {
        if (_replyToMessage == sentReply) _clearReply();
        if (_pendingImageUrl == sentImageUrl) _pendingImageUrl = null;
      });
      _scrollToBottom();
    } catch (e) {
      debugPrint('Error sending message: $e');
      _showToast(AppStrings.s('failed_send_message'), isError: true);
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendNotification(
    User user,
    String text,
    String? imageUrl,
  ) async {
    try {
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      final senderName = await _senderNameFor(user);
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      await PushNotificationService.push(
        toUserId: widget.otherUserId,
        title: senderName,
        body: text.isEmpty && imageUrl != null
            ? '📷 ${AppStrings.s('photo')}'
            : text,
        data: {
          'type': 'new_message',
          'chatId': widget.chatId,
          'senderId': user.uid,
          'senderName': senderName,
        },
      );
    } catch (e) {
      debugPrint('[Chat] push error: $e');
    }
  }

  Map<String, dynamic>? get _currentReplyPreview => _replyToMessage == null
      ? null
      : {
          'text': (_replyText ?? '').characters.take(240).toString(),
          'senderId': _replySenderId,
        };

  void _clearReply() {
    _replyToMessage = null;
    _replyText = null;
    _replySenderId = null;
  }

  Future<void> _pickImage() async {
    if (_isSending || _isUploadingImage) return;
    if (_chatUserId == null ||
        FirebaseAuth.instance.currentUser?.uid != _chatUserId) {
      _showToast(AppStrings.s('failed_send_message'), isError: true);
      return;
    }
    final draft = _messageController.value;
    final replyTo = _replyToMessage;
    final replyPreview = _currentReplyPreview;
    setState(() => _isUploadingImage = true);
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
      );
      if (image == null || !mounted) return;

      HapticFeedback.mediumImpact();
      _showToast(AppStrings.s('uploading_image'), isError: false);

      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/dq1ztkiqj/image/upload',
      );

      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = 'my_uploads'
        ..fields['folder'] = 'chat_images'
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: image.name),
        );

      _imageUploadClient = http.Client();
      final response = await _imageUploadClient!
          .send(request)
          .timeout(const Duration(seconds: 45));
      final responseBody = await response.stream.bytesToString().timeout(
        const Duration(seconds: 30),
      );
      if (!mounted) return;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Image upload failed (${response.statusCode}).');
      }
      final body = jsonDecode(responseBody);
      final url = body is Map ? body['secure_url'] : null;
      final imageUri = url is String ? Uri.tryParse(url) : null;
      if (imageUri == null ||
          imageUri.scheme != 'https' ||
          imageUri.host.isEmpty) {
        throw const FormatException('The image upload returned no image URL.');
      }
      if (FirebaseAuth.instance.currentUser?.uid != _chatUserId) {
        throw StateError('The signed-in account changed during image upload.');
      }
      setState(() => _pendingImageUrl = url as String);
      await _sendMessage(
        imageUrl: url as String,
        draft: draft,
        replyTo: replyTo,
        replyPreview: replyPreview,
      );
    } catch (e) {
      debugPrint('Image upload error: $e');
      _showToast(AppStrings.s('failed_upload_image'), isError: true);
    } finally {
      _imageUploadClient?.close();
      _imageUploadClient = null;
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _scrollToBottom() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showToast(String message, {required bool isError}) {
    if (!mounted || !_isCorrectAccount) return;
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

  String _getInitials(String name) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return '?';
    final parts = trimmedName.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0].characters.first}${parts[1].characters.first}'
          .toUpperCase();
    }
    return trimmedName.characters.first.toUpperCase();
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  Future<void> _showMessageOptions(String messageId, bool isMine) async {
    _optionsOpen = true;
    await showModalBottomSheet<void>(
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
                icon: Icons.reply_rounded,
                label: AppStrings.s('reply'),
                onTap: () {
                  Navigator.pop(context);
                  if (!mounted) return;
                  for (final message in _latestMessages) {
                    if (message.id == messageId) {
                      final data = message.data();
                      setState(() {
                        _replyToMessage = messageId;
                        _replyText = _messagePreview(data);
                        _replySenderId = data['senderId'] is String
                            ? data['senderId'] as String
                            : null;
                      });
                      _messageFocusNode.requestFocus();
                      break;
                    }
                  }
                },
              ),
              const Divider(height: 1, color: kDivider),
              if (isMine)
                _buildOptionTile(
                  icon: Icons.delete_outline_rounded,
                  label: AppStrings.s('delete_message'),
                  onTap: () {
                    Navigator.pop(context);
                    _deleteMessage(messageId);
                  },
                  isDestructive: true,
                ),
              if (!isMine)
                _buildOptionTile(
                  icon: Icons.flag_rounded,
                  label: AppStrings.s('report_message'),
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
    _optionsOpen = false;
    _scheduleReadReceipts();
  }

  Future<void> _deleteMessage(String messageId) async {
    if (!_deletingMessages.add(messageId)) return;
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null || userId != _chatUserId) {
        throw StateError('Sign in to delete this message.');
      }
      await _repository.deleteMessage(
        chatId: widget.chatId,
        messageId: messageId,
        senderId: userId,
      );
      if (mounted && _replyToMessage == messageId) setState(_clearReply);
      _showToast(AppStrings.s('message_deleted'), isError: false);
    } catch (e) {
      debugPrint('Error deleting message: $e');
      _showToast(AppStrings.s('failed_delete_message'), isError: true);
    } finally {
      _deletingMessages.remove(messageId);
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
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _typingDebounce?.cancel();
    _typingExpiryTimer?.cancel();
    _imageUploadClient?.close();
    unawaited(_authSubscription?.cancel() ?? Future<void>.value());
    _fadeController.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _messageFocusNode.dispose();
    unawaited(_updateTypingStatus(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    if (!_isCorrectAccount) {
      return Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(backgroundColor: kSurface),
        body: Center(
          child: Text(
            AppStrings.s(
              FirebaseAuth.instance.currentUser == null
                  ? 'login_to_view_messages'
                  : 'message_unavailable',
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: kBg,
      appBar: _buildAppBar(),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          children: [
            if (widget.listingId != null) _buildListingBanner(),
            Expanded(child: _buildMessagesList()),
            _buildInputSection(),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: kSurface,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: kInk),
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.pop(context);
        },
      ),
      title: Row(
        children: [
          Hero(
            tag: 'avatar_${widget.otherUserId}',
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                gradient: kAccentGradient,
                shape: BoxShape.circle,
              ),
              child: widget.otherUserAvatar != null
                  ? ClipOval(
                      child: Image.network(
                        _getCorsProxyUrl(widget.otherUserAvatar!),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Center(
                            child: Text(
                              _getInitials(widget.otherUserName),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: kWhite,
                              ),
                            ),
                          );
                        },
                      ),
                    )
                  : Center(
                      child: Text(
                        _getInitials(widget.otherUserName),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: kWhite,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.otherUserName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: _chatStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasData && snapshot.data!.exists) {
                      final data = snapshot.data!.data();
                      final typingAt =
                          data?['typingUpdatedAt_${widget.otherUserId}'];
                      final expiresAt = typingAt is Timestamp
                          ? typingAt.toDate().add(const Duration(seconds: 5))
                          : null;
                      final isTyping =
                          data?['typing_${widget.otherUserId}'] == true &&
                          expiresAt != null &&
                          DateTime.now().isBefore(expiresAt);
                      _otherTypingUntil = isTyping ? expiresAt : null;

                      if (isTyping) {
                        return Row(
                          children: [
                            SizedBox(
                              width: 40,
                              child: Row(
                                children: List.generate(
                                  3,
                                  (index) => TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0.0, end: 1.0),
                                    duration: const Duration(milliseconds: 600),
                                    curve: Curves.easeInOut,
                                    builder: (context, value, child) {
                                      return Opacity(
                                        opacity: value,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: Container(
                                            width: 4,
                                            height: 4,
                                            decoration: const BoxDecoration(
                                              color: kPrimary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              AppStrings.s('typing'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: kPrimary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        );
                      }
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.more_vert_rounded, color: kInk),
          onPressed: () {
            HapticFeedback.lightImpact();
            _showChatOptions();
          },
        ),
      ],
    );
  }

  Future<void> _showChatOptions() async {
    _optionsOpen = true;
    await showModalBottomSheet<void>(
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
                label: '${AppStrings.s('block')} ${widget.otherUserName}',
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
                label: '${AppStrings.s('report')} ${widget.otherUserName}',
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
    _optionsOpen = false;
    _scheduleReadReceipts();
  }

  Widget _buildListingBanner() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            kPrimary.withValues(alpha: 0.1),
            kTeal.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kPrimary.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        children: [
          if (widget.listingImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                _getCorsProxyUrl(widget.listingImage!),
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 60,
                    height: 60,
                    color: kSurfaceDark,
                    child: const Icon(Icons.home, color: kLight),
                  );
                },
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.s('chatting_about'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: kPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.listingTitle ?? AppStrings.s('listing'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
            color: kPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesList() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _messagesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          _latestMessages = [];
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppStrings.s('failed_load_messages')),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {
                    _messagesStream = _messagesQuery.snapshots(
                      includeMetadataChanges: true,
                    );
                  }),
                  child: Text(AppStrings.s('retry')),
                ),
              ],
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(kPrimary),
            ),
          );
        }

        _latestMessages = snapshot.data?.docs ?? [];
        if (_latestMessages.isEmpty) {
          _lastMessageId = null;
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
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
                    size: 50,
                    color: kPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppStrings.s('start_conversation'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${AppStrings.s('say_hi_to')} ${widget.otherUserName}',
                  style: const TextStyle(fontSize: 14, color: kInkLight),
                ),
              ],
            ),
          );
        }

        final newest = _latestMessages.last;
        if (newest.id != _lastMessageId) {
          final shouldScroll =
              _lastMessageId == null ||
              newest.data()['senderId'] == currentUser.uid ||
              (_scrollController.hasClients &&
                  _scrollController.position.extentAfter < 100);
          _lastMessageId = newest.id;
          if (shouldScroll) {
            _scrollToBottom();
          }
        }
        // Acknowledge confirmed incoming messages each time the stream changes.
        if (snapshot.data?.metadata.isFromCache == false) {
          _scheduleReadReceipts();
        }
        final messagesById = {
          for (final message in _latestMessages) message.id: message.data(),
        };
        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: _latestMessages.length,
          itemBuilder: (context, index) {
            final message = _latestMessages[index];
            final messageData = message.data();
            final isMine = messageData['senderId'] == currentUser.uid;
            final replyId = messageData['replyTo'];
            final replyPreview = messageData['replyPreview'];
            final replySource = replyId is String
                ? messagesById[replyId]
                : null;
            final savedReplyText = replyPreview is Map
                ? replyPreview['text']
                : null;
            final replyText = replyId is! String
                ? null
                : replySource != null
                ? _messagePreview(replySource)
                : savedReplyText is String && savedReplyText.isNotEmpty
                ? savedReplyText
                : AppStrings.s('message_unavailable');

            return _buildMessageBubble(
              messageId: message.id,
              text: messageData['text'] is String
                  ? messageData['text'] as String
                  : '',
              imageUrl:
                  messageData['imageUrl'] is String &&
                      (messageData['imageUrl'] as String).isNotEmpty
                  ? messageData['imageUrl'] as String
                  : null,
              timestamp: messageData['timestamp'] is Timestamp
                  ? messageData['timestamp'] as Timestamp
                  : null,
              isMine: isMine,
              isRead: messageData['isRead'] == true,
              replyText: replyText,
            );
          },
        );
      },
    );
  }

  String _messagePreview(Map<String, dynamic> data) {
    final text = data['text'];
    if (text is String && text.trim().isNotEmpty) return text;
    final image = data['imageUrl'];
    if (image is String && image.isNotEmpty) {
      return '📷 ${AppStrings.s('photo')}';
    }
    return AppStrings.s('message_unavailable');
  }

  Widget _buildMessageBubble({
    required String messageId,
    required String text,
    String? imageUrl,
    required Timestamp? timestamp,
    required bool isMine,
    required bool isRead,
    String? replyText,
  }) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(messageId),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(isMine ? 50 * (1 - value) : -50 * (1 - value), 0),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: () {
            HapticFeedback.mediumImpact();
            _showMessageOptions(messageId, isMine);
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            child: Column(
              crossAxisAlignment: isMine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(imageUrl != null ? 4 : 12),
                  decoration: BoxDecoration(
                    gradient: isMine ? kAccentGradient : null,
                    color: isMine ? null : kSurface,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isMine ? 20 : 4),
                      bottomRight: Radius.circular(isMine ? 4 : 20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kOverlayLight,
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (replyText != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isMine
                                ? kWhite.withValues(alpha: 0.15)
                                : kPrimary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.reply_rounded,
                                size: 16,
                                color: isMine ? kWhite : kPrimary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  replyText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isMine ? kWhite : kInkLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (imageUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            _getCorsProxyUrl(imageUrl),
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                width: 200,
                                height: 200,
                                color: kSurfaceDark,
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      kPrimary,
                                    ),
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 200,
                                height: 200,
                                color: kSurfaceDark,
                                child: const Icon(Icons.error, color: kLight),
                              );
                            },
                          ),
                        ),
                        if (text.isNotEmpty) const SizedBox(height: 8),
                      ],
                      if (text.isNotEmpty)
                        Padding(
                          padding: imageUrl != null
                              ? const EdgeInsets.all(8)
                              : EdgeInsets.zero,
                          child: Text(
                            text,
                            style: TextStyle(
                              fontSize: 15,
                              color: isMine ? kWhite : kInk,
                              height: 1.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatTime(timestamp),
                      style: const TextStyle(
                        fontSize: 11,
                        color: kLight,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (isMine) ...[
                      const SizedBox(width: 4),
                      Icon(
                        isRead ? Icons.done_all_rounded : Icons.done_rounded,
                        size: 14,
                        color: isRead ? kSuccess : kLight,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kSurface,
        boxShadow: [
          BoxShadow(
            color: kOverlayLight,
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            if (_replyToMessage != null) _buildReplyPreview(),
            if (_pendingImageUrl != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        _getCorsProxyUrl(_pendingImageUrl!),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.image_rounded),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(AppStrings.s('photo'))),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: _isSending || _isUploadingImage
                          ? null
                          : () => setState(() => _pendingImageUrl = null),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                // Image picker button
                Container(
                  decoration: const BoxDecoration(
                    gradient: kAccentGradient,
                    shape: BoxShape.circle,
                  ),
                  child: Material(
                    color: kTransparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: _isSending || _isUploadingImage
                          ? null
                          : _pickImage,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: _isUploadingImage
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    kWhite,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.image_rounded,
                                color: kWhite,
                                size: 22,
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Text input field
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: kBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: kBorder, width: 1),
                    ),
                    child: TextField(
                      controller: _messageController,
                      focusNode: _messageFocusNode,
                      decoration: InputDecoration(
                        hintText: AppStrings.s('type_a_message'),
                        hintStyle: const TextStyle(color: kLight, fontSize: 15),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Send button
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _messageController,
                  builder: (context, value, child) {
                    final hasText = value.text.trim().isNotEmpty;
                    final canSend =
                        (hasText || _pendingImageUrl != null) &&
                        !_isSending &&
                        !_isUploadingImage &&
                        FirebaseAuth.instance.currentUser?.uid == _chatUserId;
                    return Container(
                      decoration: BoxDecoration(
                        gradient: canSend || _isSending
                            ? kAccentGradient
                            : null,
                        color: canSend || _isSending ? null : kBorder,
                        shape: BoxShape.circle,
                        boxShadow: canSend
                            ? [
                                BoxShadow(
                                  color: kPrimary.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Material(
                        color: kTransparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(30),
                          onTap: canSend
                              ? () {
                                  HapticFeedback.mediumImpact();
                                  _sendMessage();
                                }
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: _isSending
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        kWhite,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    color: canSend ? kWhite : kInkLight,
                                    size: 22,
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyPreview() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kPrimary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kPrimary.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 40,
            decoration: BoxDecoration(
              gradient: kAccentGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.s('replying_to_message'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: kPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _replyText ?? AppStrings.s('message_unavailable'),
                  style: const TextStyle(fontSize: 13, color: kInkLight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20, color: kInkLight),
            onPressed: () {
              setState(_clearReply);
            },
          ),
        ],
      ),
    );
  }
}
