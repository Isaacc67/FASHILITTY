import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/app_notification.dart';
import '../../models/maintenance_report.dart';
import '../../models/report_comment.dart';
import '../../models/report_event.dart';
import 'report_repository.dart';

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

  @override
  Future<List<MaintenanceReport>> fetchReports(AppUser user) async {
    return _reports.map((report) => report.copy()).toList();
  }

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
      ),
    );
  }
}
