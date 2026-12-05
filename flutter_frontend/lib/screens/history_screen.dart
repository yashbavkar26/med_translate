import 'package:flutter/material.dart';
import '../services/history_service.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _reports = [];
  bool _isLoading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final reports = await HistoryService.getReports();
    if (!mounted) return;
    setState(() {
      _reports = reports;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final query = _query.trim().toLowerCase();
    final visibleReports = _reports.where((report) {
      return ['title', 'date', 'type', 'explanation', 'tags'].any(
        (key) => (report[key]?.toString().toLowerCase() ?? '').contains(query),
      );
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Report history',
          style: AppTheme.display(context, size: 29),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTheme.contentWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${_reports.length} ${_reports.length == 1 ? 'report' : 'reports'} analyzed',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search reports',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : visibleReports.isEmpty
                        ? SingleChildScrollView(
                            child: Container(
                              padding: const EdgeInsets.all(24),
                              decoration: palette.panel(),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.folder_open_outlined,
                                    color: palette.primaryColor,
                                    size: 30,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _reports.isEmpty
                                        ? 'Reports you analyze will appear here.'
                                        : 'No reports match your search.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 20),
                            itemCount: visibleReports.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) =>
                                _HistoryEntry(report: visibleReports[index]),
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

class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry({required this.report});

  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.of(context);
    final tags = report['tags'] as List? ?? [];
    final score = report['score'];
    final urgency = report['urgency'] as String? ?? 'self_care';
    final (label, icon, color) = switch (urgency) {
      'urgent' => ('Urgent', Icons.warning_amber_rounded, palette.errorColor),
      'soon' => ('Visit soon', Icons.schedule_rounded, palette.warningColor),
      _ => ('Self-care', Icons.check_circle_outline, palette.successColor),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: palette.panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                report['date'] as String? ?? '',
                style: TextStyle(color: palette.textSecondary),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(icon, size: 16, color: color),
                    ),
                    TextSpan(text: ' $label'),
                  ],
                ),
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
              if (score is num)
                Text(
                  'Triage score ${score.toStringAsFixed(0)}',
                  style: TextStyle(color: palette.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            report['title'] as String? ?? 'Report',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            report['explanation'] as String? ?? '',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textSecondary),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in tags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.bgSecondary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tag.toString(),
                      style: TextStyle(
                        color: palette.primaryColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
