import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/auth_provider.dart' as ap;
import 'package:gpt_voice_assistant_app/providers/chat_provider.dart';
import 'package:gpt_voice_assistant_app/screens/settings/settings_screen.dart';
import 'package:gpt_voice_assistant_app/screens/profile/profile_screen.dart';
import 'package:gpt_voice_assistant_app/services/firestore_service.dart';

class MenuDrawer extends StatefulWidget {
  const MenuDrawer({super.key});

  @override
  State<MenuDrawer> createState() => _MenuDrawerState();
}

class _MenuDrawerState extends State<MenuDrawer> {
  final FirestoreService _firestoreService = FirestoreService();
  List<ChatHistoryItem> _history = [];
  bool _historyLoading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || !mounted) return;
    setState(() => _historyLoading = true);
    try {
      final chats = await _firestoreService.getChatHistory(uid);
      if (mounted) setState(() { _history = chats; _historyLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.inAppWebView)) {
      throw Exception('Could not launch $url');
    }
  }

  void _navigate(BuildContext context, Widget screen) {
    Navigator.of(context).pop();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  String _relativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(date.year, date.month, date.day);
    if (d == today) return 'Сьогодні';
    if (d == today.subtract(const Duration(days: 1))) return 'Вчора';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final auth = context.watch<ap.AuthProvider>();
    final chatProvider = context.read<ChatProvider>();
    final user = auth.user;
    final size = MediaQuery.of(context).size;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Drawer(
      width: size.width * 0.72,
      backgroundColor: Pallete.surfaceColor,
      child: Column(
        children: [
          // User header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            decoration: const BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: Pallete.borderColor, width: 0.5)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: Pallete.assistantCircleColor,
                  backgroundImage: (user?.photoURL?.isNotEmpty ?? false)
                      ? NetworkImage(user!.photoURL!)
                      : null,
                  child: (user?.photoURL?.isEmpty ?? true)
                      ? Text(
                          _initials(user?.displayName),
                          style: const TextStyle(
                              color: Pallete.blackColor,
                              fontFamily: 'Cera Pro',
                              fontWeight: FontWeight.bold),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? loc.appTitle,
                        style: const TextStyle(
                            color: Pallete.mainFontColor,
                            fontFamily: 'Cera Pro',
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (user?.email != null)
                        Text(
                          user!.email!,
                          style: const TextStyle(
                              color: Pallete.greyColor,
                              fontFamily: 'Cera Pro',
                              fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          // New Chat
          _DrawerItem(
            icon: Icons.add_circle_outline,
            label: loc.newChat,
            onTap: () {
              chatProvider.startNewChat();
              Navigator.of(context).pop();
            },
          ),

          // History section header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Нещодавні чати',
                    style: TextStyle(
                      color: Pallete.secondaryText,
                      fontFamily: 'Cera Pro',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                if (_historyLoading)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 1.5, color: Pallete.primaryColor),
                  )
                else
                  GestureDetector(
                    onTap: _loadHistory,
                    child: const Icon(Icons.refresh,
                        size: 16, color: Pallete.greyColor),
                  ),
              ],
            ),
          ),

          // History list
          Expanded(
            child: _history.isEmpty && !_historyLoading
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Text(
                      loc.noHistory,
                      style: const TextStyle(
                        color: Pallete.greyColor,
                        fontFamily: 'Cera Pro',
                        fontSize: 12,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    itemCount: _history.length,
                    itemBuilder: (_, i) {
                      final chat = _history[i];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 0),
                        leading: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Pallete.greyColor,
                            size: 18),
                        title: Text(
                          chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Pallete.mainFontColor,
                            fontFamily: 'Cera Pro',
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          _relativeDate(chat.createdAt),
                          style: const TextStyle(
                            color: Pallete.greyColor,
                            fontFamily: 'Cera Pro',
                            fontSize: 10,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          chatProvider.loadSession(uid, chat.id);
                        },
                      );
                    },
                  ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Divider(color: Pallete.borderColor, height: 1),
          ),

          // Profile
          _DrawerItem(
            icon: Icons.person_outline,
            label: loc.profile,
            onTap: () => _navigate(context, const ProfileScreen()),
          ),

          // Settings
          _DrawerItem(
            icon: Icons.settings_outlined,
            label: loc.settings,
            onTap: () => _navigate(context, const SettingsScreen()),
          ),

          // Help Center
          _DrawerItem(
            icon: Icons.help_outline,
            label: loc.helpCenter,
            onTap: () {
              Navigator.of(context).pop();
              _openUrl(
                  'https://help.openai.com/en/collections/5461535-android-app');
            },
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Divider(color: Pallete.borderColor, height: 1),
          ),

          // Sign out
          _DrawerItem(
            icon: Icons.logout,
            label: loc.signOut,
            iconColor: Colors.redAccent,
            labelColor: Colors.redAccent,
            onTap: () {
              Navigator.of(context).pop();
              auth.signOut();
            },
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  String _initials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;
  final Color labelColor;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = Pallete.mainFontColor,
    this.labelColor = Pallete.mainFontColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(
        label,
        style: TextStyle(
          color: labelColor,
          fontFamily: 'Cera Pro',
          fontSize: 15,
        ),
      ),
      onTap: onTap,
    );
  }
}
