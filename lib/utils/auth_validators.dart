import '../l10n/app_localizations.dart';

abstract final class AuthValidators {
  static String? studentId(String? value, AppLocalizations strings) {
    final id = value?.trim() ?? '';
    if (id.isEmpty) return strings.t('error.enterStudentId');
    return RegExp(r'^[0-9]{7}$').hasMatch(id)
        ? null
        : strings.t('error.studentIdLength');
  }

  static String? email(String? value, AppLocalizations strings) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return strings.t('error.enterEmail');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return strings.t('error.validEmail');
    }
    return null;
  }

  static String? institutionalId(String? value, AppLocalizations strings) {
    final id = value?.trim().toUpperCase() ?? '';
    if (id.isEmpty) return strings.t('error.enterId');

    if (RegExp(r'^\d+$').hasMatch(id)) {
      if (id.length != 7) {
        return strings.t('error.studentIdLength');
      }
      return null;
    }

    if (!RegExp(r'^[A-Z][A-Z0-9]{5,}$').hasMatch(id)) {
      return strings.t('error.validId');
    }
    return null;
  }
}
