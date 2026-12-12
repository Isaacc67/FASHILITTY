import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../services/reports/report_repository.dart';
import '../../services/reports/report_draft_store.dart';
import '../../services/reports/report_history_store.dart';
import '../../services/rewards/rewards_repository.dart';
import '../../services/users/technician_repository.dart';
import '../../widgets/auth/auth_scope.dart';
import '../admin_dashboard.dart';
import '../reporter_home.dart';
import 'reset_password_screen.dart';
import 'google_profile_screen.dart';
import 'start_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    required this.reportRepository,
    required this.technicianRepository,
    required this.rewardsRepository,
    this.reportDraftStore,
    this.reportHistoryStore,
    this.adminHistoryStore,
    super.key,
  });

  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;
  final RewardsRepository rewardsRepository;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;
  final ReportHistoryStore? adminHistoryStore;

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
    if (authRepository.needsGoogleProfile) return const GoogleProfileScreen();
    if (user == null) return const StartScreen();

    return switch (user.role) {
      UserRole.reporter => ReporterHomeScreen(
        key: ValueKey(user.id),
        user: user,
        onLogout: authRepository.signOut,
        reportRepository: reportRepository,
        rewardsRepository: rewardsRepository,
        reportDraftStore: reportDraftStore,
        reportHistoryStore: reportHistoryStore,
      ),
      UserRole.administrator => AdminDashboardScreen(
        key: ValueKey(user.id),
        user: user,
        onLogout: authRepository.signOut,
        reportRepository: reportRepository,
        technicianRepository: technicianRepository,
        historyStore: adminHistoryStore,
      ),
    };
  }
}
