import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/maintenance_report.dart';
import '../../services/reports/report_repository.dart';
import '../../services/users/technician_repository.dart';
import '../../widgets/auth/auth_scope.dart';
import '../admin_dashboard.dart';
import '../reporter_home.dart';
import '../technician_dashboard.dart';
import 'reset_password_screen.dart';
import 'start_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    required this.reportRepository,
    required this.technicianRepository,
    super.key,
  });

  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;

  @override
  Widget build(BuildContext context) {
    final authRepository = AuthScope.watch(context);
    final user = authRepository.currentUser;

    if (authRepository.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (authRepository.isPasswordRecovery) {
      return const ResetPasswordScreen();
    }
    if (user == null) return const StartScreen();

    return _ReportDashboard(
      key: ValueKey(user.id),
      user: user,
      onLogout: authRepository.signOut,
      reportRepository: reportRepository,
      technicianRepository: technicianRepository,
    );
  }
}

class _ReportDashboard extends StatefulWidget {
  const _ReportDashboard({
    required this.user,
    required this.onLogout,
    required this.reportRepository,
    required this.technicianRepository,
    super.key,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;

  @override
  State<_ReportDashboard> createState() => _ReportDashboardState();
}

class _ReportDashboardState extends State<_ReportDashboard> {
  List<MaintenanceReport>? _reports;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _error = null);
    try {
      final reports = await widget.reportRepository.fetchReports(widget.user);
      if (!mounted) return;
      setState(() => _reports = reports);
    } on ReportRepositoryException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = _reports;
    if (reports == null && _error == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 42),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loadReports,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return switch (widget.user.role) {
      UserRole.reporter => ReporterHomeScreen(
        reports: reports!,
        reportRepository: widget.reportRepository,
        user: widget.user,
        onLogout: widget.onLogout,
      ),
      UserRole.technician => TechnicianDashboardScreen(
        reports: reports!,
        user: widget.user,
        onLogout: widget.onLogout,
      ),
      UserRole.administrator => AdminDashboardScreen(
        reports: reports!,
        reportRepository: widget.reportRepository,
        technicianRepository: widget.technicianRepository,
        user: widget.user,
        onLogout: widget.onLogout,
      ),
    };
  }
}
