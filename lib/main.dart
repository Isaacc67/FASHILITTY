import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'data/sample_data.dart';
import 'l10n/app_localizations.dart';
import 'screens/auth/auth_gate.dart';
import 'services/auth/auth_repository.dart';
import 'services/auth/supabase_auth_repository.dart';
import 'services/reports/in_memory_report_repository.dart';
import 'services/reports/report_draft_store.dart';
import 'services/reports/report_history_store.dart';
import 'services/reports/report_repository.dart';
import 'services/reports/supabase_report_repository.dart';
import 'services/rewards/in_memory_rewards_repository.dart';
import 'services/rewards/rewards_repository.dart';
import 'services/rewards/supabase_rewards_repository.dart';
import 'services/users/supabase_technician_repository.dart';
import 'services/users/technician_repository.dart';
import 'settings/app_settings_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/auth/auth_scope.dart';
import 'widgets/settings/settings_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!AppConfig.hasSupabaseConfiguration) {
    runApp(const _ConfigurationErrorApp());
    return;
  }

  // Start listening for auth callbacks before Supabase finishes processing the
  // initial deep link. Otherwise a password-recovery event can be missed when
  // the email link launches a fully closed app.
  final supabaseInitialization = Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
  final client = Supabase.instance.client;
  final authRepository = SupabaseAuthRepository(client);
  final settingsController = AppSettingsController();
  await Future.wait([supabaseInitialization, settingsController.load()]);

  final supportsSqlite =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);
  runApp(
    FashilittyApp(
      authRepository: authRepository,
      reportRepository: SupabaseReportRepository(client),
      rewardsRepository: SupabaseRewardsRepository(client),
      technicianRepository: SupabaseTechnicianRepository(client),
      settingsController: settingsController,
      reportDraftStore: supportsSqlite ? SqliteReportDraftStore() : null,
      reportHistoryStore: supportsSqlite ? SqliteReportHistoryStore() : null,
    ),
  );
}

class FashilittyApp extends StatelessWidget {
  FashilittyApp({
    required this.authRepository,
    required this.technicianRepository,
    ReportRepository? reportRepository,
    RewardsRepository? rewardsRepository,
    AppSettingsController? settingsController,
    this.reportDraftStore,
    this.reportHistoryStore,
    super.key,
  }) : reportRepository =
           reportRepository ?? InMemoryReportRepository(sampleReports),
       rewardsRepository = rewardsRepository ?? InMemoryRewardsRepository(),
       settingsController = settingsController ?? AppSettingsController();

  final AuthRepository authRepository;
  final TechnicianRepository technicianRepository;
  final ReportRepository reportRepository;
  final RewardsRepository rewardsRepository;
  final AppSettingsController settingsController;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: settingsController,
      child: AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) => AuthScope(
          repository: authRepository,
          child: MaterialApp(
            title: 'FASHILITTY',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settingsController.themeMode,
            locale: settingsController.locale,
            supportedLocales: const [Locale('en'), Locale('ms'), Locale('zh')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: AuthGate(
              reportRepository: reportRepository,
              rewardsRepository: rewardsRepository,
              technicianRepository: technicianRepository,
              reportDraftStore: reportDraftStore,
              reportHistoryStore: reportHistoryStore,
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfigurationErrorApp extends StatelessWidget {
  const _ConfigurationErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FASHILITTY',
      theme: AppTheme.light,
      home: const Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Supabase configuration is missing. Run the app with '
                '--dart-define-from-file=config/supabase.json.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
