import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gpt_voice_assistant_app/firebase_options.dart';
import 'package:gpt_voice_assistant_app/home_page.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/auth_provider.dart' as ap;
import 'package:gpt_voice_assistant_app/providers/chat_provider.dart';
import 'package:gpt_voice_assistant_app/providers/locale_provider.dart';
import 'package:gpt_voice_assistant_app/screens/auth/login_screen.dart';
import 'package:gpt_voice_assistant_app/widgets/phone_simulator.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();
  // Phone frame: 390+32 wide, 844+28 tall (bezel included)
  const windowOptions = WindowOptions(
    size: Size(422, 872),
    minimumSize: Size(422, 872),
    maximumSize: Size(422, 872),
    center: true,
    title: 'Voice GPT',
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
  );
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    await windowManager.setAsFrameless();
    await windowManager.setResizable(false);
  });

  await dotenv.load(fileName: '.env');
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAuth.instance.signOut(); // always require login on each app launch
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => ap.AuthProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: Consumer<LocaleProvider>(
        builder: (_, localeProvider, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Voice GPT',
          locale: localeProvider.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(useMaterial3: true).copyWith(
            scaffoldBackgroundColor: Pallete.backgroundColor,
            dividerColor: Colors.transparent,
            appBarTheme: const AppBarTheme(
              backgroundColor: Pallete.backgroundColor,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
            ),
            drawerTheme: const DrawerThemeData(
              backgroundColor: Pallete.surfaceColor,
            ),
            snackBarTheme: SnackBarThemeData(
              backgroundColor: Pallete.surfaceElevated,
              contentTextStyle: const TextStyle(
                color: Pallete.mainFontColor,
                fontFamily: 'Cera Pro',
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              behavior: SnackBarBehavior.floating,
            ),
          ),
          builder: (context, child) => PhoneSimulator(child: child!),
          home: Consumer<ap.AuthProvider>(
            builder: (_, authProvider, __) => authProvider.isAuthenticated
                ? const HomePage()
                : const LoginScreen(),
          ),
        ),
      ),
    );
  }
}
