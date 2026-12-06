import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/app_notification.dart';
import '../../models/maintenance_report.dart';
import '../../models/report_comment.dart';
import '../../models/report_event.dart';

abstract interface class ReportRepository {
  Future<List<MaintenanceReport>> fetchReports(AppUser user);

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

class ReportEvidenceUploadException extends ReportRepositoryException {
  const ReportEvidenceUploadException() : super('Could not upload the photo.');
}
