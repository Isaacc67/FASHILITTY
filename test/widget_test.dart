import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/main.dart';
import 'package:tarcare/models/app_user.dart';
import 'package:tarcare/models/app_notification.dart';
import 'package:tarcare/models/maintenance_report.dart';
import 'package:tarcare/models/report_reference.dart';
import 'package:tarcare/models/reporting_status.dart';
import 'package:tarcare/models/reward_models.dart';
import 'package:tarcare/models/technician.dart';
import 'package:tarcare/services/auth/auth_repository.dart';
import 'package:tarcare/services/auth/profile_cache.dart';
import 'package:tarcare/services/reports/report_draft_store.dart';
import 'package:tarcare/services/reports/report_history_store.dart';
import 'package:tarcare/services/reports/report_repository.dart';
import 'package:tarcare/services/rewards/rewards_repository.dart';
import 'package:tarcare/services/users/technician_repository.dart';
import 'package:tarcare/settings/app_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_memory_report_repository.dart';
import 'support/in_memory_rewards_repository.dart';
import 'support/sample_data.dart';

void main() {
  testWidgets('admin filters the saved report page after losing connection', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: 'ADM001', password: 'test-password');
    final repository = _ReconnectableReportRepository([
      MaintenanceReport(
        id: 'FASH-004100',
        databaseId: 'saved-admin-report',
        title: 'Loose handrail',
        location: 'Library',
        category: 'General',
        description: 'Needs repair',
      ),
      MaintenanceReport(
        id: 'FASH-004101',
        databaseId: 'other-admin-report',
        title: 'Broken window',
        location: 'Cafeteria',
        category: 'General',
        description: 'Needs repair',
      ),
    ])..online = true;
    final history = _TestReportHistoryStore();
    await tester.pumpWidget(
      _testApp(
        authRepository: auth,
        reportRepository: repository,
        adminHistoryStore: history,
      ),
    );
    await tester.pumpAndSettle();
    expect((await history.load(auth.currentUser!.id)).reports, hasLength(2));

    repository.online = false;
    final search = find.byKey(const Key('admin-report-search'));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(search, 230, scrollable: scrollable);
    await tester.enterText(search, 'handrail');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final offlineMessage = find.textContaining('latest saved report page');
    await tester.scrollUntilVisible(
      offlineMessage,
      220,
      scrollable: scrollable,
    );
    expect(offlineMessage, findsOneWidget);
    final report = find.byKey(const Key('admin-report-card-FASH-004100'));
    await tester.scrollUntilVisible(report, 220, scrollable: scrollable);
    expect(
      find.byKey(const Key('admin-report-card-FASH-004101')),
      findsNothing,
    );
    expect(
      tester
          .widget<InkWell>(
            find.descendant(of: report, matching: find.byType(InkWell)).first,
          )
          .onTap,
      isNull,
    );
  });

  for (final isAdmin in [false, true]) {
    testWidgets(
      '${isAdmin ? 'admin' : 'reporter'} paginates and searches older reports',
      (tester) async {
        final auth = _TestAuthRepository();
        await auth.signIn(
          institutionalId: isAdmin ? 'ADM001' : '2414248',
          password: 'test-password',
        );
        final repository = InMemoryReportRepository([
          for (int number = 2001; number <= 2011; number++)
            MaintenanceReport(
              id: formatReportReference(number),
              databaseId: 'report-$number',
              reporterId: 'test-student',
              title: 'Facility issue $number',
              description: 'A test facility issue',
              location: 'Library',
              category: 'General',
            ),
        ]);
        await tester.pumpWidget(
          _testApp(authRepository: auth, reportRepository: repository),
        );
        await tester.pumpAndSettle();
        final oldest = find.text('Facility issue 2001');
        final scrollable = find.byType(Scrollable).first;
        final loadMore = find.text('Load more');
        await tester.scrollUntilVisible(
          loadMore,
          400,
          scrollable: scrollable,
          maxScrolls: 40,
        );
        expect(oldest, findsNothing);
        await Scrollable.ensureVisible(tester.element(loadMore), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(loadMore);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(oldest, 200, scrollable: scrollable);
        final search = find.byKey(
          Key(isAdmin ? 'admin-report-search' : 'reporter-report-search'),
        );
        await tester.scrollUntilVisible(
          search,
          -400,
          scrollable: scrollable,
          maxScrolls: 40,
        );
        await tester.enterText(search, 'FASH-002002');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.text('Facility issue 2002'), findsOneWidget);
        expect(find.text('Facility issue 2011'), findsNothing);

        await tester.enterText(search, 'TC-2001');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.text('Facility issue 2001'), findsOneWidget);
        expect(find.text('Facility issue 2002'), findsNothing);
      },
    );
  }

  testWidgets('admin Inbox opens an unlisted report and shows the submitter', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: 'ADM001', password: 'test-password');
    final repository = _ReportIdentityRepository(
      [
        MaintenanceReport(
          id: 'FASH-004001',
          databaseId: 'notification-report',
          reporterId: 'test-student',
          title: 'Earlier report',
          status: 'Resolved',
          location: 'Library',
          category: 'Electrical',
          description: 'A completed report.',
        ),
      ],
      notifications: [
        _notification(
          id: 'completed-report',
          recipientId: 'test-admin',
          type: 'new_report',
          title: 'Earlier report',
        ),
      ],
    );
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    expect(find.text('Earlier report'), findsNothing);
    await tester.tap(find.byKey(const Key('admin-bottom-nav-inbox')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('inbox-notification-completed-report')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification-detail')), findsOneWidget);
    repository.markReadGate.complete();
    await tester.pumpAndSettle();
    final view = find.byKey(const Key('inbox-view-report'));
    await _dragUntilFound(tester, view);
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('Submitted by'), findsOneWidget);
    expect(find.text('Test Student · 2414248'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification-detail')), findsOneWidget);
  });
  test('language and appearance preferences persist', () async {
    SharedPreferences.setMockInitialValues({});
    final firstController = AppSettingsController();
    await firstController.load();
    await firstController.setLanguage(AppLanguage.chinese);
    await firstController.setThemeMode(ThemeMode.dark);

    final restoredController = AppSettingsController();
    await restoredController.load();

    expect(restoredController.language, AppLanguage.chinese);
    expect(restoredController.themeMode, ThemeMode.dark);
  });

  testWidgets('shows the FASHILITTY start page', (tester) async {
    await tester.pumpWidget(_testApp());

    expect(find.byKey(const Key('start-logo')), findsOneWidget);
    expect(find.text('FASHILITTY'), findsNothing);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('Malay localizes the start and login screens', (tester) async {
    final settings = AppSettingsController();
    await settings.setLanguage(AppLanguage.malay);
    await tester.pumpWidget(_testApp(settingsController: settings));

    expect(find.text('Log masuk'), findsOneWidget);
    expect(find.text('Cipta akaun'), findsOneWidget);

    await tester.tap(find.text('Log masuk'));
    await tester.pumpAndSettle();
    expect(find.text('ID pengguna'), findsOneWidget);
    expect(find.text('Kata laluan'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Log masuk'));
    await tester.pump();
    expect(find.text('Masukkan ID pelajar atau staf anda.'), findsOneWidget);
    expect(find.text('Masukkan kata laluan anda.'), findsOneWidget);
  });

  testWidgets('Chinese localizes dashboards and report details', (
    tester,
  ) async {
    final settings = AppSettingsController();
    await settings.setLanguage(AppLanguage.chinese);
    final authRepository = _TestAuthRepository();
    await authRepository.signIn(
      institutionalId: '2414248',
      password: 'test-password',
    );
    await tester.pumpWidget(
      _testApp(authRepository: authRepository, settingsController: settings),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的报告'), findsOneWidget);

    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('类别'), findsOneWidget);
    expect(find.text('电气'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('进度'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('进度'), findsOneWidget);
  });

  testWidgets('validates empty login credentials', (tester) async {
    await _openLogin(tester);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
    await tester.pump();

    expect(find.text('Enter your student or staff ID.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('incorrect password appears as an inline error', (tester) async {
    await _openLogin(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '2414248');
    await tester.enterText(fields.at(1), 'wrong-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth-error-banner')), findsOneWidget);
    expect(find.text('The ID or password is incorrect.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('forgot password requests a reset email', (tester) async {
    final authRepository = _TestAuthRepository();
    await tester.pumpWidget(_testApp(authRepository: authRepository));
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Can’t log in?'));
    await tester.pumpAndSettle();

    expect(find.text('Forgot password'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'student@example.com');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();

    expect(authRepository.passwordResetEmail, 'student@example.com');
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('Back to login'), findsOneWidget);
  });

  testWidgets('recovery link opens the new password form', (tester) async {
    await tester.pumpWidget(
      _testApp(authRepository: _TestAuthRepository(passwordRecovery: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create new password'), findsOneWidget);
    expect(find.text('New password'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);
  });

  testWidgets('production login does not display demo accounts', (
    tester,
  ) async {
    await _openLogin(tester);

    expect(find.text('View demo accounts'), findsNothing);
    expect(find.textContaining('Student123!'), findsNothing);
  });

  testWidgets('reporter can log in and log out', (tester) async {
    await _login(tester, id: '2414248', password: 'test-password');

    expect(find.text('My Reports'), findsOneWidget);
    expect(find.text('New Report'), findsOneWidget);

    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();

    expect(find.text('Test Student'), findsOneWidget);
    expect(find.text('Student account'), findsOneWidget);
    await _dragUntilFound(tester, find.text('About FASHILITTY'));
    expect(find.text('About FASHILITTY'), findsOneWidget);

    await _dragUntilFound(tester, find.text('Log out'));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('start-logo')), findsOneWidget);
  });

  testWidgets('reporter dashboard bars float above scrolling content', (
    tester,
  ) async {
    await _login(tester, id: '2414248', password: 'test-password');
    final topBar = find.byKey(const Key('floating-dashboard-top-bar'));
    final bottomBar = find.byKey(const Key('floating-dashboard-bottom-bar'));
    final topBefore = tester.getTopLeft(topBar);
    final bottomBefore = tester.getTopLeft(bottomBar);

    expect(find.byType(BackdropFilter), findsNWidgets(2));
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(topBar), topBefore);
    expect(tester.getTopLeft(bottomBar), bottomBefore);
  });

  testWidgets('reporter can create a maintenance report', (tester) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    expect(find.text('Create Report'), findsOneWidget);
    expect(find.text('Tell us what needs attention.'), findsOneWidget);
    final title = find.byKey(const Key('report-title'));
    final description = find.byKey(const Key('report-description'));
    final submit = find.widgetWithText(ElevatedButton, 'Submit Report');
    await tester.enterText(title, 'AB');
    await tester.enterText(description, '   ');
    await _dragUntilFound(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter between 3 and 120 characters.'), findsOneWidget);
    expect(find.text('Please describe the problem.'), findsOneWidget);
    expect(find.text('Create Report'), findsOneWidget);
    await tester.enterText(title, 'Projector not working');
    await tester.enterText(description, 'The projector does not turn on.');

    final location = find.byKey(const Key('report-location'));
    await tester.ensureVisible(location);
    await tester.tap(location);
    await tester.pumpAndSettle();
    final search = find.byKey(const Key('report-location-search'));
    await tester.enterText(search, 'dk8');
    await tester.pumpAndSettle();
    expect(find.text('Lecture Halls'), findsOneWidget);
    expect(find.text('DK7'), findsNothing);
    await tester.enterText(search, 'swimming');
    await tester.pumpAndSettle();
    expect(find.text('Swimming Pool'), findsOneWidget);
    await tester.enterText(search, 'block m m205');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block M · Room M205'));
    await tester.pumpAndSettle();
    expect(find.text('Block M · Room M205'), findsOneWidget);
    final category = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Electrical').last);
    await tester.pumpAndSettle();

    await _dragUntilFound(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('Projector not working'), findsOneWidget);
    expect(find.text('Report added.'), findsOneWidget);
  });

  testWidgets('reporter resumes and submits a saved draft', (tester) async {
    final drafts = _TestReportDraftStore();
    final auth = _TestAuthRepository();
    final user = await auth.signIn(
      institutionalId: '2414248',
      password: 'test-password',
    );
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportDraftStore: drafts),
    );
    await tester.pumpAndSettle();

    Future<void> openForm() async {
      await tester.tap(find.text('New Report'));
      await tester.pumpAndSettle();
    }

    Future<void> tapFormButton(String label) async {
      final button = find.text(label);
      await _dragUntilFound(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await openForm();
    final title = find.byKey(const Key('report-title'));
    final locationDetails = find.byKey(const Key('report-location-details'));
    await tester.enterText(title, 'Leaking classroom tap');
    await tester.enterText(locationDetails, 'Beside the rear entrance');
    await tester.enterText(
      find.byKey(const Key('report-description')),
      'Water pools under the sink.',
    );
    final location = find.byKey(const Key('report-location'));
    await tester.ensureVisible(location);
    await tester.tap(location);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('report-location-search')),
      'h206',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block H · Room H206').last);
    await tester.pumpAndSettle();
    final category = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plumbing').last);
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    final keep = find.widgetWithText(OutlinedButton, 'Keep Editing');
    final discard = find.widgetWithText(TextButton, 'Discard Changes');
    final save = find.widgetWithText(FilledButton, 'Save Draft and Leave');
    expect(tester.getCenter(keep).dx, tester.getCenter(discard).dx);
    expect(
      tester.getBottomLeft(keep).dy,
      lessThan(tester.getTopLeft(discard).dy),
    );
    expect(tester.getBottomLeft(save).dy, lessThan(tester.getTopLeft(keep).dy));
    expect(tester.getTopLeft(save).dx, tester.getTopLeft(keep).dx);
    expect(tester.getTopRight(save).dx, tester.getTopRight(discard).dx);
    await tester.tap(keep);
    await tester.pumpAndSettle();
    expect(find.text('Leaking classroom tap'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Draft and Leave'));
    await tester.pumpAndSettle();
    expect((await drafts.load(user.id))?.title, 'Leaking classroom tap');
    expect(
      (await drafts.load(user.id))?.locationDetails,
      'Beside the rear entrance',
    );

    expect(find.text('Leaking classroom tap'), findsNothing);
    await openForm();
    expect(find.text('Draft restored from this device.'), findsOneWidget);
    expect(find.text('Water pools under the sink.'), findsOneWidget);
    await tester.enterText(title, 'Unsaved replacement title');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard Changes'));
    await tester.pumpAndSettle();
    await openForm();
    expect(find.text('Leaking classroom tap'), findsOneWidget);
    await tapFormButton('Submit Report');
    expect(find.text('Create Report'), findsNothing);
    expect(find.text('Leaking classroom tap'), findsOneWidget);
    expect(await drafts.load(user.id), isNull);
    expect(
      find.text('Block H · Room H206 — Beside the rear entrance'),
      findsOneWidget,
    );
  });

  testWidgets('an unlisted report location requires an exact spot', (
    tester,
  ) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    final location = find.byKey(const Key('report-location'));
    final details = find.byKey(const Key('report-location-details'));
    expect(
      tester.getTopLeft(location).dy,
      lessThan(tester.getTopLeft(details).dy),
    );
    await tester.enterText(
      find.byKey(const Key('report-title')),
      'Loose handrail',
    );
    await tester.tap(location);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('report-location-search')),
      'walkway',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching locations'), findsOneWidget);
    await tester.tap(find.text('Other location'));
    await tester.pumpAndSettle();
    expect(find.text('Exact spot (required)'), findsOneWidget);

    final category = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipment').last);
    await tester.pumpAndSettle();
    final description = find.byKey(const Key('report-description'));
    await tester.ensureVisible(description);
    await tester.enterText(description, 'The handrail moves when held.');
    await tester.enterText(details, '   ');
    final submit = find.widgetWithText(ElevatedButton, 'Submit Report');
    await _dragUntilFound(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the exact spot for this location.'),
      findsOneWidget,
    );

    const spot = 'Walkway between Block M and the library';
    await tester.enterText(details, spot);
    await _dragUntilFound(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Loose handrail'), findsOneWidget);
    expect(find.text(spot), findsOneWidget);
  });

  testWidgets('reporter opens saved report history and retries online', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    final reporter = await auth.signIn(
      institutionalId: '2414248',
      password: 'test-password',
    );
    final report = MaintenanceReport(
      id: 'FASH-001010',
      databaseId: 'report-1010',
      reporterId: reporter.id,
      title: 'Library light',
      location: 'Library',
      category: 'Electrical',
      description: 'The light above the entrance is flickering.',
      status: 'Submitted',
    );
    final history = _TestReportHistoryStore();
    await history.replace(reporter.id, [report]);
    await history.save(
      'another-reporter',
      MaintenanceReport(
        id: 'FASH-001011',
        databaseId: 'report-1011',
        reporterId: 'another-reporter',
        title: 'Someone else’s report',
        location: 'Library',
        category: 'Electrical',
        description: 'This report should never be displayed here.',
      ),
    );
    final repository = _ReconnectableReportRepository([
      report.copy()..status = 'Under Review',
    ]);
    await tester.pumpWidget(
      _testApp(
        authRepository: auth,
        reportRepository: repository,
        reportHistoryStore: history,
      ),
    );
    await tester.pumpAndSettle();
    final offlineMessage = find.text(
      'Connection unavailable. Showing the last reports saved on this device.',
    );
    expect(offlineMessage, findsOneWidget);
    expect(find.textContaining('Last refreshed:'), findsOneWidget);
    expect(find.text('Library light'), findsOneWidget);
    expect(find.text('Someone else’s report'), findsNothing);
    await tester.tap(find.text('Library light'));
    await tester.pumpAndSettle();
    expect(
      find.text('The light above the entrance is flickering.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('reporter-comment-field')), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    repository.online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(offlineMessage, findsNothing);
    expect(
      (await history.load(reporter.id)).reports.single.status,
      'Under Review',
    );
    expect(
      (await history.load('another-reporter')).reports.single.id,
      'FASH-001011',
    );
    expect(find.textContaining('Last refreshed:'), findsNothing);
    repository.online = false;
    final refresh = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator).first,
    );
    await refresh.onRefresh();
    await tester.pumpAndSettle();
    expect(offlineMessage, findsOneWidget);
    expect(find.textContaining('Last refreshed:'), findsOneWidget);
  });

  testWidgets('reporter filters open, resolved, and rejected reports', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    final reports = [
      for (final (index, status) in [
        'Submitted',
        'Under Review',
        'In Progress',
        'Resolved',
        'Rejected',
      ].indexed)
        MaintenanceReport(
          id: formatReportReference(index + 1020),
          title: 'Example $status report',
          location: 'Library',
          category: 'Electrical',
          description: 'Test report for the history filters.',
          status: status,
        ),
    ];
    await tester.pumpWidget(
      _testApp(
        authRepository: auth,
        reportRepository: InMemoryReportRepository(reports),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> checkFilter(String label, List<String> expected) async {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      for (final report in reports) {
        final card = find.byKey(Key('reporter-report-card-${report.id}'));
        if (expected.contains(report.status)) {
          await tester.scrollUntilVisible(
            card,
            120,
            scrollable: find.byType(Scrollable).first,
          );
          expect(card, findsOneWidget);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
        } else {
          expect(card, findsNothing);
        }
      }
    }

    await checkFilter('Open', ['Submitted', 'Under Review', 'In Progress']);
    await checkFilter('Rejected', ['Rejected']);
    await checkFilter('Resolved', ['Resolved']);
  });

  testWidgets('reporter can view and add report comments', (tester) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    await _dragUntilFound(
      tester,
      find.byKey(const Key('reporter-comment-field')),
    );

    expect(find.text('No comment has been posted.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('reporter-comment-field')),
      'The issue is still happening today.',
    );
    await tester.tap(find.byKey(const Key('reporter-send-comment')));
    await tester.pumpAndSettle();

    expect(find.text('The issue is still happening today.'), findsOneWidget);
  });

  testWidgets('rejected report uses a closed red progress state', (
    tester,
  ) async {
    final report = MaintenanceReport(
      id: 'FASH-002001',
      databaseId: 'test-rejected',
      title: 'Duplicate lighting report',
      location: 'Block H',
      category: 'Electrical',
      description: 'This issue was already reported.',
    );
    final repository = InMemoryReportRepository([report]);
    await repository.updateReport(
      report: report,
      status: 'Rejected',
      priority: 'Low',
      category: report.category,
      location: report.location,
      isEscalated: false,
      changeNote: 'Duplicate report.',
    );
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Rejected'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.block_rounded), findsWidgets);
    await tester.tap(find.text(report.title));
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('Report rejected'));
    expect(find.text('Report rejected'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsWidgets);
  });

  testWidgets('reopened report appears in the reporter progress timeline', (
    tester,
  ) async {
    final report = MaintenanceReport(
      id: 'FASH-002002',
      databaseId: 'test-reopened',
      title: 'Reopened door repair',
      location: 'Block D',
      category: 'General',
      description: 'The repaired door is stuck again.',
      assignedTechnician: 'Test Technician · General',
      assignedTechnicianId: 'test-technician',
    );
    final repository = InMemoryReportRepository([report]);
    await repository.updateReport(
      report: report,
      status: 'Resolved',
      priority: 'Medium',
      category: report.category,
      location: report.location,
      isEscalated: false,
      assignedTechnicianId: report.assignedTechnicianId,
    );
    await repository.updateReport(
      report: report,
      status: 'Under Review',
      priority: 'Medium',
      category: report.category,
      location: report.location,
      isEscalated: false,
      assignedTechnicianId: report.assignedTechnicianId,
    );
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(report.title));
    await tester.pumpAndSettle();

    await _dragUntilFound(tester, find.text('Report reopened'));
    expect(find.text('Report reopened'), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsWidgets);
  });

  testWidgets('direct resolution does not invent earlier progress steps', (
    tester,
  ) async {
    final report = MaintenanceReport(
      id: 'FASH-002003',
      databaseId: 'direct-resolution',
      title: 'Directly resolved test report',
      location: 'Block H',
      category: 'Electrical',
      description: 'A report closed directly after submission.',
      assignedTechnician: 'Test Technician · Electrical',
      assignedTechnicianId: 'test-technician',
    );
    final repository = InMemoryReportRepository([report]);
    await repository.updateReport(
      report: report,
      status: 'Resolved',
      priority: 'Low',
      category: report.category,
      location: report.location,
      isEscalated: false,
      assignedTechnicianId: report.assignedTechnicianId,
    );
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Resolved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(report.title));
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('Problem resolved'));
    expect(find.text('Problem resolved'), findsOneWidget);
    expect(find.text('Under review'), findsNothing);
    expect(find.text('Maintenance work started'), findsNothing);
  });

  testWidgets('report evidence appears for reporters and administrators', (
    tester,
  ) async {
    final repository = InMemoryReportRepository(sampleReports);
    final report = await repository.createReport(
      reporter: const AppUser(
        id: 'test-student',
        fullName: 'Test Student',
        institutionalId: '2414248',
        email: 'student@example.com',
        accountType: AccountType.student,
        role: UserRole.reporter,
      ),
      title: 'Leaking ceiling with photo',
      location: 'Library',
      category: 'Plumbing',
      description: 'Water is dripping near the entrance.',
      evidenceBytes: base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
      evidenceExtension: 'png',
    );

    final reporterAuth = _TestAuthRepository();
    await reporterAuth.signIn(
      institutionalId: '2414248',
      password: 'test-password',
    );
    await tester.pumpWidget(
      _testApp(authRepository: reporterAuth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('reporter-report-thumbnail-${report.id}')),
      findsOneWidget,
    );
    await tester.tap(find.text(report.title));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reporter-report-evidence')), findsOneWidget);

    final adminAuth = _TestAuthRepository();
    await adminAuth.signIn(
      institutionalId: 'ADM001',
      password: 'test-password',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _testApp(authRepository: adminAuth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('admin-report-thumbnail-${report.id}')),
      findsOneWidget,
    );
    await tester.tap(find.text(report.title));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('admin-report-evidence')), findsOneWidget);
  });

  testWidgets('profile keeps the bottom navigation and slides its highlight', (
    tester,
  ) async {
    await _login(tester, id: '2414248', password: 'test-password');
    final highlight = find.byKey(const Key('bottom-nav-highlight'));
    final startingLeft = tester.getTopLeft(highlight).dx;

    await tester.tap(find.byKey(const Key('bottom-nav-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    final movingLeft = tester.getTopLeft(highlight).dx;
    await tester.pumpAndSettle();
    final profileLeft = tester.getTopLeft(highlight).dx;

    expect(movingLeft, greaterThan(startingLeft));
    expect(profileLeft, greaterThan(movingLeft));
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.byKey(const Key('bottom-nav-reports')), findsOneWidget);
    expect(find.byKey(const Key('bottom-nav-inbox')), findsOneWidget);
    expect(find.byKey(const Key('bottom-nav-rewards')), findsOneWidget);
    expect(find.byKey(const Key('bottom-nav-profile')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      tester.getBottomRight(find.byType(ListView).last).dy,
      greaterThan(
        tester
            .getTopLeft(find.byKey(const Key('floating-dashboard-bottom-bar')))
            .dy,
      ),
    );
  });

  testWidgets('profile refreshes when pulled down', (tester) async {
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: 'ADM001', password: 'test-password');
    await tester.pumpWidget(_testApp(authRepository: auth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-bottom-nav-profile')));
    await tester.pumpAndSettle();

    expect(find.text('Refresh profile'), findsNothing);
    expect(find.textContaining('Institutional ID'), findsNothing);
    final profile = find.byKey(const Key('profile-scroll-view'));
    await tester.dragFrom(
      tester.getTopLeft(profile) + const Offset(100, 80),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    expect(auth.profileRefreshCount, 1);
  });

  testWidgets('offline Rewards refresh shows Retry and keeps points visible', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    final rewards = _ReconnectableRewardsRepository();
    await tester.pumpWidget(
      _testApp(authRepository: auth, rewardsRepository: rewards),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bottom-nav-rewards')));
    await tester.pumpAndSettle();

    rewards.offline = true;
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(find.text('Could not load rewards.'), findsOneWidget);
    expect(find.byKey(const Key('reward-total-points')), findsOneWidget);

    rewards.offline = false;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load rewards.'), findsNothing);
    expect(find.byKey(const Key('reward-total-points')), findsOneWidget);
  });

  testWidgets('reporter can open points badges frames and leaderboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.byKey(const Key('bottom-nav-profile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-rewards-card')), findsOneWidget);
    expect(find.text('280 pts'), findsOneWidget);
    expect(find.text('Campus Helper'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-rewards-card')));
    await tester.pumpAndSettle();

    expect(find.text('Points and achievements'), findsOneWidget);
    expect(
      find.byKey(const Key('floating-dashboard-bottom-bar')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('bottom-nav-rewards')), findsOneWidget);
    expect(find.byKey(const Key('rewards-back-button')), findsNothing);
    expect(find.byKey(const Key('reward-total-points')), findsOneWidget);
    expect(find.text('280'), findsOneWidget);
    expect(find.byKey(const Key('leaderboard-participation')), findsNothing);

    await _dragUntilFound(tester, find.byKey(const Key('monthly-leaderboard')));
    expect(find.byKey(const Key('leaderboard-avatar-1')), findsOneWidget);
    expect(find.byKey(const Key('leaderboard-avatar-3')), findsOneWidget);
    for (var rank = 1; rank <= 10; rank++) {
      expect(find.byKey(Key('leaderboard-entry-$rank')), findsOneWidget);
    }
    expect(find.byKey(const Key('leaderboard-entry-11')), findsNothing);
    expect(find.text('Empty slot'), findsNWidgets(7));

    await _dragUntilFound(tester, find.byKey(const Key('reward-frames-link')));
    await tester.tap(find.byKey(const Key('reward-frames-link')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reward-frames-list')), findsOneWidget);
    expect(find.byKey(const Key('reward-frame-helper')), findsOneWidget);
    await tester.tap(find.byKey(const Key('reward-frames-back-button')));
    await tester.pumpAndSettle();

    await _dragUntilFound(tester, find.byKey(const Key('reward-badges-link')));
    await tester.tap(find.byKey(const Key('reward-badges-link')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reward-badges-list')), findsOneWidget);
    expect(find.byKey(const Key('achievement-first_step')), findsOneWidget);
    await tester.tap(find.byKey(const Key('reward-badges-back-button')));
    await tester.pumpAndSettle();

    await _dragUntilFound(
      tester,
      find.byKey(const Key('recent-points-expansion')),
    );
    expect(find.text('FASH-001002'), findsNothing);
    await tester.tap(find.byKey(const Key('recent-points-expansion')));
    await tester.pumpAndSettle();
    expect(find.text('FASH-001002'), findsOneWidget);
    await tester.tap(find.byKey(const Key('recent-points-expansion')));
    await tester.pumpAndSettle();

    await _dragUntilFound(tester, find.text('How to earn points'));
    expect(find.text('How to earn points'), findsOneWidget);
  });

  testWidgets('third strike pauses reporting and can be appealed from Inbox', (
    tester,
  ) async {
    final reports = List.generate(
      3,
      (index) => MaintenanceReport(
        id: formatReportReference(4000 + index),
        databaseId: 'moderation-$index',
        reporterId: 'test-student',
        title: 'Review report $index',
        location: 'Block H',
        category: 'General',
        description: 'Report submitted for moderation.',
      ),
    );
    final repository = InMemoryReportRepository(reports);
    final adminAuth = _TestAuthRepository();
    final admin = await adminAuth.signIn(
      institutionalId: 'ADM001',
      password: 'test-password',
    );
    for (final report in reports.take(2)) {
      await repository.moderateReport(
        admin: admin,
        report: report,
        action: StrikeAction.issue,
        reason: 'Confirmed false report',
      );
    }
    await tester.pumpWidget(
      _testApp(authRepository: adminAuth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('Review report 2'));
    await tester.tap(find.text('Review report 2'));
    await tester.pumpAndSettle();
    final moderate = find.byKey(const Key('moderate-report-action'));
    await _dragUntilFound(tester, moderate);
    await tester.tap(moderate);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('pause new submissions for 7 days'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('reporting-reason')),
      'False report confirmed',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final reporterAuth = _TestAuthRepository();
    final reporter = await reporterAuth.signIn(
      institutionalId: '2414248',
      password: 'test-password',
    );
    final status = await repository.fetchReportingStatus(reporter);
    expect(status.activeCount, 3);
    expect(status.suspendedUntil, isNotNull);
    await tester.pumpWidget(
      _testApp(authRepository: reporterAuth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();
    expect(find.text('Report submissions paused'), findsOneWidget);
    expect(
      find.textContaining('You can submit new reports again on'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('bottom-nav-inbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Strike issued').first);
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('Reporting status'));
    await tester.tap(find.text('Reporting status'));
    await tester.pumpAndSettle();
    expect(find.text('Active strikes: 3 / 3'), findsOneWidget);
    final request = find.text('Request a review').first;
    await _dragUntilFound(tester, request);
    await tester.tap(request);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('reporting-reason')),
      'I have evidence for review.',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Review requested'), findsOneWidget);
    final appealed = (await repository.fetchReportingStatus(reporter)).strikes
        .singleWhere((strike) => strike.pendingReview);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      _testApp(authRepository: adminAuth, reportRepository: repository),
    );
    await tester.pumpAndSettle();
    await _selectAdminReportStatus(tester, 'Rejected');
    final appealedCard = find.byKey(
      Key('admin-report-card-${appealed.reportNumber}'),
    );
    await _dragUntilFound(tester, appealedCard);
    await Scrollable.ensureVisible(tester.element(appealedCard), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(appealedCard);
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, moderate);
    await tester.tap(moderate);
    await tester.pumpAndSettle();
    final review = find.byType(AlertDialog);
    expect(
      find.descendant(of: review, matching: find.text('Strike issued')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: review,
        matching: find.text('I have evidence for review.'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Overturn strike'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reporting-reason')), findsOneWidget);
  });

  testWidgets('user can edit profile and open photo source choices', (
    tester,
  ) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();

    expect(find.text('2414248'), findsOneWidget);
    expect(find.text('student@example.com'), findsOneWidget);

    await tester.tap(find.byKey(const Key('change-profile-photo')));
    await tester.pumpAndSettle();
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Choose from library'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Updated Student');
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('UPDATED STUDENT'), findsOneWidget);
    expect(find.text('Profile updated.'), findsOneWidget);
  });

  testWidgets('user can change password after confirming current password', (
    tester,
  ) async {
    final authRepository = _TestAuthRepository();
    await _login(
      tester,
      id: '2414248',
      password: 'test-password',
      authRepository: authRepository,
    );
    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('Change Password'));
    await tester.tap(find.text('Change Password'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), 'wrong-password');
    await tester.enterText(fields.at(1), 'NewPassword12!');
    await tester.enterText(fields.at(2), 'NewPassword12!');
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Change Password'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change Password'));
    await tester.pumpAndSettle();

    expect(find.text('The current password is incorrect.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'test-password');
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Change Password'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change Password'));
    await tester.pumpAndSettle();

    expect(authRepository.activePassword, 'NewPassword12!');
    expect(find.text('Password changed successfully.'), findsOneWidget);
  });

  testWidgets('about page shows localized FASHILITTY information', (
    tester,
  ) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();
    await _dragUntilFound(tester, find.text('About FASHILITTY'));
    await tester.tap(find.text('About FASHILITTY'));
    await tester.pumpAndSettle();

    expect(find.text('About FASHILITTY'), findsOneWidget);
    expect(find.text('FASHILITTY'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    expect(find.text('How FASHILITTY helps you'), findsOneWidget);
    expect(find.byKey(const Key('about-back-button')), findsOneWidget);
  });

  testWidgets('language and appearance update immediately', (tester) async {
    await _login(tester, id: '2414248', password: 'test-password');
    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language and appearance'));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Bahasa Melayu'), findsNothing);
    expect(find.text('中文'), findsNothing);

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();

    expect(find.text('Bahasa Melayu'), findsOneWidget);
    expect(find.text('中文'), findsOneWidget);

    await tester.tap(find.text('Bahasa Melayu'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('close-preference-sheet')));
    await tester.pumpAndSettle();

    expect(find.text('Bahasa dan paparan'), findsOneWidget);
    expect(find.text('Bahasa'), findsOneWidget);
    expect(find.text('Paparan'), findsOneWidget);

    await tester.tap(find.text('Paparan'));
    await tester.pumpAndSettle();

    expect(find.text('Cerah'), findsWidgets);
    expect(find.text('Gelap'), findsOneWidget);
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    final scaffoldContext = tester.element(find.byType(Scaffold).last);
    expect(Theme.of(scaffoldContext).brightness, Brightness.dark);

    await tester.tap(find.byKey(const Key('close-preference-sheet')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Bahasa dan paparan'), findsOneWidget);
    await _dragUntilFound(tester, find.text('Log keluar'));
    expect(find.text('Log keluar'), findsOneWidget);
  });

  testWidgets('administrator is routed to the admin dashboard', (tester) async {
    await _login(tester, id: 'ADM001', password: 'test-password');

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Maintenance Reports'), findsOneWidget);
    expect(find.byKey(const Key('admin-technicians-button')), findsOneWidget);
    expect(
      find.byKey(const Key('floating-dashboard-bottom-bar')),
      findsOneWidget,
    );
  });

  testWidgets('administrator main tabs share the floating blurred navigation', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    final bar = find.byKey(const Key('floating-dashboard-bottom-bar'));
    final startingPosition = tester.getTopLeft(bar);

    await tester.tap(find.byKey(const Key('admin-bottom-nav-technicians')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar), startingPosition);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      tester.getBottomRight(find.byType(ListView).last).dy,
      greaterThan(tester.getTopLeft(bar).dy),
    );

    await tester.tap(find.byKey(const Key('admin-bottom-nav-inbox')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar), startingPosition);
    expect(find.byType(BackdropFilter), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-bottom-nav-profile')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar), startingPosition);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      tester.getBottomRight(find.byType(ListView).last).dy,
      greaterThan(tester.getTopLeft(bar).dy),
    );
  });

  testWidgets('administrator profile does not show About FASHILITTY', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('About FASHILITTY'), findsNothing);
    expect(find.byKey(const Key('profile-rewards-card')), findsNothing);
  });

  testWidgets('administrator can inspect workload and assign a report', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.byKey(const Key('admin-technicians-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('technician-search')), findsOneWidget);
    expect(find.text('Test Technician'), findsOneWidget);
    expect(find.text('0/4'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('technician-card-test-technician')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('technician-card-test-technician')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assign-report-from-team')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();

    expect(find.text('Air conditioner rosak'), findsOneWidget);
    expect(find.text('FASH-001001 · H206'), findsOneWidget);
  });

  testWidgets('administrator can manage a report and post a comment', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();

    expect(find.text('Report FASH-001001'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('No comment has been posted.'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'Please inspect this room today.',
    );
    await tester.tap(find.byKey(const Key('send-comment-button')));
    await tester.pumpAndSettle();
    expect(find.text('Please inspect this room today.'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-report-button')));
    await tester.pumpAndSettle();
    expect(find.text('Workflow status'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('report-status-Resolved')),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(const Key('report-status-Resolved')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-status-Resolved')));
    await tester.pumpAndSettle();
    await _dragUntilFound(
      tester,
      find.byKey(const Key('technician-test-technician')),
    );
    await tester.tap(find.byKey(const Key('technician-test-technician')));
    await _dragUntilFound(
      tester,
      find.byKey(const Key('save-report-management')),
    );
    await tester.tap(find.byKey(const Key('save-report-management')));
    await tester.pumpAndSettle();
    expect(find.text('Changes saved.'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final updatedCard = find.byKey(const Key('admin-report-card-FASH-001001'));
    expect(updatedCard, findsNothing);
    await _selectAdminReportStatus(tester, 'Resolved');
    expect(
      find.descendant(of: updatedCard, matching: find.text('Resolved')),
      findsOneWidget,
    );
  });

  testWidgets('administrator can combine report filters', (tester) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.byKey(const Key('admin-report-filter')));
    await tester.pumpAndSettle();

    expect(
      find.text('Combine filters to narrow the report list.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'All').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(ChoiceChip, 'Medium'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -60));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Medium'));
    await tester.scrollUntilVisible(
      find.text('Furniture'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -80));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Furniture'));
    await tester.tap(find.byKey(const Key('apply-admin-filters')));
    await tester.pumpAndSettle();

    expect(find.text('Broken classroom chair'), findsOneWidget);
    expect(find.text('Air conditioner rosak'), findsNothing);
  });

  testWidgets('administrator can escalate a report', (tester) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('escalate-report-action')),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(const Key('escalate-report-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('escalate-report-action')));
    await tester.pumpAndSettle();

    expect(find.text('Escalate this report?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-escalate-report')));
    await tester.pumpAndSettle();

    expect(find.text('Remove escalation'), findsOneWidget);
    expect(find.text('Changes saved.'), findsOneWidget);
    await _dragUntilFound(
      tester,
      find.byKey(const Key('admin-report-back')),
      dragOffset: const Offset(0, 300),
    );
    await tester.tap(find.byKey(const Key('admin-report-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('escalated-reports-banner')), findsOneWidget);

    await _selectAdminReportStatus(tester, 'Resolved');
    final search = find.byKey(const Key('admin-report-search'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'no matching report');
    await tester.pumpAndSettle();
    expect(find.text('Air conditioner rosak'), findsNothing);

    final banner = find.byKey(const Key('escalated-reports-banner'));
    await tester.ensureVisible(banner);
    await tester.pumpAndSettle();
    await tester.tap(banner);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(find.text('Air conditioner rosak'), findsOneWidget);
  });

  testWidgets('closed reports require confirmation before reopening', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await _selectAdminReportStatus(tester, 'Resolved');
    await _dragUntilFound(tester, find.text('Broken classroom chair'));
    await tester.tap(find.text('Broken classroom chair'));
    await tester.pumpAndSettle();
    await _dragUntilFound(
      tester,
      find.byKey(const Key('reopen-report-action')),
    );

    expect(find.byKey(const Key('escalate-report-action')), findsNothing);
    expect(find.byKey(const Key('reject-report-action')), findsNothing);
    expect(find.byKey(const Key('reopen-report-action')), findsOneWidget);
    final editButton = tester.widget<IconButton>(
      find.byKey(const Key('edit-report-button')),
    );
    expect(editButton.onPressed, isNull);

    await tester.ensureVisible(find.byKey(const Key('reopen-report-action')));
    await tester.tap(find.byKey(const Key('reopen-report-action')));
    await tester.pumpAndSettle();
    expect(find.text('Reopen this report?'), findsOneWidget);
    expect(find.byKey(const Key('confirm-reopen-report')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reopen-report-action')), findsOneWidget);
  });

  testWidgets('active work requires an assigned technician', (tester) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-report-button')));
    await tester.pumpAndSettle();

    await _dragUntilFound(
      tester,
      find.byKey(const Key('save-report-management')),
    );
    await tester.tap(find.byKey(const Key('save-report-management')));
    await tester.pump();

    expect(
      find.text(
        'Assign a maintenance staff member before setting this status.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('save-report-management')), findsOneWidget);
  });

  testWidgets('rejecting a report closes the reason dialog safely', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    await _dragUntilFound(
      tester,
      find.byKey(const Key('reject-report-action')),
    );
    await tester.tap(find.byKey(const Key('reject-report-action')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Duplicate report');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('reopen-report-action')), findsOneWidget);
    await _dragUntilFound(
      tester,
      find.byKey(const Key('activity-history-expansion')),
    );
    expect(find.byKey(const Key('activity-history-expansion')), findsOneWidget);
  });

  testWidgets('administrator can add a technician record', (tester) async {
    final auth = _TestAuthRepository();
    final technicianRepository = _TestTechnicianRepository();
    await auth.signIn(institutionalId: 'ADM001', password: 'test-password');
    await tester.pumpWidget(
      _testApp(
        authRepository: auth,
        technicianRepository: technicianRepository,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-technicians-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-technician')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('technician-staff-id-field')),
      'TECH002',
    );
    await tester.enterText(
      find.byKey(const Key('technician-name-field')),
      'New Technician',
    );
    await tester.enterText(
      find.byKey(const Key('technician-phone-field')),
      '0123456789',
    );
    await tester.enterText(
      find.byKey(const Key('technician-specialty-field')),
      'Electrical',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      technicianRepository.technicians.any(
        (technician) =>
            technician.name == 'New Technician' &&
            technician.institutionalId == 'TECH002',
      ),
      isTrue,
    );
  });

  testWidgets('administrator filters technicians from the search bar', (
    tester,
  ) async {
    await _login(tester, id: 'ADM001', password: 'test-password');
    await tester.tap(find.byKey(const Key('admin-technicians-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('technician-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Filter technicians'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Unavailable'));
    await tester.tap(find.byKey(const Key('apply-technician-filters')));
    await tester.pumpAndSettle();

    expect(
      find.text('No maintenance staff match these filters.'),
      findsOneWidget,
    );
  });

  testWidgets('reporter inbox shows only relevant notifications', (
    tester,
  ) async {
    final repository = InMemoryReportRepository(
      [
        ...sampleReports,
        MaintenanceReport(
          id: 'FASH-004001',
          databaseId: 'notification-report',
          reporterId: 'test-student',
          title: 'Archived facility issue',
          location: 'Library',
          category: 'Electrical',
          description: 'An earlier maintenance report.',
          status: 'Resolved',
        ),
      ],
      notifications: [
        _notification(
          id: 'reporter-alert',
          recipientId: 'test-student',
          type: 'new_comment',
          title: 'Reporter-only update',
          commentBody: 'The technician will inspect the room tomorrow.',
        ),
        _notification(
          id: 'admin-alert',
          recipientId: 'test-admin',
          type: 'new_report',
          title: 'Admin-only update',
        ),
      ],
    );
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: '2414248', password: 'test-password');
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-inbox-badge')), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-inbox-menu')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('floating-dashboard-bottom-bar')),
      findsOneWidget,
    );
    expect(find.text('Reporter-only update'), findsOneWidget);
    expect(find.text('Admin-only update'), findsNothing);
    expect(find.text('Inbox'), findsWidgets);
    expect(find.byKey(const Key('mark-all-notifications-read')), findsNothing);

    await tester.tap(
      find.byKey(const Key('inbox-notification-reporter-alert')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification-detail')), findsOneWidget);
    expect(find.text('Notification details'), findsOneWidget);
    expect(
      find.text('The technician will inspect the room tomorrow.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('notification-comment-body')), findsOneWidget);
    final viewReport = find.byKey(const Key('inbox-view-report'));
    await _dragUntilFound(tester, viewReport);
    await tester.tap(viewReport);
    await tester.pumpAndSettle();
    expect(find.text('Archived facility issue'), findsOneWidget);
    expect(find.text('Submitted by'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('floating-dashboard-bottom-bar')),
      findsOneWidget,
    );
  });

  testWidgets('administrator receives report notifications', (tester) async {
    final repository = InMemoryReportRepository(
      sampleReports,
      notifications: [
        _notification(
          id: 'admin-new-report',
          recipientId: 'test-admin',
          type: 'new_report',
          title: 'New classroom issue',
        ),
      ],
    );
    final auth = _TestAuthRepository();
    await auth.signIn(institutionalId: 'ADM001', password: 'test-password');
    await tester.pumpWidget(
      _testApp(authRepository: auth, reportRepository: repository),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();

    expect(find.text('New classroom issue'), findsOneWidget);
    expect(find.text('New report submitted'), findsOneWidget);
  });

  testWidgets('registered student is assigned the reporter role', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Student');
    await tester.enterText(fields.at(1), '9999999');
    await tester.enterText(fields.at(2), 'student@example.com');
    await tester.enterText(fields.at(3), 'NewStudent1');
    await tester.enterText(fields.at(4), 'NewStudent1');
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.text('My Reports'), findsOneWidget);
    expect(find.text('New Report'), findsOneWidget);
  });

  testWidgets('registration shows a live password strength indicator', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(3),
      'StrongPassword12!',
    );
    await tester.pump();

    expect(
      find.byKey(const Key('password-strength-indicator')),
      findsOneWidget,
    );
    expect(find.text('Strong'), findsOneWidget);
  });

  testWidgets(
    'first Google sign-in asks for a student ID and saves an uppercase name',
    (tester) async {
      final auth = _TestAuthRepository();
      await _openLogin(tester, authRepository: auth);
      final google = find.text('Continue with Google');
      await tester.ensureVisible(google);
      await tester.tap(google);
      await tester.pumpAndSettle();
      expect(find.text('Complete your profile'), findsOneWidget);
      expect(find.text('GOOGLE STUDENT'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'Mixed Case');
      await tester.enterText(fields.last, '0012345');
      expect(find.text('MIXED CASE'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('My Reports'), findsOneWidget);
      expect(auth.currentUser?.institutionalId, '0012345');
      expect(auth.currentUser?.role, UserRole.reporter);
    },
  );

  testWidgets('public registration requires a seven digit student ID', (
    tester,
  ) async {
    await _openAndFillRegistration(tester, institutionalId: 'ADM002');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.text('My Reports'), findsNothing);
    expect(
      find.text('Student ID must contain exactly 7 numbers.'),
      findsOneWidget,
    );
  });

  testWidgets('duplicate institutional ID appears as an inline error', (
    tester,
  ) async {
    await _openAndFillRegistration(tester, institutionalId: '2414248');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth-error-banner')), findsOneWidget);
    expect(
      find.text('An account has already been registered with this ID.'),
      findsOneWidget,
    );
  });

  testWidgets('student IDs must contain exactly seven digits', (tester) async {
    await _openLogin(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '24142488');
    await tester.enterText(fields.at(1), 'test-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
    await tester.pump();

    expect(
      find.text('Student ID must contain exactly 7 numbers.'),
      findsOneWidget,
    );
  });
}

AppNotification _notification({
  required String id,
  required String recipientId,
  required String type,
  required String title,
  String? commentBody,
}) {
  return AppNotification(
    id: id,
    recipientId: recipientId,
    type: type,
    createdAt: DateTime(2026, 12, 3, 10, 30),
    reportDatabaseId: 'notification-report',
    reportNumber: 'FASH-004001',
    reportTitle: title,
    status: 'In Progress',
    actorName: 'FASHILITTY user',
    commentBody: commentBody,
  );
}

FashilittyApp _testApp({
  _TestAuthRepository? authRepository,
  AppSettingsController? settingsController,
  ReportRepository? reportRepository,
  TechnicianRepository? technicianRepository,
  RewardsRepository? rewardsRepository,
  ReportDraftStore? reportDraftStore,
  ReportHistoryStore? reportHistoryStore,
  ReportHistoryStore? adminHistoryStore,
}) {
  return FashilittyApp(
    authRepository: authRepository ?? _TestAuthRepository(),
    technicianRepository: technicianRepository ?? _TestTechnicianRepository(),
    reportRepository:
        reportRepository ?? InMemoryReportRepository(sampleReports),
    rewardsRepository: rewardsRepository ?? InMemoryRewardsRepository(),
    settingsController: settingsController,
    reportDraftStore: reportDraftStore,
    reportHistoryStore: reportHistoryStore,
    adminHistoryStore: adminHistoryStore,
  );
}

Future<void> _selectAdminReportStatus(
  WidgetTester tester,
  String status,
) async {
  final filters = find.byKey(const Key('admin-report-filter'));
  await _dragUntilFound(tester, filters);
  await tester.tap(filters);
  await tester.pumpAndSettle();
  final option = find.widgetWithText(ChoiceChip, status);
  await Scrollable.ensureVisible(tester.element(option), alignment: .45);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pump();
  await tester.tap(find.byKey(const Key('apply-admin-filters')));
  await tester.pumpAndSettle();
}

Future<void> _openLogin(
  WidgetTester tester, {
  _TestAuthRepository? authRepository,
}) async {
  await tester.pumpWidget(_testApp(authRepository: authRepository));
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
}

Future<void> _dragUntilFound(
  WidgetTester tester,
  Finder target, {
  int maxDrags = 12,
  Offset dragOffset = const Offset(0, -300),
}) async {
  for (var index = 0; index < maxDrags; index++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      return;
    }
    await tester.drag(find.byType(ListView).last, dragOffset);
    await tester.pumpAndSettle();
  }
  expect(target, findsWidgets);
}

Future<void> _login(
  WidgetTester tester, {
  required String id,
  required String password,
  _TestAuthRepository? authRepository,
}) async {
  await _openLogin(tester, authRepository: authRepository);
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), id);
  await tester.enterText(fields.at(1), password);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
  await tester.pumpAndSettle();
}

Future<void> _openAndFillRegistration(
  WidgetTester tester, {
  required String institutionalId,
}) async {
  await tester.pumpWidget(_testApp());
  await tester.tap(find.text('Create account'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Test User');
  await tester.enterText(fields.at(1), institutionalId);
  await tester.enterText(fields.at(2), 'student@example.com');
  await tester.enterText(fields.at(3), 'NewStudent1');
  await tester.enterText(fields.at(4), 'NewStudent1');
  await tester.ensureVisible(
    find.widgetWithText(ElevatedButton, 'Create account'),
  );
}

class _ReconnectableRewardsRepository extends InMemoryRewardsRepository {
  bool offline = false;

  @override
  Future<RewardsDashboard> fetchDashboard(AppUser user) async {
    if (offline) {
      throw const RewardsRepositoryException('Could not load rewards.');
    }
    return super.fetchDashboard(user);
  }
}

class _ReportIdentityRepository extends InMemoryReportRepository {
  _ReportIdentityRepository(super.reports, {super.notifications});

  final markReadGate = Completer<void>();

  @override
  Future<void> markNotificationRead(String notificationId) async {
    await markReadGate.future;
    await super.markNotificationRead(notificationId);
  }

  @override
  Future<ReporterIdentity?> fetchReporterIdentity(
    AppUser admin,
    String reporterId,
  ) async => const ReporterIdentity('Test Student', '2414248');
}

class _ReconnectableReportRepository extends InMemoryReportRepository {
  _ReconnectableReportRepository(super.reports);

  bool online = false;

  @override
  Future<ReportPage> fetchReportPage(
    AppUser user,
    ReportQuery query, {
    int? before,
  }) async {
    if (!online) throw const ReportConnectionException();
    return super.fetchReportPage(user, query, before: before);
  }

  @override
  Future<List<MaintenanceReport>> fetchReports(AppUser user) async {
    if (!online) throw const ReportConnectionException();
    return super.fetchReports(user);
  }
}

class _TestReportHistoryStore implements ReportHistoryStore {
  final _reports = <String, List<MaintenanceReport>>{};
  final _refreshTimes = <String, DateTime>{};

  @override
  Future<ReportHistorySnapshot> load(String reporterId) async =>
      ReportHistorySnapshot(
        _reports[reporterId]?.map((report) => report.copy()).toList() ?? [],
        lastRefreshedAt: _refreshTimes[reporterId],
      );

  @override
  Future<DateTime> replace(
    String reporterId,
    List<MaintenanceReport> reports, {
    bool merge = false,
  }) async {
    _reports[reporterId] = {
      if (merge)
        for (final report in _reports[reporterId] ?? <MaintenanceReport>[])
          report.id: report,
      for (final report in reports) report.id: report.copy(),
    }.values.toList();
    return _refreshTimes[reporterId] = DateTime(2026, 12, 7, 14, 30);
  }

  @override
  Future<void> save(String reporterId, MaintenanceReport report) async {
    (_reports[reporterId] ??= []).add(report.copy());
  }
}

class _TestReportDraftStore implements ReportDraftStore {
  final _drafts = <String, ReportDraft>{};

  @override
  Future<ReportDraft?> load(String reporterId) async => _drafts[reporterId];

  @override
  Future<void> save(String reporterId, ReportDraft draft) async {
    _drafts[reporterId] = draft;
  }

  @override
  Future<void> delete(String reporterId) async {
    _drafts.remove(reporterId);
  }
}

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository({bool passwordRecovery = false})
    : _isPasswordRecovery = passwordRecovery;

  AppUser? _currentUser;
  bool _isPasswordRecovery;
  bool _needsGoogleProfile = false;
  String? passwordResetEmail;
  Uint8List? profileImageBytes;
  int profileRefreshCount = 0;
  String _password = 'test-password';

  String get activePassword => _password;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<CachedProfile?> refreshProfileDetails() async {
    profileRefreshCount++;
    return null;
  }

  @override
  bool get isLoading => false;

  @override
  bool get isPasswordRecovery => _isPasswordRecovery;

  @override
  String get googleProfileName => 'Google Student';

  @override
  bool get needsGoogleProfile => _needsGoogleProfile;

  @override
  String? get googleSignInErrorKey => null;

  @override
  Future<void> signInWithGoogle() async {
    _needsGoogleProfile = true;
    notifyListeners();
  }

  @override
  Future<void> completeGoogleProfile({
    required String fullName,
    required String studentId,
  }) async {
    _needsGoogleProfile = false;
    await register(
      fullName: fullName,
      institutionalId: studentId,
      email: 'google@example.com',
      password: '',
    );
  }

  @override
  Future<AppUser> signIn({
    required String institutionalId,
    required String password,
  }) async {
    if (password != _password) {
      throw const AuthException('The ID or password is incorrect.');
    }
    _currentUser = switch (institutionalId.toUpperCase()) {
      '2414248' => const AppUser(
        id: 'test-student',
        fullName: 'Test Student',
        institutionalId: '2414248',
        email: 'student@example.com',
        accountType: AccountType.student,
        role: UserRole.reporter,
      ),
      'ADM001' => const AppUser(
        id: 'test-admin',
        fullName: 'Test Administrator',
        institutionalId: 'ADM001',
        email: 'admin@example.com',
        accountType: AccountType.staff,
        role: UserRole.administrator,
      ),
      _ => throw const AuthException('The ID or password is incorrect.'),
    };
    notifyListeners();
    return _currentUser!;
  }

  @override
  Future<AppUser?> register({
    required String fullName,
    required String institutionalId,
    required String email,
    required String password,
  }) async {
    if (institutionalId == '2414248') {
      throw const AuthException(
        'An account has already been registered with this ID.',
      );
    }
    _currentUser = AppUser(
      id: 'test-registration',
      fullName: fullName,
      institutionalId: institutionalId,
      email: email,
      accountType: AccountType.student,
      role: UserRole.reporter,
    );
    notifyListeners();
    return _currentUser;
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    passwordResetEmail = email;
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    if (newPassword.length < 8) {
      throw const AuthException('Use at least 8 characters.');
    }
    _password = newPassword;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword != _password) {
      throw const AuthException('The current password is incorrect.');
    }
    _password = newPassword;
  }

  @override
  Future<AppUser> updateProfile({
    required String fullName,
    Uint8List? avatarBytes,
  }) async {
    final user = _currentUser;
    if (user == null) throw const AuthException('Not logged in.');
    profileImageBytes = avatarBytes ?? profileImageBytes;
    _currentUser = user.copyWith(
      fullName: fullName.trim().toUpperCase(),
      avatarPath: avatarBytes == null ? user.avatarPath : 'test/avatar',
    );
    notifyListeners();
    return _currentUser!;
  }

  @override
  Future<Uint8List?> loadProfileImage(String? avatarPath) async {
    return profileImageBytes;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _needsGoogleProfile = false;
    _isPasswordRecovery = false;
    notifyListeners();
  }
}

class _TestTechnicianRepository implements TechnicianRepository {
  final List<Technician> technicians = [
    Technician(
      id: 'test-technician',
      institutionalId: 'TECH001',
      name: 'Test Technician',
      specialty: 'General',
    ),
  ];

  @override
  Future<List<Technician>> fetchTechnicians() async {
    return technicians;
  }

  @override
  Future<Technician> createTechnician({
    required String institutionalId,
    required String name,
    required String phone,
    required String specialty,
  }) async {
    final technician = Technician(
      id: 'test-technician-${technicians.length + 1}',
      institutionalId: institutionalId,
      name: name,
      phone: phone,
      specialty: specialty,
    );
    technicians.add(technician);
    return technician;
  }

  @override
  Future<void> updateTechnician(Technician technician) async {}
}
