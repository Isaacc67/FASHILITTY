import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../models/app_user.dart';
import '../../models/report_reference.dart';
import '../../models/reward_models.dart';
import 'rewards_repository.dart';

class SupabaseRewardsRepository implements RewardsRepository {
  const SupabaseRewardsRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<RewardsDashboard> fetchDashboard(AppUser user) async {
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _client
            .from('reward_profiles')
            .select('total_points, equipped_frame')
            .eq('user_id', user.id)
            .single(),
        _client
            .from('point_transactions')
            .select('id, event_type, points, metadata, created_at')
            .eq('user_id', user.id)
            .order('created_at', ascending: false)
            .limit(500),
        _client
            .from('user_achievements')
            .select('achievement_id, unlocked_at')
            .eq('user_id', user.id),
        _client.rpc('get_monthly_rewards_leaderboard'),
      ]).timeout(const Duration(seconds: 12));
      final profileRow = results[0] as Map<String, dynamic>;
      final transactionRows = results[1] as List<dynamic>;
      final achievementRows = results[2] as List<dynamic>;
      final leaderboardRows = results[3] as List<dynamic>;
      final transactions = transactionRows
          .map((row) => _mapTransaction(row as Map<String, dynamic>))
          .toList();
      final totalPoints = profileRow['total_points'] as int? ?? 0;
      final now = DateTime.now();
      final monthPoints = transactions
          .where(
            (item) =>
                item.createdAt.year == now.year &&
                item.createdAt.month == now.month,
          )
          .fold<int>(0, (total, item) => total + item.points);
      final unlocked = <String, DateTime>{
        for (final row in achievementRows.cast<Map<String, dynamic>>())
          row['achievement_id'] as String: DateTime.parse(
            row['unlocked_at'] as String,
          ).toLocal(),
      };
      return RewardsDashboard(
        profile: RewardProfile(
          totalPoints: totalPoints,
          monthPoints: monthPoints,
          equippedFrame: profileRow['equipped_frame'] as String? ?? 'none',
        ),
        achievements: _achievementProgress(transactions, unlocked),
        frames: _framesFor(totalPoints),
        transactions: transactions.take(20).toList(),
        leaderboard: leaderboardRows
            .cast<Map<String, dynamic>>()
            .map(
              (row) => LeaderboardEntry(
                rank: (row['rank'] as num).toInt(),
                displayName: row['display_name'] as String,
                points: (row['points'] as num).toInt(),
                isCurrentUser: row['is_current_user'] as bool? ?? false,
                frameId: row['frame_id'] as String? ?? 'none',
                avatarPath: row['avatar_path'] as String?,
              ),
            )
            .toList(),
      );
    } on TimeoutException {
      throw _loadConnectionError;
    } on http.ClientException {
      throw _loadConnectionError;
    } on supabase.PostgrestException catch (error) {
      throw RewardsRepositoryException(error.message);
    }
  }

  @override
  Future<void> equipFrame(AppUser user, String frameId) async {
    try {
      await _client
          .rpc('equip_reward_frame', params: {'new_frame': frameId})
          .timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw _equipConnectionError;
    } on http.ClientException {
      throw _equipConnectionError;
    } on supabase.PostgrestException catch (error) {
      throw RewardsRepositoryException(error.message);
    }
  }

  static const _loadConnectionError = RewardsRepositoryException(
    'Could not load rewards. Check your connection and try again.',
  );
  static const _equipConnectionError = RewardsRepositoryException(
    'Could not confirm the frame change. Reopen Profile Frames to check.',
  );
}

PointTransaction _mapTransaction(Map<String, dynamic> row) {
  final metadata = Map<String, dynamic>.from(
    row['metadata'] as Map<String, dynamic>? ?? const {},
  );
  final reference = metadata['report_number'] as String?;
  return PointTransaction(
    id: '${row['id']}',
    eventType: row['event_type'] as String,
    points: row['points'] as int,
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    reportNumber: reference == null
        ? null
        : normalizeReportReference(reference),
    metadata: metadata,
  );
}

List<RewardAchievement> _achievementProgress(
  List<PointTransaction> transactions,
  Map<String, DateTime> unlocked,
) {
  final accepted = transactions
      .where((item) => item.eventType == 'report_accepted')
      .length;
  final resolved = transactions
      .where((item) => item.eventType == 'report_resolved')
      .length;
  final photos = transactions
      .where((item) => item.eventType == 'photo_evidence')
      .length;
  final comments = transactions
      .where((item) => item.eventType == 'helpful_comment')
      .length;
  final acceptedTransactions = transactions.where(
    (item) => item.eventType == 'report_accepted',
  );
  final locations = acceptedTransactions
      .map((item) => item.metadata['location'] as String?)
      .whereType<String>()
      .toSet()
      .length;
  final categories = acceptedTransactions
      .map((item) => item.metadata['category'] as String?)
      .whereType<String>()
      .toSet()
      .length;
  final months = acceptedTransactions
      .map((item) => '${item.createdAt.year}-${item.createdAt.month}')
      .toSet()
      .length;

  RewardAchievement item(String id, int progress, int target) {
    return RewardAchievement(
      id: id,
      progress: progress.clamp(0, target),
      target: target,
      unlockedAt: unlocked[id],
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
