import 'dart:typed_data';

import 'package:tarcare/models/app_notification.dart';
import 'package:tarcare/models/app_user.dart';
import 'package:tarcare/models/maintenance_report.dart';
import 'package:tarcare/models/report_comment.dart';
import 'package:tarcare/models/report_event.dart';
import 'package:tarcare/models/reporting_status.dart';
import 'package:tarcare/services/reports/report_repository.dart';

class InMemoryReportRepository implements ReportRepository {
  InMemoryReportRepository(
    Iterable<MaintenanceReport> reports, {
    Iterable<AppNotification> notifications = const [],
  }) : _reports = reports.map((report) => report.copy()).toList(),
       _notifications = notifications.toList();

  final List<MaintenanceReport> _reports;
  final Map<String, List<ReportComment>> _comments = {};
  final Map<String, List<ReportEvent>> _events = {};
  final Map<String, Uint8List> _evidence = {};
  final List<AppNotification> _notifications;
  final Map<String, ReportStrike> _strikes = {};
  final Map<String, DateTime> _suspensions = {};

  ReportingStatus _reportingStatus(String userId, {String? reportId}) {
    final strikes = [
      for (final report in _reports)
        if (report.reporterId == userId && _strikes[report.databaseId] != null)
          _strikes[report.databaseId]!,
    ];
    final now = DateTime.now();
    DateTime? until;
    for (final anchor in strikes) {
      final end = _suspensions[anchor.reportId];
      if (end == null || !end.isAfter(now)) continue;
      final issued = anchor.expiresAt.subtract(const Duration(days: 90));
      final countAtIssue = strikes
          .where(
            (strike) => !strike.overturned && strike.expiresAt.isAfter(issued),
          )
          .length;
      if (countAtIssue >= 3 && (until == null || end.isAfter(until))) {
        until = end;
      }
    }
    return ReportingStatus(
      activeCount: strikes.where((strike) => strike.isActive).length,
      suspendedUntil: until,
      strikes: reportId == null
          ? strikes
                .where(
                  (strike) =>
                      strike.expiresAt.isAfter(now) || strike.pendingReview,
                )
                .toList()
          : strikes.where((strike) => strike.reportId == reportId).toList(),
    );
  }

  @override
  Future<ReportingStatus> fetchReportingStatus(
    AppUser user, {
    String? reportId,
  }) async {
    if (reportId == null) return _reportingStatus(user.id);
    if (user.role != UserRole.administrator) {
      throw const ReportRepositoryException('Administrator access required.');
    }
    final report = _reports.firstWhere(
      (report) => report.databaseId == reportId,
    );
    return _reportingStatus(report.reporterId ?? '', reportId: reportId);
  }

  @override
  Future<MaintenanceReport> moderateReport({
    required AppUser admin,
    required MaintenanceReport report,
    required StrikeAction action,
    required String reason,
  }) async {
    final id = report.databaseId;
    final reporter = report.reporterId;
    if (admin.role != UserRole.administrator ||
        id == null ||
        reporter == null) {
      throw const ReportRepositoryException('This report cannot be moderated.');
    }
    final before = _reportingStatus(reporter);
    final existing = _strikes[id];
    final updated = report.copy();
    final now = DateTime.now();
    if (action == StrikeAction.issue) {
      if (existing != null) {
        throw const ReportRepositoryException(
          'This report already had a strike.',
        );
      }
      final deadline = now.add(const Duration(days: 90));
      _strikes[id] = ReportStrike(
        reportId: id,
        reportNumber: report.id,
        reason: reason,
        expiresAt: deadline,
      );
      updated
        ..status = 'Rejected'
        ..strikeIssued = true
        ..isEscalated = false;
      if (before.activeCount >= 2 && before.suspendedUntil == null) {
        final end = now.add(const Duration(days: 7));
        _suspensions[id] = end;
        _addNotification(
          recipientId: reporter,
          type: 'suspension_started',
          report: updated,
          moderationDeadline: end,
          moderationReason: reason,
        );
      }
      _addNotification(
        recipientId: reporter,
        type: before.activeCount == 1
            ? 'strike_final_warning'
            : 'strike_issued',
        report: updated,
        moderationDeadline: deadline,
        moderationReason: reason,
      );
    } else {
      if (existing == null ||
          existing.overturned ||
          (action == StrikeAction.uphold && !existing.pendingReview)) {
        throw const ReportRepositoryException(
          'This strike cannot be reviewed.',
        );
      }
      final overturned = action == StrikeAction.overturn;
      _strikes[id] = ReportStrike(
        reportId: id,
        reportNumber: report.id,
        reason: existing.reason,
        expiresAt: existing.expiresAt,
        appealReason: existing.appealReason,
        reviewReason: reason,
        overturned: overturned,
      );
      updated.strikeIssued = !overturned;
      _addNotification(
        recipientId: reporter,
        type: overturned ? 'strike_overturned' : 'strike_reviewed',
        report: updated,
        moderationReason: reason,
      );
      if (before.suspendedUntil != null &&
          _reportingStatus(reporter).suspendedUntil == null) {
        for (final strike in before.strikes) {
          _suspensions.remove(strike.reportId);
        }
        _addNotification(
          recipientId: reporter,
          type: 'suspension_ended',
          report: updated,
        );
      }
    }
    final index = _reports.indexWhere((item) => item.databaseId == id);
    _reports[index] = updated.copy();
    _events
        .putIfAbsent(id, () => [])
        .add(
          ReportEvent(
            id: 'moderation-${now.microsecondsSinceEpoch}',
            type: 'admin_update',
            status: updated.status,
            note: reason,
            actorName: admin.fullName,
            createdAt: now,
          ),
        );
    return updated;
  }

  @override
  Future<void> requestStrikeReview(
    AppUser user,
    String reportId,
    String reason,
  ) async {
    final strike = _reportingStatus(
      user.id,
      reportId: reportId,
    ).strikes.firstOrNull;
    if (strike == null ||
        !strike.isActive ||
        strike.appealReason != null ||
        strike.reviewReason != null) {
      throw const ReportRepositoryException('This strike cannot be reviewed.');
    }
    _strikes[reportId] = ReportStrike(
      reportId: reportId,
      reportNumber: strike.reportNumber,
      reason: strike.reason,
      expiresAt: strike.expiresAt,
      appealReason: reason,
    );
    _addNotification(
      recipientId: 'test-admin',
      type: 'strike_appealed',
      report: _reports.firstWhere((report) => report.databaseId == reportId),
    );
  }

  @override
  Future<List<MaintenanceReport>> fetchReports(AppUser user) async {
    return _reports.map((report) => report.copy()).toList();
  }

  @override
  Future<ReportPage> fetchReportPage(
    AppUser user,
    ReportQuery query, {
    int? before,
  }) async {
    final reports =
        (await fetchReports(user))
            .where(
              (report) =>
                  (user.role == UserRole.administrator ||
                      report.reporterId == null ||
                      report.reporterId == user.id) &&
                  query.matches(report) &&
                  (before == null || report.number < before),
            )
            .toList()
          ..sort((a, b) => b.number.compareTo(a.number));
    final page = reports.take(reportPageSize).toList();
    return ReportPage(
      page,
      nextCursor: reports.length > reportPageSize ? page.last.number : null,
    );
  }

  @override
  Future<MaintenanceReport?> fetchReport(AppUser user, String reportId) async =>
      (await fetchReports(user))
          .where(
            (report) =>
                report.databaseId == reportId &&
                (user.role == UserRole.administrator ||
                    report.reporterId == null ||
                    report.reporterId == user.id),
          )
          .firstOrNull;

  @override
  Future<ReportSummary> fetchReportSummary(AppUser admin) async {
    final reports = await fetchReports(admin);
    return ReportSummary(
      total: reports.length,
      open: reports.where((report) => report.isOpen).length,
      resolved: reports.where((report) => report.status == 'Resolved').length,
      escalated: reports
          .where((report) => report.isOpen && report.isEscalated)
          .length,
      categories: reports.map((report) => report.category).toSet().toList()
        ..sort(),
    );
  }

  @override
  Future<ReporterIdentity?> fetchReporterIdentity(
    AppUser admin,
    String reporterId,
  ) async => null;

  @override
  Future<MaintenanceReport> createReport({
    required AppUser reporter,
    required String title,
    required String location,
    required String category,
    required String description,
    Uint8List? evidenceBytes,
    String? evidenceExtension,
  }) async {
    final suspension = _reportingStatus(reporter.id).suspendedUntil;
    if (suspension != null) throw ReportingSuspendedException(suspension);
    var highestNumber = 1000;
    for (final report in _reports) {
      final number = int.tryParse(report.id.replaceFirst('TC-', ''));
      if (number != null && number > highestNumber) highestNumber = number;
    }
    final evidencePath = evidenceBytes == null
        ? null
        : 'memory/${DateTime.now().microsecondsSinceEpoch}/evidence.${evidenceExtension ?? 'jpg'}';
    if (evidencePath != null) _evidence[evidencePath] = evidenceBytes!;
    final report = MaintenanceReport(
      id: 'TC-${highestNumber + 1}',
      databaseId: 'memory-${highestNumber + 1}',
      title: title,
      location: location,
      category: category,
      description: description,
      evidencePath: evidencePath,
      reporterId: reporter.id,
    );
    _reports.insert(0, report);
    _addNotification(
      recipientId: 'test-admin',
      type: 'new_report',
      report: report,
      actorName: reporter.fullName,
    );
    return report.copy();
  }

  @override
  Future<MaintenanceReport> updateReport({
    required MaintenanceReport report,
    required String status,
    required String priority,
    required String category,
    required String location,
    required bool isEscalated,
    String? assignedTechnicianId,
    DateTime? dueAt,
    String? changeNote,
  }) async {
    if (report.strikeIssued && status != 'Rejected') {
      throw const ReportRepositoryException(
        'Overturn the strike before reopening.',
      );
    }
    report.status = status;
    report.priority = priority;
    report.assignedTechnicianId = assignedTechnicianId;
    report.category = category;
    report.location = location;
    report.isEscalated = isEscalated;
    report.dueAt = dueAt;
    final reportId = report.databaseId;
    if (reportId != null) {
      _events
          .putIfAbsent(reportId, () => [])
          .add(
            ReportEvent(
              id: 'event-${DateTime.now().microsecondsSinceEpoch}',
              type: 'admin_update',
              status: status,
              note: changeNote,
              actorName: 'Test Administrator',
              createdAt: DateTime.now(),
            ),
          );
    }
    final index = _reports.indexWhere(
      (item) => item.databaseId == report.databaseId,
    );
    if (index != -1) _reports[index] = report.copy();
    if (report.reporterId != null) {
      _addNotification(
        recipientId: report.reporterId!,
        type: isEscalated ? 'report_escalated' : 'report_updated',
        report: report,
        status: status,
        actorName: 'Test Administrator',
      );
    }
    return report;
  }

  @override
  Future<List<ReportEvent>> fetchEvents(String reportDatabaseId) async {
    return List.unmodifiable(_events[reportDatabaseId] ?? const []);
  }

  @override
  Future<Uint8List?> fetchEvidence(String evidencePath) async {
    return _evidence[evidencePath];
  }

  @override
  Future<List<ReportComment>> fetchComments(String reportDatabaseId) async {
    return List.unmodifiable(_comments[reportDatabaseId] ?? const []);
  }

  @override
  Future<ReportComment> addComment({
    required String reportDatabaseId,
    required AppUser author,
    required String body,
  }) async {
    final comment = ReportComment(
      id: 'comment-${DateTime.now().microsecondsSinceEpoch}',
      authorName: author.fullName,
      body: body.trim(),
      createdAt: DateTime.now(),
    );
    _comments.putIfAbsent(reportDatabaseId, () => []).add(comment);
    final report = _reports.where(
      (item) => item.databaseId == reportDatabaseId,
    );
    if (report.isNotEmpty) {
      final target = report.first;
      final recipients = <String>{
        if (target.reporterId != null) target.reporterId!,
        'test-admin',
      }..remove(author.id);
      for (final recipientId in recipients) {
        _addNotification(
          recipientId: recipientId,
          type: 'new_comment',
          report: target,
          actorName: author.fullName,
          commentBody: comment.body,
        );
      }
    }
    return comment;
  }

  @override
  Future<List<AppNotification>> fetchNotifications(AppUser user) async {
    final result =
        _notifications
            .where((notification) => notification.recipientId == user.id)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final index = _notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(
        readAt: DateTime.now(),
      );
    }
  }

  void _addNotification({
    required String recipientId,
    required String type,
    required MaintenanceReport report,
    String? status,
    String? actorName,
    String? commentBody,
    String? moderationReason,
    DateTime? moderationDeadline,
  }) {
    _notifications.add(
      AppNotification(
        id: 'notification-${DateTime.now().microsecondsSinceEpoch}-${_notifications.length}',
        recipientId: recipientId,
        type: type,
        createdAt: DateTime.now(),
        reportDatabaseId: report.databaseId,
        reportNumber: report.id,
        reportTitle: report.title,
        status: status,
        actorName: actorName,
        commentBody: commentBody,
        moderationReason: moderationReason,
        moderationDeadline: moderationDeadline,
      ),
    );
  }
}
