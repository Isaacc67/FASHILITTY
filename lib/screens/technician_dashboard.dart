import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/maintenance_report.dart';
import 'profile_screen.dart';

class TechnicianDashboardScreen extends StatelessWidget {
  const TechnicianDashboardScreen({
    required this.reports,
    required this.user,
    required this.onLogout,
    super.key,
  });

  final List<MaintenanceReport> reports;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final assignedReports = reports
        .where((report) => report.assignedTechnician.startsWith(user.fullName))
        .toList();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(strings.t('technicianDashboard')),
        actions: [
          IconButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    ProfileScreen(user: user, onLogout: onLogout),
              ),
            ),
            tooltip: strings.t('openProfile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            strings.t('welcome', {'name': user.fullName}),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text('${user.institutionalId} · ${strings.t('roleTechnician')}'),
          const SizedBox(height: 24),
          Text(
            strings.t('assignedJobs'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (assignedReports.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(strings.t('noAssignedJobs')),
              ),
            ),
          for (final report in assignedReports)
            Card(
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
                    Text('${report.id} · ${report.location}'),
                    Text(
                      '${strings.dataLabel(report.priority)} · '
                      '${strings.dataLabel(report.status)}',
                    ),
                    if (report.dueAt != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${strings.t('dueDate')}: '
                        '${report.dueAt!.day}/${report.dueAt!.month}/${report.dueAt!.year}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                    if (report.internalNotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.t('internalNotes'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(report.internalNotes),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
