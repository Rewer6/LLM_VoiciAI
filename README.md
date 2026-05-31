# VoiceGPT — Голосовий ШІ-асистент

> Flutter Windows-застосунок, що імітує мобільний інтерфейс для голосового спілкування з ChatGPT, генерації зображень через DALL-E та веб-пошуку в реальному часі.

---

## Автор

- **Яремко Юрій**: 
- **ФЕІ-45**: *(вкажіть групу)*
- **Хамар І.О**: *(вкажіть керівника)*

---

## Загальна інформація

- **Тип проєкту**: Desktop-застосунок (Windows), з інтерфейсом мобільного телефону
- **Мова програмування**: Dart
- **Фреймворк**: Flutter 3.x
- **Бекенд / хмарні сервіси**: Firebase (Auth, Firestore, Storage)
- **AI API**: OpenAI (GPT-4o-mini, Whisper, TTS, DALL-E / gpt-image-1)

---

## Опис функціоналу

- **Автентифікація** — реєстрація та вхід через email/пароль або Google-акаунт (Firebase Auth)
- **Голосовий ввід** — запис мовлення, конвертація в текст через OpenAI Whisper (STT)
- **Чат з GPT** — стрімінг відповідей від GPT-4o-mini у режимі реального часу
- **Озвучення відповідей** — синтез мовлення через OpenAI TTS (голос "nova") для укр. мови та flutter_tts для англ.
- **Генерація зображень** — DALL-E (gpt-image-1) з автоматичним покращенням промпту
- **Веб-пошук** — актуальна інформація через gpt-4o-mini-search-preview з посиланнями на джерела
- **Розумна класифікація** — автоматичне визначення типу запиту: чат, зображення або пошук
- **Збереження чатів** — вся переписка зберігається у Firestore, зображення — у Firebase Storage
- **Підтримка мов** — інтерфейс та відповіді Ukrainian / English
- **Історія чатів** — перегляд та видалення попередніх розмов
- **Профіль користувача** — перегляд даних акаунту та аватар
- **Налаштування** — вибір мови інтерфейсу, параметрів застосунку
- **Симулятор телефону** — вікно фіксованого розміру 422×872 px із кастомними рамками

---

## Структура ключових файлів

| Файл / Директорія | Призначення |
|---|---|
| `lib/main.dart` | Точка входу; ініціалізація Firebase, вікна, провайдерів |
| `lib/home_page.dart` | Головний екран чату (запис голосу, стрімінг, TTS, UI бульбашок) |
| `lib/firebase_options.dart` | Конфігурація Firebase (автогенерація FlutterFire CLI) |
| `lib/services/openai_service.dart` | GPT-4o-mini: chat, streaming, search, DALL-E, класифікація |
| `lib/services/whisper_service.dart` | Транскрипція аудіо через OpenAI Whisper API |
| `lib/services/openai_tts_service.dart` | Синтез мовлення OpenAI TTS |
| `lib/services/firestore_service.dart` | Збереження/завантаження чатів у Firestore |
| `lib/services/storage_service.dart` | Завантаження зображень у Firebase Storage |
| `lib/services/auth_service.dart` | Логін/реєстрація/Google через Firebase Auth |
| `lib/providers/auth_provider.dart` | State management автентифікації |
| `lib/providers/chat_provider.dart` | State management чату та повідомлень |
| `lib/providers/locale_provider.dart` | Перемикання мови інтерфейсу |
| `lib/screens/auth/login_screen.dart` | Екран входу |
| `lib/screens/auth/register_screen.dart` | Екран реєстрації |
| `lib/screens/history/history_screen.dart` | Список збережених чатів |
| `lib/screens/settings/settings_screen.dart` | Налаштування застосунку |
| `lib/screens/profile/profile_screen.dart` | Профіль користувача |
| `lib/widgets/phone_simulator.dart` | Обгортка-симулятор телефонного фрейму |
| `lib/pallete.dart` | Кольорова палітра та теми |
| `lib/l10n/` | Локалізаційні рядки (uk, en) |
| `assets/images/` | Зображення застосунку |
| `assets/fonts/` | Шрифт Cera Pro |
| `pubspec.yaml` | Залежності та assets |
| `.env` | **Секретний файл** — OpenAI API ключ |

---

## Як запустити проєкт "з нуля"

### Крок 1 — Встановлення Flutter SDK

1. Завантажте Flutter SDK для Windows з офіційного сайту:
   [https://docs.flutter.dev/get-started/install/windows/desktop](https://docs.flutter.dev/get-started/install/windows/desktop)

2. Розпакуйте у директорію без пробілів та кирилиці, наприклад:
   ```
   C:\flutter
   ```

3. Додайте `C:\flutter\bin` до змінної середовища `PATH`

4. Перевірте встановлення:
   ```bash
   flutter doctor
   ```
   Потрібно: Flutter SDK ✓, Visual Studio (C++ tools) ✓

5. Увімкніть підтримку Windows Desktop:
   ```bash
   flutter config --enable-windows-desktop
   ```

> **Важливо для Windows:** Якщо шлях до проєкту містить кириличні символи (наприклад, `Дипломна`), Flutter build може завершитися помилкою. Рекомендовано скопіювати проєкт у шлях без кирилиці, наприклад `C:\Projects\gpt_app`, або створити `junction`:
> ```powershell
> New-Item -ItemType Junction -Path "C:\Projects\gpt_app" -Target "D:\4курс\Дипломна\gpt_voice_assistant_app-master"
> cd C:\Projects\gpt_app
> flutter run -d windows
> ```

---

### Крок 2 — Встановлення Visual Studio (для Windows Desktop)

Flutter для Windows потребує **Visual Studio 2022** з компонентом **"Desktop development with C++"**.

1. Завантажте Visual Studio Community 2022 (безкоштовно):
   [https://visualstudio.microsoft.com/](https://visualstudio.microsoft.com/)

2. Під час встановлення оберіть **"Desktop development with C++"**

---

### Крок 3 — Налаштування Firebase

Проєкт вже містить готовий файл `lib/firebase_options.dart` із налаштованим Firebase-проєктом.

> Якщо ви хочете використовувати **власний Firebase-проєкт** (необов'язково):

1. Встановіть Firebase CLI:
   ```bash
   npm install -g firebase-tools
   firebase login
   ```

2. Встановіть FlutterFire CLI:
   ```bash
   dart pub global activate flutterfire_cli
   ```

3. Створіть проєкт на [https://console.firebase.google.com](https://console.firebase.google.com)

4. Підключіть Flutter-проєкт:
   ```bash
   flutterfire configure
   ```
   Це замінить `lib/firebase_options.dart` на ваш проєкт.

5. В Firebase Console увімкніть:
   - **Authentication** → Email/Password + Google
   - **Firestore Database** → створіть базу
   - **Storage** → увімкніть

> Правила Firestore (для розробки):
> ```
> rules_version = '2';
> service cloud.firestore {
>   match /databases/{database}/documents {
>     match /{document=**} {
>       allow read, write: if request.auth != null;
>     }
>   }
> }
> ```

---

### Крок 4 — Отримання OpenAI API ключа

1. Зареєструйтесь на [https://platform.openai.com](https://platform.openai.com)

2. Перейдіть до **API Keys** → **Create new secret key**

3. Скопіюйте ключ (він показується лише один раз)

4. Переконайтесь, що на акаунті є **кредити** (розділ Billing). Без балансу API не відповідатиме.

> Застосунок використовує:
> - `gpt-4o-mini` — для чату та класифікації запитів
> - `gpt-4o-mini-search-preview` — для веб-пошуку
> - `gpt-image-1` — для генерації зображень
> - `whisper-1` — для розпізнавання мовлення
> - OpenAI TTS (`tts-1`) — для озвучення відповідей

---

### Крок 5 — Створення `.env` файлу

Створіть файл `.env` у **кореневій директорії проєкту** (поруч із `pubspec.yaml`):


> **Без цього файлу застосунок не запуститься!**


---

### Крок 6 — Встановлення залежностей

У кореневій директорії проєкту виконайте:

```bash
flutter pub get
```

Команда завантажить всі необхідні пакети із pub.dev.

---

### Крок 7 — Запуск застосунку

```bash
flutter run -d windows
```

Або для збірки окремого exe-файлу:

```bash
flutter build windows --release
```

Готовий застосунок буде у:
```
build\windows\x64\runner\Release\gpt_voice_assistant_app.exe
```

---

## Інструкція для користувача

### Вхід в застосунок

1. **Реєстрація** — введіть email та пароль → кнопка "Зареєструватись"
2. **Вхід** — введіть email та пароль → кнопка "Увійти"
3. **Google** — кнопка "Увійти через Google" (потребує браузера)

---

### Головний екран (чат)

| Елемент | Дія |
|---|---|
| Кнопка мікрофона (синя) | Почати запис голосу |
| Кнопка стоп (червона, під час запису) | Зупинити запис та надіслати |
| Поле вводу тексту | Написати повідомлення вручну |
| Кнопка відправки (стрілка) | Надіслати текст |
| Довге натискання на повідомлення | Скопіювати текст |
| Кнопка "Копіювати" під відповіддю | Скопіювати відповідь асистента |

**Типи запитів (визначаються автоматично):**
- **Звичайне питання** → ChatGPT відповідає зі стрімінгом та озвученням
- **"Намалюй...", "Згенеруй зображення..."** → DALL-E генерує картинку
- **"Яка погода?", "Останні новини..."** → пошук в реальному часі з джерелами

---

### Бокове меню (ліве)

| Пункт | Призначення |
|---|---|
| Новий чат | Розпочати нову розмову |
| Історія | Переглянути/завантажити попередні чати |
| Профіль | Дані акаунту та аватар |
| Налаштування | Мова інтерфейсу (uk/en) |
| Вийти | Завершити сесію |

---

## Відомі проблеми та рішення

| Проблема | Рішення |
|---|---|
| `OPENAI_API_KEY` не знайдено | Перевірте наявність файлу `.env` у корені проєкту |
| API повертає 401 | Невірний або прострочений OpenAI ключ — перевірте в [platform.openai.com](https://platform.openai.com) |
| API повертає 429 | Перевищено ліміт запитів — зачекайте хвилину або поповніть баланс |
| Генерація зображень заблокована | Змініть формулювання запиту (OpenAI модерація) |
| Firebase: `PigeonUserDetails` помилка | Перевірте версію `firebase_auth` у `pubspec.yaml` |
| Мікрофон не працює | Перевірте дозволи для мікрофону у налаштуваннях Windows |
| Помилка CMake при збірці | Переконайтесь, що Visual Studio C++ tools встановлені |
| `flutter run` з кириличним шляхом | Скопіюйте проєкт у `C:\Projects\` або використайте junction |
| `flutter pub get` завершується з помилкою | Запустіть `flutter clean` і повторіть `flutter pub get` |
| Google Sign-In не відкриває браузер | Переконайтесь, що у Firebase Console додано SHA-1 відбиток |

---

## Використані технології та джерела

**Документація:**
- [Flutter — офіційна документація](https://docs.flutter.dev)
- [Firebase для Flutter](https://firebase.google.com/docs/flutter/setup)
- [OpenAI API Reference](https://platform.openai.com/docs/api-reference)
- [FlutterFire CLI](https://firebase.flutter.dev/docs/cli)

**Пакети (pub.dev):**
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`
- `provider` — state management
- `record` — запис аудіо
- `flutter_tts` — Text-to-Speech
- `audioplayers` — відтворення TTS аудіо
- `flutter_dotenv` — завантаження `.env` файлу
- `window_manager` — керування вікном Windows
- `flutter_markdown` — рендеринг Markdown у відповідях
- `animate_do` — анімації
- `google_sign_in` — Google автентифікація
- `http` — HTTP запити до OpenAI API
- `intl`, `flutter_localizations` — локалізація

---

## Скриншоти

*(Додайте зображення у папку `assets/screenshots/` та вкажіть їх тут)*

| Екран входу | Головний чат | Генерація зображення |
|---|---|---|
| *(screenshot)* | *(screenshot)* | *(screenshot)* |
