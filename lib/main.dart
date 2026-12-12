import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'l10n/app_localizations.dart';
import 'screens/auth/auth_gate.dart';
import 'services/auth/auth_repository.dart';
import 'services/auth/profile_cache.dart';
import 'services/auth/supabase_auth_repository.dart';
import 'services/reports/report_draft_store.dart';
import 'services/reports/report_history_store.dart';
import 'services/reports/report_repository.dart';
import 'services/reports/supabase_report_repository.dart';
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
  final supportsSqlite =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);
  final authRepository = SupabaseAuthRepository(
    client,
    profileCache: supportsSqlite ? SqliteProfileCache() : null,
  );
  final settingsController = AppSettingsController();
  await Future.wait([supabaseInitialization, settingsController.load()]);
  runApp(
    FashilittyApp(
      authRepository: authRepository,
      reportRepository: SupabaseReportRepository(client),
      rewardsRepository: SupabaseRewardsRepository(client),
      technicianRepository: SupabaseTechnicianRepository(client),
      settingsController: settingsController,
      reportDraftStore: supportsSqlite ? SqliteReportDraftStore() : null,
      reportHistoryStore: supportsSqlite ? SqliteReportHistoryStore() : null,
      adminHistoryStore: supportsSqlite
          ? SqliteReportHistoryStore.admin()
          : null,
    ),
  );
}

class FashilittyApp extends StatelessWidget {
  FashilittyApp({
    required this.authRepository,
    required this.technicianRepository,
    required this.reportRepository,
    required this.rewardsRepository,
    AppSettingsController? settingsController,
    this.reportDraftStore,
    this.reportHistoryStore,
    this.adminHistoryStore,
    super.key,
  }) : settingsController = settingsController ?? AppSettingsController();

  final AuthRepository authRepository;
  final TechnicianRepository technicianRepository;
  final ReportRepository reportRepository;
  final RewardsRepository rewardsRepository;
  final AppSettingsController settingsController;
  final ReportDraftStore? reportDraftStore;
  final ReportHistoryStore? reportHistoryStore;
  final ReportHistoryStore? adminHistoryStore;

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
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: child ?? const SizedBox.shrink(),
            ),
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
              adminHistoryStore: adminHistoryStore,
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
