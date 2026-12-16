import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../../models/maintenance_report.dart';
import '../../models/report_reference.dart';

class ReportHistorySnapshot {
  const ReportHistorySnapshot(this.reports, {this.lastRefreshedAt});

  final List<MaintenanceReport> reports;
  final DateTime? lastRefreshedAt;
}

abstract interface class ReportHistoryStore {
  Future<ReportHistorySnapshot> load(String reporterId);
  Future<DateTime> replace(
    String reporterId,
    List<MaintenanceReport> reports, {
    bool merge = false,
  });
  Future<void> save(String reporterId, MaintenanceReport report);
}

class SqliteReportHistoryStore implements ReportHistoryStore {
  SqliteReportHistoryStore() : _admin = false;

  SqliteReportHistoryStore.admin() : _admin = true;

  final bool _admin;
  static const _table = 'report_history';
  static const _refreshTable = 'report_history_refresh';
  static const _createRefreshTable = '''
    CREATE TABLE report_history_refresh (
      reporter_id TEXT PRIMARY KEY NOT NULL,
      refreshed_at INTEGER NOT NULL
    )
  ''';

  Future<Database> _open() async => openDatabase(
    path.join(
      await getDatabasesPath(),
      _admin ? 'admin_report_history.db' : 'reporter_history.db',
    ),
    version: 4,
    onCreate: (db, _) async {
      await db.execute('''
      CREATE TABLE report_history (
        reporter_id TEXT NOT NULL,
        database_id TEXT NOT NULL,
        source_reporter_id TEXT,
        report_number TEXT NOT NULL,
        title TEXT NOT NULL,
        location TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT NOT NULL,
        submitted_at INTEGER NOT NULL,
        status TEXT NOT NULL,
        priority TEXT NOT NULL,
        assigned_technician TEXT NOT NULL,
        assigned_technician_id TEXT,
        evidence_path TEXT,
        due_at INTEGER,
        is_escalated INTEGER NOT NULL,
        strike_issued INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (reporter_id, database_id)
      )
    ''');
      await db.execute(_createRefreshTable);
    },
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) await db.execute(_createRefreshTable);
      if (oldVersion < 3) {
        await db.execute(
          'ALTER TABLE report_history ADD COLUMN strike_issued INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (oldVersion < 4) {
        await db.execute(
          'ALTER TABLE report_history ADD COLUMN source_reporter_id TEXT',
        );
      }
    },
  );

  @override
  Future<ReportHistorySnapshot> load(String reporterId) async {
    final db = await _open();
    return db.transaction((transaction) async {
      final rows = await transaction.query(
        _table,
        where: 'reporter_id = ?',
        whereArgs: [reporterId],
        orderBy: 'submitted_at DESC, report_number DESC',
      );
      final refresh = await transaction.query(
        _refreshTable,
        where: 'reporter_id = ?',
        whereArgs: [reporterId],
        limit: 1,
      );
      return ReportHistorySnapshot(
        rows.map(_fromRow).toList(),
        lastRefreshedAt: refresh.isEmpty
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                refresh.single['refreshed_at'] as int,
              ),
      );
    });
  }

  @override
  Future<DateTime> replace(
    String reporterId,
    List<MaintenanceReport> reports, {
    bool merge = false,
  }) async {
    final db = await _open();
    final refreshedAt = DateTime.now();
    final batch = db.batch();
    if (!merge) {
      batch.delete(_table, where: 'reporter_id = ?', whereArgs: [reporterId]);
    }
    for (final report in reports) {
      if ((_admin || report.reporterId == reporterId) &&
          report.databaseId != null) {
        batch.insert(
          _table,
          _toRow(reporterId, report),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
    batch.insert(_refreshTable, {
      'reporter_id': reporterId,
      'refreshed_at': refreshedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await batch.commit(noResult: true);
    return refreshedAt;
  }

  @override
  Future<void> save(String reporterId, MaintenanceReport report) async {
    if ((!_admin && report.reporterId != reporterId) ||
        report.databaseId == null) {
      return;
    }
    final db = await _open();
    await db.insert(
      _table,
      _toRow(reporterId, report),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Map<String, Object?> _toRow(String reporterId, MaintenanceReport report) => {
    'reporter_id': reporterId,
    'database_id': report.databaseId,
    'source_reporter_id': report.reporterId,
    'report_number': report.id,
    'title': report.title,
    'location': report.location,
    'category': report.category,
    'description': report.description,
    'submitted_at': report.submittedAt.millisecondsSinceEpoch,
    'status': report.status,
    'priority': report.priority,
    'assigned_technician': report.assignedTechnician,
    'assigned_technician_id': report.assignedTechnicianId,
    'evidence_path': report.evidencePath,
    'due_at': report.dueAt?.millisecondsSinceEpoch,
    'is_escalated': report.isEscalated ? 1 : 0,
    'strike_issued': report.strikeIssued ? 1 : 0,
  };

  MaintenanceReport _fromRow(Map<String, Object?> row) {
    final dueAt = row['due_at'] as int?;
    return MaintenanceReport(
      id: normalizeReportReference(row['report_number'] as String),
      databaseId: row['database_id'] as String,
      reporterId:
          (_admin ? row['source_reporter_id'] : row['reporter_id']) as String?,
      title: row['title'] as String,
      location: row['location'] as String,
      category: row['category'] as String,
      description: row['description'] as String,
      submittedAt: DateTime.fromMillisecondsSinceEpoch(
        row['submitted_at'] as int,
      ),
      status: row['status'] as String,
      priority: row['priority'] as String,
      assignedTechnician: row['assigned_technician'] as String,
      assignedTechnicianId: row['assigned_technician_id'] as String?,
      evidencePath: row['evidence_path'] as String?,
      dueAt: dueAt == null ? null : DateTime.fromMillisecondsSinceEpoch(dueAt),
      isEscalated: row['is_escalated'] == 1,
      strikeIssued: row['strike_issued'] == 1,
    );
  }
}
