import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gpt_voice_assistant_app/models/chat_message.dart';
import 'package:gpt_voice_assistant_app/services/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:gpt_voice_assistant_app/models/chat_message.dart';

class ChatProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<ChatMessage> _messages = [];
  String? _currentChatId;
  bool _isLoading = false;
  bool _isStreaming = false;

  // Layer 1: in-memory store for images that never reached Firestore.
  // Keyed by chatId. Lives for the entire app session.
  // startNewChat() must NOT clear this — it spans all chats.
  final Map<String, List<ChatMessage>> _localOnlyMessages = {};

  List<ChatMessage> get messages    => List.unmodifiable(_messages);
  String? get currentChatId         => _currentChatId;
  bool get isLoading                => _isLoading;
  bool get isStreaming               => _isStreaming;

  void setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  Future<void> addMessage({
    required String uid,
    required String role,
    required String content,
    required String type,
    int audioDurationSeconds = 0,
  }) async {
    final message = ChatMessage(
      role: role,
      content: content,
      type: type,
      timestamp: DateTime.now(),
      audioDurationSeconds: audioDurationSeconds,
    );
    _messages.add(message);
    notifyListeners();

    if (uid.isEmpty) return;
    _currentChatId ??= await _firestoreService.createChat(uid, content);
    await _firestoreService.addMessage(uid, _currentChatId!, message);
  }

  // Add a message locally without saving to Firestore (e.g. when Storage upload fails).
  // Also caches in memory (Layer 1) and SharedPreferences (Layer 2) for image messages.
  void addLocalMessage({
    required String role,
    required String content,
    required String type,
    int audioDurationSeconds = 0,
  }) {
    final msg = ChatMessage(
      role: role,
      content: content,
      type: type,
      timestamp: DateTime.now(),
      audioDurationSeconds: audioDurationSeconds,
    );
    _messages.add(msg);
    notifyListeners();

    // Layer 1: keep in memory across chat switches.
    final cacheKey = _currentChatId ?? '__pending__';
    _localOnlyMessages.putIfAbsent(cacheKey, () => []).add(msg);

    // Layer 2: persist images to SharedPreferences so they survive app restarts.
    if (type == 'image' && _currentChatId != null) {
      _persistLocalImage(_currentChatId!, msg);
    }
  }

  // ── Streaming support ──────────────────────────────────────────────────────

  void beginStreamingMessage() {
    _isLoading = false;
    _isStreaming = true;
    _messages.add(ChatMessage(
      role: 'assistant',
      content: '',
      type: 'text',
      timestamp: DateTime.now(),
    ));
    notifyListeners();
  }

  void appendStreamToken(String token) {
    if (_messages.isEmpty || _messages.last.role != 'assistant') return;
    final idx = _messages.length - 1;
    _messages[idx] = _messages[idx].copyWith(
      content: _messages[idx].content + token,
    );
    notifyListeners();
  }

  Future<void> finishStreamingMessage(String uid) async {
    _isStreaming = false;
    notifyListeners();
    if (uid.isEmpty || _messages.isEmpty || _currentChatId == null) return;
    final last = _messages.last;
    if (last.role != 'assistant' || last.content.isEmpty) return;
    await _firestoreService.addMessage(uid, _currentChatId!, last);
  }

  // ── Session persistence ────────────────────────────────────────────────────

  Future<void> loadLastSession(String uid) async {
    if (uid.isEmpty) return;
    try {
      final chats = await _firestoreService.getChatHistory(uid);
      if (chats.isEmpty) return;
      _currentChatId = chats.first.id;
      _messages = await _firestoreService.getChatMessages(uid, chats.first.id);
      await _mergeLocalImages(_currentChatId!);
      notifyListeners();
    } catch (e) {
      debugPrint('[ChatProvider] loadLastSession error: $e');
    }
  }

  Future<void> loadSession(String uid, String chatId) async {
    if (uid.isEmpty) return;
    _messages = [];
    _currentChatId = chatId;
    _isLoading = false;
    _isStreaming = false;
    notifyListeners();
    try {
      _messages = await _firestoreService.getChatMessages(uid, chatId);
      await _mergeLocalImages(chatId);
      notifyListeners();
    } catch (e) {
      debugPrint('[ChatProvider] loadSession error: $e');
    }
  }

  void startNewChat() {
    _messages = [];
    _currentChatId = null;
    _isLoading = false;
    _isStreaming = false;
    notifyListeners();
    // _localOnlyMessages intentionally NOT cleared — it covers ALL chats.
  }

  // ── Local image helpers ────────────────────────────────────────────────────

  // Merges local-only images (Layer 1 then Layer 2) into _messages.
  Future<void> _mergeLocalImages(String chatId) async {
    var local = _localOnlyMessages[chatId] ?? [];

    // Layer 2 fallback: SharedPreferences (e.g. after app restart)
    if (local.isEmpty) {
      local = await _loadLocalImagesFromPrefs(chatId);
      if (local.isNotEmpty) {
        _localOnlyMessages[chatId] = List.of(local); // warm the in-memory cache
      }
    }

    if (local.isNotEmpty) {
      _messages = [..._messages, ...local]
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
  }

  // SharedPreferences key: local_img_{chatId}_{timestampMs}
  Future<void> _persistLocalImage(String chatId, ChatMessage msg) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'local_img_${chatId}_${msg.timestamp.millisecondsSinceEpoch}';
      await prefs.setString(key, jsonEncode(msg.toMap()));
      debugPrint('[ChatProvider] persisted local image: $key');
    } catch (e) {
      debugPrint('[ChatProvider] _persistLocalImage error: $e');
    }
  }

  Future<List<ChatMessage>> _loadLocalImagesFromPrefs(String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = 'local_img_${chatId}_';
      final keys = prefs.getKeys().where((k) => k.startsWith(prefix));
      final result = <ChatMessage>[];
      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null) continue;
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          result.add(ChatMessage.fromMap(map));
        } catch (e) {
          debugPrint('[ChatProvider] corrupt prefs entry $key: $e');
        }
      }
      debugPrint('[ChatProvider] loaded ${result.length} local image(s) for chat $chatId');
      return result;
    } catch (e) {
      debugPrint('[ChatProvider] _loadLocalImagesFromPrefs error: $e');
      return [];
    }
  }

  Future<void> _cleanUpPrefsForChat(String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = 'local_img_${chatId}_';
      final keys = prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
      debugPrint('[ChatProvider] cleaned ${keys.length} prefs key(s) for chat $chatId');
    } catch (e) {
      debugPrint('[ChatProvider] _cleanUpPrefsForChat error: $e');
    }
  }

  // Call this instead of FirestoreService.deleteChat directly so caches are cleaned up.
  Future<void> deleteChat(String uid, String chatId) async {
    _localOnlyMessages.remove(chatId);
    await _cleanUpPrefsForChat(chatId);
    await _firestoreService.deleteChat(uid, chatId);
  }
}
