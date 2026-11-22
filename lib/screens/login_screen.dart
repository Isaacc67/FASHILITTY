import 'package:material_ui/material_ui.dart';

import '../data/sample_data.dart';
import '../data/sample_technicians.dart';
import '../models/maintenance_report.dart';
import '../models/technician.dart';
import 'admin_dashboard_screen.dart';
import 'reporter_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final List<MaintenanceReport> _reports;
  late final List<Technician> _technicians;

  @override
  void initState() {
    super.initState();
    _reports = sampleReports.map((report) => report.copy()).toList();
    _technicians = sampleTechnicians
        .map((technician) => technician.copy())
        .toList();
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
        builder: (context) =>
            AdminDashboardScreen(reports: _reports, technicians: _technicians),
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
            Text(
              'TARCare',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => _openReporterScreen(context),
              child: const Text('Reporter'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _openAdminScreen(context),
              child: const Text('Administrator'),
            ),
          ],
        ),
      ),
    );
  }
}
