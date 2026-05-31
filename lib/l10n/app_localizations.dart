import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;
  const AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('uk'),
  ];

  String _t(String key) =>
      _strings[locale.languageCode]?[key] ?? _strings['en']![key] ?? key;

  // App
  String get appTitle => _t('appTitle');

  // Auth
  String get signIn => _t('signIn');
  String get signUp => _t('signUp');
  String get email => _t('email');
  String get password => _t('password');
  String get confirmPassword => _t('confirmPassword');
  String get signInWithGoogle => _t('signInWithGoogle');
  String get forgotPassword => _t('forgotPassword');
  String get dontHaveAccount => _t('dontHaveAccount');
  String get alreadyHaveAccount => _t('alreadyHaveAccount');
  String get createAccount => _t('createAccount');
  String get signOut => _t('signOut');
  String get displayName => _t('displayName');
  String get passwordMismatch => _t('passwordMismatch');
  String get fillAllFields => _t('fillAllFields');

  // Home
  String get welcome => _t('welcome');
  String get hereAreCommands => _t('hereAreCommands');
  String get chatgptHeader => _t('chatgptHeader');
  String get chatgptDesc => _t('chatgptDesc');
  String get dalleHeader => _t('dalleHeader');
  String get dalleDesc => _t('dalleDesc');
  String get smartHeader => _t('smartHeader');
  String get smartDesc => _t('smartDesc');
  String get copiedToClipboard => _t('copiedToClipboard');
  String get thinking => _t('thinking');
  String get typeMessage => _t('typeMessage');
  String get listening => _t('listening');
  String get micNotAvailable => _t('micNotAvailable');
  String get micNetworkError => _t('micNetworkError');
  String get transcribing => _t('transcribing');
  String get transcribeError => _t('transcribeError');

  // Drawer
  String get newChat => _t('newChat');
  String get history => _t('history');
  String get settings => _t('settings');
  String get helpCenter => _t('helpCenter');
  String get profile => _t('profile');
  String get signInDrawer => _t('signInDrawer');

  // History
  String get historyTitle => _t('historyTitle');
  String get noHistory => _t('noHistory');
  String get deleteChat => _t('deleteChat');
  String get today => _t('today');
  String get yesterday => _t('yesterday');

  // Settings
  String get settingsTitle => _t('settingsTitle');
  String get language => _t('language');
  String get english => _t('english');
  String get ukrainian => _t('ukrainian');

  // Profile
  String get profileTitle => _t('profileTitle');
  String get updateProfile => _t('updateProfile');
  String get profileUpdated => _t('profileUpdated');

  // Common
  String get ok => _t('ok');
  String get cancel => _t('cancel');
  String get error => _t('error');
  String get delete => _t('delete');
  String get save => _t('save');
  String get retry => _t('retry');
  String get confirmDelete => _t('confirmDelete');
  String get anErrorOccurred => _t('anErrorOccurred');

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'appTitle': 'Voice GPT',
      // Auth
      'signIn': 'Sign In',
      'signUp': 'Sign Up',
      'email': 'Email',
      'password': 'Password',
      'confirmPassword': 'Confirm Password',
      'signInWithGoogle': 'Continue with Google',
      'forgotPassword': 'Forgot password?',
      'dontHaveAccount': "Don't have an account? Sign Up",
      'alreadyHaveAccount': 'Already have an account? Sign In',
      'createAccount': 'Create Account',
      'signOut': 'Sign Out',
      'displayName': 'Display Name',
      'passwordMismatch': 'Passwords do not match',
      'fillAllFields': 'Please fill in all fields',
      // Home
      'welcome': 'Good day! What can I help you with?',
      'hereAreCommands': 'Here are a few commands',
      'chatgptHeader': 'ChatGPT',
      'chatgptDesc': 'A smarter way to stay organized and informed with ChatGPT',
      'dalleHeader': 'Dall-E',
      'dalleDesc': 'Get inspired and stay creative with your personal assistant powered by Dall-E',
      'smartHeader': 'Smart Voice Assistant',
      'smartDesc': 'Get the best of both worlds with a voice assistant powered by Dall-E and ChatGPT',
      'copiedToClipboard': 'Copied to clipboard',
      'thinking': 'Thinking...',
      'typeMessage': 'Type a message...',
      'listening': 'Listening...',
      'micNotAvailable': 'Microphone not available. Allow access in browser settings.',
      'micNetworkError': 'Speech recognition failed (network error). The browser cannot reach the speech service. Please use text input.',
      'transcribing': 'Transcribing...',
      'transcribeError': 'Could not recognize speech. Please try again or use text input.',
      // Drawer
      'newChat': 'New Chat',
      'history': 'History',
      'settings': 'Settings',
      'helpCenter': 'Help Center',
      'profile': 'Profile',
      'signInDrawer': 'Sign In',
      // History
      'historyTitle': 'Chat History',
      'noHistory': 'No conversations yet.\nStart a new chat!',
      'deleteChat': 'Delete Chat',
      'today': 'Today',
      'yesterday': 'Yesterday',
      // Settings
      'settingsTitle': 'Settings',
      'language': 'App Language',
      'english': 'English',
      'ukrainian': 'Ukrainian',
      // Profile
      'profileTitle': 'My Profile',
      'updateProfile': 'Update Profile',
      'profileUpdated': 'Profile updated successfully',
      // Common
      'ok': 'OK',
      'cancel': 'Cancel',
      'error': 'Error',
      'delete': 'Delete',
      'save': 'Save',
      'retry': 'Retry',
      'confirmDelete': 'Are you sure you want to delete this chat?',
      'anErrorOccurred': 'An error occurred. Please try again.',
    },
    'uk': {
      'appTitle': 'Voice GPT',
      // Auth
      'signIn': 'Увійти',
      'signUp': 'Реєстрація',
      'email': 'Електронна пошта',
      'password': 'Пароль',
      'confirmPassword': 'Підтвердіть пароль',
      'signInWithGoogle': 'Продовжити з Google',
      'forgotPassword': 'Забули пароль?',
      'dontHaveAccount': 'Немає акаунту? Зареєструватись',
      'alreadyHaveAccount': 'Вже є акаунт? Увійти',
      'createAccount': 'Створити акаунт',
      'signOut': 'Вийти',
      'displayName': "Ім'я",
      'passwordMismatch': 'Паролі не збігаються',
      'fillAllFields': 'Будь ласка, заповніть всі поля',
      // Home
      'welcome': 'Вітаю! Чим я можу вам допомогти?',
      'hereAreCommands': 'Ось кілька команд',
      'chatgptHeader': 'ChatGPT',
      'chatgptDesc': 'Розумніший спосіб бути організованим та поінформованим з ChatGPT',
      'dalleHeader': 'Dall-E',
      'dalleDesc': 'Надихайтесь та будьте творчими з особистим помічником на основі Dall-E',
      'smartHeader': 'Розумний голосовий помічник',
      'smartDesc': 'Отримайте найкраще від голосового помічника на основі Dall-E та ChatGPT',
      'copiedToClipboard': 'Скопійовано до буфера обміну',
      'thinking': 'Думаю...',
      'typeMessage': 'Введіть повідомлення...',
      'listening': 'Слухаю...',
      'micNotAvailable': 'Мікрофон недоступний. Дозвольте доступ у налаштуваннях браузера.',
      'micNetworkError': 'Помилка розпізнавання мови (мережева помилка). Браузер не може підключитися до сервісу. Використовуйте текстовий ввід.',
      'transcribing': 'Розпізнаю...',
      'transcribeError': 'Не вдалося розпізнати мову. Спробуйте ще раз або введіть текст.',
      // Drawer
      'newChat': 'Новий чат',
      'history': 'Історія',
      'settings': 'Налаштування',
      'helpCenter': 'Центр допомоги',
      'profile': 'Профіль',
      'signInDrawer': 'Увійти',
      // History
      'historyTitle': 'Історія чатів',
      'noHistory': 'Поки що немає розмов.\nПочніть новий чат!',
      'deleteChat': 'Видалити чат',
      'today': 'Сьогодні',
      'yesterday': 'Вчора',
      // Settings
      'settingsTitle': 'Налаштування',
      'language': 'Мова застосунку',
      'english': 'Англійська',
      'ukrainian': 'Українська',
      // Profile
      'profileTitle': 'Мій профіль',
      'updateProfile': 'Оновити профіль',
      'profileUpdated': 'Профіль успішно оновлено',
      // Common
      'ok': 'OK',
      'cancel': 'Скасувати',
      'error': 'Помилка',
      'delete': 'Видалити',
      'save': 'Зберегти',
      'retry': 'Повторити',
      'confirmDelete': 'Ви впевнені, що хочете видалити цей чат?',
      'anErrorOccurred': 'Виникла помилка. Спробуйте ще раз.',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'uk'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
