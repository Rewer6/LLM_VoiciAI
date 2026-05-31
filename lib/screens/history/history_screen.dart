import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/chat_provider.dart';
import 'package:gpt_voice_assistant_app/services/firestore_service.dart';
import 'package:provider/provider.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  List<ChatHistoryItem>? _chats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  Future<void> _loadChats() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final chats = await _firestoreService.getChatHistory(uid);
      if (!mounted) return;
      setState(() {
        _chats = chats;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _chats = [];
        _loading = false;
      });
    }
  }

  Future<void> _deleteChat(String chatId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      // Use ChatProvider.deleteChat so in-memory and SharedPreferences caches are cleaned up.
      await context.read<ChatProvider>().deleteChat(uid, chatId);
    } catch (_) {}
    if (!mounted) return;
    await _loadChats();
  }

  String _formatDate(DateTime date, AppLocalizations loc) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final d = DateTime(date.year, date.month, date.day);
    if (d == today) return loc.today;
    if (d == yesterday) return loc.yesterday;
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Pallete.backgroundColor,
      appBar: AppBar(
        backgroundColor: Pallete.backgroundColor,
        title: Text(
          loc.historyTitle,
          style: const TextStyle(
              color: Pallete.mainFontColor, fontFamily: 'Cera Pro'),
        ),
        iconTheme: const IconThemeData(color: Pallete.mainFontColor),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Pallete.mainFontColor),
            onPressed: _loadChats,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                  color: Pallete.assistantCircleColor))
          : (_chats == null || _chats!.isEmpty)
              ? Center(
                  child: Text(
                    loc.noHistory,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Pallete.greyColor,
                      fontFamily: 'Cera Pro',
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _chats!.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Pallete.greyColor, height: 1),
                  itemBuilder: (context, index) {
                    final chat = _chats![index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 6, horizontal: 4),
                      leading: const CircleAvatar(
                        backgroundColor: Pallete.blackColor,
                        child: Icon(Icons.chat_bubble_outline,
                            color: Pallete.assistantCircleColor, size: 20),
                      ),
                      title: Text(
                        chat.title,
                        style: const TextStyle(
                            color: Pallete.mainFontColor,
                            fontFamily: 'Cera Pro'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        _formatDate(chat.createdAt, loc),
                        style: const TextStyle(
                          color: Pallete.greyColor,
                          fontFamily: 'Cera Pro',
                          fontSize: 12,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Pallete.greyColor),
                        onPressed: () =>
                            _showDeleteDialog(context, loc, chat.id),
                      ),
                    );
                  },
                ),
    );
  }

  void _showDeleteDialog(
      BuildContext ctx, AppLocalizations loc, String chatId) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: Pallete.blackColor,
        title: Text(loc.deleteChat,
            style: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro')),
        content: Text(loc.confirmDelete,
            style: const TextStyle(
                color: Pallete.greyColor, fontFamily: 'Cera Pro')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.cancel,
                style: const TextStyle(color: Pallete.greyColor)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteChat(chatId);
            },
            child: Text(loc.delete,
                style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}
