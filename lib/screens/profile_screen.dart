import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import 'language_appearance_screen.dart';
import '../widgets/profile/profile_menu_tile.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({required this.user, required this.onLogout, super.key});

  final AppUser user;
  final VoidCallback onLogout;

  String get _initials {
    final parts = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _accountLabel(AppLocalizations strings) => switch (user.role) {
    UserRole.reporter =>
      user.accountType == AccountType.student
          ? strings.studentAccount
          : strings.staffAccount,
    UserRole.technician => strings.technicianAccount,
    UserRole.administrator => strings.administratorAccount,
  };

  void _showComingSoon(BuildContext context, String feature) {
    final strings = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                feature,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(strings.comingNext, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.gotIt),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
    Navigator.pop(context);
    onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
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
            const SizedBox(height: 12),
            Center(
              child: CircleAvatar(
                radius: 35,
                backgroundColor: colors.surfaceContainerHighest,
                child: Text(
                  _initials,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                  ),
                ),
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
              onTap: () => _showComingSoon(context, strings.editProfile),
            ),
            ProfileMenuTile(
              icon: Icons.notifications_none_rounded,
              label: strings.inbox,
              onTap: () => _showComingSoon(context, strings.inbox),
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
              onTap: () => _showComingSoon(context, strings.changePassword),
            ),
            ProfileMenuTile(
              icon: Icons.info_outline_rounded,
              label: strings.about,
              onTap: () => _showComingSoon(context, strings.about),
            ),
            ProfileMenuTile(
              icon: Icons.logout_rounded,
              label: strings.logout,
              onTap: () => _confirmLogout(context),
            ),
          ],
        ),
      ),
    );
  }
}
