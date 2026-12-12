import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../../models/app_user.dart';

class CachedProfile {
  const CachedProfile(this.fullName, this.institutionalId, this.syncedAt);

  final String fullName, institutionalId;
  final DateTime syncedAt;
}

abstract interface class ProfileCache {
  Future<CachedProfile?> load(String userId);
  Future<void> save(AppUser user, DateTime syncedAt);
}

class SqliteProfileCache implements ProfileCache {
  Future<Database> _open() async => openDatabase(
    path.join(await getDatabasesPath(), 'profile_cache.db'),
    version: 1,
    onCreate: (db, _) => db.execute('''
      CREATE TABLE profiles (
        user_id TEXT PRIMARY KEY NOT NULL,
        full_name TEXT NOT NULL,
        institutional_id TEXT NOT NULL,
        synced_at INTEGER NOT NULL
      )
    '''),
  );

  @override
  Future<CachedProfile?> load(String userId) async {
    final db = await _open();
    final rows = await db.query(
      'profiles',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return CachedProfile(
      row['full_name'] as String,
      row['institutional_id'] as String,
      DateTime.fromMillisecondsSinceEpoch(row['synced_at'] as int),
    );
  }

  @override
  Future<void> save(AppUser user, DateTime syncedAt) async {
    final db = await _open();
    await db.transaction((transaction) async {
      final rows = await transaction.query(
        'profiles',
        columns: ['synced_at'],
        where: 'user_id = ?',
        whereArgs: [user.id],
        limit: 1,
      );
      final timestamp = syncedAt.millisecondsSinceEpoch;
      if (rows.isNotEmpty && (rows.single['synced_at'] as int) > timestamp) {
        return;
      }
      await transaction.insert('profiles', {
        'user_id': user.id,
        'full_name': user.fullName,
        'institutional_id': user.institutionalId,
        'synced_at': timestamp,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
