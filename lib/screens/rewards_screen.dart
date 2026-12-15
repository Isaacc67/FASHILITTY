import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/reward_models.dart';
import '../services/rewards/rewards_repository.dart';
import '../widgets/navigation/floating_dashboard_chrome.dart';
import '../widgets/rewards/profile_frame_avatar.dart';
import 'reward_badges_screen.dart';
import 'reward_frames_screen.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({
    required this.user,
    required this.rewardsRepository,
    super.key,
    this.embedded = false,
  });

  final AppUser user;
  final RewardsRepository rewardsRepository;
  final bool embedded;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  RewardsDashboard? _dashboard;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final dashboard = await widget.rewardsRepository.fetchDashboard(
        widget.user,
      );
      if (mounted) setState(() => _dashboard = dashboard);
    } on RewardsRepositoryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _openFrames(RewardsDashboard dashboard) async {
    await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => RewardFramesScreen(
          user: widget.user,
          profile: dashboard.profile,
          frames: dashboard.frames,
          rewardsRepository: widget.rewardsRepository,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openBadges(RewardsDashboard dashboard) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            RewardBadgesScreen(achievements: dashboard.achievements),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final content = SafeArea(
      bottom: !widget.embedded,
      child: _dashboard == null
          ? _error == null
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_outlined,
                            color: colors.primary,
                            size: 44,
                          ),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: _load,
                            child: Text(strings.t('retry')),
                          ),
                        ],
                      ),
                    ),
                  )
          : Column(
              children: [
                if (_error case final String error)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Semantics(
                      liveRegion: true,
                      child: Material(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  error,
                                  style: TextStyle(
                                    color: colors.onErrorContainer,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _load,
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.onErrorContainer,
                                ),
                                child: Text(strings.t('retry')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(child: _buildDashboard(context, _dashboard!)),
              ],
            ),
    );
    return widget.embedded ? content : Scaffold(body: content);
  }

  Widget _buildDashboard(BuildContext context, RewardsDashboard dashboard) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final profile = dashboard.profile;
    final unlockedBadges = dashboard.achievements
        .where((item) => item.isUnlocked)
        .length;
    final unlockedFrames = dashboard.frames
        .where((item) => item.isUnlocked)
        .length;
    const leaderboardSize = 10;
    final topEntries = dashboard.leaderboard
        .where((entry) => entry.rank <= leaderboardSize)
        .take(leaderboardSize)
        .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('rewards-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          widget.embedded ? 28 : 16,
          20,
          widget.embedded
              ? FloatingBottomBarFrame.bodyBottomPadding(context)
              : 32,
        ),
        children: [
          if (!widget.embedded) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('rewards-back-button'),
                onPressed: () => Navigator.pop(context, profile.equippedFrame),
                tooltip: strings.back,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  side: BorderSide(color: colors.outline, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          Text(
            strings.t('pointsAndAchievements'),
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 20),
          _PointsHero(user: widget.user, profile: profile),
          const SizedBox(height: 28),
          _SectionHeader(
            title: strings.t('monthlyLeaderboard'),
            subtitle: strings.t('leaderboardPrivacyHelp'),
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('monthly-leaderboard'),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(22),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var index = 0; index < leaderboardSize; index++)
                  _LeaderboardTile(
                    rank: index + 1,
                    entry: index < topEntries.length ? topEntries[index] : null,
                    currentUser: widget.user,
                  ),
              ],
            ),
          ),
          for (final entry in dashboard.leaderboard)
            if (entry.isCurrentUser && entry.rank > leaderboardSize) ...[
              const SizedBox(height: 8),
              _LeaderboardTile(
                rank: entry.rank,
                entry: entry,
                currentUser: widget.user,
              ),
            ],
          const SizedBox(height: 28),
          _RewardDestinationCard(
            key: const Key('reward-frames-link'),
            icon: Icons.account_circle_outlined,
            title: strings.t('profileFrames'),
            subtitle: strings.t('unlockedCount', {
              'count': unlockedFrames,
              'total': dashboard.frames.length,
            }),
            onTap: () => _openFrames(dashboard),
          ),
          const SizedBox(height: 10),
          _RewardDestinationCard(
            key: const Key('reward-badges-link'),
            icon: Icons.workspace_premium_outlined,
            title: strings.t('badges'),
            subtitle: strings.t('unlockedCount', {
              'count': unlockedBadges,
              'total': dashboard.achievements.length,
            }),
            onTap: () => _openBadges(dashboard),
          ),
          const SizedBox(height: 28),
          _RecentPointsExpansion(transactions: dashboard.transactions),
          const SizedBox(height: 28),
          _SectionHeader(
            title: strings.t('howToEarnPoints'),
            subtitle: strings.t('howPointsHelp'),
          ),
          const SizedBox(height: 12),
          const _PointRulesGrid(),
          const SizedBox(height: 22),
          Text(
            strings.t('rewardsFairUse'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _PointsHero extends StatelessWidget {
  const _PointsHero({required this.user, required this.profile});

  final AppUser user;
  final RewardProfile profile;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final next = profile.nextLevelPoints;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          ProfileFrameAvatar(
            fullName: user.fullName,
            avatarPath: user.avatarPath,
            frameId: profile.equippedFrame,
            radius: 38,
          ),
          const SizedBox(height: 12),
          Text(
            '${profile.totalPoints}',
            key: const Key('reward-total-points'),
            style: TextStyle(
              color: colors.onPrimaryContainer,
              fontSize: 38,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          Text(
            strings.t('points'),
            style: TextStyle(
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.t('rewardLevel.${profile.levelId}'),
            style: TextStyle(
              color: colors.primary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
            value: profile.levelProgress,
            minHeight: 9,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: colors.surface.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 7),
          Text(
            next == null
                ? strings.t('highestLevelReached')
                : strings.t('pointsToNextLevel', {
                    'count': next - profile.totalPoints,
                  }),
            style: TextStyle(color: colors.onPrimaryContainer, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            strings.t('monthlyPoints', {'count': profile.monthPoints}),
            style: TextStyle(color: colors.onPrimaryContainer, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardTile extends StatelessWidget {
  const _LeaderboardTile({
    required this.rank,
    required this.entry,
    required this.currentUser,
  });

  final int rank;
  final LeaderboardEntry? entry;
  final AppUser currentUser;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final entry = this.entry;
    final isCurrentUser = entry?.isCurrentUser ?? false;
    final name = isCurrentUser ? currentUser.fullName : entry?.displayName;
    final avatarPath = isCurrentUser
        ? currentUser.avatarPath
        : entry?.avatarPath;
    return Container(
      key: Key('leaderboard-entry-$rank'),
      color: isCurrentUser
          ? colors.primaryContainer.withValues(alpha: 0.65)
          : Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: SizedBox(
          width: 54,
          height: 54,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (entry == null)
                CircleAvatar(
                  radius: 17,
                  backgroundColor: colors.surfaceContainerHighest,
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                )
              else
                ProfileFrameAvatar(
                  key: Key('leaderboard-avatar-$rank'),
                  fullName: name!,
                  avatarPath: avatarPath,
                  frameId: entry.frameId,
                  radius: 17,
                ),
              Positioned(
                left: 0,
                bottom: 0,
                child: Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: entry != null && rank <= 3
                        ? colors.secondary
                        : colors.surfaceContainerHighest,
                    border: Border.all(color: colors.surface, width: 1.5),
                  ),
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        title: Text(
          isCurrentUser
              ? strings.t('you')
              : entry?.displayName ?? strings.t('leaderboardEmptySlot'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: entry == null
              ? TextStyle(color: colors.onSurfaceVariant)
              : const TextStyle(fontWeight: FontWeight.w700),
        ),
        trailing: Text(
          entry == null
              ? '—'
              : strings.t('pointsValue', {'count': entry.points}),
          style: TextStyle(
            color: entry == null ? colors.onSurfaceVariant : colors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _RewardDestinationCard extends StatelessWidget {
  const _RewardDestinationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primaryContainer,
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentPointsExpansion extends StatelessWidget {
  const _RecentPointsExpansion({required this.transactions});

  final List<PointTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: const Key('recent-points-expansion'),
        initiallyExpanded: false,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.history_rounded, color: colors.primary),
        title: Text(
          strings.t('recentPoints'),
          style: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(strings.t('recentPointsHelp')),
        children: [
          if (transactions.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Text(strings.t('noPointActivity')),
            )
          else
            for (var index = 0; index < transactions.length; index++) ...[
              _PointActivityTile(transaction: transactions[index]),
              if (index != transactions.length - 1)
                Divider(height: 1, color: colors.outlineVariant),
            ],
        ],
      ),
    );
  }
}

class _PointActivityTile extends StatelessWidget {
  const _PointActivityTile({required this.transaction});

  final PointTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.primaryContainer,
        child: Icon(Icons.add_rounded, color: colors.primary),
      ),
      title: Text(strings.t('pointEvent.${transaction.eventType}')),
      subtitle: Text(
        transaction.reportNumber ?? _formatRewardDate(transaction.createdAt),
      ),
      trailing: Text(
        '+${transaction.points}',
        style: TextStyle(
          color: colors.primary,
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _PointRulesGrid extends StatelessWidget {
  const _PointRulesGrid();

  static const _rules = <(String, int, IconData)>[
    ('report_submitted', 10, Icons.add_task_rounded),
    ('photo_evidence', 10, Icons.add_a_photo_outlined),
    ('detailed_report', 10, Icons.notes_rounded),
    ('report_accepted', 20, Icons.verified_outlined),
    ('helpful_comment', 10, Icons.forum_outlined),
    ('report_resolved', 30, Icons.task_alt_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final rule in _rules)
              _PointRuleCard(
                width: width,
                eventType: rule.$1,
                points: rule.$2,
                icon: rule.$3,
              ),
          ],
        );
      },
    );
  }
}

class _PointRuleCard extends StatelessWidget {
  const _PointRuleCard({
    required this.width,
    required this.eventType,
    required this.points,
    required this.icon,
  });

  final double width;
  final String eventType;
  final int points;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: colors.primary, size: 24),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  strings.t('pointEvent.$eventType'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '+$points',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(subtitle),
      ],
    );
  }
}

String _formatRewardDate(DateTime date) {
  return '${date.day}/${date.month}/${date.year}';
}
