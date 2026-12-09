import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/reporting_status.dart';
import '../services/reports/report_repository.dart';

void openReportingStatus(
  BuildContext context,
  AppUser user,
  ReportRepository repository,
) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ReportingStatusScreen(user: user, repository: repository),
    ),
  );
}

String formatReportingDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final strings = MaterialLocalizations.of(context);
  final time = strings.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${strings.formatMediumDate(local)} · $time';
}

Future<String?> askReportingReason(
  BuildContext context, {
  required String title,
  required String hint,
  String? consequence,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReportingReasonDialog(
      title: title,
      hint: hint,
      consequence: consequence,
    ),
  );
}

class _ReportingReasonDialog extends StatefulWidget {
  const _ReportingReasonDialog({
    required this.title,
    required this.hint,
    this.consequence,
  });

  final String title;
  final String hint;
  final String? consequence;

  @override
  State<_ReportingReasonDialog> createState() => _ReportingReasonDialogState();
}

class _ReportingReasonDialogState extends State<_ReportingReasonDialog> {
  String _reason = '';

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.consequence case final text?) ...[
            Text(text),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('reporting-reason'),
            onChanged: (value) => setState(() => _reason = value.trim()),
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: InputDecoration(labelText: widget.hint),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _reason.isEmpty
              ? null
              : () => Navigator.pop(context, _reason),
          child: Text(strings.t('confirm')),
        ),
      ],
    );
  }
}

class ReportingStatusScreen extends StatefulWidget {
  const ReportingStatusScreen({
    required this.user,
    required this.repository,
    super.key,
  });

  final AppUser user;
  final ReportRepository repository;

  @override
  State<ReportingStatusScreen> createState() => _ReportingStatusScreenState();
}

class _ReportingStatusScreenState extends State<ReportingStatusScreen> {
  late Future<ReportingStatus> _status = _fetch();
  bool _sending = false;

  Future<ReportingStatus> _fetch() =>
      widget.repository.fetchReportingStatus(widget.user);

  Future<void> _reload() async {
    final result = _fetch();
    setState(() {
      _status = result;
    });
    try {
      await result;
    } on ReportRepositoryException {
      // The FutureBuilder displays the retry action.
    }
  }

  Future<void> _appeal(ReportStrike strike) async {
    final strings = AppLocalizations.of(context);
    final reason = await askReportingReason(
      context,
      title: strings.t('requestStrikeReview'),
      hint: strings.t('strikeAppealHint'),
    );
    if (!mounted || reason == null || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.repository.requestStrikeReview(
        widget.user,
        strike.reportId,
        reason,
      );
      if (mounted) await _reload();
    } on ReportRepositoryException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<ReportingStatus>(
          future: _status,
          builder: (context, snapshot) {
            final status = snapshot.data;
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: strings.back,
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 20,
                      ),
                      style: IconButton.styleFrom(
                        side: BorderSide(color: colors.outline),
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    strings.t('reportingStatus'),
                    style: theme.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 20),
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      status == null)
                    const Center(child: CircularProgressIndicator())
                  else if (snapshot.hasError || status == null) ...[
                    Text(strings.t('reportingStatusError')),
                    TextButton(
                      onPressed: _reload,
                      child: Text(strings.t('retry')),
                    ),
                  ] else ...[
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: status.suspendedUntil == null
                            ? colors.primaryContainer
                            : colors.errorContainer,
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            status.activeCount == 0
                                ? strings.t('noActiveStrikes')
                                : strings.t('activeStrikes', {
                                    'count': status.activeCount,
                                  }),
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(switch (status.suspendedUntil) {
                            final end? => strings.t('reportingPausedUntil', {
                              'date': formatReportingDate(context, end),
                            }),
                            null => strings.t('reportingStrikePolicy'),
                          }),
                        ],
                      ),
                    ),
                    for (final strike in status.strikes)
                      Card(
                        margin: const EdgeInsets.only(top: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strike.reportNumber,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(strike.reason),
                              const SizedBox(height: 6),
                              Text(
                                strike.overturned
                                    ? strings.t('strikeOverturned')
                                    : strike.isActive
                                    ? strings.t('strikeExpires', {
                                        'date': formatReportingDate(
                                          context,
                                          strike.expiresAt,
                                        ),
                                      })
                                    : strings.t('strikeExpired'),
                              ),
                              if (strike.pendingReview)
                                Text(strings.t('strikeReviewPending')),
                              if (strike.reviewReason case final reason?)
                                Text(
                                  strings.t('strikeReviewDecision', {
                                    'reason': reason,
                                  }),
                                ),
                              if (strike.isActive &&
                                  strike.appealReason == null &&
                                  strike.reviewReason == null)
                                TextButton(
                                  onPressed: _sending
                                      ? null
                                      : () => _appeal(strike),
                                  child: Text(strings.t('requestStrikeReview')),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
