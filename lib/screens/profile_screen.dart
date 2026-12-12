import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/reward_models.dart';
import '../services/auth/auth_repository.dart';
import '../services/auth/profile_cache.dart';
import '../services/reports/report_repository.dart';
import '../services/rewards/rewards_repository.dart';
import '../widgets/auth/auth_scope.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import '../widgets/profile/profile_avatar.dart';
import '../widgets/profile/profile_menu_tile.dart';
import '../widgets/rewards/profile_frame_avatar.dart';
import 'about_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'language_appearance_screen.dart';
import 'rewards_screen.dart';
import 'reporting_status_screen.dart';
import 'inbox_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.user,
    required this.onLogout,
    required this.reportRepository,
    super.key,
    this.embedded = false,
    this.unreadCount = 0,
    this.onOpenInbox,
    this.onOpenRewards,
    this.onUnreadChanged,
    this.rewardsRepository,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final ReportRepository reportRepository;
  final bool embedded;
  final int unreadCount;
  final VoidCallback? onOpenInbox;
  final VoidCallback? onOpenRewards;
  final ValueChanged<int>? onUnreadChanged;
  final RewardsRepository? rewardsRepository;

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
      bottom: !embedded,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          embedded ? FloatingBottomBarFrame.bodyBottomPadding(context) : 32,
        ),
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
          if (user.role == UserRole.reporter && rewardsRepository != null)
            _ReporterRewardsHeader(
              user: user,
              accountLabel: _accountLabel(strings),
              rewardsRepository: rewardsRepository!,
              onOpenRewards: onOpenRewards,
            )
          else ...[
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
          ],
          const SizedBox(height: 42),
          ProfileMenuTile(
            icon: Icons.edit_note_rounded,
            label: strings.editProfile,
            onTap: () => _openEditProfile(context, user),
          ),
          ProfileMenuTile(
            key: const Key('profile-inbox-menu'),
            icon: Icons.notifications_none_rounded,
            label: strings.inbox,
            badgeCount: unreadCount,
            onTap:
                onOpenInbox ??
                () => Navigator.push<void>(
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
          if (user.role == UserRole.reporter)
            ProfileMenuTile(
              key: const Key('reporting-status-menu'),
              icon: Icons.shield_outlined,
              label: strings.t('reportingStatus'),
              onTap: () => openReportingStatus(context, user, reportRepository),
            ),
          if (user.role == UserRole.reporter)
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
          _ProfileDetails(user: user),
        ],
      ),
    );
    return embedded ? content : Scaffold(body: content);
  }
}

class _ProfileDetails extends StatefulWidget {
  const _ProfileDetails({required this.user});

  final AppUser user;

  @override
  State<_ProfileDetails> createState() => _ProfileDetailsState();
}

class _ProfileDetailsState extends State<_ProfileDetails> {
  CachedProfile? _cached;
  bool _refreshing = false;
  bool _refreshFailed = false;

  @override
  void didUpdateWidget(covariant _ProfileDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        oldWidget.user.fullName != widget.user.fullName ||
        oldWidget.user.institutionalId != widget.user.institutionalId) {
      _cached = null;
      _refreshFailed = false;
    }
  }

  Future<void> _refresh() async {
    final userId = widget.user.id;
    setState(() {
      _refreshing = true;
      _refreshFailed = false;
    });
    try {
      final cached = await AuthScope.read(context).refreshProfileDetails();
      if (mounted && widget.user.id == userId) {
        setState(() => _cached = cached);
      }
    } on AuthException {
      if (mounted && widget.user.id == userId) {
        setState(() => _refreshFailed = true);
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cached = _cached;
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(
          '${strings.t('institutionalId')} · ${cached?.institutionalId ?? widget.user.institutionalId}',
          textAlign: TextAlign.center,
        ),
        if (cached != null)
          Text(
            strings.t('profileSavedOnDevice', {
              'name': cached.fullName,
              'date': MaterialLocalizations.of(context)
                  .formatShortDate(cached.syncedAt),
              'time': MaterialLocalizations.of(context)
                  .formatTimeOfDay(TimeOfDay.fromDateTime(cached.syncedAt)),
            }),
            textAlign: TextAlign.center,
          ),
        if (_refreshFailed)
          Text(
            strings.t('profileRefreshUnavailable'),
            textAlign: TextAlign.center,
          ),
        TextButton(
          onPressed: _refreshing ? null : _refresh,
          child: Text(strings.t('refreshProfile')),
        ),
      ],
    );
  }
}

class _ReporterRewardsHeader extends StatefulWidget {
  const _ReporterRewardsHeader({
    required this.user,
    required this.accountLabel,
    required this.rewardsRepository,
    this.onOpenRewards,
  });

  final AppUser user;
  final String accountLabel;
  final RewardsRepository rewardsRepository;
  final VoidCallback? onOpenRewards;

  @override
  State<_ReporterRewardsHeader> createState() => _ReporterRewardsHeaderState();
}

class _ReporterRewardsHeaderState extends State<_ReporterRewardsHeader> {
  RewardProfile? _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final dashboard = await widget.rewardsRepository.fetchDashboard(
        widget.user,
      );
      if (mounted) setState(() => _profile = dashboard.profile);
    } on RewardsRepositoryException {
      // The profile remains usable when rewards cannot be loaded.
    }
  }

  Future<void> _openRewards() async {
    final onOpenRewards = widget.onOpenRewards;
    if (onOpenRewards != null) {
      onOpenRewards();
      return;
    }
    await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => RewardsScreen(
          user: widget.user,
          rewardsRepository: widget.rewardsRepository,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final profile = _profile;
    return Column(
      children: [
        if (profile == null)
          ProfileAvatar(
            fullName: widget.user.fullName,
            avatarPath: widget.user.avatarPath,
            radius: 35,
          )
        else
          ProfileFrameAvatar(
            fullName: widget.user.fullName,
            avatarPath: widget.user.avatarPath,
            frameId: profile.equippedFrame,
            radius: 35,
          ),
        const SizedBox(height: 14),
        Text(
          widget.user.fullName,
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
          widget.accountLabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
        ),
        if (profile != null) ...[
          const SizedBox(height: 18),
          Material(
            key: const Key('profile-rewards-card'),
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: _openRewards,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.secondary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.emoji_events_outlined,
                        color: colors.onSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.t('pointsValue', {
                              'count': profile.totalPoints,
                            }),
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            strings.t('rewardLevel.${profile.levelId}'),
                            style: TextStyle(color: colors.primary),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
