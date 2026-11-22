import 'package:material_ui/material_ui.dart';

import '../models/maintenance_report.dart';

class ReportStatusScreen extends StatelessWidget {
  const ReportStatusScreen({required this.report, super.key});

  final MaintenanceReport report;

  @override
  Widget build(BuildContext context) {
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
          child: const Text('Back'),
        ),
        title: Text('Report ${report.id}'),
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
                  Text('Submitted: ${report.submittedDateLabel}'),
                  Text('Location: ${report.location}'),
                  Text('Category: ${report.category}'),
                  Text('Status: ${report.status}'),
                  Text('Priority: ${report.priority}'),
                  Text('Assigned to: ${report.assignedTechnician}'),
                  const SizedBox(height: 12),
                  Text(report.description),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Progress', style: Theme.of(context).textTheme.titleLarge),
          const _ProgressRow(
            number: 1,
            title: 'Report submitted',
            detail: 'Report received.',
          ),
          if (statusLevel >= 1)
            const _ProgressRow(
              number: 2,
              title: 'Under review',
              detail: 'Details reviewed.',
            ),
          if (report.assignedTechnician != 'Unassigned')
            _ProgressRow(
              number: 3,
              title: 'Technician assigned',
              detail: report.assignedTechnician,
            ),
          if (statusLevel >= 2)
            const _ProgressRow(
              number: 4,
              title: 'Maintenance work started',
              detail: 'Work has started.',
            ),
          if (statusLevel >= 3)
            const _ProgressRow(
              number: 5,
              title: 'Problem resolved',
              detail: 'Report completed.',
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
