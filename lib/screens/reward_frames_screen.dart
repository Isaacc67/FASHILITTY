import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../models/reward_models.dart';
import '../services/rewards/rewards_repository.dart';
import '../widgets/rewards/reward_cards.dart';

class RewardFramesScreen extends StatefulWidget {
  const RewardFramesScreen({
    required this.user,
    required this.profile,
    required this.frames,
    required this.rewardsRepository,
    super.key,
  });

  final AppUser user;
  final RewardProfile profile;
  final List<RewardFrame> frames;
  final RewardsRepository rewardsRepository;

  @override
  State<RewardFramesScreen> createState() => _RewardFramesScreenState();
}

class _RewardFramesScreenState extends State<RewardFramesScreen> {
  late String _selectedFrame = widget.profile.equippedFrame;
  bool _saving = false;

  Future<void> _equip(RewardFrame frame) async {
    if (_saving || !frame.isUnlocked || frame.id == _selectedFrame) return;
    setState(() => _saving = true);
    try {
      await widget.rewardsRepository.equipFrame(widget.user, frame.id);
      if (mounted) setState(() => _selectedFrame = frame.id);
    } on RewardsRepositoryException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('reward-frames-list'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('reward-frames-back-button'),
                onPressed: () => Navigator.pop(context, _selectedFrame),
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
              strings.t('profileFrames'),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(strings.t('profileFramesHelp')),
            const SizedBox(height: 22),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.frames.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent:
                    170 +
                    (MediaQuery.textScalerOf(context).scale(40) - 40).clamp(
                      0,
                      double.infinity,
                    ),
              ),
              itemBuilder: (context, index) {
                final frame = widget.frames[index];
                return RewardFrameCard(
                  frame: frame,
                  selected: frame.id == _selectedFrame,
                  user: widget.user,
                  onTap: () => _equip(frame),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
