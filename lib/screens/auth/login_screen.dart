import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/auth_provider.dart' as ap;
import 'package:gpt_voice_assistant_app/screens/auth/register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscurePass = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithEmail(ap.AuthProvider auth) async {
    final loc = AppLocalizations.of(context);
    if (_emailCtrl.text.trim().isEmpty || _passCtrl.text.isEmpty) {
      _showSnack(loc.fillAllFields);
      return;
    }
    final ok = await auth.signInWithEmail(_emailCtrl.text, _passCtrl.text);
    if (!mounted) return;
    if (!ok) _showSnack(auth.error ?? loc.anErrorOccurred);
  }

  Future<void> _signInWithGoogle(ap.AuthProvider auth) async {
    final ok = await auth.signInWithGoogle();
    if (!mounted) return;
    if (!ok && auth.error != null) _showSnack(auth.error!);
  }

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final auth = context.watch<ap.AuthProvider>();

    return Scaffold(
      backgroundColor: Pallete.backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 60),
              Center(
                child: Image.asset(
                  'assets/images/virtualAssistant2.png',
                  width: 100,
                  height: 100,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                loc.appTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cera Pro',
                  color: Pallete.mainFontColor,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                loc.signIn,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cera Pro',
                  color: Pallete.greyColor,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 40),
              _buildField(
                controller: _emailCtrl,
                label: loc.email,
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              _buildField(
                controller: _passCtrl,
                label: loc.password,
                icon: Icons.lock_outline,
                obscureText: _obscurePass,
                suffix: IconButton(
                  icon: Icon(
                    _obscurePass ? Icons.visibility_off : Icons.visibility,
                    color: Pallete.greyColor,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePass = !_obscurePass),
                ),
              ),
              const SizedBox(height: 28),
              auth.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Pallete.assistantCircleColor))
                  : ElevatedButton(
                      onPressed: () => _signInWithEmail(auth),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Pallete.assistantCircleColor,
                        foregroundColor: Pallete.blackColor,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        loc.signIn,
                        style: const TextStyle(
                            fontFamily: 'Cera Pro',
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
              const SizedBox(height: 20),
              const Row(children: [
                Expanded(child: Divider(color: Pallete.greyColor)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('OR',
                      style:
                          TextStyle(color: Pallete.greyColor, fontFamily: 'Cera Pro')),
                ),
                Expanded(child: Divider(color: Pallete.greyColor)),
              ]),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: auth.isLoading ? null : () => _signInWithGoogle(auth),
                icon: Image.asset('assets/images/chatgpt_logo.png',
                    width: 20, height: 20),
                label: Text(
                  loc.signInWithGoogle,
                  style: const TextStyle(
                      fontFamily: 'Cera Pro', color: Pallete.mainFontColor),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Pallete.borderColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterScreen())),
                child: Text(
                  loc.dontHaveAccount,
                  style: const TextStyle(
                      color: Pallete.assistantCircleColor,
                      fontFamily: 'Cera Pro'),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
          color: Pallete.mainFontColor, fontFamily: 'Cera Pro'),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            const TextStyle(color: Pallete.greyColor, fontFamily: 'Cera Pro'),
        prefixIcon: Icon(icon, color: Pallete.greyColor),
        suffixIcon: suffix,
        filled: true,
        fillColor: Pallete.blackColor,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: Pallete.borderColor, width: 0.5)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: Pallete.assistantCircleColor)),
      ),
    );
  }
}
