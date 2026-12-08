import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/app_user.dart';
import '../../models/reward_models.dart';
import 'profile_frame_avatar.dart';

class RewardFrameCard extends StatelessWidget {
  const RewardFrameCard({
    required this.frame,
    required this.selected,
    required this.user,
    required this.onTap,
    super.key,
  });

  final RewardFrame frame;
  final bool selected;
  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: Key('reward-frame-${frame.id}'),
      color: selected ? colors.primaryContainer : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: frame.isUnlocked ? onTap : null,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              ProfileFrameAvatar(
                fullName: user.fullName,
                avatarPath: user.avatarPath,
                frameId: frame.id,
                radius: 31,
              ),
              const SizedBox(height: 12),
              Text(
                strings.t('rewardFrame.${frame.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                frame.isUnlocked
                    ? selected
                          ? strings.t('equipped')
                          : strings.t('tapToEquip')
                    : strings.t('unlocksAtPoints', {
                        'count': frame.requiredPoints,
                      }),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RewardAchievementCard extends StatelessWidget {
  const RewardAchievementCard({required this.achievement, super.key});

  final RewardAchievement achievement;

  IconData get _icon => switch (achievement.id) {
    'first_step' => Icons.directions_walk_rounded,
    'campus_helper' => Icons.volunteer_activism_outlined,
    'active_contributor' => Icons.bolt_rounded,
    'campus_champion' => Icons.emoji_events_outlined,
    'problem_solver' => Icons.handyman_outlined,
    'clear_reporter' => Icons.add_a_photo_outlined,
    'helpful_communicator' => Icons.forum_outlined,
    'campus_explorer' => Icons.explore_outlined,
    'all_round_helper' => Icons.category_outlined,
    _ => Icons.calendar_month_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final unlocked = achievement.isUnlocked;
    return Container(
      key: Key('achievement-${achievement.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked ? colors.secondary : colors.surfaceContainerHigh,
              border: Border.all(
                color: unlocked ? colors.primary : colors.outline,
                width: 2,
              ),
            ),
            child: Icon(
              unlocked ? _icon : Icons.lock_outline_rounded,
              color: unlocked ? colors.primary : colors.onSurfaceVariant,
              size: 28,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            strings.t('achievement.${achievement.id}.title'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.t('achievement.${achievement.id}.detail'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
          const Spacer(),
          LinearProgressIndicator(
            value: achievement.target == 0
                ? 0
                : achievement.progress / achievement.target,
            minHeight: 5,
            borderRadius: BorderRadius.circular(99),
          ),
          const SizedBox(height: 5),
          Text(
            '${achievement.progress}/${achievement.target}',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
