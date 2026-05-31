import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/auth_provider.dart' as ap;

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _register(ap.AuthProvider auth) async {
    final loc = AppLocalizations.of(context);
    if (_nameCtrl.text.trim().isEmpty ||
        _emailCtrl.text.trim().isEmpty ||
        _passCtrl.text.isEmpty ||
        _confirmCtrl.text.isEmpty) {
      _showSnack(loc.fillAllFields);
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      _showSnack(loc.passwordMismatch);
      return;
    }
    final ok = await auth.signUpWithEmail(
        _emailCtrl.text, _passCtrl.text, _nameCtrl.text);
    if (!mounted) return;
    if (!ok) _showSnack(auth.error ?? loc.anErrorOccurred);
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
              const SizedBox(height: 50),
              Center(
                child: Image.asset('assets/images/virtualAssistant2.png',
                    width: 80, height: 80),
              ),
              const SizedBox(height: 16),
              Text(
                loc.createAccount,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cera Pro',
                  color: Pallete.mainFontColor,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 36),
              _buildField(
                  controller: _nameCtrl,
                  label: loc.displayName,
                  icon: Icons.person_outline),
              const SizedBox(height: 16),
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
              const SizedBox(height: 16),
              _buildField(
                controller: _confirmCtrl,
                label: loc.confirmPassword,
                icon: Icons.lock_outline,
                obscureText: _obscureConfirm,
                suffix: IconButton(
                  icon: Icon(
                    _obscureConfirm ? Icons.visibility_off : Icons.visibility,
                    color: Pallete.greyColor,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              const SizedBox(height: 28),
              auth.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Pallete.assistantCircleColor))
                  : ElevatedButton(
                      onPressed: () => _register(auth),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Pallete.assistantCircleColor,
                        foregroundColor: Pallete.blackColor,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        loc.signUp,
                        style: const TextStyle(
                            fontFamily: 'Cera Pro',
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  loc.alreadyHaveAccount,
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
