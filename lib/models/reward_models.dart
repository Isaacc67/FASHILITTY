class RewardProfile {
  const RewardProfile({
    required this.totalPoints,
    required this.monthPoints,
    required this.equippedFrame,
  });

  final int totalPoints;
  final int monthPoints;
  final String equippedFrame;

  String get levelId => switch (totalPoints) {
    >= 3000 => 'hero',
    >= 1500 => 'champion',
    >= 600 => 'contributor',
    >= 200 => 'helper',
    _ => 'newReporter',
  };

  int get levelStart => switch (totalPoints) {
    >= 3000 => 3000,
    >= 1500 => 1500,
    >= 600 => 600,
    >= 200 => 200,
    _ => 0,
  };

  int? get nextLevelPoints => switch (totalPoints) {
    >= 3000 => null,
    >= 1500 => 3000,
    >= 600 => 1500,
    >= 200 => 600,
    _ => 200,
  };

  double get levelProgress {
    final next = nextLevelPoints;
    if (next == null) return 1;
    return ((totalPoints - levelStart) / (next - levelStart)).clamp(0, 1);
  }

  RewardProfile copyWith({String? equippedFrame}) {
    return RewardProfile(
      totalPoints: totalPoints,
      monthPoints: monthPoints,
      equippedFrame: equippedFrame ?? this.equippedFrame,
    );
  }
}

class PointTransaction {
  const PointTransaction({
    required this.id,
    required this.eventType,
    required this.points,
    required this.createdAt,
    this.reportNumber,
    this.metadata = const {},
  });

  final String id;
  final String eventType;
  final int points;
  final DateTime createdAt;
  final String? reportNumber;
  final Map<String, dynamic> metadata;
}

class RewardAchievement {
  const RewardAchievement({
    required this.id,
    required this.progress,
    required this.target,
    this.unlockedAt,
  });

  final String id;
  final int progress;
  final int target;
  final DateTime? unlockedAt;

  bool get isUnlocked => unlockedAt != null;
}

class RewardFrame {
  const RewardFrame({
    required this.id,
    required this.requiredPoints,
    required this.isUnlocked,
  });

  final String id;
  final int requiredPoints;
  final bool isUnlocked;
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.displayName,
    required this.points,
    required this.isCurrentUser,
    required this.frameId,
    this.avatarPath,
  });

  final int rank;
  final String displayName;
  final int points;
  final bool isCurrentUser;
  final String frameId;
  final String? avatarPath;
}

class RewardsDashboard {
  const RewardsDashboard({
    required this.profile,
    required this.achievements,
    required this.frames,
    required this.transactions,
    required this.leaderboard,
  });

  final RewardProfile profile;
  final List<RewardAchievement> achievements;
  final List<RewardFrame> frames;
  final List<PointTransaction> transactions;
  final List<LeaderboardEntry> leaderboard;

  RewardsDashboard copyWith({RewardProfile? profile}) {
    return RewardsDashboard(
      profile: profile ?? this.profile,
      achievements: achievements,
      frames: frames,
      transactions: transactions,
      leaderboard: leaderboard,
    );
  }
}
