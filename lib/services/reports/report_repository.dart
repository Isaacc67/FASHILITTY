import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/app_notification.dart';
import '../../models/maintenance_report.dart';
import '../../models/report_comment.dart';
import '../../models/report_event.dart';
import '../../models/reporting_status.dart';

abstract interface class ReportRepository {
  Future<List<MaintenanceReport>> fetchReports(AppUser user);

  Future<ReportPage> fetchReportPage(
    AppUser user,
    ReportQuery query, {
    int? before,
  });
  Future<MaintenanceReport?> fetchReport(AppUser user, String reportId);
  Future<ReportSummary> fetchReportSummary(AppUser admin);
  Future<ReporterIdentity?> fetchReporterIdentity(
    AppUser admin,
    String reporterId,
  );

  Future<MaintenanceReport> createReport({
    required AppUser reporter,
    required String title,
    required String location,
    required String category,
    required String description,
    Uint8List? evidenceBytes,
    String? evidenceExtension,
  });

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
  });

  Future<List<ReportEvent>> fetchEvents(String reportDatabaseId);

  Future<Uint8List?> fetchEvidence(String evidencePath);

  Future<List<ReportComment>> fetchComments(String reportDatabaseId);

  Future<ReportComment> addComment({
    required String reportDatabaseId,
    required AppUser author,
    required String body,
  });

  Future<List<AppNotification>> fetchNotifications(AppUser user);

  Future<void> markNotificationRead(String notificationId);

  Future<ReportingStatus> fetchReportingStatus(
    AppUser user, {
    String? reportId,
  });

  Future<MaintenanceReport> moderateReport({
    required AppUser admin,
    required MaintenanceReport report,
    required StrikeAction action,
    required String reason,
  });

  Future<void> requestStrikeReview(
    AppUser user,
    String reportId,
    String reason,
  );
}

class ReportQuery {
  const ReportQuery({
    this.status = 'Open',
    this.search = '',
    this.priority,
    this.category,
    this.technician,
    this.escalatedOnly = false,
  });

  final String? status;
  final String search;
  final String? priority, category, technician;
  final bool escalatedOnly;

  bool matches(MaintenanceReport report) {
    final term = search.trim().toLowerCase();
    return (status == 'Open'
            ? report.isOpen
            : status == null || report.status == status) &&
        (priority == null || report.priority == priority) &&
        (category == null || report.category == category) &&
        (technician == null ||
            (technician == 'unassigned'
                ? report.assignedTechnicianId == null
                : report.assignedTechnicianId == technician)) &&
        (!escalatedOnly || report.isEscalated) &&
        (report.title.toLowerCase().contains(term) ||
            report.location.toLowerCase().contains(term) ||
            report.id.toLowerCase().contains(term) ||
            (report.number > 0 && 'tc-${report.number}'.contains(term)));
  }
}

const reportPageSize = 10;

class ReportPage {
  const ReportPage(this.reports, {this.nextCursor});
  final List<MaintenanceReport> reports;
  final int? nextCursor;
}

class ReportSummary {
  const ReportSummary({
    this.total = 0,
    this.open = 0,
    this.resolved = 0,
    this.escalated = 0,
    this.categories = const [],
  });
  final int total, open, resolved, escalated;
  final List<String> categories;
}

class ReporterIdentity {
  const ReporterIdentity(this.name, this.institutionalId);
  final String name, institutionalId;
}

class ReportRepositoryException implements Exception {
  const ReportRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReportConnectionException extends ReportRepositoryException {
  const ReportConnectionException()
    : super('Could not connect. Check your connection and try again.');
}

class ReportingSuspendedException extends ReportRepositoryException {
  const ReportingSuspendedException(this.until) : super('Reporting suspended.');

  final DateTime? until;
}

class ReportEvidenceUploadException extends ReportRepositoryException {
  const ReportEvidenceUploadException() : super('Could not upload the photo.');
}
