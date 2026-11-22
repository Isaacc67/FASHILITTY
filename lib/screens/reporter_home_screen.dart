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
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Report added.')));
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
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        title: const Text('Reporter Dashboard'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createReport,
        label: const Text('New Report'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('My Reports', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final report in widget.reports)
            Card(
              child: InkWell(
                onTap: () => _viewReport(report),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text('${report.id} · ${report.submittedDateLabel}'),
                      Text(report.location),
                      Text('${report.priority} priority · ${report.status}'),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
