import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/voice_service.dart';
import 'chat_screen.dart';

class ResultScreen extends StatefulWidget {
  final String aiResponse;
  final String? safetyNotice;
  final String? model;
  final String? sessionId;

  const ResultScreen({
    super.key,
    required this.aiResponse,
    this.safetyNotice,
    this.model,
    this.sessionId,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  // Parsed result fields
  String _explanation = '';
  String _urgency = '';
  String _uncertainty = '';
  List<String> _safeNextSteps = [];
  List<String> _warningSigns = [];
  String _doctorVisitGuidance = '';
  List<Map<String, String>> _homeRemedies = [];
  bool _isParsed = false;
  bool _isSpeaking = false;
  final _voice = VoiceService.instance;

  @override
  void initState() {
    super.initState();
    _parseResponse();

    // Auto-speak the explanation after a short delay
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) {
        final textToSpeak = _isParsed && _explanation.isNotEmpty
            ? _explanation
            : widget.aiResponse;
        _speakText(textToSpeak);
      }
    });
  }

  void _parseResponse() {
    try {
      final parsed = jsonDecode(widget.aiResponse);
      if (parsed is Map<String, dynamic>) {
        setState(() {
          _explanation = parsed['explanation'] as String? ?? '';
          _urgency = parsed['urgency'] as String? ?? '';
          _uncertainty = parsed['uncertainty'] as String? ?? '';
          _safeNextSteps =
              (parsed['safeNextSteps'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          _warningSigns =
              (parsed['warningSigns'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          _doctorVisitGuidance = parsed['doctorVisitGuidance'] as String? ?? '';
          _homeRemedies =
              (parsed['homeRemedies'] as List<dynamic>?)
                  ?.map(
                    (e) => Map<String, String>.from(
                      (e as Map).map(
                        (k, v) => MapEntry(k.toString(), v.toString()),
                      ),
                    ),
                  )
                  .toList() ??
              [];
          _isParsed = true;
        });
      }
    } catch (_) {
      // Response is plain text, not JSON
      _isParsed = false;
    }
  }

  @override
  void dispose() {
    _voice.stop();
    super.dispose();
  }

  Future<void> _speakText(String text) async {
    if (_isSpeaking) {
      await _voice.stop();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    await _voice.speak(
      text,
      onComplete: () {
        if (mounted) setState(() => _isSpeaking = false);
      },
    );
  }

  void _openChat() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          sessionId: widget.sessionId!,
          initialResponse: widget.aiResponse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final explanation = _isParsed && _explanation.isNotEmpty
        ? _explanation
        : widget.aiResponse;
    final (urgencyLabel, urgencyIcon, urgencyColor) = switch (_urgency) {
      'urgent' => (
        'Urgent. Seek care immediately.',
        Icons.error_outline_rounded,
        palette.errorColor,
      ),
      'soon' => (
        'Visit a doctor soon',
        Icons.schedule_rounded,
        palette.warningColor,
      ),
      'self_care' => (
        'Self-care. Monitor at home.',
        Icons.check_circle_outline,
        palette.successColor,
      ),
      _ => ('', Icons.info_outline, palette.infoColor),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Report analysis',
          style: AppTheme.display(context, size: 29),
        ),
        actions: [
          if (widget.sessionId != null)
            IconButton(
              tooltip: 'Open report chat',
              onPressed: _openChat,
              icon: const Icon(Icons.chat_bubble_outline_rounded),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppTheme.contentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: palette.panel(color: palette.bgSecondary),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your report at a glance',
                          style: AppTheme.display(context, size: 34),
                        ),
                        if (widget.model case final model?
                            when model.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Model: $model',
                            style: TextStyle(color: palette.textSecondary),
                          ),
                        ],
                        if (urgencyLabel.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _FindingLine(
                            icon: urgencyIcon,
                            text: urgencyLabel,
                            color: urgencyColor,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Plain-language explanation',
                    icon: Icons.description_outlined,
                    action: IconButton(
                      tooltip: _isSpeaking
                          ? 'Stop reading'
                          : 'Read explanation aloud',
                      onPressed: () => _speakText(explanation),
                      icon: Icon(
                        _isSpeaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                      ),
                      color: palette.primaryColor,
                    ),
                    child: SelectableText(
                      explanation,
                      style: const TextStyle(height: 1.55),
                    ),
                  ),
                  if (_uncertainty.isNotEmpty)
                    _SectionCard(
                      title: 'What is uncertain',
                      icon: Icons.help_outline_rounded,
                      child: SelectableText(_uncertainty),
                    ),
                  if (_safeNextSteps.isNotEmpty)
                    _SectionCard(
                      title: 'Safe next steps',
                      icon: Icons.checklist_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final step in _safeNextSteps)
                            _FindingLine(
                              icon: Icons.check_circle_outline,
                              text: step,
                              color: palette.successColor,
                            ),
                        ],
                      ),
                    ),
                  if (_warningSigns.isNotEmpty)
                    _SectionCard(
                      title: 'Warning signs to watch',
                      icon: Icons.warning_amber_rounded,
                      accent: palette.errorColor,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final sign in _warningSigns)
                            _FindingLine(
                              icon: Icons.info_outline,
                              text: sign,
                              color: palette.errorColor,
                            ),
                        ],
                      ),
                    ),
                  if (_doctorVisitGuidance.isNotEmpty)
                    _SectionCard(
                      title: 'Doctor visit guidance',
                      icon: Icons.medical_services_outlined,
                      child: SelectableText(_doctorVisitGuidance),
                    ),
                  if (_homeRemedies.isNotEmpty)
                    _SectionCard(
                      title: 'Home remedies',
                      icon: Icons.spa_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final remedy in _homeRemedies)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    remedy['remedy'] ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SelectableText(remedy['instruction'] ?? ''),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (widget.sessionId != null) ...[
                    FilledButton.icon(
                      onPressed: _openChat,
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('Ask a follow-up question'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: palette.panel(color: palette.bgSecondary),
                    child: _FindingLine(
                      icon: Icons.info_outline_rounded,
                      color: palette.infoColor,
                      text:
                          widget.safetyNotice ??
                          'AI-generated analysis for informational purposes only. Always consult a qualified healthcare professional.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FindingLine extends StatelessWidget {
  const _FindingLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 9),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.accent,
    this.action,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Color? accent;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: palette.panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent ?? palette.primaryColor, size: 21),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
