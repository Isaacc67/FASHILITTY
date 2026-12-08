import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../models/app_user.dart';
import '../../models/app_notification.dart';
import '../../models/maintenance_report.dart';
import '../../models/report_comment.dart';
import '../../models/report_event.dart';
import 'report_repository.dart';

class SupabaseReportRepository implements ReportRepository {
  const SupabaseReportRepository(this._client);

  final supabase.SupabaseClient _client;

  static const _reportSelect =
      '*, assigned_technician:technicians!reports_assigned_technician_id_fkey(full_name, specialty)';

  @override
  Future<List<MaintenanceReport>> fetchReports(AppUser user) async {
    try {
      final query = _client.from('reports').select(_reportSelect);
      final rows =
          await (user.role == UserRole.reporter
                  ? query.eq('reporter_id', user.id)
                  : query)
              .order('created_at', ascending: false)
              .timeout(const Duration(seconds: 12));
      return rows.map(_mapReport).toList();
    } on http.ClientException {
      throw const ReportConnectionException();
    } on TimeoutException {
      throw const ReportConnectionException();
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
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
    String? uploadedPath;
    var reportInsertStarted = false;
    try {
      if (evidenceBytes != null) {
        final extension = evidenceExtension ?? 'jpg';
        uploadedPath =
            '${reporter.id}/${DateTime.now().microsecondsSinceEpoch}/evidence.$extension';
        await _client.storage
            .from('report-images')
            .uploadBinary(
              uploadedPath,
              evidenceBytes,
              fileOptions: supabase.FileOptions(
                contentType: _contentType(extension),
              ),
            )
            .timeout(const Duration(seconds: 12));
      }

      reportInsertStarted = true;
      final row = await _client
          .from('reports')
          .insert({
            'reporter_id': reporter.id,
            'title': title.trim(),
            'location': location,
            'category': category,
            'description': description.trim(),
            'evidence_path': uploadedPath,
          })
          .select(_reportSelect)
          .single()
          .timeout(const Duration(seconds: 12));
      return _mapReport(row);
    } on supabase.StorageException {
      await _removeUnattachedEvidence(uploadedPath);
      throw const ReportEvidenceUploadException();
    } on http.ClientException {
      if (!reportInsertStarted) {
        await _removeUnattachedEvidence(uploadedPath);
      }
      throw const ReportConnectionException();
    } on TimeoutException {
      // Once insertion starts, the server may have committed the report even
      // if the response is lost. Keep its evidence attached in that case.
      if (!reportInsertStarted) {
        await _removeUnattachedEvidence(uploadedPath);
      }
      throw const ReportConnectionException();
    } on supabase.PostgrestException catch (error) {
      await _removeUnattachedEvidence(uploadedPath);
      throw ReportRepositoryException(error.message);
    }
  }

  Future<void> _removeUnattachedEvidence(String? uploadedPath) async {
    if (uploadedPath == null) return;
    try {
      await _client.storage.from('report-images').remove([uploadedPath]);
    } catch (_) {
      // Preserve the original submission error if cleanup also fails.
    }
  }

  String _contentType(String extension) => switch (extension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };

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
    final reportId = report.databaseId;
    if (reportId == null) {
      throw const ReportRepositoryException('This report cannot be updated.');
    }
    try {
      await _client.rpc(
        'admin_manage_report',
        params: {
          'target_report_id': reportId,
          'new_status': _databaseValue(status),
          'new_priority': _databaseValue(priority),
          'new_technician_id': assignedTechnicianId,
          'new_category': category.trim(),
          'new_location': location.trim(),
          'new_due_at': dueAt?.toUtc().toIso8601String(),
          'new_is_escalated': isEscalated,
          'change_note': changeNote?.trim(),
        },
      );
      final row = await _client
          .from('reports')
          .select(_reportSelect)
          .eq('id', reportId)
          .single();
      return _mapReport(row);
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<List<ReportEvent>> fetchEvents(String reportDatabaseId) async {
    try {
      final rows = await _client
          .from('report_events')
          .select(
            'id, event_type, status, note, created_at, actor:profiles!report_events_created_by_fkey(full_name)',
          )
          .eq('report_id', reportDatabaseId)
          .order('created_at', ascending: false);
      return rows.map((row) {
        final actor = row['actor'] as Map<String, dynamic>?;
        return ReportEvent(
          id: '${row['id']}',
          type: row['event_type'] as String? ?? 'status_changed',
          status: _displayValue(row['status'] as String),
          note: row['note'] as String?,
          actorName: actor?['full_name'] as String?,
          createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
        );
      }).toList();
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<Uint8List?> fetchEvidence(String evidencePath) async {
    try {
      return await _client.storage.from('report-images').download(evidencePath);
    } on supabase.StorageException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<List<ReportComment>> fetchComments(String reportDatabaseId) async {
    try {
      final rows = await _client
          .from('report_comments')
          .select(
            'id, body, created_at, author:profiles!report_comments_author_id_fkey(full_name)',
          )
          .eq('report_id', reportDatabaseId)
          .order('created_at');
      return rows.map(_mapComment).toList();
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<ReportComment> addComment({
    required String reportDatabaseId,
    required AppUser author,
    required String body,
  }) async {
    try {
      final row = await _client
          .from('report_comments')
          .insert({
            'report_id': reportDatabaseId,
            'author_id': author.id,
            'body': body.trim(),
          })
          .select(
            'id, body, created_at, author:profiles!report_comments_author_id_fkey(full_name)',
          )
          .single();
      return _mapComment(row);
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<List<AppNotification>> fetchNotifications(AppUser user) async {
    try {
      final rows = await _client
          .from('app_notifications')
          .select(
            'id, recipient_id, report_id, notification_type, data, created_at, read_at',
          )
          .order('created_at', ascending: false);
      return rows.map((row) {
        final data = row['data'] as Map<String, dynamic>? ?? const {};
        return AppNotification(
          id: '${row['id']}',
          recipientId: row['recipient_id'] as String,
          type: row['notification_type'] as String,
          createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
          reportDatabaseId: row['report_id'] as String?,
          reportNumber: data['report_number']?.toString(),
          reportTitle: data['report_title'] as String?,
          status: data['status'] == null
              ? null
              : _displayValue(data['status'] as String),
          actorName: data['actor_name'] as String?,
          commentBody: data['comment_body'] as String?,
          readAt: row['read_at'] == null
              ? null
              : DateTime.parse(row['read_at'] as String).toLocal(),
        );
      }).toList();
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    try {
      await _client.rpc(
        'mark_notification_read',
        params: {'target_notification_id': int.parse(notificationId)},
      );
    } on FormatException {
      throw const ReportRepositoryException('Invalid notification.');
    } on supabase.PostgrestException catch (error) {
      throw ReportRepositoryException(error.message);
    }
  }

  ReportComment _mapComment(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>?;
    return ReportComment(
      id: '${row['id']}',
      authorName: author?['full_name'] as String? ?? 'FASHILITTY user',
      body: row['body'] as String,
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    );
  }

  MaintenanceReport _mapReport(Map<String, dynamic> row) {
    final assignedProfile = row['assigned_technician'] as Map<String, dynamic>?;
    final specialty = assignedProfile?['specialty'] as String?;
    final assignedName = assignedProfile?['full_name'] as String?;
    final assignment = assignedName == null
        ? 'Unassigned'
        : specialty == null
        ? assignedName
        : '$assignedName · $specialty';

    return MaintenanceReport(
      databaseId: row['id'] as String,
      id: 'TC-${row['report_number']}',
      title: row['title'] as String,
      location: row['location'] as String,
      category: row['category'] as String,
      description: row['description'] as String,
      submittedAt: DateTime.parse(row['created_at'] as String).toLocal(),
      status: _displayValue(row['status'] as String),
      priority: _displayValue(row['priority'] as String),
      assignedTechnician: assignment,
      assignedTechnicianId: row['assigned_technician_id'] as String?,
      reporterId: row['reporter_id'] as String?,
      evidencePath: row['evidence_path'] as String?,
      dueAt: row['due_at'] == null
          ? null
          : DateTime.parse(row['due_at'] as String).toLocal(),
      isEscalated: row['is_escalated'] as bool? ?? false,
    );
  }

  String _displayValue(String value) => value
      .split('_')
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');

  String _databaseValue(String value) =>
      value.toLowerCase().replaceAll(' ', '_');
}
