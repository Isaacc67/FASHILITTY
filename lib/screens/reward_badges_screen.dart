import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/reward_models.dart';
import '../widgets/rewards/reward_cards.dart';

class RewardBadgesScreen extends StatelessWidget {
  const RewardBadgesScreen({required this.achievements, super.key});

  final List<RewardAchievement> achievements;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final unlocked = achievements.where((item) => item.isUnlocked).length;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('reward-badges-list'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('reward-badges-back-button'),
                onPressed: () => Navigator.pop(context),
                tooltip: strings.back,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  side: BorderSide(color: colors.outline, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              strings.t('badges'),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(strings.t('badgesHelp')),
            const SizedBox(height: 6),
            Text(
              strings.t('unlockedCount', {
                'count': unlocked,
                'total': achievements.length,
              }),
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 22),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: achievements.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent:
                    224 +
                    (MediaQuery.textScalerOf(context).scale(90) - 90).clamp(
                      0,
                      double.infinity,
                    ),
              ),
              itemBuilder: (context, index) =>
                  RewardAchievementCard(achievement: achievements[index]),
            ),
          ],
        ),
      ),
    );
  }
}
