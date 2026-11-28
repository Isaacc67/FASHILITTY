import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../config/app_config.dart';
import '../../models/app_user.dart';
import 'auth_repository.dart';

class SupabaseAuthRepository extends AuthRepository {
  SupabaseAuthRepository(this._client) {
    _authSubscription = _client.auth.onAuthStateChange.listen(
      _handleAuthStateChange,
      onError: (_, _) {
        _isLoading = false;
        notifyListeners();
      },
    );
    unawaited(_restoreSession());
  }

  final supabase.SupabaseClient _client;
  late final StreamSubscription<supabase.AuthState> _authSubscription;
  AppUser? _currentUser;
  bool _isLoading = true;
  bool _isPasswordRecovery = false;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  bool get isLoading => _isLoading;

  @override
  bool get isPasswordRecovery => _isPasswordRecovery;

  Future<void> _restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }
    await _loadCurrentProfile(session.user.id);
  }

  Future<void> _handleAuthStateChange(supabase.AuthState state) async {
    final session = state.session;

    // A recovery session is only used to authorize updateUser(). It should not
    // be routed through the normal profile-loading/login flow.
    if (state.event == supabase.AuthChangeEvent.passwordRecovery &&
        session != null) {
      _isPasswordRecovery = true;
      _currentUser = null;
      _isLoading = false;
      notifyListeners();
      return;
    }

    if (session == null) {
      _currentUser = null;
      _isLoading = false;
      _isPasswordRecovery = false;
      notifyListeners();
      return;
    }

    await _loadCurrentProfile(session.user.id);
  }

  Future<AppUser> _loadCurrentProfile(String userId) async {
    try {
      final profile = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();
      final user = _mapProfile(profile);
      _currentUser = user;
      _isLoading = false;
      notifyListeners();
      return user;
    } on supabase.PostgrestException catch (error) {
      _currentUser = null;
      _isLoading = false;
      notifyListeners();
      throw AuthException(error.message);
    }
  }

  @override
  Future<AppUser> signIn({
    required String institutionalId,
    required String password,
  }) async {
    try {
      final response = await _client.functions
          .invoke(
            'login-with-id',
            body: {
              'institutionalId': institutionalId.trim().toUpperCase(),
              'password': password,
            },
          )
          .timeout(const Duration(seconds: 15));
      final data = Map<String, dynamic>.from(response.data as Map);
      final refreshToken = data['refresh_token'] as String?;
      final accessToken = data['access_token'] as String?;
      if (refreshToken == null || accessToken == null) {
        throw const AuthException(
          'The login service returned an invalid session.',
        );
      }

      final authResponse = await _client.auth.setSession(
        refreshToken,
        accessToken: accessToken,
      );
      final userId = authResponse.user?.id;
      if (userId == null) {
        throw const AuthException('Unable to start your session.');
      }
      return await _loadCurrentProfile(userId);
    } on supabase.FunctionException catch (error) {
      throw AuthException(_functionErrorMessage(error));
    } on supabase.AuthException catch (error) {
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'The login service took too long to respond. Please try again.',
      );
    }
  }

  @override
  Future<AppUser?> register({
    required String fullName,
    required String institutionalId,
    required String email,
    required String password,
  }) async {
    try {
      await _checkRegistration(institutionalId: institutionalId, email: email);
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        emailRedirectTo: AppConfig.authRedirectUrl,
        data: {
          'full_name': fullName.trim(),
          'institutional_id': institutionalId.trim().toUpperCase(),
        },
      );
      final session = response.session;
      final user = response.user;
      if (user == null) {
        throw const AuthException('Supabase could not create the account.');
      }
      if (session == null) return null;
      return await _loadCurrentProfile(user.id);
    } on supabase.AuthException catch (error) {
      throw AuthException(_friendlySignUpMessage(error.message));
    } on TimeoutException {
      throw const AuthException(
        'The registration service took too long to respond. Please try again.',
      );
    }
  }

  Future<void> _checkRegistration({
    required String institutionalId,
    required String email,
  }) async {
    try {
      final status = await _client
          .rpc(
            'registration_status',
            params: {
              'requested_id': institutionalId.trim().toUpperCase(),
              'requested_email': email.trim().toLowerCase(),
            },
          )
          .timeout(const Duration(seconds: 12));

      switch (status) {
        case 'available':
          return;
        case 'unknown_id':
          throw const AuthException(
            'This ID is not listed in the institutional directory.',
          );
        case 'inactive':
          throw const AuthException(
            'This institutional account is not active.',
          );
        case 'duplicate':
          throw const AuthException(
            'An account has already been registered with this ID.',
          );
        case 'email_mismatch':
          throw const AuthException(
            'The email does not match the record for this ID.',
          );
        default:
          throw const AuthException(
            'Unable to verify this institutional account.',
          );
      }
    } on supabase.PostgrestException catch (error) {
      throw AuthException(
        error.code == 'PGRST202'
            ? 'Registration checking is not configured in Supabase yet.'
            : 'Unable to verify this institutional account right now.',
      );
    } on TimeoutException {
      throw const AuthException(
        'The registration check took too long. Please try again.',
      );
    }
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _client.auth
          .resetPasswordForEmail(
            email.trim().toLowerCase(),
            redirectTo: AppConfig.authRedirectUrl,
          )
          .timeout(const Duration(seconds: 15));
    } on supabase.AuthException catch (error) {
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'The password reset request took too long. Please try again.',
      );
    }
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    try {
      await _client.auth
          .updateUser(supabase.UserAttributes(password: newPassword))
          .timeout(const Duration(seconds: 15));
    } on supabase.AuthException catch (error) {
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'Updating the password took too long. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      _currentUser = null;
      _isPasswordRecovery = false;
      notifyListeners();
    } on supabase.AuthException catch (error) {
      throw AuthException(error.message);
    }
  }

  AppUser _mapProfile(Map<String, dynamic> profile) {
    return AppUser(
      id: profile['id'] as String,
      fullName: profile['full_name'] as String,
      institutionalId: profile['institutional_id'] as String,
      email: profile['email'] as String,
      accountType: switch (profile['account_type']) {
        'student' => AccountType.student,
        'staff' => AccountType.staff,
        _ => throw const AuthException('Unknown account type.'),
      },
      role: switch (profile['role']) {
        'reporter' => UserRole.reporter,
        'technician' => UserRole.technician,
        'administrator' => UserRole.administrator,
        _ => throw const AuthException('Unknown application role.'),
      },
    );
  }

  String _functionErrorMessage(supabase.FunctionException error) {
    final details = error.details;
    if (details is Map && details['error'] is String) {
      return details['error'] as String;
    }
    return 'Unable to log in right now. Please try again.';
  }

  String _friendlySignUpMessage(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('already registered')) {
      return 'An account already exists for this ID and email.';
    }
    if (normalized.contains('database error')) {
      return 'We could not create this account. Check that the ID and email '
          'match the institutional record.';
    }
    return message;
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    super.dispose();
  }
}
