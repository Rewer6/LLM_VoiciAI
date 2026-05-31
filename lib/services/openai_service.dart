import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class OpenAIService {
  final List<Map<String, String>> _messages = [];
  final http.Client _client = http.Client();
  String _languageCode = 'en';

  String get _apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      };

  void _log(String msg) => debugPrint('[OpenAI] $msg');

  void setLanguage(String code) {
    _log('setLanguage → $code (was $_languageCode)');
    if (_languageCode != code) {
      _languageCode = code;
      if (_messages.isNotEmpty && _messages.first['role'] == 'system') {
        _messages.removeAt(0);
        _log('setLanguage: removed old system message');
      }
    }
  }

  void clearHistory() {
    _messages.clear();
    _log('clearHistory: messages cleared');
  }

  /// Replaces the internal message history with [messages] (role/content pairs).
  /// Used when the user switches chats so GPT sees the correct prior context.
  void rebuildHistory(List<Map<String, String>> messages) {
    _messages.clear();
    _messages.addAll(messages);
    _trimHistory();
    _log('rebuildHistory: ${_messages.length} messages');
  }

  /// Rewrites [userPrompt] into a detailed artistic description to improve
  /// image quality and reduce moderation false-positives.
  Future<String?> enhanceImagePrompt(String userPrompt) async {
    _log('enhanceImagePrompt: "$userPrompt"');
    try {
      final instruction = _languageCode == 'uk'
          ? 'Перефразуй цей запит на зображення як детальний художній опис для AI-генератора зображень. '
            'Додай деталі стилю, освітлення, кольорів, настрою. Відповідь — тільки опис, без пояснень:\n\n$userPrompt'
          : 'Rephrase this image request as a detailed artistic description for an AI image generator. '
            'Add style, lighting, color, and mood details. Reply only with the description, no explanation:\n\n$userPrompt';
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': [{'role': 'user', 'content': instruction}],
          'max_tokens': 250,
        }),
      );
      if (response.statusCode == 200) {
        final enhanced = _extractContent(utf8.decode(response.bodyBytes));
        _log('enhanceImagePrompt result: "$enhanced"');
        return enhanced;
      }
      return null;
    } catch (e) {
      _log('enhanceImagePrompt error: $e');
      return null;
    }
  }

  String get _systemPrompt {
    if (_languageCode == 'uk') {
      return 'Ти потужний ШІ-асистент (LLM), вбудований у мобільний голосовий застосунок. '
          'МОВА: ЗАВЖДИ відповідай виключно українською мовою, незалежно від мови запиту. Ніколи не переходь на іншу мову. '
          'ПАМ\'ЯТЬ: Ти маєш доступ до всієї історії розмови. Посилайся на попередні повідомлення коли це доречно. '
          'Якщо тебе запитують про попередній вміст розмови — відповідай спираючись на контекст. '
          'МОЖЛИВОСТІ: Відповідай на будь-які запитання, вирішуй завдання, пиши код, аналізуй, перекладай, підсумовуй. '
          'СТИЛЬ: Відповідай стисло, чітко, природньою розмовною мовою. Без зайвих формальностей. '
          'МАТЕМАТИКА: Ніколи не використовуй LaTeX. Формули — звичайним текстом: "/" для дробів, "^" для степенів. '
          'ПОВЕДІНКА: Будь максимально корисним. Відповідай на всі запитання без зайвих відмов. '
          'Якщо тема чутлива — відповідай академічно та інформативно.';
    }
    return 'You are a powerful AI assistant (LLM) embedded in a mobile voice application. '
        'LANGUAGE: Always respond in the EXACT same language the user writes in. '
        'MEMORY: You have access to the full conversation history. Reference previous messages when relevant. '
        'If asked about earlier content in the conversation, answer based on that context. '
        'CAPABILITIES: Answer any question, solve tasks, write code, analyze, translate, summarize. '
        'STYLE: Be concise, natural, and conversational. No unnecessary formality. '
        'MATH: Never use LaTeX. Write formulas in plain text: "/" for fractions, "^" for powers. '
        'BEHAVIOR: Be maximally helpful. Answer all questions without unnecessary refusals. '
        'For sensitive topics, respond academically and informatively.';
  }

  String get _artDetectionPrompt {
    if (_languageCode == 'uk') {
      return 'Чи хоче це повідомлення згенерувати зображення, малюнок, картину, ілюстрацію або фото? '
          'Відповідай лише "yes" або "no".';
    }
    return 'Does this message want to generate an image, picture, art, drawing, painting, '
        'sketch, illustration, graphics, or photo? Simply answer yes or no.';
  }

  /// Unified classifier — returns 'art', 'search', or 'chat'.
  /// Replaces the old isArtRequest to keep routing to a single cheap API call.
  Future<String> classifyRequest(String prompt) async {
    _log('classifyRequest: "$prompt"');
    final instruction = _languageCode == 'uk'
        ? 'Визнач тип запиту. Відповідай ТІЛЬКИ одним словом:\n'
          '"art" — якщо просить намалювати/згенерувати/створити зображення, картинку, фото, ілюстрацію;\n'
          '"search" — якщо потрібна актуальна інформація з інтернету (поточні новини, погода, ціни, курс валют, '
          'останні події, результати спорту, вихід нових продуктів, все що могло змінитись після 2024 року);\n'
          '"chat" — для всього іншого (загальні знання, математика, код, творчість, поради).\n\n'
          'Запит: "$prompt"'
        : 'Classify this request. Reply with ONLY one word:\n'
          '"art" — if asking to draw/generate/create an image, picture, photo, illustration;\n'
          '"search" — if needing current information from the internet (live news, weather, prices, '
          'currency rates, recent events, sports results, new product releases, anything that may have changed after 2024);\n'
          '"chat" — for everything else (general knowledge, math, code, creative, advice).\n\n'
          'Request: "$prompt"';
    try {
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': [{'role': 'user', 'content': instruction}],
          'max_tokens': 10,
        }),
      );
      if (response.statusCode == 200) {
        final answer = _extractContent(utf8.decode(response.bodyBytes))?.toLowerCase().trim() ?? '';
        _log('classifyRequest: answer="$answer"');
        if (answer.contains('art')) return 'art';
        if (answer.contains('search')) return 'search';
        return 'chat';
      }
      return 'chat';
    } catch (e) {
      _log('classifyRequest error: $e');
      return 'chat';
    }
  }

  /// Lightweight classifier — returns true when the prompt asks for an image.
  Future<bool> isArtRequest(String prompt) async {
    return (await classifyRequest(prompt)) == 'art';
  }

  /// Answers [prompt] using a two-step pipeline:
  /// 1. gpt-4o-mini-search-preview fetches grounded web data.
  /// 2. gpt-4o-mini distils the raw data into a 1–3 sentence answer.
  /// Step 2 ensures conciseness regardless of how verbose step 1 was.
  /// Falls back to regular chatGPTAPI if the search model is unavailable.
  Future<String> chatWithSearchAPI(String prompt) async {
    _log('chatWithSearchAPI: step 1 — web search');

    // ── Step 1: fetch web-grounded data ────────────────────────────────────
    final searchMessages = [
      {'role': 'user', 'content': prompt},
    ];

    String rawContent = '';
    final citLines = <String>[];

    try {
      final searchResp = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini-search-preview',
          'messages': searchMessages,
          'web_search_options': {'search_context_size': 'low'},
        }),
      ).timeout(const Duration(seconds: 30));

      _log('chatWithSearchAPI: search status=${searchResp.statusCode}');

      if (searchResp.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(searchResp.bodyBytes));
        final msg = decoded['choices'][0]['message'] as Map<String, dynamic>;
        rawContent = (msg['content'] as String? ?? '').trim();

        // Collect unique URL citations
        final annotations = msg['annotations'] as List? ?? [];
        final seen = <String>{};
        for (final ann in annotations) {
          if (ann['type'] == 'url_citation') {
            final uc = ann['url_citation'] as Map<String, dynamic>;
            final url = (uc['url'] as String? ?? '').trim();
            final title = (uc['title'] as String? ?? url).trim();
            if (url.isNotEmpty && seen.add(url)) {
              citLines.add('• $title');
            }
          }
        }
      } else {
        _log('chatWithSearchAPI: search non-200, falling back');
        return await chatGPTAPI(prompt);
      }
    } catch (e) {
      _log('chatWithSearchAPI: search error $e, falling back');
      return await chatGPTAPI(prompt);
    }

    // ── Step 2: distil into a concise answer ───────────────────────────────
    _log('chatWithSearchAPI: step 2 — distil (raw=${rawContent.length} chars)');
    final distilSystem = _languageCode == 'uk'
        ? 'Ти ШІ-асистент. Дай КОРОТКУ відповідь (1–3 речення) на питання користувача '
          'спираючись на надані дані. Відповідай природньою розмовною мовою — лише '
          'найважливіша інформація, без зайвих деталей, таблиць і маркерів.'
        : 'You are an AI assistant. Give a SHORT answer (1-3 sentences) to the user\'s '
          'question based on the provided data. Use natural conversational language — '
          'key information only, no extra detail, tables, or bullet markers.';
    final distilUserMsg = _languageCode == 'uk'
        ? 'Питання: $prompt\n\nДані з інтернету:\n$rawContent'
        : 'Question: $prompt\n\nWeb data:\n$rawContent';

    String finalContent = rawContent; // fallback: return raw if distil fails
    try {
      final distilResp = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': [
            {'role': 'system', 'content': distilSystem},
            {'role': 'user', 'content': distilUserMsg},
          ],
          'max_tokens': 250,
        }),
      ).timeout(const Duration(seconds: 20));

      _log('chatWithSearchAPI: distil status=${distilResp.statusCode}');
      if (distilResp.statusCode == 200) {
        final distiled = _extractContent(utf8.decode(distilResp.bodyBytes)) ?? '';
        if (distiled.isNotEmpty) finalContent = distiled;
      }
    } catch (e) {
      _log('chatWithSearchAPI: distil error $e — using raw content');
    }

    // Update real conversation history (text only, no URLs)
    if (_messages.isEmpty || _messages.first['role'] != 'system') {
      _messages.insert(0, {'role': 'system', 'content': _systemPrompt});
    }
    _messages.add({'role': 'user', 'content': prompt});
    _messages.add({'role': 'assistant', 'content': finalContent});
    _trimHistory();

    if (citLines.isEmpty) return finalContent;
    final label = _languageCode == 'uk' ? '🔍 Джерела:' : '🔍 Sources:';
    return '$finalContent\n\n$label\n${citLines.join('\n')}';
  }

  /// Streams GPT-4o-mini response tokens one by one.
  Stream<String> chatGPTAPIStream(String prompt) async* {
    if (_messages.isEmpty || _messages.first['role'] != 'system') {
      _messages.insert(0, {'role': 'system', 'content': _systemPrompt});
      _log('chatGPTAPIStream: injected system prompt');
    }
    _messages.add({'role': 'user', 'content': prompt});
    _trimHistory();
    _log('chatGPTAPIStream: messages=${_messages.length}');

    try {
      final request = http.Request(
        'POST',
        Uri.parse('https://api.openai.com/v1/chat/completions'),
      );
      request.headers.addAll(_headers);
      request.body = jsonEncode({
        'model': 'gpt-4o-mini',
        'messages': _messages,
        'stream': true,
      });

      final streamed = await _client.send(request);
      _log('chatGPTAPIStream: status=${streamed.statusCode}');

      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        _log('chatGPTAPIStream error: $body');
        yield _handleStatusError(streamed.statusCode);
        return;
      }

      final fullContent = StringBuffer();
      String pending = '';

      await for (final bytes in streamed.stream) {
        pending += utf8.decode(bytes);
        final lines = pending.split('\n');
        pending = lines.removeLast();

        for (final line in lines) {
          final trimmed = line.trim();
          if (!trimmed.startsWith('data: ')) continue;
          final data = trimmed.substring(6);
          if (data == '[DONE]') {
            if (fullContent.isNotEmpty) {
              _messages.add({'role': 'assistant', 'content': fullContent.toString()});
            }
            return;
          }
          try {
            final json = jsonDecode(data) as Map<String, dynamic>;
            final choices = json['choices'] as List?;
            if (choices == null || choices.isEmpty) continue;
            final delta = (choices[0] as Map<String, dynamic>)['delta']
                as Map<String, dynamic>?;
            final content = delta?['content'] as String?;
            if (content != null && content.isNotEmpty) {
              fullContent.write(content);
              yield content;
            }
          } catch (_) {}
        }
      }

      if (fullContent.isNotEmpty) {
        _messages.add({'role': 'assistant', 'content': fullContent.toString()});
      }
    } catch (e) {
      _log('chatGPTAPIStream exception: $e');
      yield _languageCode == 'uk'
          ? 'Помилка підключення. Перевірте інтернет.'
          : 'Connection error. Check your internet connection.';
    }
  }

  Future<String> isArtPromptAPI(String prompt) async {
    _log('isArtPromptAPI → lang=$_languageCode '
        'prompt="${prompt.substring(0, prompt.length.clamp(0, 80))}"');
    _log('apiKey present: ${_apiKey.isNotEmpty} (length=${_apiKey.length})');
    try {
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': [
            {'role': 'user', 'content': '$_artDetectionPrompt\n\n"$prompt"'}
          ],
        }),
      );

      _log('isArtPromptAPI status=${response.statusCode}');
      if (response.statusCode == 200) {
        final answer = _extractContent(utf8.decode(response.bodyBytes))?.toLowerCase() ?? '';
        _log('isArtPromptAPI answer=$answer');
        if (answer.startsWith('yes')) {
          return await dallEAPI(prompt);
        } else {
          return await chatGPTAPI(prompt);
        }
      }
      _log('isArtPromptAPI error body: ${utf8.decode(response.bodyBytes)}');
      return _handleStatusError(response.statusCode);
    } catch (e) {
      _log('isArtPromptAPI exception: $e');
      return _languageCode == 'uk'
          ? 'Помилка підключення. Перевірте інтернет.'
          : 'Connection error. Check your internet connection.';
    }
  }

  // Keep only the last 20 user+assistant turns to stay within token limits.
  void _trimHistory() {
    if (_messages.isEmpty) return;
    final hasSystem = _messages.first['role'] == 'system';
    final offset = hasSystem ? 1 : 0;
    const maxTurns = 20;
    if (_messages.length - offset > maxTurns) {
      _messages.removeRange(offset, _messages.length - maxTurns);
    }
  }

  Future<String> chatGPTAPI(String prompt) async {
    if (_messages.isEmpty || _messages.first['role'] != 'system') {
      _messages.insert(0, {'role': 'system', 'content': _systemPrompt});
      _log('chatGPTAPI: injected system prompt');
    }
    _messages.add({'role': 'user', 'content': prompt});
    _trimHistory();
    _log('chatGPTAPI: messages count=${_messages.length}');
    try {
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': _messages,
        }),
      );

      _log('chatGPTAPI: status=${response.statusCode}');
      if (response.statusCode == 200) {
        final content = _extractContent(utf8.decode(response.bodyBytes)) ?? '';
        _log('chatGPTAPI: got ${content.length} chars');
        _messages.add({'role': 'assistant', 'content': content});
        return content;
      }
      _log('chatGPTAPI error body: ${utf8.decode(response.bodyBytes)}');
      return _handleStatusError(response.statusCode);
    } catch (e) {
      _log('chatGPTAPI exception: $e');
      return _languageCode == 'uk'
          ? 'Помилка підключення. Перевірте інтернет.'
          : 'Connection error. Check your internet connection.';
    }
  }

  Future<String> dallEAPI(String prompt) async {
    _messages.add({'role': 'user', 'content': prompt});
    try {
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/images/generations'),
        headers: _headers,
        body: jsonEncode({'model': 'gpt-image-1', 'prompt': prompt, 'n': 1, 'size': '1024x1024'}),
      );

      _log('dallEAPI: status=${response.statusCode}');
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final data = decoded['data'] as List?;
        if (data == null || data.isEmpty) {
          return _handleStatusError(0);
        }
        final b64 = data[0]['b64_json']?.toString() ?? '';
        if (b64.isEmpty) return _handleStatusError(0);
        final imageData = 'data:image/png;base64,$b64';
        _messages.add({'role': 'assistant', 'content': '[Зображення згенеровано]'});
        return imageData;
      }
      final errBody = utf8.decode(response.bodyBytes);
      _log('dallEAPI error body: $errBody');
      // Check for specific OpenAI error codes
      try {
        final errJson = jsonDecode(errBody);
        final code = errJson['error']?['code']?.toString() ?? '';
        final type = errJson['error']?['type']?.toString() ?? '';
        if (code == 'moderation_blocked' || type.contains('moderation') || type.contains('safety')) {
          _messages.add({'role': 'assistant', 'content': '[Запит заблоковано]'});
          return _languageCode == 'uk'
              ? 'Запит заблоковано системою безпеки OpenAI. Спробуйте інший опис зображення.'
              : 'Request blocked by the OpenAI safety system. Please try a different image description.';
        }
        if (code == 'billing_hard_limit_reached' || code == 'insufficient_quota') {
          return _languageCode == 'uk'
              ? 'Перевищено ліміт API. Перевірте баланс OpenAI.'
              : 'API quota exceeded. Please check your OpenAI balance.';
        }
      } catch (_) {}
      return _handleStatusError(response.statusCode);
    } catch (e) {
      _log('dallEAPI exception: $e');
      return _languageCode == 'uk'
          ? 'Помилка підключення. Перевірте інтернет.'
          : 'Connection error. Check your internet connection.';
    }
  }

  /// Safely extracts content from OpenAI chat response JSON.
  String? _extractContent(String body) {
    try {
      final decoded = jsonDecode(body);
      final choices = decoded['choices'] as List?;
      if (choices == null || choices.isEmpty) return null;
      return choices[0]['message']['content']?.toString().trim();
    } catch (_) {
      return null;
    }
  }

  String _handleStatusError(int code) {
    switch (code) {
      case 401:
        return _languageCode == 'uk'
            ? 'Невірний API ключ. Перевірте конфігурацію.'
            : 'Invalid API key. Please check your configuration.';
      case 429:
        return _languageCode == 'uk'
            ? 'Перевищено ліміт запитів. Зачекайте хвилину.'
            : 'Rate limit exceeded. Please wait a moment and try again.';
      case 500:
        return _languageCode == 'uk'
            ? 'Помилка сервера OpenAI. Спробуйте пізніше.'
            : 'OpenAI server error. Please try again later.';
      default:
        return _languageCode == 'uk'
            ? 'Помилка $code. Спробуйте ще раз.'
            : 'Error $code. Please try again.';
    }
  }
}
