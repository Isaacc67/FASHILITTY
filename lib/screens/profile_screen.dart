import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../services/reports/report_repository.dart';
import '../widgets/auth/auth_scope.dart';
import '../widgets/profile/profile_avatar.dart';
import '../widgets/profile/profile_menu_tile.dart';
import 'about_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'language_appearance_screen.dart';
import 'inbox_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.user,
    required this.onLogout,
    required this.reportRepository,
    super.key,
    this.embedded = false,
    this.unreadCount = 0,
    this.onUnreadChanged,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final ReportRepository reportRepository;
  final bool embedded;
  final int unreadCount;
  final ValueChanged<int>? onUnreadChanged;

  String _accountLabel(AppLocalizations strings) => switch (user.role) {
    UserRole.reporter =>
      user.accountType == AccountType.student
          ? strings.studentAccount
          : strings.staffAccount,
    UserRole.administrator => strings.administratorAccount,
  };

  Future<void> _confirmLogout(BuildContext context) async {
    final strings = AppLocalizations.of(context);
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.logoutQuestion),
        content: Text(strings.logoutMessage),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.logout),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted) return;
    if (!embedded) Navigator.pop(context);
    onLogout();
  }

  Future<void> _openEditProfile(BuildContext context, AppUser user) async {
    final updatedUser = await Navigator.push<AppUser>(
      context,
      MaterialPageRoute(builder: (context) => EditProfileScreen(user: user)),
    );
    if (updatedUser != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('profileUpdated')),
        ),
      );
    }
  }

  Future<void> _openChangePassword(BuildContext context) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('passwordChanged')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.watch(context).currentUser ?? this.user;
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final content = SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, embedded ? 110 : 32),
        children: [
          if (!embedded)
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('profile-back-button'),
                onPressed: () => Navigator.pop(context),
                tooltip: strings.back,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                color: colors.onSurface,
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  side: BorderSide(color: colors.outline, width: 1.2),
                ),
              ),
            ),
          SizedBox(height: embedded ? 20 : 12),
          Center(
            child: ProfileAvatar(
              fullName: user.fullName,
              avatarPath: user.avatarPath,
              radius: 35,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            user.fullName,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 27,
              height: 1.12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _accountLabel(strings),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.primary,
              fontSize: 16,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 42),
          ProfileMenuTile(
            icon: Icons.edit_note_rounded,
            label: strings.editProfile,
            onTap: () => _openEditProfile(context, user),
          ),
          ProfileMenuTile(
            icon: Icons.notifications_none_rounded,
            label: strings.inbox,
            badgeCount: unreadCount,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) => InboxScreen(
                  user: user,
                  reportRepository: reportRepository,
                  onUnreadChanged: onUnreadChanged,
                ),
              ),
            ),
          ),
          ProfileMenuTile(
            icon: Icons.light_mode_outlined,
            label: strings.languageAndAppearance,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) => const LanguageAppearanceScreen(),
              ),
            ),
          ),
          ProfileMenuTile(
            icon: Icons.lock_outline_rounded,
            label: strings.changePassword,
            onTap: () => _openChangePassword(context),
          ),
          ProfileMenuTile(
            icon: Icons.info_outline_rounded,
            label: strings.about,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (context) => const AboutScreen()),
            ),
          ),
          ProfileMenuTile(
            icon: Icons.logout_rounded,
            label: strings.logout,
            onTap: () => _confirmLogout(context),
          ),
        ],
      ),
    );
    return embedded ? content : Scaffold(body: content);
  }
}
