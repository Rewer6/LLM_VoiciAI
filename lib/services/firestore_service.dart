import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gpt_voice_assistant_app/models/chat_message.dart';

class ChatHistoryItem {
  final String id;
  final String title;
  final DateTime createdAt;

  const ChatHistoryItem({
    required this.id,
    required this.title,
    required this.createdAt,
  });

  factory ChatHistoryItem.fromMap(String id, Map<String, dynamic> map) =>
      ChatHistoryItem(
        id: id,
        title: map['title'] as String? ?? 'Chat',
        createdAt: map['createdAt'] != null
            ? (map['createdAt'] as Timestamp).toDate()
            : DateTime.now(),
      );
}

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _chatsRef(String uid) =>
      _db.collection('users').doc(uid).collection('chats');

  CollectionReference<Map<String, dynamic>> _messagesRef(
          String uid, String chatId) =>
      _chatsRef(uid).doc(chatId).collection('messages');

  Future<String> createChat(String uid, String firstMessage) async {
    final title = firstMessage.length > 45
        ? '${firstMessage.substring(0, 45)}...'
        : firstMessage;
    final doc = await _chatsRef(uid).add({
      'title': title,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> addMessage(String uid, String chatId, ChatMessage msg) async {
    await _messagesRef(uid, chatId).add({
      'role': msg.role,
      'content': msg.content,
      'type': msg.type,
      'audioDurationSeconds': msg.audioDurationSeconds,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<List<ChatHistoryItem>> getChatHistory(String uid) async {
    final snap = await _chatsRef(uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => ChatHistoryItem.fromMap(d.id, d.data()))
        .toList();
  }

  Future<List<ChatMessage>> getChatMessages(String uid, String chatId) async {
    final snap =
        await _messagesRef(uid, chatId).orderBy('timestamp').get();
    return snap.docs
        .map((d) => ChatMessage.fromMap(d.data()))
        .toList();
  }

  Future<void> deleteChat(String uid, String chatId) async {
    final messages = await _messagesRef(uid, chatId).get();
    final batch = _db.batch();
    for (final doc in messages.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_chatsRef(uid).doc(chatId));
    await batch.commit();
  }
}
