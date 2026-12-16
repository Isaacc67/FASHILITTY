import 'package:tarcare/models/app_user.dart';
import 'package:tarcare/models/reward_models.dart';
import 'package:tarcare/services/rewards/rewards_repository.dart';

class InMemoryRewardsRepository implements RewardsRepository {
  InMemoryRewardsRepository({this.initialPoints = 280});

  final int initialPoints;
  final Map<String, String> _frames = {};

  @override
  Future<RewardsDashboard> fetchDashboard(AppUser user) async {
    final profile = RewardProfile(
      totalPoints: initialPoints,
      monthPoints: 90,
      equippedFrame: _frames[user.id] ?? 'helper',
    );
    final now = DateTime.now();
    final transactions = [
      PointTransaction(
        id: 'memory-resolved',
        eventType: 'report_resolved',
        points: 30,
        reportNumber: 'FASH-001002',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      PointTransaction(
        id: 'memory-accepted',
        eventType: 'report_accepted',
        points: 20,
        reportNumber: 'FASH-001001',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      PointTransaction(
        id: 'memory-photo',
        eventType: 'photo_evidence',
        points: 10,
        reportNumber: 'FASH-001001',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
    return RewardsDashboard(
      profile: profile,
      achievements: _buildAchievements(
        accepted: 5,
        resolved: 2,
        photos: 3,
        comments: 1,
        locations: 2,
        categories: 3,
        months: 2,
      ),
      frames: _framesFor(profile.totalPoints),
      transactions: transactions,
      leaderboard: [
        const LeaderboardEntry(
          rank: 1,
          displayName: 'Aina M.',
          points: 240,
          isCurrentUser: false,
          frameId: 'champion',
        ),
        const LeaderboardEntry(
          rank: 2,
          displayName: 'Daniel L.',
          points: 170,
          isCurrentUser: false,
          frameId: 'contributor',
        ),
        LeaderboardEntry(
          rank: 3,
          displayName: 'You',
          points: 90,
          isCurrentUser: true,
          frameId: profile.equippedFrame,
          avatarPath: user.avatarPath,
        ),
      ],
    );
  }

  @override
  Future<void> equipFrame(AppUser user, String frameId) async {
    final allowed = _framesFor(initialPoints)
        .any((frame) => frame.id == frameId && frame.isUnlocked);
    if (!allowed) {
      throw const RewardsRepositoryException('This frame is still locked.');
    }
    _frames[user.id] = frameId;
  }
}

List<RewardAchievement> _buildAchievements({
  required int accepted,
  required int resolved,
  required int photos,
  required int comments,
  required int locations,
  required int categories,
  required int months,
}) {
  final now = DateTime.now();
  RewardAchievement item(String id, int progress, int target) {
    return RewardAchievement(
      id: id,
      progress: progress.clamp(0, target),
      target: target,
      unlockedAt: progress >= target ? now : null,
    );
  }

  return [
    item('first_step', accepted, 1),
    item('campus_helper', accepted, 5),
    item('active_contributor', accepted, 10),
    item('campus_champion', accepted, 25),
    item('problem_solver', resolved, 5),
    item('clear_reporter', photos, 5),
    item('helpful_communicator', comments, 5),
    item('campus_explorer', locations, 3),
    item('all_round_helper', categories, 4),
    item('consistent_contributor', months, 3),
  ];
}

List<RewardFrame> _framesFor(int points) => [
  const RewardFrame(id: 'none', requiredPoints: 0, isUnlocked: true),
  RewardFrame(id: 'helper', requiredPoints: 200, isUnlocked: points >= 200),
  RewardFrame(
    id: 'contributor',
    requiredPoints: 600,
    isUnlocked: points >= 600,
  ),
  RewardFrame(id: 'champion', requiredPoints: 1500, isUnlocked: points >= 1500),
  RewardFrame(id: 'hero', requiredPoints: 3000, isUnlocked: points >= 3000),
];
