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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: frame.isUnlocked ? onTap : null,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ProfileFrameAvatar(
                      fullName: user.fullName,
                      avatarPath: user.avatarPath,
                      frameId: frame.id,
                      radius: 31,
                    ),
                    if (selected || !frame.isUnlocked)
                      PositionedDirectional(
                        end: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundColor: selected
                              ? colors.primary
                              : colors.surfaceContainerHighest,
                          child: Icon(
                            selected
                                ? Icons.check_rounded
                                : Icons.lock_outline_rounded,
                            size: 14,
                            color: selected
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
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
    final palette = switch (achievement.id) {
      'campus_champion' || 'consistent_contributor' => (
        const Color(0xFFFFE1A3),
        const Color(0xFF9B5424),
      ),
      'active_contributor' ||
      'campus_explorer' => (const Color(0xFFD7E2FF), const Color(0xFF415DA0)),
      'problem_solver' ||
      'clear_reporter' => (const Color(0xFFB0ECD9), const Color(0xFF176658)),
      'all_round_helper' || 'helpful_communicator' => (
        const Color(0xFFF6D5EC),
        const Color(0xFF844670),
      ),
      _ => (const Color(0xFFE0F2B4), const Color(0xFF4D702D)),
    };
    return Container(
      key: Key('achievement-${achievement.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? colors.primaryContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipPath(
                  clipper: const _BadgeShield(),
                  child: ColoredBox(
                    color: unlocked ? palette.$2 : colors.outlineVariant,
                    child: Center(
                      child: ClipPath(
                        clipper: const _BadgeShield(),
                        child: Container(
                          width: 57,
                          height: 57,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: unlocked
                                  ? [Colors.white, palette.$1]
                                  : [
                                      colors.surfaceContainerHigh,
                                      colors.surfaceContainerHighest,
                                    ],
                            ),
                          ),
                          child: Icon(
                            _icon,
                            size: 27,
                            color: unlocked
                                ? palette.$2
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!unlocked)
                  PositionedDirectional(
                    end: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: colors.surfaceContainerHighest,
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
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

class _BadgeShield extends CustomClipper<Path> {
  const _BadgeShield();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(w * .5, 0)
      ..lineTo(w * .92, h * .18)
      ..lineTo(w * .92, h * .55)
      ..quadraticBezierTo(w * .9, h * .81, w * .5, h)
      ..quadraticBezierTo(w * .1, h * .81, w * .08, h * .55)
      ..lineTo(w * .08, h * .18)
      ..close();
  }

  @override
  bool shouldReclip(_BadgeShield oldClipper) => false;
}
