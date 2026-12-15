import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../translation/App Strings.dart';

/// Keeps message documents, conversation previews, and unread counts in sync.
class ChatRepository {
  ChatRepository(this.firestore);

  final FirebaseFirestore firestore;

  Future<String> sendMessage({
    required String chatId,
    required String senderId,
    required String recipientId,
    required String text,
    String? imageUrl,
    String? replyTo,
    Map<String, dynamic>? replyPreview,
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty && (imageUrl == null || imageUrl.isEmpty)) {
      throw ArgumentError('A message must contain text or an image.');
    }
    final chatRef = firestore.collection('chats').doc(chatId);
    final messageRef = chatRef.collection('messages').doc();

    await firestore.runTransaction((transaction) async {
      final chat = await transaction.get(chatRef);
      final data = _requireParticipant(chat, senderId);
      final participants = data['participants'] as List;
      if (recipientId == senderId || !participants.contains(recipientId)) {
        throw StateError('The message recipient is not in this conversation.');
      }
      if (data['isDeleting'] == true) {
        throw StateError('This conversation is being deleted.');
      }

      transaction.set(messageRef, {
        'senderId': senderId,
        'text': trimmedText,
        'imageUrl': imageUrl,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'replyTo': replyTo,
        if (replyTo != null && replyPreview != null)
          'replyPreview': replyPreview,
      });
      transaction.update(chatRef, {
        'lastMessage': _preview(trimmedText, imageUrl),
        'lastMessageTime': FieldValue.serverTimestamp(),
        'lastMessageId': messageRef.id,
        'lastMessageSenderId': senderId,
        'unreadCount_$recipientId': _unreadCount(data, recipientId) + 1,
      });
    });
    return messageRef.id;
  }

  Future<void> markMessagesAsRead({
    required String chatId,
    required String readerId,
    required Iterable<String> messageIds,
  }) async {
    final ids = messageIds.toSet().toList();
    final chatRef = firestore.collection('chats').doc(chatId);

    // Leave space below Firestore's transaction write limit for the chat doc.
    for (var start = 0; start < ids.length; start += 100) {
      final chunk = ids.sublist(start, math.min(start + 100, ids.length));
      await firestore.runTransaction((transaction) async {
        final chat = await transaction.get(chatRef);
        final data = _requireParticipant(chat, readerId);
        final messages = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final id in chunk) {
          messages.add(
            await transaction.get(chatRef.collection('messages').doc(id)),
          );
        }
        final newlyRead = messages.where((message) {
          final messageData = message.data();
          return messageData != null &&
              messageData['senderId'] != readerId &&
              (data['participants'] as List).contains(
                messageData['senderId'],
              ) &&
              messageData['isRead'] != true;
        }).toList();

        for (final message in newlyRead) {
          transaction.update(message.reference, {'isRead': true});
        }
        if (newlyRead.isNotEmpty) {
          transaction.update(chatRef, {
            'unreadCount_$readerId': math.max(
              0,
              _unreadCount(data, readerId) - newlyRead.length,
            ),
          });
        }
      });
    }
  }

  Future<void> deleteMessage({
    required String chatId,
    required String messageId,
    required String senderId,
  }) async {
    final chatRef = firestore.collection('chats').doc(chatId);
    final messagesRef = chatRef.collection('messages');
    final messageRef = messagesRef.doc(messageId);

    for (var attempt = 0; attempt < 5; attempt++) {
      // Flutter Firestore transactions read document refs, so find a possible
      // predecessor first and verify its current data inside the transaction.
      final latest = await messagesRef
          .orderBy('timestamp', descending: true)
          .limit(2)
          .get();
      final candidates = latest.docs.where((doc) => doc.id != messageId);
      final fallbackRef = candidates.isEmpty
          ? null
          : candidates.first.reference;
      final wasLatest =
          latest.docs.isNotEmpty && latest.docs.first.id == messageId;

      final retry = await firestore.runTransaction<bool>((transaction) async {
        final chat = await transaction.get(chatRef);
        final data = _requireParticipant(chat, senderId);
        final message = await transaction.get(messageRef);
        final fallback = fallbackRef == null
            ? null
            : await transaction.get(fallbackRef);
        final messageData = message.data();
        if (messageData == null) return false;
        if (messageData['senderId'] != senderId) {
          throw StateError('Only the sender can delete this message.');
        }

        final lastMessageId = data['lastMessageId'];
        final ownsPreview = lastMessageId is String && lastMessageId.isNotEmpty
            ? lastMessageId == messageId &&
                  data['lastMessageTime'] == messageData['timestamp']
            : wasLatest && data['lastMessageTime'] == messageData['timestamp'];
        if (ownsPreview && fallback != null && !fallback.exists) return true;

        final updates = <String, dynamic>{};
        if (ownsPreview) {
          final fallbackData = fallback?.data();
          updates.addAll({
            'lastMessage': fallbackData == null
                ? ''
                : _preview(
                    fallbackData['text'] is String
                        ? fallbackData['text'] as String
                        : '',
                    fallbackData['imageUrl'] is String
                        ? fallbackData['imageUrl'] as String
                        : null,
                  ),
            'lastMessageTime': fallbackData?['timestamp'],
            'lastMessageId': fallbackData == null ? null : fallback!.id,
            'lastMessageSenderId': fallbackData?['senderId'],
          });
        }
        if (messageData['isRead'] != true) {
          for (final participant in data['participants'] as List) {
            if (participant is String && participant != senderId) {
              updates['unreadCount_$participant'] = math.max(
                0,
                _unreadCount(data, participant) - 1,
              );
            }
          }
        }
        transaction.delete(messageRef);
        if (updates.isNotEmpty) transaction.update(chatRef, updates);
        return false;
      });
      if (!retry) return;
    }
    throw StateError('The conversation changed. Please retry deleting.');
  }

  Map<String, dynamic> _requireParticipant(
    DocumentSnapshot<Map<String, dynamic>> chat,
    String userId,
  ) {
    final data = chat.data();
    final participants = data?['participants'];
    if (data == null ||
        participants is! List ||
        !participants.contains(userId)) {
      throw StateError('This conversation is unavailable.');
    }
    return data;
  }

  int _unreadCount(Map<String, dynamic> data, String userId) {
    final count = data['unreadCount_$userId'];
    return count is num && count.isFinite ? math.max(0, count.toInt()) : 0;
  }

  String _preview(String text, String? imageUrl) {
    final trimmedText = text.trim();
    return trimmedText.isNotEmpty
        ? trimmedText
        : imageUrl?.isNotEmpty == true
        ? '📷 ${AppStrings.s('photo')}'
        : '';
  }
}
