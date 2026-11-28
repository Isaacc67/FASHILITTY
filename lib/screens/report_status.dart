import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/maintenance_report.dart';

class ReportStatusScreen extends StatelessWidget {
  const ReportStatusScreen({required this.report, super.key});

  final MaintenanceReport report;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final statusLevel = switch (report.status) {
      'Under Review' => 1,
      'In Progress' => 2,
      'Resolved' => 3,
      _ => 0,
    };

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.back),
        ),
        title: Text(strings.t('reportTitle', {'id': report.id})),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.t('submittedLabel', {
                      'value': report.submittedDateLabelFor(
                        strings.locale.languageCode,
                      ),
                    }),
                  ),
                  Text(strings.t('locationLabel', {'value': report.location})),
                  Text(
                    strings.t('categoryLabel', {
                      'value': strings.dataLabel(report.category),
                    }),
                  ),
                  Text(
                    strings.t('statusLabel', {
                      'value': strings.dataLabel(report.status),
                    }),
                  ),
                  Text(
                    strings.t('priorityLabel', {
                      'value': strings.dataLabel(report.priority),
                    }),
                  ),
                  Text(
                    strings.t('assignedTo', {
                      'name': strings.dataLabel(report.assignedTechnician),
                    }),
                  ),
                  const SizedBox(height: 12),
                  Text(report.description),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            strings.t('progress'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          _ProgressRow(
            number: 1,
            title: strings.t('reportSubmitted'),
            detail: strings.t('reportReceived'),
          ),
          if (statusLevel >= 1)
            _ProgressRow(
              number: 2,
              title: strings.t('underReviewTimeline'),
              detail: strings.t('detailsReviewed'),
            ),
          if (report.assignedTechnician != 'Unassigned')
            _ProgressRow(
              number: 3,
              title: strings.t('technicianAssigned'),
              detail: report.assignedTechnician,
            ),
          if (statusLevel >= 2)
            _ProgressRow(
              number: 4,
              title: strings.t('maintenanceStarted'),
              detail: strings.t('workStarted'),
            ),
          if (statusLevel >= 3)
            _ProgressRow(
              number: 5,
              title: strings.t('problemResolved'),
              detail: strings.t('reportCompleted'),
            ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.number,
    required this.title,
    required this.detail,
  });

  final int number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 28, child: Text('$number.')),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                Text(detail),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
