enum AccountType { student, staff }

enum UserRole { reporter, technician, administrator }

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.institutionalId,
    required this.email,
    required this.accountType,
    required this.role,
    this.avatarPath,
  });

  final String id;
  final String fullName;
  final String institutionalId;
  final String email;
  final AccountType accountType;
  final UserRole role;
  final String? avatarPath;

  AppUser copyWith({String? fullName, String? avatarPath}) {
    return AppUser(
      id: id,
      fullName: fullName ?? this.fullName,
      institutionalId: institutionalId,
      email: email,
      accountType: accountType,
      role: role,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }
}

extension AccountTypeLabel on AccountType {
  String get label => switch (this) {
    AccountType.student => 'Student',
    AccountType.staff => 'Staff',
  };
}

extension UserRoleLabel on UserRole {
  String get label => switch (this) {
    UserRole.reporter => 'Reporter',
    UserRole.technician => 'Technician',
    UserRole.administrator => 'Administrator',
  };
}
