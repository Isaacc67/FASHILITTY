import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/maintenance_report.dart';
import '../../services/reports/report_repository.dart';
import '../../services/reports/report_draft_store.dart';
import '../../services/reports/report_history_store.dart';
import '../../services/rewards/rewards_repository.dart';
import '../../services/users/technician_repository.dart';
import '../../widgets/auth/auth_scope.dart';
import '../admin_dashboard.dart';
import '../reporter_home.dart';
import 'reset_password_screen.dart';
import 'start_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    required this.reportRepository,
    required this.technicianRepository,
    required this.rewardsRepository,
    this.reportDraftStore,
    this.reportHistoryStore,
    super.key,
  });

  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;
  final RewardsRepository rewardsRepository;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;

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
      key: ValueKey((user.id, user.role)),
      user: user,
      onLogout: authRepository.signOut,
      reportRepository: reportRepository,
      technicianRepository: technicianRepository,
      rewardsRepository: rewardsRepository,
      reportDraftStore: reportDraftStore,
      reportHistoryStore: reportHistoryStore,
    );
  }
}

class _ReportDashboard extends StatefulWidget {
  const _ReportDashboard({
    required this.user,
    required this.onLogout,
    required this.reportRepository,
    required this.technicianRepository,
    required this.rewardsRepository,
    required this.reportDraftStore,
    required this.reportHistoryStore,
    super.key,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final ReportRepository reportRepository;
  final TechnicianRepository technicianRepository;
  final RewardsRepository rewardsRepository;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;

  @override
  State<_ReportDashboard> createState() => _ReportDashboardState();
}

class _ReportDashboardState extends State<_ReportDashboard> {
  List<MaintenanceReport>? _reports;
  String? _error;
  bool _offline = false;
  DateTime? _lastRefreshedAt;

  ReportHistoryStore? get _historyStore =>
      widget.user.role == UserRole.reporter ? widget.reportHistoryStore : null;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _error = null);
    final reporterId = widget.user.id;
    try {
      final reports = await widget.reportRepository.fetchReports(widget.user);
      if (!mounted) return;
      DateTime? lastRefreshedAt;
      try {
        lastRefreshedAt = await _historyStore?.replace(reporterId, reports);
      } on Exception {
        // Live results remain usable if the device cache is unavailable.
      }
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _offline = false;
        _lastRefreshedAt = lastRefreshedAt;
      });
    } on ReportConnectionException catch (error) {
      final historyStore = _historyStore;
      if (!mounted) return;
      if (historyStore == null) {
        setState(() => _error = error.message);
        return;
      }
      ReportHistorySnapshot cached;
      try {
        cached = await historyStore.load(reporterId);
      } on Exception {
        cached = const ReportHistorySnapshot([]);
      }
      if (!mounted) return;
      setState(() {
        _reports = cached.reports;
        _offline = true;
        _lastRefreshedAt = cached.lastRefreshedAt;
      });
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
        rewardsRepository: widget.rewardsRepository,
        user: widget.user,
        onLogout: widget.onLogout,
        reportDraftStore: widget.reportDraftStore,
        reportHistoryStore: _historyStore,
        initiallyOffline: _offline,
        initialHistoryRefresh: _lastRefreshedAt,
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
