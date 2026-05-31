import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/auth_provider.dart' as ap;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameCtrl;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    _nameCtrl = TextEditingController(text: user?.displayName ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(ap.AuthProvider auth) async {
    final loc = AppLocalizations.of(context);
    final ok = await auth.updateProfile(_nameCtrl.text);
    if (!mounted) return;
    if (ok) {
      setState(() => _editing = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(loc.profileUpdated)));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.error ?? loc.anErrorOccurred)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final auth = context.watch<ap.AuthProvider>();
    final user = auth.user;

    return Scaffold(
      backgroundColor: Pallete.backgroundColor,
      appBar: AppBar(
        backgroundColor: Pallete.backgroundColor,
        title: Text(loc.profileTitle,
            style: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro')),
        iconTheme: const IconThemeData(color: Pallete.mainFontColor),
        actions: [
          if (!_editing)
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Pallete.mainFontColor),
              onPressed: () => setState(() => _editing = true),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 16),
            CircleAvatar(
              radius: 52,
              backgroundColor: Pallete.assistantCircleColor,
              backgroundImage: (user?.photoURL?.isNotEmpty ?? false)
                  ? NetworkImage(user!.photoURL!)
                  : null,
              child: (user?.photoURL?.isEmpty ?? true)
                  ? Text(
                      _initials(user?.displayName),
                      style: const TextStyle(
                        fontSize: 34,
                        color: Pallete.blackColor,
                        fontFamily: 'Cera Pro',
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            Text(
              user?.displayName ?? '—',
              style: const TextStyle(
                color: Pallete.mainFontColor,
                fontFamily: 'Cera Pro',
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              user?.email ?? '',
              style: const TextStyle(
                  color: Pallete.greyColor,
                  fontFamily: 'Cera Pro',
                  fontSize: 14),
            ),
            const SizedBox(height: 36),
            _InfoRow(label: loc.email, value: user?.email ?? '—'),
            const SizedBox(height: 16),
            if (_editing) ...[
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(
                    color: Pallete.mainFontColor, fontFamily: 'Cera Pro'),
                decoration: InputDecoration(
                  labelText: loc.displayName,
                  labelStyle: const TextStyle(
                      color: Pallete.greyColor, fontFamily: 'Cera Pro'),
                  prefixIcon: const Icon(Icons.person_outline,
                      color: Pallete.greyColor),
                  filled: true,
                  fillColor: Pallete.blackColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                          color: Pallete.borderColor, width: 0.5)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                          color: Pallete.assistantCircleColor)),
                ),
              ),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _editing = false),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Pallete.borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(loc.cancel,
                        style: const TextStyle(
                            color: Pallete.greyColor, fontFamily: 'Cera Pro')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: auth.isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: Pallete.assistantCircleColor))
                      : ElevatedButton(
                          onPressed: () => _save(auth),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Pallete.assistantCircleColor,
                            foregroundColor: Pallete.blackColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(loc.save,
                              style: const TextStyle(
                                  fontFamily: 'Cera Pro',
                                  fontWeight: FontWeight.bold)),
                        ),
                ),
              ]),
            ] else
              _InfoRow(label: loc.displayName, value: user?.displayName ?? '—'),
          ],
        ),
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: Pallete.greyColor,
              fontFamily: 'Cera Pro',
              fontSize: 11,
              letterSpacing: 1.1,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Pallete.blackColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Pallete.borderColor, width: 0.5),
          ),
          child: Text(
            value,
            style: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro'),
          ),
        ),
      ],
    );
  }
}
