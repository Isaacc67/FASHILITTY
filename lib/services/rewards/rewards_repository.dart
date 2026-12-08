import '../../models/app_user.dart';
import '../../models/reward_models.dart';

abstract interface class RewardsRepository {
  Future<RewardsDashboard> fetchDashboard(AppUser user);

  Future<void> equipFrame(AppUser user, String frameId);
}

class RewardsRepositoryException implements Exception {
  const RewardsRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}
