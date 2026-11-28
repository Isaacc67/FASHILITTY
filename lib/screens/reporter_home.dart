import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import 'create_report.dart';
import 'profile_screen.dart';
import 'report_status.dart';

class ReporterHomeScreen extends StatefulWidget {
  const ReporterHomeScreen({
    required this.reports,
    super.key,
    this.user,
    this.onLogout,
  });

  final List<MaintenanceReport> reports;
  final AppUser? user;
  final VoidCallback? onLogout;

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
          SnackBar(
            content: Text(AppLocalizations.of(context).t('reportAdded')),
          ),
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

  void _openProfile() {
    final user = widget.user;
    final onLogout = widget.onLogout;
    if (user == null || onLogout == null) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(user: user, onLogout: onLogout),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(strings.t('reporterDashboard')),
        actions: [
          if (widget.onLogout != null)
            IconButton(
              onPressed: _openProfile,
              tooltip: strings.t('openProfile'),
              icon: const Icon(Icons.account_circle_outlined),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createReport,
        label: Text(strings.t('newReport')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.user != null) ...[
            Text(
              strings.t('welcome', {'name': widget.user!.fullName}),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              '${widget.user!.institutionalId} · ${strings.t('roleReporter')}',
            ),
            const SizedBox(height: 24),
          ],
          Text(
            strings.t('myReports'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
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
                      Text(
                        '${report.id} · '
                        '${report.submittedDateLabelFor(strings.locale.languageCode)}',
                      ),
                      Text(report.location),
                      Text(
                        '${strings.dataLabel(report.priority)} · '
                        '${strings.dataLabel(report.status)}',
                      ),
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
