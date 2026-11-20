import 'package:material_ui/material_ui.dart';

import '../data/sample_data.dart';
import '../models/maintenance_report.dart';
import 'admin_dashboard_screen.dart';
import 'reporter_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final List<MaintenanceReport> _reports;

  @override
  void initState() {
    super.initState();
    _reports = sampleReports.map((report) => report.copy()).toList();
  }

  void _openReporterScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReporterHomeScreen(reports: _reports),
      ),
    );
  }

  void _openAdminScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdminDashboardScreen(reports: _reports),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TARCare')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.home_repair_service, size: 80, color: Colors.teal),
            const SizedBox(height: 16),
            Text(
              'Campus Facility Maintenance',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose how you want to continue.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => _openReporterScreen(context),
              icon: const Icon(Icons.person),
              label: const Text('Continue as Reporter'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _openAdminScreen(context),
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text('Continue as Administrator'),
            ),
          ],
        ),
      ),
    );
  }
}
