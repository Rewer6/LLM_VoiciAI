import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class OpenAITtsService {
  final http.Client _client = http.Client();

  String get _apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';

  void _log(String msg) => debugPrint('[TTS-AI] $msg');

  /// Synthesizes [text] and returns raw MP3 bytes, or null on failure.
  /// [voice] options: nova, shimmer, alloy, echo, fable, onyx
  Future<Uint8List?> synthesize(String text, {String voice = 'nova'}) async {
    if (_apiKey.isEmpty || text.trim().isEmpty) return null;

    final input =
        text.length > 4096 ? text.substring(0, 4096) : text;
    _log('synthesize: ${input.length} chars, voice=$voice');

    try {
      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/audio/speech'),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'tts-1',
          'input': input,
          'voice': voice,
          'response_format': 'mp3',
        }),
      );

      _log('synthesize: status=${response.statusCode}');
      if (response.statusCode == 200) return response.bodyBytes;
      _log('synthesize error: ${utf8.decode(response.bodyBytes)}');
      return null;
    } catch (e) {
      _log('synthesize exception: $e');
      return null;
    }
  }
}
