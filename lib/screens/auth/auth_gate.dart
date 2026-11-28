import 'package:material_ui/material_ui.dart';

import '../../data/sample_data.dart';
import '../../models/app_user.dart';
import '../../models/maintenance_report.dart';
import '../../services/users/technician_repository.dart';
import '../../widgets/auth/auth_scope.dart';
import '../admin_dashboard.dart';
import '../reporter_home.dart';
import '../technician_dashboard.dart';
import 'reset_password_screen.dart';
import 'start_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({required this.technicianRepository, super.key});

  final TechnicianRepository technicianRepository;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final List<MaintenanceReport> _reports;

  @override
  void initState() {
    super.initState();
    _reports = sampleReports.map((report) => report.copy()).toList();
  }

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

    void signOut() {
      authRepository.signOut();
    }

    return switch (user.role) {
      UserRole.reporter => ReporterHomeScreen(
        key: ValueKey(user.id),
        reports: _reports,
        user: user,
        onLogout: signOut,
      ),
      UserRole.technician => TechnicianDashboardScreen(
        key: ValueKey(user.id),
        reports: _reports,
        user: user,
        onLogout: signOut,
      ),
      UserRole.administrator => AdminDashboardScreen(
        key: ValueKey(user.id),
        reports: _reports,
        technicianRepository: widget.technicianRepository,
        user: user,
        onLogout: signOut,
      ),
    };
  }
}
