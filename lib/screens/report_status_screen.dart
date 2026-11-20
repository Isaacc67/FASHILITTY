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
      appBar: AppBar(title: Text('Report ${report.id}')),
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
                  Text('Photo evidence: ${report.hasPhoto ? 'Added' : 'None'}'),
                  const SizedBox(height: 12),
                  Text(report.description),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Progress', style: Theme.of(context).textTheme.titleLarge),
          const ListTile(
            leading: Icon(Icons.check_circle, color: Colors.green),
            title: Text('Report submitted'),
            subtitle: Text('The maintenance team received the report.'),
          ),
          if (statusLevel >= 1)
            const ListTile(
              leading: Icon(Icons.visibility, color: Colors.blue),
              title: Text('Under review'),
              subtitle: Text('Facilities reviewed the report details.'),
            ),
          if (report.assignedTechnician != 'Unassigned')
            ListTile(
              leading: const Icon(Icons.person_pin, color: Colors.indigo),
              title: const Text('Technician assigned'),
              subtitle: Text(report.assignedTechnician),
            ),
          if (statusLevel >= 2)
            const ListTile(
              leading: Icon(Icons.engineering, color: Colors.orange),
              title: Text('Maintenance work started'),
              subtitle: Text('A technician is handling the problem.'),
            ),
          if (statusLevel >= 3)
            const ListTile(
              leading: Icon(Icons.task_alt, color: Colors.green),
              title: Text('Problem resolved'),
              subtitle: Text('The report has been completed.'),
            ),
        ],
      ),
    );
  }
}
