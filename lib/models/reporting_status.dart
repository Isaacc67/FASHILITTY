import 'report_reference.dart';

class ReportingStatus {
  const ReportingStatus({
    required this.activeCount,
    this.suspendedUntil,
    this.strikes = const [],
  });

  factory ReportingStatus.fromJson(Map<String, dynamic> json) {
    return ReportingStatus(
      activeCount: json['active_count'] as int,
      suspendedUntil: _date(json['suspended_until']),
      strikes: (json['strikes'] as List).map((row) {
        final data = row as Map<String, dynamic>;
        return ReportStrike(
          reportId: data['report_id'] as String,
          reportNumber: normalizeReportReference(
            data['report_number'] as String,
          ),
          reason: data['reason'] as String,
          expiresAt: DateTime.parse(data['expires_at'] as String),
          appealReason: data['appeal_reason'] as String?,
          reviewReason: data['review_reason'] as String?,
          overturned: data['overturned_at'] != null,
        );
      }).toList(),
    );
  }

  final int activeCount;
  final DateTime? suspendedUntil;
  final List<ReportStrike> strikes;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

enum StrikeAction { issue, uphold, overturn }

class ReportStrike {
  const ReportStrike({
    required this.reportId,
    required this.reportNumber,
    required this.reason,
    required this.expiresAt,
    this.appealReason,
    this.reviewReason,
    this.overturned = false,
  });

  final String reportId;
  final String reportNumber;
  final String reason;
  final DateTime expiresAt;
  final String? appealReason;
  final String? reviewReason;
  final bool overturned;

  bool get isActive => !overturned && expiresAt.isAfter(DateTime.now());
  bool get pendingReview => appealReason != null && reviewReason == null;
}
