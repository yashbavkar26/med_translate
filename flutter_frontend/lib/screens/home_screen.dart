import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/voice_service.dart';
import 'result_screen.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'history_screen.dart';
import 'dart:convert';
import '../services/history_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  int _inputMode = 0;
  bool _isAnalyzing = false;
  final _textController = TextEditingController();
  String? _selectedFileName;
  File? _selectedFile;
  bool _isListening = false;
  final _voice = VoiceService.instance;

  // Chat sessions
  String? _activeSessionId;
  String? _activeSessionResponse;

  List<Map<String, dynamic>> _recentReports = [];
  int _reportCount = 0;

  @override
  void initState() {
    super.initState();
    _loadRecentReports();
  }

  Future<void> _loadRecentReports() async {
    final reports = await HistoryService.getReports();
    if (mounted) {
      setState(() {
        _recentReports = reports.take(3).toList();
        _reportCount = reports.length;
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _saveToHistory(String response, int mode) async {
    try {
      final decoded = jsonDecode(response);
      final report = {
        'title': mode == 0 ? 'Text Analysis' : 'PDF Document Upload',
        'date': DateTime.now().toString().split(
          ' ',
        )[0], // simple date string YYYY-MM-DD
        'type': mode == 0 ? 'Text' : 'PDF',
        'explanation': decoded['explanation'] ?? '',
        'urgency': decoded['urgency'] ?? 'self_care',
        'score': decoded['urgency'] == 'urgent'
            ? 60
            : (decoded['urgency'] == 'soon' ? 80 : 95),
        'tags': decoded['affectedBodyParts'] ?? [],
      };
      await HistoryService.saveReport(report);
    } catch (e) {
      // If parsing fails or anything goes wrong, we just don't save history, or save a generic one to avoid crashing
      final report = {
        'title': mode == 0 ? 'Text Analysis' : 'PDF Document Upload',
        'date': DateTime.now().toString().split(' ')[0],
        'type': mode == 0 ? 'Text' : 'PDF',
        'explanation': 'Result format unavailable for history short-summary.',
        'urgency': 'soon',
        'score': 85,
        'tags': [],
      };
      await HistoryService.saveReport(report);
    }
    await _loadRecentReports();
  }

  Future<void> _analyze() async {
    if (_inputMode == 0 && _textController.text.trim().isEmpty) {
      _showSnack('Please enter medical text to analyze');
      return;
    }
    if (_inputMode == 1 && _selectedFile == null) {
      _showSnack('Please select a PDF file');
      return;
    }

    setState(() => _isAnalyzing = true);

    try {
      Map<String, dynamic> result;

      if (_inputMode == 0) {
        // Text analyze mode
        result = await ApiService.analyzeText(_textController.text.trim());
        if (mounted) {
          final aiResponse = _normalizeAiResponse(result['response']);
          _saveToHistory(aiResponse, 0); // background save
          setState(() => _isAnalyzing = false);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ResultScreen(
                aiResponse: aiResponse,
                safetyNotice: result['safetyNotice'] as String?,
                model: result['model'] as String?,
              ),
            ),
          );
        }
      } else {
        // PDF upload mode
        result = await ApiService.uploadReport(_selectedFile!);
        final sessionId = result['sessionId'] as String?;
        final response = _normalizeAiResponse(result['response']);

        if (mounted) {
          _saveToHistory(response, 1); // background save
          setState(() {
            _isAnalyzing = false;
            _activeSessionId = sessionId;
            _activeSessionResponse = response;
          });
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ResultScreen(
                aiResponse: response,
                safetyNotice: result['safetyNotice'] as String?,
                model: result['model'] as String?,
                sessionId: sessionId,
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzing = false);
        _showSnack('Error: ${e.toString()}');
      }
    }
  }

  String _normalizeAiResponse(dynamic value) {
    if (value == null) return 'No response';
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? 'No response' : trimmed;
    }
    try {
      return jsonEncode(value);
    } catch (_) {
      return value.toString();
    }
  }

  void _showSnack(String msg) {
    final palette = AppTheme.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: palette.bgCard)),
        backgroundColor: palette.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (mounted && result != null && result.files.single.path != null) {
        setState(() {
          _selectedFileName = result.files.single.name;
          _selectedFile = File(result.files.single.path!);
        });
      }
    } catch (e) {
      _showSnack('Error picking file: $e');
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _voice.stopListening();
      if (mounted) setState(() => _isListening = false);
    } else {
      await _voice.startListening(
        onResult: (text) {
          if (mounted) setState(() => _textController.text = text);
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

  Widget _buildHome() {
    final palette = AppTheme.of(context);
    return SafeArea(
      top: false,
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 950),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final composer = _buildComposer(palette);
                final recent = _buildRecentReports(palette);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: palette.panel(color: palette.bgSecondary),
                      padding: const EdgeInsets.all(24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Medical reports, made clearer.',
                                  style: AppTheme.display(
                                    context,
                                    size: constraints.maxWidth > 600 ? 46 : 36,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Get a plain-language explanation from a PDF or the text you provide.',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (constraints.maxWidth >= 300) ...[
                            const SizedBox(width: 12),
                            Icon(
                              Icons.description_outlined,
                              size: constraints.maxWidth > 600 ? 54 : 32,
                              color: palette.primaryColor,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (constraints.maxWidth >= 720)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: composer),
                          const SizedBox(width: 20),
                          Expanded(flex: 2, child: recent),
                        ],
                      )
                    else ...[
                      composer,
                      const SizedBox(height: 20),
                      recent,
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(AppPalette palette) {
    final textMode = _inputMode == 0;
    return Container(
      decoration: palette.panel(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Analyze a report', style: AppTheme.display(context, size: 27)),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('Text'),
                icon: Icon(Icons.notes_rounded),
              ),
              ButtonSegment(
                value: 1,
                label: Text('PDF'),
                icon: Icon(Icons.picture_as_pdf_outlined),
              ),
            ],
            selected: {_inputMode},
            showSelectedIcon: false,
            onSelectionChanged: _isAnalyzing
                ? null
                : (selection) => setState(() => _inputMode = selection.first),
          ),
          const SizedBox(height: 16),
          if (textMode) ...[
            TextField(
              controller: _textController,
              enabled: !_isAnalyzing,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                alignLabelWithHint: true,
                labelText: 'Report text',
                hintText: _isListening
                    ? 'Listening… speak now'
                    : 'Paste or type the text from your report.',
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _isAnalyzing ? null : _toggleListening,
                icon: Icon(
                  _isListening
                      ? Icons.stop_circle_outlined
                      : Icons.mic_none_rounded,
                ),
                label: Text(_isListening ? 'Stop dictation' : 'Dictate'),
              ),
            ),
          ] else ...[
            Container(
              decoration: palette.panel(color: palette.bgSecondary),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(
                    Icons.upload_file_outlined,
                    size: 30,
                    color: palette.primaryColor,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedFileName ?? 'Choose a medical report',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PDF, up to 10 MB',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _isAnalyzing ? null : _pickFile,
                    child: Text(
                      _selectedFileName == null ? 'Choose PDF' : 'Change PDF',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: _isAnalyzing ? null : _analyze,
            icon: _isAnalyzing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward_rounded),
            iconAlignment: IconAlignment.end,
            label: Text(_isAnalyzing ? 'Analyzing report…' : 'Analyze report'),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentReports(AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Recent reports',
                style: AppTheme.display(context, size: 27),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _selectedIndex = 2),
              child: const Text('View all'),
            ),
          ],
        ),
        if (_recentReports.isEmpty)
          Container(
            decoration: palette.panel(),
            padding: const EdgeInsets.all(16),
            child: Text(
              'Reports you analyze will appear here.',
              style: TextStyle(color: palette.textSecondary),
            ),
          )
        else ...[
          Text(
            '$_reportCount ${_reportCount == 1 ? 'report' : 'reports'} in your history',
            style: TextStyle(color: palette.textSecondary),
          ),
          const SizedBox(height: 8),
          ..._recentReports.map((report) => _ReportCard(report: report)),
        ],
        const SizedBox(height: 16),
        Container(
          decoration: palette.panel(color: palette.bgSecondary),
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                color: palette.primaryColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Health tip',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Keep a copy of your report to bring to your next appointment.',
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatTab() {
    if (_activeSessionId != null && _activeSessionResponse != null) {
      return ChatScreen(
        sessionId: _activeSessionId!,
        initialResponse: _activeSessionResponse!,
      );
    }

    final palette = AppTheme.of(context);
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 40)
                  .clamp(0, double.infinity)
                  .toDouble(),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  decoration: palette.panel(),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 32,
                        color: palette.primaryColor,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Report chat',
                        style: AppTheme.display(context),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Upload a PDF report to ask follow-up questions about it.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => setState(() {
                          _selectedIndex = 0;
                          _inputMode = 1;
                        }),
                        icon: const Icon(Icons.upload_file_outlined),
                        label: const Text('Upload report'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final screen = switch (_selectedIndex) {
      1 => _buildChatTab(),
      2 => const HistoryScreen(),
      3 => const ProfileScreen(),
      _ => _buildHome(),
    };
    return Scaffold(
      appBar: _selectedIndex == 0
          ? AppBar(
              title: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.primaryColor,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(
                        Icons.monitor_heart_outlined,
                        size: 21,
                        color: palette.onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Flexible(
                    child: Text(
                      'MedTranslate',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Profile',
                  onPressed: () => setState(() => _selectedIndex = 3),
                  icon: const Icon(Icons.account_circle_outlined),
                ),
                const SizedBox(width: 8),
              ],
            )
          : null,
      body: screen,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: palette.borderColor)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final isPdf = report['type'] == 'PDF';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: palette.panel(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isPdf ? Icons.picture_as_pdf_outlined : Icons.notes_rounded,
            color: palette.primaryColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report['title'] as String? ?? 'Report',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  report['explanation'] as String? ?? 'Analysis complete',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  report['date'] as String? ?? '',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
