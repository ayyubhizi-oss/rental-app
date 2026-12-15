// Test doubles deliberately implement the plugin's sealed public interfaces.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:final_rental_app2/features/chat/chat_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _MemoryFirestore db;
  late ChatRepository repository;

  setUp(() {
    db = _MemoryFirestore();
    repository = ChatRepository(db);
    db.documents['chats/chat'] = {
      'participants': ['alice', 'bob'],
      'lastMessage': '',
      'unreadCount_alice': 0,
      'unreadCount_bob': 0,
    };
  });

  Future<String> send({String text = 'Hello', String? imageUrl}) =>
      repository.sendMessage(
        chatId: 'chat',
        senderId: 'alice',
        recipientId: 'bob',
        text: text,
        imageUrl: imageUrl,
      );

  test(
    'sending commits message, preview, reply and unread count together',
    () async {
      final id = await repository.sendMessage(
        chatId: 'chat',
        senderId: 'alice',
        recipientId: 'bob',
        text: 'Hello',
        replyTo: 'original',
        replyPreview: {'text': 'Question', 'senderId': 'bob'},
      );

      final message = db.documents['chats/chat/messages/$id']!;
      final chat = db.documents['chats/chat']!;
      expect(message['senderId'], 'alice');
      expect(message['text'], 'Hello');
      expect(message['isRead'], false);
      expect(message['replyTo'], 'original');
      expect(chat['lastMessage'], 'Hello');
      expect(chat['lastMessageId'], id);
      expect(chat['lastMessageSenderId'], 'alice');
      expect(chat['unreadCount_bob'], 1);
      expect(chat['lastMessageTime'], message['timestamp']);
      expect(db.transactionWriteCounts, [2]);
    },
  );

  test(
    'a failed commit leaves both message and conversation untouched',
    () async {
      db.failCommit = true;
      await expectLater(send(), throwsA(isA<StateError>()));
      expect(db.documents.length, 1);
      expect(db.documents['chats/chat']!['lastMessage'], '');
      expect(db.documents['chats/chat']!['unreadCount_bob'], 0);
    },
  );

  test('a retried send allocates one message and increments once', () async {
    db.retryNextTransaction = true;
    final id = await send();
    expect(db.allocatedIds, 1);
    expect(db.documents.keys.where((key) => key.contains('/messages/')), [
      'chats/chat/messages/$id',
    ]);
    expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
  });

  test('a deleting conversation rejects new messages', () async {
    db.documents['chats/chat']!['isDeleting'] = true;
    await expectLater(send(), throwsA(anything));
    expect(db.documents.length, 1);
  });

  test('sending cannot recreate a removed conversation', () async {
    db.documents.remove('chats/chat');
    await expectLater(send(), throwsA(anything));
    expect(db.documents, isEmpty);
  });

  test('sending validates both participants', () async {
    await expectLater(
      repository.sendMessage(
        chatId: 'chat',
        senderId: 'alice',
        recipientId: 'eve',
        text: 'Hello',
      ),
      throwsA(anything),
    );
    expect(db.documents.length, 1);
  });

  test('read receipts preserve unseen messages and are idempotent', () async {
    final first = await send(text: 'First');
    final unseen = await send(text: 'Arrived after snapshot');
    db.documents['chats/chat/messages/own'] = {
      'senderId': 'bob',
      'text': 'Own',
      'isRead': false,
    };

    for (var i = 0; i < 2; i++) {
      await repository.markMessagesAsRead(
        chatId: 'chat',
        readerId: 'bob',
        messageIds: [first, first, 'own', 'missing'],
      );
    }

    expect(db.documents['chats/chat/messages/$first']!['isRead'], true);
    expect(db.documents['chats/chat/messages/$unseen']!['isRead'], false);
    expect(db.documents['chats/chat/messages/own']!['isRead'], false);
    expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
  });

  test(
    'large unread histories are acknowledged in bounded transactions',
    () async {
      for (var i = 0; i < 620; i++) {
        db.documents['chats/chat/messages/$i'] = {
          'senderId': 'alice',
          'text': '$i',
          'isRead': false,
        };
      }
      db.documents['chats/chat']!['unreadCount_bob'] = 620;
      await repository.markMessagesAsRead(
        chatId: 'chat',
        readerId: 'bob',
        messageIds: List.generate(620, (i) => '$i'),
      );
      expect(db.documents['chats/chat']!['unreadCount_bob'], 0);
      expect(db.transactionWriteCounts.every((writes) => writes <= 500), true);
      expect(
        db.documents.values.skip(1).every((data) => data['isRead'] == true),
        true,
      );
    },
  );

  test('deleting newest text restores the previous photo preview', () async {
    final photo = await send(
      text: '',
      imageUrl: 'https://example.test/photo.jpg',
    );
    final text = await send(text: 'Newest');
    await repository.deleteMessage(
      chatId: 'chat',
      messageId: text,
      senderId: 'alice',
    );
    final chat = db.documents['chats/chat']!;
    expect(chat['lastMessageId'], photo);
    expect(chat['lastMessage'], contains('Photo'));
    expect(
      chat['lastMessageTime'],
      db.documents['chats/chat/messages/$photo']!['timestamp'],
    );
    expect(chat['unreadCount_bob'], 1);
    expect(db.documents.containsKey('chats/chat/messages/$text'), false);
  });

  test('deleting final message clears the preview and unread count', () async {
    final id = await send();
    await repository.deleteMessage(
      chatId: 'chat',
      messageId: id,
      senderId: 'alice',
    );
    final chat = db.documents['chats/chat']!;
    expect(chat['lastMessage'], '');
    expect(chat['lastMessageId'], isNull);
    expect(chat['lastMessageSenderId'], isNull);
    expect(chat['unreadCount_bob'], 0);
    expect(db.documents.length, 1);
  });

  test('deleting an older message preserves the newest preview', () async {
    final old = await send(text: 'Old');
    final newest = await send(text: 'Newest');
    await repository.deleteMessage(
      chatId: 'chat',
      messageId: old,
      senderId: 'alice',
    );
    expect(db.documents['chats/chat']!['lastMessageId'], newest);
    expect(db.documents['chats/chat']!['lastMessage'], 'Newest');
    expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
  });

  test(
    'a send between deletion query and transaction keeps its preview',
    () async {
      final old = await send(text: 'Old newest');
      db.afterNextQuery = () {
        final timestamp = Timestamp.fromMillisecondsSinceEpoch(999999);
        db.documents['chats/chat/messages/concurrent'] = {
          'senderId': 'bob',
          'text': 'Concurrent',
          'isRead': false,
          'timestamp': timestamp,
        };
        db.documents['chats/chat']!.addAll({
          'lastMessageId': 'concurrent',
          'lastMessageSenderId': 'bob',
          'lastMessage': 'Concurrent',
          'lastMessageTime': timestamp,
          'unreadCount_alice': 1,
        });
      };
      await repository.deleteMessage(
        chatId: 'chat',
        messageId: old,
        senderId: 'alice',
      );
      expect(db.documents['chats/chat']!['lastMessageId'], 'concurrent');
      expect(db.documents['chats/chat']!['lastMessage'], 'Concurrent');
      expect(db.documents['chats/chat']!['unreadCount_alice'], 1);
    },
  );

  test('deleting another participant message is rejected', () async {
    final id = await send();
    await expectLater(
      repository.deleteMessage(chatId: 'chat', messageId: id, senderId: 'bob'),
      throwsA(anything),
    );
    expect(db.documents.containsKey('chats/chat/messages/$id'), true);
    expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
  });

  test(
    'legacy preview without message ID is repaired after deletion',
    () async {
      final previous = await send(text: 'Previous');
      final latest = await send(text: 'Legacy latest');
      db.documents['chats/chat']!.remove('lastMessageId');
      await repository.deleteMessage(
        chatId: 'chat',
        messageId: latest,
        senderId: 'alice',
      );
      expect(db.documents['chats/chat']!['lastMessageId'], previous);
      expect(db.documents['chats/chat']!['lastMessage'], 'Previous');
    },
  );

  test('deletion retries when its preview predecessor disappears', () async {
    final first = await send(text: 'First');
    final predecessor = await send(text: 'Predecessor');
    final latest = await send(text: 'Latest');
    db.afterNextQuery = () {
      db.documents.remove('chats/chat/messages/$predecessor');
      db.documents['chats/chat']!['unreadCount_bob'] = 2;
    };
    await repository.deleteMessage(
      chatId: 'chat',
      messageId: latest,
      senderId: 'alice',
    );
    expect(db.documents['chats/chat']!['lastMessageId'], first);
    expect(db.documents['chats/chat']!['lastMessage'], 'First');
    expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
  });

  test(
    'deleting a read message does not decrement other unread messages',
    () async {
      final read = await send(text: 'Read');
      await repository.markMessagesAsRead(
        chatId: 'chat',
        readerId: 'bob',
        messageIds: [read],
      );
      final unread = await send(text: 'Unread');
      await repository.deleteMessage(
        chatId: 'chat',
        messageId: read,
        senderId: 'alice',
      );
      expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
      expect(db.documents['chats/chat']!['lastMessageId'], unread);
    },
  );

  test('a nonparticipant cannot acknowledge messages', () async {
    final id = await send();
    await expectLater(
      repository.markMessagesAsRead(
        chatId: 'chat',
        readerId: 'eve',
        messageIds: [id],
      ),
      throwsA(anything),
    );
    expect(db.documents['chats/chat/messages/$id']!['isRead'], false);
  });

  test('nonfinite legacy unread counters do not prevent sending', () async {
    for (final counter in [double.nan, double.infinity]) {
      db.documents['chats/chat']!['unreadCount_bob'] = counter;
      await send();
      expect(db.documents['chats/chat']!['unreadCount_bob'], 1);
    }
  });

  test(
    'a legacy client update with a stale head ID keeps its newer preview',
    () async {
      final old = await send(text: 'Old');
      final latest = await send(text: 'Sent by old app');
      db.documents['chats/chat']!['lastMessageId'] = old;
      await repository.deleteMessage(
        chatId: 'chat',
        messageId: old,
        senderId: 'alice',
      );
      expect(db.documents['chats/chat']!['lastMessage'], 'Sent by old app');
      expect(
        db.documents['chats/chat']!['lastMessageTime'],
        db.documents['chats/chat/messages/$latest']!['timestamp'],
      );
    },
  );
}

// The fake enforces Firestore's read-before-write transaction ordering and
// commits staged mutations atomically. It also permits deterministic retries
// and changes between an outside query and the transaction's document reads.
class _MemoryFirestore implements FirebaseFirestore {
  final documents = <String, Map<String, dynamic>>{};
  final transactionWriteCounts = <int>[];
  int allocatedIds = 0;
  int _clock = 0;
  bool failCommit = false;
  bool retryNextTransaction = false;
  void Function()? afterNextQuery;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _MemoryCollection(this, path);

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    if (retryNextTransaction) {
      retryNextTransaction = false;
      await handler(_MemoryTransaction(this));
    }
    final transaction = _MemoryTransaction(this);
    final result = await handler(transaction);
    if (failCommit) throw StateError('Simulated commit failure');
    transaction.commit();
    transactionWriteCounts.add(transaction.operations.length);
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryQuery implements Query<Map<String, dynamic>> {
  _MemoryQuery(
    this.firestore,
    this.path, {
    this.sortField,
    this.descending = false,
    this.max,
  });
  @override
  final _MemoryFirestore firestore;
  final String path;
  final String? sortField;
  final bool descending;
  final int? max;

  @override
  Query<Map<String, dynamic>> orderBy(
    Object field, {
    bool descending = false,
  }) => _MemoryQuery(
    firestore,
    path,
    sortField: field as String,
    descending: descending,
    max: max,
  );

  @override
  Query<Map<String, dynamic>> limit(int limit) => _MemoryQuery(
    firestore,
    path,
    sortField: sortField,
    descending: descending,
    max: limit,
  );

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    final prefix = '$path/';
    final entries = firestore.documents.entries
        .where(
          (entry) =>
              entry.key.startsWith(prefix) &&
              !entry.key.substring(prefix.length).contains('/') &&
              (sortField == null || entry.value.containsKey(sortField)),
        )
        .toList();
    if (sortField != null) {
      entries.sort((a, b) {
        final first = a.value[sortField] as Timestamp;
        final second = b.value[sortField] as Timestamp;
        final comparison = first.compareTo(second);
        return descending ? -comparison : comparison;
      });
    }
    final snapshot = _MemoryQuerySnapshot(
      entries
          .take(max ?? entries.length)
          .map(
            (entry) => _MemoryQueryDocument(
              _MemoryReference(firestore, entry.key),
              Map.of(entry.value),
            ),
          )
          .toList(),
    );
    final callback = firestore.afterNextQuery;
    firestore.afterNextQuery = null;
    callback?.call();
    return snapshot;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryCollection extends _MemoryQuery
    implements CollectionReference<Map<String, dynamic>> {
  _MemoryCollection(super.firestore, super.path);
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _MemoryReference(
        firestore,
        '${this.path}/${path ?? 'generated${++firestore.allocatedIds}'}',
      );
}

class _MemoryReference implements DocumentReference<Map<String, dynamic>> {
  _MemoryReference(this.firestore, this.path);
  @override
  final _MemoryFirestore firestore;
  @override
  final String path;
  @override
  String get id => path.split('/').last;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _MemoryCollection(firestore, '${this.path}/$path');
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _MemoryDocument<Map<String, dynamic>>(
    this,
    firestore.documents[path] == null
        ? null
        : Map.of(firestore.documents[path]!),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryDocument<T extends Object?> implements DocumentSnapshot<T> {
  _MemoryDocument(this.reference, this.value);
  @override
  final DocumentReference<T> reference;
  final T? value;
  @override
  String get id => reference.id;
  @override
  bool get exists => value != null;
  @override
  T? data() => value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryQueryDocument extends _MemoryDocument<Map<String, dynamic>>
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _MemoryQueryDocument(super.reference, super.value);
  @override
  Map<String, dynamic> data() => value!;
}

class _MemoryQuerySnapshot implements QuerySnapshot<Map<String, dynamic>> {
  _MemoryQuerySnapshot(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryTransaction implements Transaction {
  _MemoryTransaction(this.db);
  final _MemoryFirestore db;
  final operations =
      <void Function(Map<String, Map<String, dynamic>>, Timestamp)>[];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> reference,
  ) async {
    if (operations.isNotEmpty) throw StateError('Transaction read after write');
    final data = db.documents[reference.path];
    return _MemoryDocument<T>(
      reference,
      data == null ? null : Map.of(data) as T,
    );
  }

  @override
  Transaction set<T>(
    DocumentReference<T> reference,
    T data, [
    SetOptions? options,
  ]) {
    operations.add((documents, timestamp) {
      documents[reference.path] = _resolve(
        Map<String, dynamic>.from(data as Map),
        const {},
        timestamp,
      );
    });
    return this;
  }

  @override
  Transaction update(DocumentReference reference, Map<Object, Object?> data) {
    operations.add((documents, timestamp) {
      final previous = documents[reference.path];
      if (previous == null) throw StateError('Updating missing document');
      final next = Map<String, dynamic>.of(previous);
      next.addAll(
        _resolve(
          data.map((key, value) => MapEntry(key as String, value)),
          previous,
          timestamp,
        ),
      );
      for (final entry in data.entries) {
        if (entry.value == FieldValue.delete()) next.remove(entry.key);
      }
      documents[reference.path] = next;
    });
    return this;
  }

  @override
  Transaction delete(DocumentReference reference) {
    operations.add((documents, timestamp) => documents.remove(reference.path));
    return this;
  }

  void commit() {
    final next = db.documents.map(
      (key, value) => MapEntry(key, Map<String, dynamic>.of(value)),
    );
    final timestamp = Timestamp.fromMillisecondsSinceEpoch(++db._clock * 1000);
    for (final operation in operations) {
      operation(next, timestamp);
    }
    db.documents
      ..clear()
      ..addAll(next);
  }

  Map<String, dynamic> _resolve(
    Map<String, dynamic> data,
    Map<String, dynamic> previous,
    Timestamp timestamp,
  ) => data.map((key, value) {
    if (value == FieldValue.serverTimestamp()) {
      return MapEntry(key, timestamp);
    }
    if (value == FieldValue.increment(1)) {
      return MapEntry(key, (previous[key] as num? ?? 0) + 1);
    }
    if (value == FieldValue.increment(-1)) {
      return MapEntry(key, (previous[key] as num? ?? 0) - 1);
    }
    return MapEntry(key, value);
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
