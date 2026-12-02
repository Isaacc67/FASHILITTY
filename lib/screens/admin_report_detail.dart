import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../models/report_comment.dart';
import '../models/report_event.dart';
import '../models/technician.dart';
import '../services/reports/report_repository.dart';
import '../widgets/reports/report_evidence_image.dart';
import 'admin_edit_report.dart';

class AdminReportDetailScreen extends StatefulWidget {
  const AdminReportDetailScreen({
    required this.report,
    required this.admin,
    required this.technicians,
    required this.reportRepository,
    super.key,
  });

  final MaintenanceReport report;
  final AppUser admin;
  final List<Technician> technicians;
  final ReportRepository reportRepository;

  @override
  State<AdminReportDetailScreen> createState() =>
      _AdminReportDetailScreenState();
}

class _AdminReportDetailScreenState extends State<AdminReportDetailScreen> {
  final _commentController = TextEditingController();
  final List<ReportComment> _comments = [];
  final List<ReportEvent> _events = [];
  late MaintenanceReport _report;
  bool _commentsLoading = true;
  bool _eventsLoading = true;
  bool _postingComment = false;

  bool get _isClosed =>
      _report.status == 'Resolved' || _report.status == 'Rejected';

  @override
  void initState() {
    super.initState();
    _report = widget.report;
    _loadComments();
    _loadEvents();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final reportId = _report.databaseId;
    if (reportId == null) {
      setState(() => _commentsLoading = false);
      return;
    }
    try {
      final comments = await widget.reportRepository.fetchComments(reportId);
      if (!mounted) return;
      setState(() {
        _comments
          ..clear()
          ..addAll(comments);
        _commentsLoading = false;
      });
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      setState(() => _commentsLoading = false);
      _showError(error.message);
    }
  }

  Future<void> _loadEvents() async {
    final reportId = _report.databaseId;
    if (reportId == null) {
      setState(() => _eventsLoading = false);
      return;
    }
    try {
      final events = await widget.reportRepository.fetchEvents(reportId);
      if (!mounted) return;
      setState(() {
        _events
          ..clear()
          ..addAll(events);
        _eventsLoading = false;
      });
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      setState(() => _eventsLoading = false);
      _showError(error.message);
    }
  }

  Future<void> _postComment() async {
    final body = _commentController.text.trim();
    final reportId = _report.databaseId;
    if (body.isEmpty || reportId == null || _postingComment) return;
    setState(() => _postingComment = true);
    try {
      final comment = await widget.reportRepository.addComment(
        reportDatabaseId: reportId,
        author: widget.admin,
        body: body,
      );
      if (!mounted) return;
      setState(() {
        _comments.add(comment);
        _commentController.clear();
      });
    } on ReportRepositoryException catch (error) {
      if (mounted) _showError(error.message);
    } finally {
      if (mounted) setState(() => _postingComment = false);
    }
  }

  Future<void> _editReport() async {
    final strings = AppLocalizations.of(context);
    final result = await Navigator.push<AdminReportEditResult>(
      context,
      MaterialPageRoute(
        builder: (context) => AdminEditReportScreen(
          report: _report,
          technicians: widget.technicians,
        ),
      ),
    );
    if (result == null || !mounted) return;

    try {
      final updated = await widget.reportRepository.updateReport(
        report: _report,
        status: result.status,
        priority: result.priority,
        category: result.category,
        location: result.location,
        dueAt: result.dueAt,
        internalNotes: result.internalNotes,
        isEscalated: _report.isEscalated,
        assignedTechnicianId: result.technicianId,
        changeNote: strings.t('reportSettingsUpdated'),
      );
      if (!mounted) return;
      if (result.technicianId == null) {
        updated.assignedTechnician = 'Unassigned';
      } else {
        final technician = widget.technicians.firstWhere(
          (item) => item.id == result.technicianId,
        );
        updated.assignedTechnician = technician.assignmentLabel;
      }
      setState(() => _report = updated);
      await _loadEvents();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.t('changesSaved'))));
    } on ReportRepositoryException catch (error) {
      if (mounted) _showError(error.message);
    }
  }

  Future<String?> _requestReason({
    required String title,
    required String hint,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (context) => _ReasonDialog(title: title, hint: hint),
    );
  }

  Future<void> _applyQuickAction({
    String? status,
    bool? isEscalated,
    required String note,
    String? publicComment,
  }) async {
    final strings = AppLocalizations.of(context);
    try {
      final updated = await widget.reportRepository.updateReport(
        report: _report,
        status: status ?? _report.status,
        priority: _report.priority,
        category: _report.category,
        location: _report.location,
        internalNotes: _report.internalNotes,
        isEscalated: isEscalated ?? _report.isEscalated,
        assignedTechnicianId: _report.assignedTechnicianId,
        dueAt: _report.dueAt,
        changeNote: note,
      );
      if (publicComment != null && updated.databaseId != null) {
        final comment = await widget.reportRepository.addComment(
          reportDatabaseId: updated.databaseId!,
          author: widget.admin,
          body: publicComment,
        );
        _comments.add(comment);
      }
      if (!mounted) return;
      setState(() => _report = updated);
      await _loadEvents();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.t('changesSaved'))));
    } on ReportRepositoryException catch (error) {
      if (mounted) _showError(error.message);
    }
  }

  Future<void> _rejectReport() async {
    final strings = AppLocalizations.of(context);
    final reason = await _requestReason(
      title: strings.t('rejectReport'),
      hint: strings.t('rejectionReasonHint'),
    );
    if (reason == null) return;
    await _applyQuickAction(
      status: 'Rejected',
      note: strings.t('reportRejectedEvent', {'reason': reason}),
      publicComment: strings.t('reportRejectedComment', {'reason': reason}),
    );
  }

  Future<void> _toggleEscalation() async {
    final strings = AppLocalizations.of(context);
    final escalated = !_report.isEscalated;
    if (escalated) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.t('escalateReportQuestion')),
          content: Text(strings.t('escalateReportMessage')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              key: const Key('confirm-escalate-report'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(strings.t('escalate')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _applyQuickAction(
      isEscalated: escalated,
      note: escalated
          ? strings.t('reportEscalatedEvent')
          : strings.t('escalationRemovedEvent'),
    );
  }

  Future<void> _reopenReport() async {
    final strings = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.t('reopenReportQuestion')),
        content: Text(strings.t('reopenReportMessage')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('confirm-reopen-report'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.t('reopenReport')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _applyQuickAction(
      status: 'Under Review',
      isEscalated: false,
      note: strings.t('reportReopenedEvent'),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('admin-report-back'),
                onPressed: () => Navigator.pop(context, _report),
                tooltip: strings.back,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  side: BorderSide(color: colors.outline, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 26),
            Text(
              strings.t('reportTitle', {'id': _report.id}),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _report.title,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton.filled(
                        key: const Key('edit-report-button'),
                        onPressed: _isClosed ? null : _editReport,
                        tooltip: _isClosed
                            ? strings.t('reopenBeforeEditing')
                            : strings.t('manageReport'),
                        icon: const Icon(Icons.edit_outlined),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.secondary,
                          foregroundColor: colors.onSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (_report.isEscalated) ...[
                    const SizedBox(height: 10),
                    Chip(
                      avatar: const Icon(Icons.priority_high_rounded, size: 18),
                      label: Text(strings.t('escalated')),
                      backgroundColor: colors.errorContainer,
                      side: BorderSide.none,
                    ),
                  ],
                  if (_report.evidencePath != null) ...[
                    const SizedBox(height: 14),
                    ReportEvidenceImage(
                      key: const Key('admin-report-evidence'),
                      evidencePath: _report.evidencePath,
                      reportRepository: widget.reportRepository,
                      width: double.infinity,
                      height: 220,
                      borderRadius: 18,
                      placeholderIcon: Icons.broken_image_outlined,
                    ),
                  ],
                  const SizedBox(height: 14),
                  _AdminDetailRow(
                    title: strings.t('submitted'),
                    value: _report.submittedDateLabelFor(
                      strings.locale.languageCode,
                    ),
                  ),
                  _AdminDetailRow(
                    title: strings.t('location'),
                    value: _report.location,
                  ),
                  _AdminDetailRow(
                    title: strings.t('category'),
                    value: strings.dataLabel(_report.category),
                  ),
                  _AdminDetailRow(
                    title: strings.t('priority'),
                    value: strings.t('priorityValue', {
                      'value': strings.dataLabel(_report.priority),
                    }),
                  ),
                  _AdminDetailRow(
                    title: strings.t('assignedToTitle'),
                    value: strings.dataLabel(_report.assignedTechnician),
                  ),
                  if (_report.dueAt != null)
                    _AdminDetailRow(
                      title: strings.t('dueDate'),
                      value:
                          '${_report.dueAt!.day}/${_report.dueAt!.month}/${_report.dueAt!.year}',
                    ),
                  Divider(color: colors.outline),
                  const SizedBox(height: 8),
                  Text(
                    _report.description,
                    style: TextStyle(color: colors.onSurface),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!_isClosed) ...[
                  ActionChip(
                    key: const Key('escalate-report-action'),
                    avatar: Icon(
                      _report.isEscalated
                          ? Icons.remove_circle_outline_rounded
                          : Icons.priority_high_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _report.isEscalated
                          ? strings.t('removeEscalation')
                          : strings.t('escalate'),
                    ),
                    onPressed: _toggleEscalation,
                  ),
                  ActionChip(
                    key: const Key('reject-report-action'),
                    avatar: const Icon(Icons.block_outlined, size: 18),
                    label: Text(strings.t('rejectReport')),
                    onPressed: _rejectReport,
                  ),
                ] else
                  ActionChip(
                    key: const Key('reopen-report-action'),
                    avatar: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(strings.t('reopenReport')),
                    onPressed: _reopenReport,
                  ),
              ],
            ),
            if (_report.internalNotes.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                strings.t('internalNotes'),
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lock_outline_rounded, color: colors.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_report.internalNotes)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(
              strings.t('comments'),
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (_commentsLoading)
              const LinearProgressIndicator()
            else if (_comments.isEmpty)
              Text(strings.t('noComments'))
            else
              for (final comment in _comments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comment.authorName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(comment.body),
                    ],
                  ),
                ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      hintText: strings.t('addComment'),
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(99),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  key: const Key('send-comment-button'),
                  onPressed: _postingComment ? null : _postComment,
                  icon: _postingComment
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_outlined),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.secondary,
                    foregroundColor: colors.onSecondary,
                    minimumSize: const Size(52, 52),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
              ),
              child: ExpansionTile(
                key: const Key('activity-history-expansion'),
                initiallyExpanded: false,
                shape: const Border(),
                collapsedShape: const Border(),
                leading: Icon(Icons.history_rounded, color: colors.primary),
                title: Text(
                  strings.t('activityHistory'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(strings.t('activityCollapsedHelp')),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                children: [
                  if (_eventsLoading)
                    const LinearProgressIndicator()
                  else if (_events.isEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(strings.t('noActivity')),
                    )
                  else
                    for (final event in _events) _ActivityItem(event: event),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        minLines: 3,
        maxLines: 5,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final value = _controller.text.trim();
            if (value.isNotEmpty) Navigator.pop(context, value);
          },
          child: Text(strings.t('confirm')),
        ),
      ],
    );
  }
}

class _ActivityItem extends StatelessWidget {
  const _ActivityItem({required this.event});

  final ReportEvent event;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final title = switch (event.type) {
      'report_created' => strings.t('reportCreatedEvent'),
      'status_changed' => strings.t('statusChangedEvent'),
      _ => strings.t('reportUpdatedEvent'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.history_rounded, color: colors.primary, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (event.note?.isNotEmpty ?? false) Text(event.note!),
                Text(
                  [
                    if (event.actorName != null) event.actorName!,
                    '${event.createdAt.day}/${event.createdAt.month}/${event.createdAt.year}',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminDetailRow extends StatelessWidget {
  const _AdminDetailRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colors.outline),
            ),
            child: Icon(
              Icons.article_outlined,
              color: colors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(value),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
