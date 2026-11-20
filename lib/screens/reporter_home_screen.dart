import 'package:material_ui/material_ui.dart';

import '../models/maintenance_report.dart';
import 'create_report_screen.dart';
import 'report_status_screen.dart';

class ReporterHomeScreen extends StatefulWidget {
  const ReporterHomeScreen({required this.reports, super.key});

  final List<MaintenanceReport> reports;

  @override
  State<ReporterHomeScreen> createState() => _ReporterHomeScreenState();
}

class _ReporterHomeScreenState extends State<ReporterHomeScreen> {
  Future<void> _createReport() async {
    final report = await Navigator.push<MaintenanceReport>(
      context,
      MaterialPageRoute(
        builder: (context) => CreateReportScreen(reportId: _nextReportId()),
      ),
    );

    if (report != null) {
      setState(() {
        widget.reports.insert(0, report);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted successfully.')),
        );
      }
    }
  }

  String _nextReportId() {
    var highestNumber = 1000;
    for (final report in widget.reports) {
      final number = int.tryParse(report.id.replaceFirst('TC-', ''));
      if (number != null && number > highestNumber) {
        highestNumber = number;
      }
    }
    return 'TC-${highestNumber + 1}';
  }

  void _viewReport(MaintenanceReport report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportStatusScreen(report: report),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reporter Dashboard')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createReport,
        icon: const Icon(Icons.add),
        label: const Text('New Report'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('My Reports', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final report in widget.reports)
            Card(
              child: ListTile(
                leading: const Icon(Icons.build_circle_outlined),
                title: Text(report.title),
                subtitle: Text(
                  '${report.id} · ${report.submittedDateLabel}\n'
                  '${report.location}\n'
                  '${report.priority} priority · ${report.status}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _viewReport(report),
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
