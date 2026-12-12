import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../config/app_config.dart';
import '../../models/app_user.dart';
import 'auth_repository.dart';
import 'profile_cache.dart';

class SupabaseAuthRepository extends AuthRepository {
  SupabaseAuthRepository(this._client, {this.profileCache}) {
    _authSubscription = _client.auth.onAuthStateChange.listen(
      _handleAuthStateChange,
      onError: (Object error, StackTrace _) {
        if (_googleSignInStarted) {
          _googleSignInStarted = false;
          _googleSignInErrorKey = switch (error) {
            supabase.AuthPKCEGrantCodeExchangeError() =>
              'googleSignInInterrupted',
            supabase.AuthException(code: 'access_denied') =>
              'googleSignInDenied',
            _ => 'googleSignInCallbackError',
          };
          if (error is supabase.AuthException) {
            final code = error.code;
            if (code != null && RegExp(r'^[a-z0-9_]{1,64}$').hasMatch(code)) {
              debugPrint('Google sign-in callback failed with code: $code');
            }
          }
        }
        _isLoading = false;
        notifyListeners();
      },
    );
    unawaited(_restoreSession());
  }

  final supabase.SupabaseClient _client;
  final ProfileCache? profileCache;
  late final StreamSubscription<supabase.AuthState> _authSubscription;
  AppUser? _currentUser;
  bool _isLoading = true;
  bool _isPasswordRecovery = false;
  bool _needsGoogleProfile = false;
  bool _googleSignInStarted = false;
  String? _googleSignInErrorKey;

  bool _hasGoogleIdentity(supabase.User user) {
    final providers = user.appMetadata['providers'];
    return user.appMetadata['provider'] == 'google' ||
        (providers is List && providers.contains('google')) ||
        (user.identities?.any((identity) => identity.provider == 'google') ??
            false);
  }

  @override
  String? get googleProfileName =>
      _client.auth.currentUser?.userMetadata?['full_name']?.toString();

  @override
  bool get needsGoogleProfile => _needsGoogleProfile;

  @override
  String? get googleSignInErrorKey => _googleSignInErrorKey;

  @override
  Future<void> signInWithGoogle() async {
    _googleSignInStarted = true;
    _googleSignInErrorKey = null;
    try {
      final opened = await _client.auth
          .signInWithOAuth(
            supabase.OAuthProvider.google,
            queryParams: const {'prompt': 'select_account'},
            redirectTo: kIsWeb ? null : AppConfig.authRedirectUrl,
            authScreenLaunchMode: kIsWeb
                ? supabase.LaunchMode.platformDefault
                : supabase.LaunchMode.externalApplication,
          )
          .timeout(const Duration(seconds: 15));
      if (!opened) throw const AuthException('googleSignInBrowserError');
    } catch (_) {
      _googleSignInStarted = false;
      throw const AuthException('googleSignInBrowserError');
    }
  }

  @override
  Future<void> completeGoogleProfile({
    required String fullName,
    required String studentId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Sign in with Google to complete your profile.',
      );
    }
    try {
      await _client
          .rpc(
            'complete_google_profile',
            params: {
              'student_id': studentId.trim(),
              'student_name': fullName.trim().toUpperCase(),
            },
          )
          .timeout(const Duration(seconds: 15));
      await _loadCurrentProfile(user.id);
    } on supabase.PostgrestException catch (error) {
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'The registration service took too long to respond. Please try again.',
      );
    }
  }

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
    await _loadSessionProfile(session.user);
  }

  Future<void> _handleAuthStateChange(supabase.AuthState state) async {
    final session = state.session;

    // A recovery session is only used to authorize updateUser(). It should not
    // be routed through the normal profile-loading/login flow.
    if (state.event == supabase.AuthChangeEvent.passwordRecovery &&
        session != null) {
      _isPasswordRecovery = true;
      _currentUser = null;
      _needsGoogleProfile = false;
      _isLoading = false;
      notifyListeners();
      return;
    }

    if (session == null) {
      _currentUser = null;
      _needsGoogleProfile = false;
      _isLoading = false;
      _isPasswordRecovery = false;
      notifyListeners();
      return;
    }

    await _loadSessionProfile(session.user);
  }

  Future<void> _loadSessionProfile(supabase.User user) async {
    final google = _hasGoogleIdentity(user);
    try {
      await _loadCurrentProfile(user.id, allowGoogleSetup: google);
      _googleSignInStarted = false;
      _googleSignInErrorKey = null;
    } on AuthException {
      if (_client.auth.currentUser?.id == user.id &&
          !_isPasswordRecovery &&
          (_googleSignInStarted || google)) {
        _googleSignInStarted = false;
        _googleSignInErrorKey = 'googleSignInProfileError';
        notifyListeners();
      }
    }
  }

  Future<AppUser?> _loadCurrentProfile(
    String userId, {
    bool allowGoogleSetup = false,
  }) async {
    try {
      final profiles = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .limit(1)
          .timeout(const Duration(seconds: 15));
      if (_client.auth.currentUser?.id != userId || _isPasswordRecovery) {
        return null;
      }
      if (profiles.isEmpty) {
        // A cached Google identity does not prove the Auth account still exists.
        final session = _client.auth.currentSession;
        if (session == null) return null;
        final token = session.accessToken;
        try {
          await _client.auth
              .getUser(token)
              .timeout(const Duration(seconds: 12));
        } on supabase.AuthException catch (error) {
          if (_client.auth.currentSession?.accessToken != token ||
              _isPasswordRecovery) {
            return null;
          }
          if (const {'401', '403', '404'}.contains(error.statusCode) ||
              const {
                'user_not_found',
                'session_not_found',
                'bad_jwt',
              }.contains(error.code)) {
            await _client.auth.signOut(scope: supabase.SignOutScope.local);
            return null;
          }
          _resetFailedProfileLoad(userId);
          throw const AuthException('Unable to start your session.');
        }
        if (_client.auth.currentSession?.accessToken != token ||
            _isPasswordRecovery) {
          return null;
        }
        _currentUser = null;
        _needsGoogleProfile = allowGoogleSetup;
        _isLoading = false;
        notifyListeners();
        if (!allowGoogleSetup) {
          throw const AuthException('Unable to start your session.');
        }
        return null;
      }
      final user = _mapProfile(profiles.single);
      _currentUser = user;
      unawaited(_saveProfileCache(user, DateTime.now()));
      _needsGoogleProfile = false;
      _isLoading = false;
      notifyListeners();
      return user;
    } on supabase.PostgrestException catch (error) {
      final code = error.code;
      if (code != null && RegExp(r'^[A-Za-z0-9_]{1,64}$').hasMatch(code)) {
        debugPrint('Profile lookup failed with code: $code');
      }
      _resetFailedProfileLoad(userId);
      throw AuthException(error.message);
    } on http.ClientException {
      if (_isActiveProfile(userId)) return _currentUser;
      _resetFailedProfileLoad(userId);
      throw const AuthException('Unable to start your session.');
    } on TimeoutException {
      if (_isActiveProfile(userId)) return _currentUser;
      _resetFailedProfileLoad(userId);
      throw const AuthException('Unable to start your session.');
    }
  }

  bool _isActiveProfile(String userId) =>
      !_isPasswordRecovery &&
      _currentUser?.id == userId &&
      _client.auth.currentUser?.id == userId;

  Future<void> _saveProfileCache(AppUser user, DateTime syncedAt) async {
    try {
      await profileCache?.save(user, syncedAt);
    } on Exception {
      // A local storage error must not interrupt a confirmed online operation.
    }
  }

  @override
  Future<CachedProfile?> refreshProfileDetails() async {
    final user = _currentUser;
    if (user == null || !_isActiveProfile(user.id)) return null;

    try {
      final profile = await _client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .single()
          .timeout(const Duration(seconds: 12));
      if (!_isActiveProfile(user.id) || _currentUser != user) return null;
      final updated = _mapProfile(profile);
      _currentUser = updated;
      notifyListeners();
      await _saveProfileCache(updated, DateTime.now());
      return null;
    } on supabase.PostgrestException catch (error) {
      throw AuthException(error.message);
    } on supabase.AuthRetryableFetchException {
      return _loadCachedProfile(user);
    } on http.ClientException {
      return _loadCachedProfile(user);
    } on TimeoutException {
      return _loadCachedProfile(user);
    }
  }

  Future<CachedProfile?> _loadCachedProfile(AppUser user) async {
    if (!_isActiveProfile(user.id) || _currentUser != user) return null;
    CachedProfile? cached;
    try {
      cached = await profileCache?.load(user.id);
    } on Exception {
      // Report an unavailable profile if SQLite also fails.
    }
    if (!_isActiveProfile(user.id) || _currentUser != user) return null;
    if (cached == null) throw const AuthException('profileRefreshUnavailable');
    return cached;
  }

  void _resetFailedProfileLoad(String userId) {
    if (_client.auth.currentUser?.id != userId || _isPasswordRecovery) return;
    _currentUser = null;
    _needsGoogleProfile = false;
    _isLoading = false;
    notifyListeners();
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
      return await _loadCurrentProfile(userId) ??
          (throw const AuthException('Unable to start your session.'));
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
      final studentId = institutionalId.trim();
      await _checkRegistration(institutionalId: studentId, email: email);
      final response = await _client.auth
          .signUp(
            email: email.trim().toLowerCase(),
            password: password,
            emailRedirectTo: AppConfig.authRedirectUrl,
            data: {
              'full_name': fullName.trim().toUpperCase(),
              'institutional_id': studentId,
            },
          )
          .timeout(const Duration(seconds: 12));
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
        case 'invalid_id':
          throw const AuthException(
            'Student ID must contain exactly 7 numbers.',
          );
        case 'duplicate':
          throw const AuthException(
            'An account has already been registered with this ID.',
          );
        default:
          throw const AuthException(
            'Unable to check whether this student ID is available.',
          );
      }
    } on supabase.PostgrestException catch (error) {
      throw AuthException(
        error.code == 'PGRST202'
            ? 'Registration checking is not configured in Supabase yet.'
            : 'Unable to check whether this student ID is available.',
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
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final currentUser = _currentUser;
    if (currentUser == null) {
      throw const AuthException(
        'You must be logged in to change your password.',
      );
    }

    try {
      await _client.auth
          .signInWithPassword(
            email: currentUser.email,
            password: currentPassword,
          )
          .timeout(const Duration(seconds: 15));
      await _client.auth
          .updateUser(
            supabase.UserAttributes(
              password: newPassword,
              currentPassword: currentPassword,
            ),
          )
          .timeout(const Duration(seconds: 15));
    } on supabase.AuthException catch (error) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid login credentials') ||
          message.contains('invalid password') ||
          message.contains('current password')) {
        throw const AuthException('The current password is incorrect.');
      }
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'Changing the password took too long. Please try again.',
      );
    }
  }

  @override
  Future<AppUser> updateProfile({
    required String fullName,
    Uint8List? avatarBytes,
  }) async {
    final currentUser = _currentUser;
    if (currentUser == null) {
      throw const AuthException('You must be logged in to edit your profile.');
    }

    final trimmedName = fullName.trim().toUpperCase();
    if (trimmedName.isEmpty) {
      throw const AuthException('Enter your full name.');
    }

    final previousAvatarPath = currentUser.avatarPath;
    var avatarPath = previousAvatarPath;
    try {
      if (avatarBytes != null) {
        avatarPath =
            '${currentUser.id}/avatar_${DateTime.now().millisecondsSinceEpoch}';
        await _client.storage
            .from('profile-images')
            .uploadBinary(
              avatarPath,
              avatarBytes,
              fileOptions: const supabase.FileOptions(
                upsert: true,
                contentType: 'image/png',
              ),
            )
            .timeout(const Duration(seconds: 20));
      }

      final profile = await _client
          .from('profiles')
          .update({'full_name': trimmedName, 'avatar_path': avatarPath})
          .eq('id', currentUser.id)
          .select()
          .single()
          .timeout(const Duration(seconds: 15));
      final updatedUser = _mapProfile(profile);
      if (_isActiveProfile(currentUser.id)) {
        _currentUser = updatedUser;
        notifyListeners();
      }
      await _saveProfileCache(updatedUser, DateTime.now());
      if (avatarBytes != null &&
          previousAvatarPath != null &&
          previousAvatarPath != avatarPath) {
        unawaited(_deleteProfileImage(previousAvatarPath));
      }
      return updatedUser;
    } on supabase.StorageException catch (error) {
      throw AuthException(error.message);
    } on supabase.PostgrestException catch (error) {
      throw AuthException(error.message);
    } on TimeoutException {
      throw const AuthException(
        'Updating your profile took too long. Please try again.',
      );
    }
  }

  @override
  Future<Uint8List?> loadProfileImage(String? avatarPath) async {
    if (avatarPath == null || avatarPath.isEmpty) return null;
    try {
      return await _client.storage
          .from('profile-images')
          .download(avatarPath)
          .timeout(const Duration(seconds: 15));
    } on supabase.StorageException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  Future<void> _deleteProfileImage(String avatarPath) async {
    try {
      await _client.storage.from('profile-images').remove([avatarPath]);
    } on supabase.StorageException {
      // The new profile is already saved, so stale-image cleanup is best effort.
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      _currentUser = null;
      _needsGoogleProfile = false;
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
        'administrator' => UserRole.administrator,
        _ => throw const AuthException('Unknown application role.'),
      },
      avatarPath: profile['avatar_path'] as String?,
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
      return 'An account already exists for this email.';
    }
    if (normalized.contains('database error')) {
      return 'Supabase could not create the account.';
    }
    return message;
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    super.dispose();
  }
}
