import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/locale_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final localeProvider = context.watch<LocaleProvider>();

    return Scaffold(
      backgroundColor: Pallete.backgroundColor,
      appBar: AppBar(
        backgroundColor: Pallete.backgroundColor,
        title: Text(
          loc.settingsTitle,
          style: const TextStyle(
              color: Pallete.mainFontColor, fontFamily: 'Cera Pro'),
        ),
        iconTheme: const IconThemeData(color: Pallete.mainFontColor),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionLabel(loc.language),
          const SizedBox(height: 8),
          _langTile(
            label: loc.english,
            flag: '🇬🇧',
            locale: const Locale('en'),
            current: localeProvider.locale,
            onTap: () => localeProvider.setLocale(const Locale('en')),
          ),
          const SizedBox(height: 8),
          _langTile(
            label: loc.ukrainian,
            flag: '🇺🇦',
            locale: const Locale('uk'),
            current: localeProvider.locale,
            onTap: () => localeProvider.setLocale(const Locale('uk')),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 4),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            color: Pallete.greyColor,
            fontFamily: 'Cera Pro',
            fontSize: 12,
            letterSpacing: 1.2,
          ),
        ),
      );

  Widget _langTile({
    required String label,
    required String flag,
    required Locale locale,
    required Locale current,
    required VoidCallback onTap,
  }) {
    final selected = current.languageCode == locale.languageCode;
    return Material(
      color: selected ? Pallete.blackColor : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? Pallete.assistantCircleColor : Pallete.borderColor,
              width: selected ? 1.5 : 0.5,
            ),
          ),
          child: Row(
            children: [
              Text(flag, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 14),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? Pallete.assistantCircleColor
                      : Pallete.mainFontColor,
                  fontFamily: 'Cera Pro',
                  fontSize: 16,
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const Spacer(),
              if (selected)
                const Icon(Icons.check_circle,
                    color: Pallete.assistantCircleColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
