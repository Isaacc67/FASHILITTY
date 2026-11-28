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
  });

  final String id;
  final String fullName;
  final String institutionalId;
  final String email;
  final AccountType accountType;
  final UserRole role;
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
