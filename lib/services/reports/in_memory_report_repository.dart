import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/maintenance_report.dart';
import '../../models/report_comment.dart';
import '../../models/report_event.dart';
import 'report_repository.dart';

class InMemoryReportRepository implements ReportRepository {
  InMemoryReportRepository(Iterable<MaintenanceReport> reports)
    : _reports = reports.map((report) => report.copy()).toList();

  final List<MaintenanceReport> _reports;
  final Map<String, List<ReportComment>> _comments = {};
  final Map<String, List<ReportEvent>> _events = {};
  final Map<String, Uint8List> _evidence = {};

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
    );
    _reports.insert(0, report);
    return report.copy();
  }

  @override
  Future<MaintenanceReport> updateReport({
    required MaintenanceReport report,
    required String status,
    required String priority,
    required String category,
    required String location,
    required String internalNotes,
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
    report.internalNotes = internalNotes;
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
    return comment;
  }
}
