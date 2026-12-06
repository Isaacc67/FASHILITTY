import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class ReportDraft {
  const ReportDraft({
    required this.title,
    required this.description,
    this.location,
    this.locationDetails = '',
    this.category,
    this.evidence,
    this.evidenceExtension,
  });

  final String title;
  final String description;
  final String? location;
  final String locationDetails;
  final String? category;
  final Uint8List? evidence;
  final String? evidenceExtension;

  bool get isEmpty =>
      title.trim().isEmpty &&
      description.trim().isEmpty &&
      location == null &&
      locationDetails.trim().isEmpty &&
      category == null &&
      evidence == null;
}

abstract interface class ReportDraftStore {
  Future<ReportDraft?> load(String reporterId);
  Future<void> save(String reporterId, ReportDraft draft);
  Future<void> delete(String reporterId);
}

class SqliteReportDraftStore implements ReportDraftStore {
  static const _table = 'report_drafts';

  Future<Database> _open() async => openDatabase(
    path.join(await getDatabasesPath(), 'reporter_drafts.db'),
    version: 2,
    onCreate: (db, _) => db.execute('''
      CREATE TABLE report_drafts (
        reporter_id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        location TEXT,
        location_details TEXT NOT NULL DEFAULT '',
        category TEXT,
        evidence BLOB,
        evidence_extension TEXT
      )
    '''),
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) {
        await db.execute(
          "ALTER TABLE report_drafts ADD COLUMN location_details TEXT NOT NULL DEFAULT ''",
        );
      }
    },
  );

  @override
  Future<ReportDraft?> load(String reporterId) async {
    final db = await _open();
    return db.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        '''
        SELECT title, description, location, location_details, category, evidence_extension,
               length(evidence) AS evidence_size
        FROM report_drafts WHERE reporter_id = ?
      ''',
        [reporterId],
      );
      if (rows.isEmpty) return null;
      final row = rows.single;
      final evidenceSize = row['evidence_size'] as int?;
      final evidence = evidenceSize == null ? null : BytesBuilder(copy: false);
      // Keep each result below Android's SQLite cursor window size.
      const chunkSize = 512 * 1024;
      for (var offset = 0; offset < (evidenceSize ?? 0); offset += chunkSize) {
        final chunks = await transaction.rawQuery(
          'SELECT substr(evidence, ?, ?) AS chunk FROM report_drafts '
          'WHERE reporter_id = ?',
          [offset + 1, chunkSize, reporterId],
        );
        evidence!.add(chunks.single['chunk'] as Uint8List);
      }
      return ReportDraft(
        title: row['title'] as String,
        description: row['description'] as String,
        location: row['location'] as String?,
        locationDetails: row['location_details'] as String,
        category: row['category'] as String?,
        evidence: evidence?.takeBytes(),
        evidenceExtension: row['evidence_extension'] as String?,
      );
    });
  }

  @override
  Future<void> save(String reporterId, ReportDraft draft) async {
    final db = await _open();
    await db.insert(_table, {
      'reporter_id': reporterId,
      'title': draft.title,
      'description': draft.description,
      'location': draft.location,
      'location_details': draft.locationDetails,
      'category': draft.category,
      'evidence': draft.evidence,
      'evidence_extension': draft.evidenceExtension,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> delete(String reporterId) async {
    final db = await _open();
    await db.delete(_table, where: 'reporter_id = ?', whereArgs: [reporterId]);
  }
}
