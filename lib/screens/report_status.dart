import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import '../models/report_comment.dart';
import '../models/report_event.dart';
import '../services/reports/report_repository.dart';
import '../widgets/reports/report_evidence_image.dart';
import 'reporting_status_screen.dart';

class ReportStatusScreen extends StatefulWidget {
  const ReportStatusScreen({
    required this.report,
    required this.reporter,
    required this.reportRepository,
    this.offline = false,
    super.key,
  });

  final MaintenanceReport report;
  final AppUser reporter;
  final ReportRepository reportRepository;
  final bool offline;

  @override
  State<ReportStatusScreen> createState() => _ReportStatusScreenState();
}

class _ReportStatusScreenState extends State<ReportStatusScreen> {
  final _commentController = TextEditingController();
  final List<ReportComment> _comments = [];
  final List<ReportEvent> _events = [];
  bool _commentsLoading = true;
  bool _commentsLoadFailed = false;
  bool _postingComment = false;

  @override
  void initState() {
    super.initState();
    if (!widget.offline) {
      _loadComments();
      _loadEvents();
    }
  }

  Future<void> _loadEvents() async {
    final reportId = widget.report.databaseId;
    if (reportId == null) return;
    try {
      final events = await widget.reportRepository.fetchEvents(reportId);
      if (!mounted) return;
      setState(() {
        _events
          ..clear()
          ..addAll(events);
      });
    } on Exception {
      // The current status still produces a useful timeline without history.
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final reportId = widget.report.databaseId;
    if (reportId == null) {
      _commentsLoading = false;
      return;
    }
    setState(() {
      _commentsLoading = true;
      _commentsLoadFailed = false;
    });
    try {
      final comments = await widget.reportRepository.fetchComments(reportId);
      if (!mounted) return;
      setState(() {
        _comments
          ..clear()
          ..addAll(comments);
        _commentsLoading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _commentsLoading = false;
        _commentsLoadFailed = true;
      });
    }
  }

  Future<void> _postComment() async {
    final body = _commentController.text.trim();
    final reportId = widget.report.databaseId;
    if (body.isEmpty ||
        reportId == null ||
        _postingComment ||
        _commentsLoading ||
        _commentsLoadFailed) {
      return;
    }
    setState(() => _postingComment = true);
    try {
      final comment = await widget.reportRepository.addComment(
        reportDatabaseId: reportId,
        author: widget.reporter,
        body: body,
      );
      if (!mounted) return;
      setState(() {
        _comments.add(comment);
        _commentController.clear();
      });
    } on ReportConnectionException {
      if (mounted) {
        _showError(AppLocalizations.of(context).t('commentSendUnconfirmed'));
        await _loadComments();
      }
    } on Exception {
      if (mounted) {
        _showError(AppLocalizations.of(context).t('commentSendFailed'));
      }
    } finally {
      if (mounted) setState(() => _postingComment = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<_ProgressStep> _progressSteps(
    AppLocalizations strings,
    MaintenanceReport report,
  ) {
    final assigned = report.assignedTechnician != 'Unassigned';
    bool reached(String status) =>
        report.status == status ||
        _events.any((event) => event.status == status);
    final wasReopened =
        report.status != 'Resolved' &&
        report.status != 'Rejected' &&
        _events.any(
          (event) => event.status == 'Resolved' || event.status == 'Rejected',
        );
    final steps = <_ProgressStep>[
      _ProgressStep(
        title: strings.t('reportSubmitted'),
        detail: strings.t('maintenanceTeamReceived'),
        state: report.status == 'Submitted'
            ? _ProgressState.current
            : _ProgressState.complete,
      ),
    ];

    if (report.status == 'Submitted') {
      steps.addAll([
        _ProgressStep(
          title: strings.t('underReviewTimeline'),
          detail: strings.t('awaitingReview'),
          state: _ProgressState.pending,
        ),
        _ProgressStep(
          title: strings.t('technicianAssigned'),
          detail: strings.t('awaitingAssignment'),
          state: _ProgressState.pending,
        ),
      ]);
      return steps;
    }

    if (reached('Under Review')) {
      steps.add(
        _ProgressStep(
          title: strings.t('underReviewTimeline'),
          detail: strings.t(
            report.status == 'Under Review'
                ? 'reviewInProgress'
                : 'facilitiesReviewed',
          ),
          state: report.status == 'Under Review' && !wasReopened
              ? _ProgressState.current
              : _ProgressState.complete,
        ),
      );
    }
    if (wasReopened) {
      steps.add(
        _ProgressStep(
          title: strings.t('reportReopenedTimeline'),
          detail: strings.t('reportReopenedDetail'),
          state: report.status == 'Under Review'
              ? _ProgressState.reopened
              : _ProgressState.complete,
        ),
      );
    }

    if (report.status == 'Rejected') {
      steps.add(
        _ProgressStep(
          title: strings.t('reportRejectedTimeline'),
          detail: strings.t('reportRejectedDetail'),
          state: _ProgressState.rejected,
        ),
      );
      return steps;
    }

    steps.add(
      _ProgressStep(
        title: strings.t('technicianAssigned'),
        detail: assigned
            ? report.assignedTechnician
            : strings.t('awaitingAssignment'),
        state: report.status == 'Under Review'
            ? assigned
                  ? _ProgressState.current
                  : _ProgressState.pending
            : assigned
            ? _ProgressState.complete
            : _ProgressState.pending,
      ),
    );
    if (reached('In Progress')) {
      steps.add(
        _ProgressStep(
          title: strings.t('maintenanceStarted'),
          detail: strings.t('workStarted'),
          state: report.status == 'In Progress'
              ? _ProgressState.current
              : _ProgressState.complete,
        ),
      );
    }
    if (report.status == 'Resolved') {
      steps.add(
        _ProgressStep(
          title: strings.t('problemResolved'),
          detail: strings.t('reportCompleted'),
          state: _ProgressState.resolved,
        ),
      );
    }
    return steps;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final report = widget.report;
    final rejected = report.status == 'Rejected';
    final resolved = report.status == 'Resolved';
    final statusForeground = rejected
        ? colors.onErrorContainer
        : resolved
        ? colors.onSecondary
        : colors.onPrimaryContainer;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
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
              strings.t('reportTitle', {'id': report.id}),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: rejected
                      ? colors.errorContainer
                      : resolved
                      ? colors.secondary
                      : colors.primaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      rejected
                          ? Icons.block_rounded
                          : resolved
                          ? Icons.check_circle_rounded
                          : Icons.schedule_rounded,
                      size: 18,
                      color: statusForeground,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        report.strikeIssued
                            ? '${strings.dataLabel(report.status)} · ${strings.t('strikeIssued')}'
                            : strings.dataLabel(report.status),
                        style: TextStyle(
                          color: statusForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (report.strikeIssued)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => openReportingStatus(
                    context,
                    widget.reporter,
                    widget.reportRepository,
                  ),
                  child: Text(strings.t('reportingStatus')),
                ),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (widget.offline) ...[
                    const SizedBox(height: 12),
                    Text(strings.t('reportDetailsOffline')),
                  ],
                  if (!widget.offline && report.evidencePath != null) ...[
                    const SizedBox(height: 16),
                    ReportEvidenceImage(
                      key: const Key('reporter-report-evidence'),
                      evidencePath: report.evidencePath,
                      reportRepository: widget.reportRepository,
                      width: double.infinity,
                      height: 220,
                      borderRadius: 18,
                      placeholderIcon: Icons.broken_image_outlined,
                    ),
                  ],
                  const SizedBox(height: 16),
                  _DetailRow(
                    title: strings.t('submitted'),
                    value: report.submittedDateLabelFor(
                      strings.locale.languageCode,
                    ),
                  ),
                  _DetailRow(
                    title: strings.t('location'),
                    value: report.location,
                  ),
                  _DetailRow(
                    title: strings.t('category'),
                    value: strings.dataLabel(report.category),
                  ),
                  _DetailRow(
                    title: strings.t('priority'),
                    value: strings.t('priorityValue', {
                      'value': strings.dataLabel(report.priority),
                    }),
                  ),
                  _DetailRow(
                    title: strings.t('assignedToTitle'),
                    value: strings.dataLabel(report.assignedTechnician),
                  ),
                  Divider(color: colors.outline),
                  const SizedBox(height: 8),
                  Text(
                    report.description,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Text(
              strings.t('progress'),
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _ProgressTimeline(steps: _progressSteps(strings, report)),
            const SizedBox(height: 26),
            Text(
              strings.t('comments'),
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (widget.offline)
              Text(strings.t('reportCommentsOffline'))
            else if (_commentsLoading)
              const LinearProgressIndicator()
            else if (_commentsLoadFailed)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.t('commentsLoadFailed')),
                  TextButton(
                    onPressed: _loadComments,
                    child: Text(strings.t('retry')),
                  ),
                ],
              )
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
            if (!widget.offline)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('reporter-comment-field'),
                      controller: _commentController,
                      readOnly: _postingComment,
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
                    key: const Key('reporter-send-comment'),
                    onPressed:
                        _postingComment ||
                            _commentsLoading ||
                            _commentsLoadFailed
                        ? null
                        : _postComment,
                    icon: _postingComment
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.secondary,
                      foregroundColor: colors.onSecondary,
                      minimumSize: const Size(46, 46),
                      maximumSize: const Size(46, 46),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressStep {
  const _ProgressStep({
    required this.title,
    required this.detail,
    required this.state,
  });

  final String title;
  final String detail;
  final _ProgressState state;
}

enum _ProgressState { pending, current, complete, reopened, resolved, rejected }

class _ProgressTimeline extends StatelessWidget {
  const _ProgressTimeline({required this.steps});

  final List<_ProgressStep> steps;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Color backgroundFor(_ProgressState state) => switch (state) {
      _ProgressState.rejected => colors.errorContainer,
      _ProgressState.reopened => colors.tertiaryContainer,
      _ProgressState.resolved || _ProgressState.complete => colors.secondary,
      _ProgressState.current => colors.primaryContainer,
      _ProgressState.pending => colors.surface,
    };
    Color foregroundFor(_ProgressState state) => switch (state) {
      _ProgressState.rejected => colors.onErrorContainer,
      _ProgressState.reopened => colors.onTertiaryContainer,
      _ => colors.primary,
    };
    IconData iconFor(_ProgressState state) => switch (state) {
      _ProgressState.rejected => Icons.close_rounded,
      _ProgressState.reopened => Icons.refresh_rounded,
      _ProgressState.resolved => Icons.check_circle_rounded,
      _ProgressState.complete => Icons.check_rounded,
      _ProgressState.current => Icons.visibility_outlined,
      _ProgressState.pending => Icons.circle_outlined,
    };
    return Column(
      children: [
        for (var index = 0; index < steps.length; index++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 56,
                  child: Column(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: backgroundFor(steps[index].state),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: steps[index].state == _ProgressState.pending
                                ? colors.outline
                                : backgroundFor(steps[index].state),
                          ),
                        ),
                        child: Icon(
                          iconFor(steps[index].state),
                          color: switch (steps[index].state) {
                            _ProgressState.resolved ||
                            _ProgressState.complete => colors.onSecondary,
                            final state => foregroundFor(state),
                          },
                          size: 22,
                        ),
                      ),
                      if (index != steps.length - 1)
                        Expanded(
                          child: Container(width: 2, color: colors.outline),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[index].title,
                          style: TextStyle(
                            color: foregroundFor(steps[index].state),
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(steps[index].detail),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
