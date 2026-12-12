import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import 'profile_cache.dart';

abstract class AuthRepository extends ChangeNotifier {
  AppUser? get currentUser;
  bool get isLoading;
  bool get isPasswordRecovery;
  String? get googleProfileName;
  bool get needsGoogleProfile;
  String? get googleSignInErrorKey;

  Future<void> signInWithGoogle();

  Future<void> completeGoogleProfile({
    required String fullName,
    required String studentId,
  });

  Future<AppUser> signIn({
    required String institutionalId,
    required String password,
  });

  Future<AppUser?> register({
    required String fullName,
    required String institutionalId,
    required String email,
    required String password,
  });

  Future<void> requestPasswordReset({required String email});

  Future<void> updatePassword({required String newPassword});

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AppUser> updateProfile({
    required String fullName,
    Uint8List? avatarBytes,
  });

  Future<Uint8List?> loadProfileImage(String? avatarPath);

  Future<CachedProfile?> refreshProfileDetails() async => null;

  Future<void> signOut();
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
