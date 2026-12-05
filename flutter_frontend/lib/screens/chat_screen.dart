import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/voice_service.dart';

class ChatScreen extends StatefulWidget {
  final String sessionId;
  final String initialResponse;

  const ChatScreen({
    super.key,
    required this.sessionId,
    required this.initialResponse,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isSending = false;
  bool _isListening = false;
  _ChatMessage? _spokenMessage;
  final _voice = VoiceService.instance;

  @override
  void initState() {
    super.initState();

    // Add the initial AI response as first message
    _messages.add(
      _ChatMessage(
        text: widget.initialResponse,
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _voice.stop();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && _scrollController.hasClients) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
          return;
        }
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _messages.add(
        _ChatMessage(text: text, isUser: true, timestamp: DateTime.now()),
      );
      _isSending = true;
    });
    _controller.clear();
    _scrollToBottom();

    try {
      final result = await ApiService.chat(widget.sessionId, text);
      final aiResponse =
          result['response'] as String? ?? 'No response received.';

      if (mounted) {
        setState(() {
          _messages.add(
            _ChatMessage(
              text: aiResponse,
              isUser: false,
              timestamp: DateTime.now(),
            ),
          );
          _isSending = false;
        });
        _scrollToBottom();
        // Auto-speak AI response
        _playMessage(_messages.last);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            _ChatMessage(
              text: 'Error: ${e.toString()}',
              isUser: false,
              isError: true,
              timestamp: DateTime.now(),
            ),
          );
          _isSending = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _voice.stopListening();
      if (mounted) setState(() => _isListening = false);
    } else {
      await _voice.startListening(
        onResult: (text) {
          if (mounted) setState(() => _controller.text = text);
        },
        onListeningStarted: () {
          if (mounted) setState(() => _isListening = true);
        },
        onListeningStopped: () {
          if (mounted) setState(() => _isListening = false);
        },
      );
    }
  }

  Future<void> _playMessage(_ChatMessage message) async {
    final previous = _spokenMessage;
    if (previous != null) {
      await _voice.stop();
      if (!mounted) return;
      setState(() => _spokenMessage = null);
      if (identical(previous, message)) return;
    }
    setState(() => _spokenMessage = message);
    await _voice.speak(
      message.displayText,
      onComplete: () {
        if (mounted && identical(_spokenMessage, message)) {
          setState(() => _spokenMessage = null);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Report chat', style: AppTheme.display(context, size: 29)),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTheme.contentWidth),
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    itemCount: _messages.length + (_isSending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index < _messages.length) {
                        return _buildMessage(_messages[index], palette);
                      }
                      return Padding(
                        padding: const EdgeInsets.all(8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            'Preparing a reply…',
                            style: TextStyle(color: palette.textSecondary),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: palette.bgCard,
                    border: Border(top: BorderSide(color: palette.borderColor)),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton.outlined(
                        tooltip: _isListening
                            ? 'Stop dictation'
                            : 'Dictate a question',
                        onPressed: _toggleListening,
                        icon: Icon(
                          _isListening
                              ? Icons.stop_circle_outlined
                              : Icons.mic_none_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _sendMessage(),
                          textInputAction: TextInputAction.send,
                          decoration: InputDecoration(
                            labelText: _isListening
                                ? 'Listening…'
                                : 'Ask about your report',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send question',
                        onPressed: _isSending || _controller.text.trim().isEmpty
                            ? null
                            : _sendMessage,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(_ChatMessage message, AppPalette palette) {
    final isPlaying = identical(_spokenMessage, message);
    return Align(
      alignment: message.isUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: EdgeInsetsDirectional.only(
            bottom: 12,
            start: message.isUser ? 18 : 0,
            end: message.isUser ? 0 : 18,
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
          decoration: palette.panel(
            color: message.isUser ? palette.bgSecondary : palette.bgCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.isUser
                    ? 'You'
                    : message.isError
                    ? 'Message failed'
                    : 'MedTranslate',
                style: TextStyle(
                  color: message.isError
                      ? palette.errorColor
                      : palette.primaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              SelectableText(
                message.displayText,
                style: const TextStyle(height: 1.55),
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    MaterialLocalizations.of(context).formatTimeOfDay(
                      TimeOfDay.fromDateTime(message.timestamp),
                    ),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  if (!message.isUser && !message.isError)
                    IconButton(
                      tooltip: isPlaying
                          ? 'Stop reading'
                          : 'Read message aloud',
                      onPressed: () => _playMessage(message),
                      icon: Icon(
                        isPlaying
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                      ),
                      color: palette.primaryColor,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    required this.timestamp,
  });

  final String text;
  final bool isUser;
  final bool isError;
  final DateTime timestamp;

  String get displayText {
    if (isUser || isError || !text.trimLeft().startsWith('{')) return text;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map && decoded['explanation'] is String) {
        return decoded['explanation'] as String;
      }
    } on FormatException {
      return text;
    }
    return text;
  }
}
