import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class WhisperService {
  String get _apiKey => dotenv.env['OPENAI_API_KEY'] ?? '';

  void _log(String msg) => debugPrint('[Whisper] $msg');

  /// Sends [audioBytes] to the OpenAI Whisper API and returns the transcription.
  /// [languageCode] is the BCP-47 base code ('uk', 'en', …). When null or empty,
  /// Whisper auto-detects the language.
  /// [filename] tells the API which container format to expect ('audio.wav', 'audio.webm', …).
  Future<String?> transcribe(
    Uint8List audioBytes, {
    String? languageCode,
    String filename = 'audio.wav',
    String? prompt,
  }) async {
    _log('transcribe: ${audioBytes.length} bytes, lang=${languageCode ?? 'auto'}, file=$filename');
    if (_apiKey.isEmpty) {
      _log('transcribe: no API key');
      return null;
    }
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.openai.com/v1/audio/transcriptions'),
      );
      req.headers['Authorization'] = 'Bearer $_apiKey';
      req.fields['model'] = 'whisper-1';
      req.fields['response_format'] = 'json';
      req.fields['temperature'] = '0'; // maximum determinism
      if (languageCode != null && languageCode.isNotEmpty) {
        req.fields['language'] = languageCode;
      }
      if (prompt != null && prompt.isNotEmpty) {
        req.fields['prompt'] = prompt;
      }
      req.files.add(
        http.MultipartFile.fromBytes('file', audioBytes, filename: filename),
      );

      final streamed = await req.send();
      final body = await streamed.stream.bytesToString();
      _log('transcribe: status=${streamed.statusCode}');

      if (streamed.statusCode == 200) {
        final text = (jsonDecode(body)['text'] as String? ?? '').trim();
        _log('transcribe: "${text.substring(0, text.length.clamp(0, 100))}"');
        return text.isNotEmpty ? text : null;
      }
      _log('transcribe: error → $body');
      return null;
    } catch (e) {
      _log('transcribe: exception → $e');
      return null;
    }
  }
}
