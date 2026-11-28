import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarcare/main.dart';
import 'package:tarcare/models/app_user.dart';
import 'package:tarcare/models/technician.dart';
import 'package:tarcare/services/auth/auth_repository.dart';
import 'package:tarcare/services/users/technician_repository.dart';
import 'package:tarcare/settings/app_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

    expect(find.text('FASHILITTY'), findsOneWidget);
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

    expect(find.text('报告者主页'), findsOneWidget);
    expect(find.text('欢迎，Test Student'), findsOneWidget);
    expect(find.text('我的报告'), findsOneWidget);

    await tester.tap(find.text('Air conditioner rosak'));
    await tester.pumpAndSettle();
    expect(find.text('进度'), findsOneWidget);
    expect(find.text('状态：进行中'), findsOneWidget);
    expect(find.text('类别：电气'), findsOneWidget);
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

    expect(find.text('Reporter Dashboard'), findsOneWidget);
    expect(find.text('Welcome, Test Student'), findsOneWidget);

    await tester.tap(find.byTooltip('Open profile'));
    await tester.pumpAndSettle();

    expect(find.text('Test Student'), findsOneWidget);
    expect(find.text('Student account'), findsOneWidget);
    expect(find.text('About FASHILITTY'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.text('FASHILITTY'), findsOneWidget);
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

    expect(find.text('Updated Student'), findsOneWidget);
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
    await tester.tap(find.text('About FASHILITTY'));
    await tester.pumpAndSettle();

    expect(find.text('About FASHILITTY'), findsOneWidget);
    expect(find.text('FASHILITTY'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    expect(find.text('What you can do'), findsOneWidget);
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
    expect(find.text('Log keluar'), findsOneWidget);
  });

  testWidgets('administrator is routed to the admin dashboard', (tester) async {
    await _login(tester, id: 'ADM001', password: 'test-password');

    expect(find.text('Administrator Dashboard'), findsOneWidget);
    expect(find.text('Welcome, Test Administrator'), findsOneWidget);
  });

  testWidgets('technician is routed to assigned jobs', (tester) async {
    await _login(tester, id: 'TECH001', password: 'test-password');

    expect(find.text('Technician Dashboard'), findsOneWidget);
    expect(find.text('Assigned jobs'), findsOneWidget);
    expect(find.text('You do not have any assigned jobs.'), findsOneWidget);
  });

  testWidgets('registered student is assigned the reporter role', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Student');
    await tester.enterText(fields.at(1), '2414249');
    await tester.enterText(fields.at(2), 'student@example.com');
    await tester.enterText(fields.at(3), 'NewStudent1');
    await tester.enterText(fields.at(4), 'NewStudent1');
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Reporter Dashboard'), findsOneWidget);
    expect(find.text('Welcome, New Student'), findsOneWidget);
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

  testWidgets('unknown institutional ID appears as an inline error', (
    tester,
  ) async {
    await _openAndFillRegistration(tester, institutionalId: '9999999');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth-error-banner')), findsOneWidget);
    expect(
      find.text('This ID is not listed in the institutional directory.'),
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

FashilittyApp _testApp({
  _TestAuthRepository? authRepository,
  AppSettingsController? settingsController,
}) {
  return FashilittyApp(
    authRepository: authRepository ?? _TestAuthRepository(),
    technicianRepository: _TestTechnicianRepository(),
    settingsController: settingsController,
  );
}

Future<void> _openLogin(
  WidgetTester tester, {
  _TestAuthRepository? authRepository,
}) async {
  await tester.pumpWidget(_testApp(authRepository: authRepository));
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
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

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository({bool passwordRecovery = false})
    : _isPasswordRecovery = passwordRecovery;

  AppUser? _currentUser;
  bool _isPasswordRecovery;
  String? passwordResetEmail;
  Uint8List? profileImageBytes;
  String _password = 'test-password';

  String get activePassword => _password;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  bool get isLoading => false;

  @override
  bool get isPasswordRecovery => _isPasswordRecovery;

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
      'TECH001' => const AppUser(
        id: 'test-technician',
        fullName: 'Test Technician',
        institutionalId: 'TECH001',
        email: 'technician@example.com',
        accountType: AccountType.staff,
        role: UserRole.technician,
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
    if (institutionalId == '9999999') {
      throw const AuthException(
        'This ID is not listed in the institutional directory.',
      );
    }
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
      fullName: fullName.trim(),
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
    _isPasswordRecovery = false;
    notifyListeners();
  }
}

class _TestTechnicianRepository implements TechnicianRepository {
  @override
  Future<List<Technician>> fetchTechnicians() async {
    return [
      Technician(
        id: 'test-technician',
        institutionalId: 'TECH001',
        name: 'Test Technician',
        specialty: 'General',
      ),
    ];
  }

  @override
  Future<void> updateTechnician(Technician technician) async {}
}
