import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:animate_do/animate_do.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:gpt_voice_assistant_app/feature_box.dart';
import 'package:gpt_voice_assistant_app/l10n/app_localizations.dart';
import 'package:gpt_voice_assistant_app/menu_drawer.dart';
import 'package:gpt_voice_assistant_app/providers/locale_provider.dart';
import 'package:gpt_voice_assistant_app/services/openai_service.dart';
import 'package:gpt_voice_assistant_app/services/openai_tts_service.dart';
import 'package:gpt_voice_assistant_app/services/storage_service.dart';
import 'package:gpt_voice_assistant_app/services/whisper_service.dart';
import 'package:gpt_voice_assistant_app/pallete.dart';
import 'package:gpt_voice_assistant_app/providers/chat_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

void _log(String msg) => debugPrint('[VoiceGPT] $msg');

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final FlutterTts _flutterTts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final OpenAITtsService _openAiTts = OpenAITtsService();
  final AudioRecorder _recorder = AudioRecorder();
  final OpenAIService _openAIService = OpenAIService();
  final WhisperService _whisperService = WhisperService();
  final StorageService _storageService = StorageService();
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _textFocus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();

  bool _isListening = false;
  bool _isTranscribing = false;
  bool _ttsUkAvailable = false;
  bool _scrollPending = false;
  final List<int> _audioChunks = [];
  final List<Future<Uint8List?>> _ttsFutures = [];
  bool _ttsChainActive = false;
  String _streamSentenceBuf = '';
  int _ttsGeneration = 0;
  Completer<void>? _firstAudioCompleter;
  final StringBuffer _pendingDisplay = StringBuffer();
  bool _waitingForAudio = false;
  StreamSubscription<Uint8List>? _recordSub;
  Timer? _amplitudeTimer;
  Completer<void>? _recordingCompleter;
  DateTime? _recordingStart;
  final ValueNotifier<List<double>> _amplitudeNotifier =
      ValueNotifier(List.filled(14, 0.0));
  // Tracks which chatId OpenAIService currently has history for.
  // When the user switches chats we rebuild the GPT context from Firestore.
  String? _openAiChatId;

  @override
  void initState() {
    super.initState();
    _initTts();
    // Always start with a fresh chat on login
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().startNewChat();
    });
  }

  Future<void> _initTts() async {
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      await _flutterTts.setSharedInstance(true);
    }
    await _flutterTts.awaitSpeakCompletion(true);
    try {
      final langs = await _flutterTts.getLanguages as List?;
      if (langs != null) {
        _ttsUkAvailable = langs.any((l) => l.toString().toLowerCase().startsWith('uk'));
      }
    } catch (e) {
      _log('TTS: getLanguages error → $e');
    }
  }

  Future<void> _configureTts(String languageCode) async {
    final lang = (languageCode == 'uk' && _ttsUkAvailable) ? 'uk-UA' : 'en-US';
    try {
      await _flutterTts.setLanguage(lang);
      await _flutterTts.setSpeechRate(0.9);
    } catch (e) {
      _log('TTS: error → $e');
    }
  }

  Future<void> _toggleListening(String languageCode) async {
    if (_isListening) {
      await _stopRecording(languageCode, send: false);
    } else if (!_isTranscribing) {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).micNotAvailable),
          backgroundColor: Pallete.surfaceElevated,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 4),
        ));
      }
      return;
    }

    _audioChunks.clear();
    _recordingCompleter = Completer<void>();
    _recordingStart = DateTime.now();

    try {
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));

      _recordSub = stream.listen(
        (data) => _audioChunks.addAll(data),
        onDone: () {
          if (!(_recordingCompleter?.isCompleted ?? true)) {
            _recordingCompleter!.complete();
          }
        },
        onError: (e) {
          _log('REC: stream error → $e');
          if (!(_recordingCompleter?.isCompleted ?? true)) {
            _recordingCompleter!.complete();
          }
        },
        cancelOnError: false,
      );

      _amplitudeTimer = Timer.periodic(const Duration(milliseconds: 80), (_) async {
        if (!_isListening) return;
        try {
          final amp = await _recorder.getAmplitude();
          final normalized = ((amp.current + 60) / 60).clamp(0.0, 1.0);
          final prev = _amplitudeNotifier.value;
          _amplitudeNotifier.value = [...prev.sublist(1), normalized];
        } catch (_) {}
      });

      if (mounted) {
        _textCtrl.clear();
        setState(() => _isListening = true);
      }
    } catch (e) {
      _log('REC: startStream error → $e');
      _recordingCompleter?.complete();
      _recordingCompleter = null;
    }
  }

  Future<void> _stopRecording(String languageCode, {bool send = true}) async {
    final durationSeconds = _recordingStart == null
        ? 0
        : DateTime.now().difference(_recordingStart!).inSeconds;
    _recordingStart = null;

    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;
    _amplitudeNotifier.value = List.filled(14, 0.0);
    if (mounted) setState(() => _isListening = false);

    try {
      await _recorder.stop();
    } catch (e) {
      _log('REC: stop error → $e');
    }

    if (_recordingCompleter != null && !_recordingCompleter!.isCompleted) {
      await _recordingCompleter!.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () => _log('REC: flush timeout'),
      );
    }
    _recordSub = null;
    _recordingCompleter = null;

    final chunks = List<int>.from(_audioChunks);
    _audioChunks.clear();

    if (chunks.isEmpty || !mounted) return;

    setState(() => _isTranscribing = true);

    final audioBytes = _buildWav(chunks);
    final whisperPrompt = languageCode == 'uk'
        ? 'Голосовий ШІ-асистент. Запитання та команди: '
          'намалюй зображення, згенеруй картинку, розкажи про, поясни, що таке, '
          'яка різниця між, як працює, допоможи мені, знайди інформацію, підсумуй, '
          'переклади, напиши код, виправ помилку, ChatGPT, штучний інтелект, OpenAI, '
          'Привіт, будь ласка, дякую, так, ні.'
        : 'Voice AI assistant. Questions and commands: '
          'draw an image, generate a picture, tell me about, explain, what is, '
          'what is the difference, how does it work, help me, find information, '
          'summarize, translate, write code, fix the bug, ChatGPT, '
          'artificial intelligence, OpenAI, Hello, please, thank you, yes, no.';

    final transcription = await _whisperService.transcribe(
      audioBytes,
      filename: 'audio.wav',
      languageCode: languageCode,
      prompt: whisperPrompt,
    );

    if (!mounted) return;
    setState(() => _isTranscribing = false);

    if (transcription == null || transcription.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).transcribeError),
        backgroundColor: Colors.orange.shade800,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ));
      return;
    }

    if (!send) {
      // Just put transcription in the text field for editing
      _textCtrl.text = transcription;
      _textCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: transcription.length),
      );
      _textFocus.requestFocus();
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final chatProvider = context.read<ChatProvider>();
    await chatProvider.addMessage(
      uid: uid,
      role: 'user',
      content: transcription,
      type: 'audio',
      audioDurationSeconds: durationSeconds,
    );
    _scrollToBottom();

    final detectedLang = _containsCyrillic(transcription) ? 'uk' : languageCode;
    _processWithGPT(transcription, detectedLang, uid: uid, chatProvider: chatProvider);
  }

  static Uint8List _buildWav(List<int> pcm16le,
      {int sampleRate = 16000, int channels = 1}) {
    const bitsPerSample = 16;
    final dataSize = pcm16le.length;
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final buf = ByteData(44 + dataSize);
    var o = 0;
    void str(String s) { for (final c in s.codeUnits) { buf.setUint8(o++, c); } }
    void u32(int v) { buf.setUint32(o, v, Endian.little); o += 4; }
    void u16(int v) { buf.setUint16(o, v, Endian.little); o += 2; }
    str('RIFF'); u32(36 + dataSize); str('WAVE');
    str('fmt '); u32(16); u16(1); u16(channels);
    u32(sampleRate); u32(byteRate); u16(blockAlign); u16(bitsPerSample);
    str('data'); u32(dataSize);
    for (var i = 0; i < pcm16le.length; i++) { buf.setUint8(44 + i, pcm16le[i]); }
    return buf.buffer.asUint8List();
  }

  static bool _containsCyrillic(String text) =>
      text.runes.any((r) => r >= 0x0400 && r <= 0x04FF);

  /// Converts ChatProvider messages to the role/content maps GPT expects.
  /// Images are replaced with a placeholder — their base64/URL is too large for context.
  static List<Map<String, String>> _toOpenAIHistory(List<ChatMessage> msgs) {
    final result = <Map<String, String>>[];
    for (final msg in msgs) {
      final content = msg.type == 'image' ? '[Зображення згенеровано]' : msg.content;
      if (content.isEmpty) continue;
      result.add({'role': msg.role, 'content': content});
    }
    return result;
  }

  void _processWithGPT(
    String text,
    String languageCode, {
    required String uid,
    required ChatProvider chatProvider,
  }) async {
    if (!mounted) return;
    _log('GPT: "$text" lang=$languageCode');
    _openAIService.setLanguage(languageCode);
    _stopAllSpeech();

    // Sync GPT context when the user switches chats.
    // Skip the last user message — it will be added by chatGPTAPIStream / dallEAPI.
    final currentChatId = chatProvider.currentChatId;
    if (currentChatId != _openAiChatId) {
      _openAiChatId = currentChatId;
      final allMsgs = chatProvider.messages.toList();
      final historyMsgs = (allMsgs.isNotEmpty && allMsgs.last.role == 'user')
          ? allMsgs.sublist(0, allMsgs.length - 1)
          : allMsgs;
      _openAIService.rebuildHistory(_toOpenAIHistory(historyMsgs));
    }

    try {
      final requestType = await _openAIService.classifyRequest(text);
      if (!mounted) return;

      if (requestType == 'art') {
        chatProvider.setLoading(true);
        // Enhance the prompt for better image quality and lower moderation risk
        final enhanced = await _openAIService.enhanceImagePrompt(text) ?? text;
        if (!mounted) return;
        final imageData = await _openAIService.dallEAPI(enhanced);
        if (!mounted) return;
        chatProvider.setLoading(false);

        if (imageData.startsWith('data:image')) {
          final b64 = imageData.split(',').last;
          final storageUrl = await _storageService.uploadBase64Image(b64, uid);
          if (!mounted) return;
          if (storageUrl != null) {
            await chatProvider.addMessage(
              uid: uid,
              role: 'assistant',
              content: storageUrl,
              type: 'image',
            );
          } else {
            chatProvider.addLocalMessage(
              role: 'assistant',
              content: imageData,
              type: 'image',
            );
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Зображення згенеровано, але не збережено в хмарі'),
              behavior: SnackBarBehavior.floating,
            ));
          }
        } else {
          await chatProvider.addMessage(
            uid: uid,
            role: 'assistant',
            content: imageData,
            type: 'text',
          );
        }
        _scrollToBottom();
      } else if (requestType == 'search') {
        chatProvider.setLoading(true);
        final result = await _openAIService.chatWithSearchAPI(text);
        if (!mounted) return;
        chatProvider.setLoading(false);

        await chatProvider.addMessage(
          uid: uid,
          role: 'assistant',
          content: result,
          type: 'text',
        );
        _scrollToBottom();

        // Speak only the answer part, not the sources list
        final ttsContent = result.split('\n\n🔍').first;
        _queueTextForTts(ttsContent, languageCode);
      } else {
        chatProvider.beginStreamingMessage();
        _scrollToBottom();

        final useOpenAiTts = languageCode == 'uk';
        if (useOpenAiTts) {
          _streamSentenceBuf = '';
          _pendingDisplay.clear();
          _waitingForAudio = true;
          _firstAudioCompleter = Completer<void>();
        }

        String fullText = '';
        await for (final token in _openAIService.chatGPTAPIStream(text)) {
          if (!mounted) return;
          fullText += token;

          // When first audio starts, flush all buffered text at once
          if (_waitingForAudio && (_firstAudioCompleter?.isCompleted ?? false)) {
            _waitingForAudio = false;
            final pending = _pendingDisplay.toString();
            _pendingDisplay.clear();
            if (pending.isNotEmpty) {
              chatProvider.appendStreamToken(pending);
              _scrollToBottom();
            }
          }

          if (_waitingForAudio) {
            _pendingDisplay.write(token);
          } else {
            chatProvider.appendStreamToken(token);
            _scrollToBottom();
          }

          if (useOpenAiTts) {
            _streamSentenceBuf += token;
            final idx = _lastSentenceEnd(_streamSentenceBuf);
            if (idx >= 0) {
              final sentence = _streamSentenceBuf.substring(0, idx + 1);
              _streamSentenceBuf = _streamSentenceBuf.substring(idx + 1);
              _processSentenceForTts(sentence);
            }
          }
        }

        if (!mounted) return;

        // GPT finished — flush any remaining buffered text (e.g. TTS failed/short response)
        if (_waitingForAudio) {
          _waitingForAudio = false;
          final pending = _pendingDisplay.toString();
          _pendingDisplay.clear();
          if (pending.isNotEmpty) {
            chatProvider.appendStreamToken(pending);
            _scrollToBottom();
          }
          if (!(_firstAudioCompleter?.isCompleted ?? true)) {
            _firstAudioCompleter!.complete();
          }
        }

        await chatProvider.finishStreamingMessage(uid);

        if (useOpenAiTts) {
          if (_streamSentenceBuf.trim().isNotEmpty) {
            _processSentenceForTts(_streamSentenceBuf);
            _streamSentenceBuf = '';
          }
        } else if (fullText.isNotEmpty) {
          _configureTts('en').then((_) => _flutterTts.speak(fullText));
        }
      }
    } catch (e) {
      _log('GPT: error → $e');
      if (mounted) chatProvider.setLoading(false);
    }
  }

  void _sendTextMessage(String text, String languageCode) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _textCtrl.clear();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final chatProvider = context.read<ChatProvider>();
    chatProvider.addMessage(uid: uid, role: 'user', content: trimmed, type: 'text');
    _scrollToBottom();
    _processWithGPT(trimmed, languageCode, uid: uid, chatProvider: chatProvider);
  }

  void _stopAllSpeech() {
    _ttsGeneration++;
    _ttsFutures.clear();
    _ttsChainActive = false;
    _streamSentenceBuf = '';
    _waitingForAudio = false;
    _pendingDisplay.clear();
    if (!(_firstAudioCompleter?.isCompleted ?? true)) {
      _firstAudioCompleter!.complete();
    }
    _firstAudioCompleter = null;
    _flutterTts.stop();
    _audioPlayer.stop();
  }

  static String _cleanTextForTts(String text) {
    var s = text;
    // Strip emoji Unicode ranges — display in chat but not spoken
    s = s.replaceAll(
      RegExp(r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE00}-\u{FE0F}\u{2300}-\u{23FF}\u{2B00}-\u{2BFF}]', unicode: true),
      '',
    );
    // Markdown code blocks
    s = s.replaceAll(RegExp(r'```[\s\S]*?```'), '');
    // Inline code
    s = s.replaceAll(RegExp(r'`[^`]*`'), '');
    // Links [text](url) → text
    s = s.replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!);
    // Bare URLs
    s = s.replaceAll(RegExp(r'https?://\S+'), '');
    // Markdown headers (## Title → Title)
    s = s.replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '');
    // Bold/italic markers
    s = s.replaceAll(RegExp(r'\*{1,3}'), '').replaceAll(RegExp(r'_{1,3}'), '');
    // Bullet/list markers
    s = s.replaceAll(RegExp(r'^[\-\*•]\s+', multiLine: true), '');
    s = s.replaceAll(RegExp(r'^\d+\.\s+', multiLine: true), '');
    // Blockquotes and horizontal rules
    s = s.replaceAll(RegExp(r'^>\s*', multiLine: true), '');
    s = s.replaceAll(RegExp(r'^[-=]{3,}\s*$', multiLine: true), '');
    // LaTeX: \frac{a}{b} → a/b
    s = s.replaceAll(r'\(', '').replaceAll(r'\)', '').replaceAll(r'\[', '').replaceAll(r'\]', '');
    s = s.replaceAllMapped(
      RegExp(r'\\frac\{([^}]*)\}\{([^}]*)\}'),
      (m) => '${m[1]}/${m[2]}',
    );
    // Remove remaining LaTeX commands (\sum, \alpha, etc.)
    s = s.replaceAll(RegExp(r'\\[a-zA-Z]+'), '');
    // Remove stray curly braces
    s = s.replaceAll('{', '').replaceAll('}', '');
    return s.trim();
  }

  void _processSentenceForTts(String sentence) {
    final trimmed = _cleanTextForTts(sentence.trim());
    if (trimmed.length < 5) return; // Skip tiny or empty fragments
    _ttsFutures.add(_openAiTts.synthesize(trimmed, voice: 'nova'));
    _drainTtsChain();
  }

  /// Splits [text] into natural sentences and queues each for TTS.
  /// Used for non-streaming responses (search results, etc.).
  void _queueTextForTts(String text, String languageCode) {
    if (text.trim().isEmpty) return;
    if (languageCode == 'uk') {
      // Queue via OpenAI TTS (same pipeline as streaming chat)
      // Use _firstSentenceEnd (forward search) to correctly split one sentence at a time.
      String buf = text.trim();
      while (buf.isNotEmpty) {
        final idx = _firstSentenceEnd(buf);
        if (idx >= 0) {
          _processSentenceForTts(buf.substring(0, idx + 1));
          buf = buf.substring(idx + 1).trim();
        } else {
          _processSentenceForTts(buf);
          break;
        }
      }
    } else {
      // English: use flutter_tts
      _configureTts(languageCode).then((_) => _flutterTts.speak(text));
    }
  }

  Future<void> _drainTtsChain() async {
    if (_ttsChainActive) return;
    _ttsChainActive = true;
    final myGen = _ttsGeneration;
    while (_ttsFutures.isNotEmpty && _ttsGeneration == myGen && mounted) {
      final future = _ttsFutures.removeAt(0);
      try {
        final bytes = await future.timeout(const Duration(seconds: 20));
        if (bytes == null || _ttsGeneration != myGen || !mounted) continue;
        await _audioPlayer.play(BytesSource(bytes));
        // Signal first audio started → release buffered text
        if (!(_firstAudioCompleter?.isCompleted ?? true)) {
          _firstAudioCompleter!.complete();
        }
        try {
          await _audioPlayer.onPlayerComplete.first
              .timeout(const Duration(seconds: 30));
        } on TimeoutException catch (_) {}
      } catch (e) {
        _log('TTS drain: $e');
      }
    }
    if (_ttsGeneration == myGen) _ttsChainActive = false;
  }

  static int _lastSentenceEnd(String s) {
    for (int i = s.length - 1; i >= 0; i--) {
      final c = s[i];
      if (c == '.' || c == '!' || c == '?' || c == '\n') return i;
    }
    return -1;
  }

  // Forward search — finds the first sentence-ending character.
  // Used by _queueTextForTts to correctly split one sentence at a time.
  static int _firstSentenceEnd(String s) {
    for (int i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '.' || c == '!' || c == '?' || c == '\n') return i;
    }
    return -1;
  }

  void _scrollToBottom() {
    if (_scrollPending) return;
    _scrollPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollPending = false;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _stopAllSpeech();
    _recordSub?.cancel();
    _amplitudeTimer?.cancel();
    _amplitudeNotifier.dispose();
    _recorder.dispose();
    _audioPlayer.dispose();
    _textCtrl.dispose();
    _textFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final languageCode = context.watch<LocaleProvider>().locale.languageCode;
    final chatProvider = context.watch<ChatProvider>();
    final messages = chatProvider.messages;
    final isLoading = chatProvider.isLoading;
    final isStreaming = chatProvider.isStreaming;
    final isBusy = isLoading || _isTranscribing || isStreaming;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Pallete.backgroundColor,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Pallete.backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        leading: IconButton(
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: const Icon(Icons.menu_rounded, color: Pallete.menuColor, size: 22),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                gradient: Pallete.primaryGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 8),
            Text(
              loc.appTitle,
              style: const TextStyle(
                color: Pallete.mainFontColor,
                fontFamily: 'Cera Pro',
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: const [SizedBox(width: 48)],
      ),
      drawer: const SafeArea(child: MenuDrawer()),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty && !isLoading && !isStreaming
                ? _WelcomeView(loc: loc)
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                    itemCount: messages.length + (isLoading ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == messages.length) return const _TypingBubble();
                      final isLastStreaming = isStreaming && i == messages.length - 1;
                      return _MessageBubble(
                        message: messages[i],
                        isStreaming: isLastStreaming,
                      );
                    },
                  ),
          ),
          _InputBar(
            controller: _textCtrl,
            focusNode: _textFocus,
            isListening: _isListening,
            isTranscribing: _isTranscribing,
            isBusy: isBusy,
            languageCode: languageCode,
            amplitudeNotifier: _amplitudeNotifier,
            onSend: _isListening
                ? () => _stopRecording(languageCode, send: true)
                : (isBusy ? null : () => _sendTextMessage(_textCtrl.text, languageCode)),
            onMicTap: (isBusy && !_isListening)
                ? null
                : () => _toggleListening(languageCode),
          ),
        ],
      ),
    );
  }
}

// ─── Welcome screen ────────────────────────────────────────────────────────

class _WelcomeView extends StatelessWidget {
  final AppLocalizations loc;
  const _WelcomeView({required this.loc});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          const SizedBox(height: 28),

          // AI orb
          ElasticIn(
            delay: const Duration(milliseconds: 100),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Pallete.primaryLight, Pallete.primaryColor],
                  radius: 0.85,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Pallete.primaryColor.withValues(alpha: 0.45),
                    blurRadius: 36,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const Icon(Icons.auto_awesome, color: Colors.white, size: 40),
            ),
          ),

          const SizedBox(height: 20),

          // Title
          FadeInDown(
            delay: const Duration(milliseconds: 300),
            child: Text(
              loc.welcome,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Pallete.mainFontColor,
                fontFamily: 'Cera Pro',
                fontWeight: FontWeight.bold,
                fontSize: 20,
                height: 1.4,
              ),
            ),
          ),

          const SizedBox(height: 8),

          FadeInDown(
            delay: const Duration(milliseconds: 400),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                loc.hereAreCommands,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Pallete.secondaryText,
                  fontFamily: 'Cera Pro',
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          FadeInUp(
            delay: const Duration(milliseconds: 500),
            child: FeatureBox(
              icon: Icons.auto_awesome_outlined,
              iconColor: Pallete.primaryColor,
              headerText: loc.chatgptHeader,
              descriptionText: loc.chatgptDesc,
            ),
          ),
          FadeInUp(
            delay: const Duration(milliseconds: 600),
            child: FeatureBox(
              icon: Icons.image_search_rounded,
              iconColor: const Color(0xFFFF6B9D),
              headerText: loc.dalleHeader,
              descriptionText: loc.dalleDesc,
            ),
          ),
          FadeInUp(
            delay: const Duration(milliseconds: 700),
            child: FeatureBox(
              icon: Icons.psychology_outlined,
              iconColor: const Color(0xFF06D6A0),
              headerText: loc.smartHeader,
              descriptionText: loc.smartDesc,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Message bubble ────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isStreaming;
  const _MessageBubble({required this.message, this.isStreaming = false});

  bool get _isUser => message.role == 'user';

  static const _wavePattern = [0.4, 0.7, 0.5, 1.0, 0.6, 0.8, 0.3, 0.9, 0.5, 0.7, 0.4, 0.6];

  @override
  Widget build(BuildContext context) {
    final showCopyButton = !_isUser &&
        message.type == 'text' &&
        message.content.isNotEmpty &&
        !isStreaming;

    return Padding(
      padding: EdgeInsets.only(
        left: _isUser ? 52 : 0,
        right: _isUser ? 0 : 52,
        top: 3,
        bottom: 3,
      ),
      child: Align(
        alignment: _isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onLongPress: () {
                if (message.type == 'text' || message.type == 'audio') {
                  Clipboard.setData(ClipboardData(text: message.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Скопійовано'),
                      duration: const Duration(seconds: 1),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: Pallete.surfaceElevated,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                }
              },
              child: _buildBubble(),
            ),
            if (showCopyButton)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4),
                child: GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: message.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Скопійовано'),
                        duration: const Duration(seconds: 1),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: Pallete.surfaceElevated,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Pallete.surfaceColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Pallete.borderColor),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded,
                            size: 12, color: Pallete.greyColor),
                        SizedBox(width: 4),
                        Text(
                          'Копіювати',
                          style: TextStyle(
                            color: Pallete.greyColor,
                            fontFamily: 'Cera Pro',
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBubble() {
    if (_isUser) {
      return Container(
        padding: message.type == 'image'
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: message.type == 'image' ? null : Pallete.primaryGradient,
          color: message.type == 'image' ? Colors.transparent : null,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: _buildContent(),
      );
    } else {
      return Container(
        padding: message.type == 'image'
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: message.type == 'image'
            ? null
            : BoxDecoration(
                color: Pallete.surfaceColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(color: Pallete.borderColor),
              ),
        child: _buildContent(),
      );
    }
  }

  Widget _buildContent() {
    switch (message.type) {
      case 'audio': return _buildVoiceBubble();
      case 'image': return _buildImageBubble();
      default:      return _buildTextBubble();
    }
  }

  Widget _buildTextBubble() {
    if (_isUser) {
      return RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Cera Pro',
            fontSize: 15,
            height: 1.45,
          ),
          children: [TextSpan(text: message.content)],
        ),
      );
    }
    // Assistant: render markdown for rich formatting
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MarkdownBody(
          data: message.content,
          shrinkWrap: true,
          selectable: true,
          styleSheet: MarkdownStyleSheet(
            p: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontSize: 15, height: 1.45),
            h1: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontSize: 20, fontWeight: FontWeight.bold),
            h2: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontSize: 17, fontWeight: FontWeight.bold),
            h3: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontSize: 15, fontWeight: FontWeight.bold),
            strong: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontWeight: FontWeight.bold),
            em: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontStyle: FontStyle.italic),
            code: const TextStyle(
                color: Pallete.primaryColor, fontFamily: 'monospace', fontSize: 13),
            codeblockDecoration: BoxDecoration(
                color: Pallete.blackColor, borderRadius: BorderRadius.circular(8)),
            listBullet: const TextStyle(
                color: Pallete.mainFontColor, fontFamily: 'Cera Pro', fontSize: 15),
            a: const TextStyle(
                color: Pallete.primaryColor, decoration: TextDecoration.underline),
            blockquoteDecoration: BoxDecoration(
              color: Pallete.blackColor.withValues(alpha: 0.4),
              border: const Border(left: BorderSide(color: Pallete.primaryColor, width: 3)),
            ),
          ),
        ),
        if (isStreaming) ...[
          const SizedBox(height: 4),
          const _StreamingCursor(),
        ],
      ],
    );
  }

  Widget _buildImageBubble() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: message.content.startsWith('data:image')
          ? Image.memory(
              base64Decode(message.content.split(',').last),
              width: 220,
              fit: BoxFit.cover,
            )
          : Image.network(message.content, width: 220, fit: BoxFit.cover),
    );
  }

  Widget _buildVoiceBubble() {
    final dur = message.audioDurationSeconds;
    final durStr = '${dur ~/ 60}:${(dur % 60).toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.mic_rounded,
                color: _isUser
                    ? Colors.white.withValues(alpha: 0.9)
                    : Pallete.primaryColor,
                size: 16),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: _wavePattern
                  .map((h) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        width: 3,
                        height: 18 * h,
                        decoration: BoxDecoration(
                          color: _isUser
                              ? Colors.white.withValues(alpha: 0.8)
                              : Pallete.primaryColor.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(width: 8),
            Text(
              durStr,
              style: TextStyle(
                color: _isUser
                    ? Colors.white.withValues(alpha: 0.7)
                    : Pallete.secondaryText,
                fontFamily: 'Cera Pro',
                fontSize: 11,
              ),
            ),
          ],
        ),
        if (message.content.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              message.content,
              style: TextStyle(
                color: _isUser
                    ? Colors.white.withValues(alpha: 0.7)
                    : Pallete.secondaryText,
                fontFamily: 'Cera Pro',
                fontSize: 12,
                fontStyle: FontStyle.italic,
                height: 1.4,
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Streaming cursor ──────────────────────────────────────────────────────

class _StreamingCursor extends StatefulWidget {
  const _StreamingCursor();
  @override
  State<_StreamingCursor> createState() => _StreamingCursorState();
}

class _StreamingCursorState extends State<_StreamingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _ctrl,
      child: Container(
        width: 2,
        height: 14,
        margin: const EdgeInsets.only(left: 2, bottom: 1),
        decoration: BoxDecoration(
          color: Pallete.primaryColor,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}

// ─── Typing indicator ──────────────────────────────────────────────────────

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 0, top: 4, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Pallete.surfaceColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: Pallete.borderColor),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AnimatedDot(delay: 0),
              SizedBox(width: 5),
              _AnimatedDot(delay: 180),
              SizedBox(width: 5),
              _AnimatedDot(delay: 360),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedDot extends StatefulWidget {
  final int delay;
  const _AnimatedDot({required this.delay});

  @override
  State<_AnimatedDot> createState() => _AnimatedDotState();
}

class _AnimatedDotState extends State<_AnimatedDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _anim = Tween<double>(begin: 0.25, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7,
        height: 7,
        decoration: const BoxDecoration(
          color: Pallete.primaryColor,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

// ─── Input bar ─────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isListening;
  final bool isTranscribing;
  final bool isBusy;
  final String languageCode;
  final ValueNotifier<List<double>> amplitudeNotifier;
  final VoidCallback? onSend;
  final VoidCallback? onMicTap;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.isListening,
    required this.isTranscribing,
    required this.isBusy,
    required this.languageCode,
    required this.amplitudeNotifier,
    required this.onSend,
    required this.onMicTap,
  });

  @override
  Widget build(BuildContext context) {
    final sendEnabled = isListening || (!isBusy);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
      decoration: BoxDecoration(
        color: Pallete.surfaceColor,
        border: const Border(
          top: BorderSide(color: Pallete.borderColor, width: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _MicButton(
              isListening: isListening,
              isTranscribing: isTranscribing,
              isBusy: isBusy,
              onTap: onMicTap,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: isListening
                    ? _WaveformField(notifier: amplitudeNotifier)
                    : Container(
                        key: const ValueKey('textfield'),
                        constraints: const BoxConstraints(maxHeight: 120),
                        decoration: BoxDecoration(
                          color: Pallete.surfaceElevated,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Pallete.borderColor, width: 0.5),
                        ),
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          enabled: !isBusy,
                          maxLines: null,
                          style: const TextStyle(
                            color: Pallete.mainFontColor,
                            fontFamily: 'Cera Pro',
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: isTranscribing
                                ? 'Транскрибування...'
                                : 'Написати повідомлення...',
                            hintStyle: TextStyle(
                              color: isTranscribing
                                  ? Pallete.primaryColor.withValues(alpha: 0.7)
                                  : Pallete.greyColor,
                              fontFamily: 'Cera Pro',
                              fontSize: 14,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => onSend?.call(),
                          textInputAction: TextInputAction.send,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            _SendButton(enabled: sendEnabled, onTap: onSend),
          ],
        ),
      ),
    );
  }
}

// ─── Waveform field (shown during recording) ───────────────────────────────

class _WaveformField extends StatelessWidget {
  final ValueNotifier<List<double>> notifier;
  const _WaveformField({required this.notifier});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('waveform'),
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFFFF4757).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFFF4757).withValues(alpha: 0.35),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 12),
          const Icon(Icons.mic_rounded, color: Color(0xFFFF4757), size: 16),
          const SizedBox(width: 10),
          Expanded(
            // Only this subtree repaints every 80 ms — the rest of the page is untouched.
            child: ValueListenableBuilder<List<double>>(
              valueListenable: notifier,
              builder: (_, levels, __) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: levels.map((level) {
                  final h = 6 + level * 26;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 80),
                    width: 3,
                    height: h,
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        const Color(0xFFFF4757).withValues(alpha: 0.4),
                        const Color(0xFFFF4757),
                        level,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Говоріть...',
            style: TextStyle(
              color: const Color(0xFFFF4757).withValues(alpha: 0.8),
              fontFamily: 'Cera Pro',
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class _MicButton extends StatefulWidget {
  final bool isListening;
  final bool isTranscribing;
  final bool isBusy;
  final VoidCallback? onTap;

  const _MicButton({
    required this.isListening,
    required this.isTranscribing,
    required this.isBusy,
    required this.onTap,
  });

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(_MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!widget.isListening && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
      _pulseCtrl.reset();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color btnColor = widget.isListening
        ? const Color(0xFFFF4757)
        : (widget.isBusy && !widget.isListening)
            ? Pallete.greyColor
            : Pallete.primaryColor;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _pulseAnim,
        builder: (_, child) => Transform.scale(
          scale: widget.isListening ? _pulseAnim.value : 1.0,
          child: child,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Pulsing glow ring
            if (widget.isListening)
              AnimatedBuilder(
                animation: _pulseAnim,
                builder: (_, __) => Container(
                  width: 44 * _pulseAnim.value,
                  height: 44 * _pulseAnim.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF4757)
                        .withValues(alpha: 0.25 * (1 - (_pulseAnim.value - 1) / 0.2)),
                  ),
                ),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: btnColor,
                shape: BoxShape.circle,
                boxShadow: widget.isListening
                    ? [BoxShadow(
                        color: const Color(0xFFFF4757).withValues(alpha: 0.5),
                        blurRadius: 12,
                        spreadRadius: 2,
                      )]
                    : null,
              ),
              child: widget.isTranscribing
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      widget.isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback? onTap;

  const _SendButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          gradient: enabled ? Pallete.primaryGradient : null,
          color: enabled ? null : Pallete.greyColor,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
      ),
    );
  }
}
