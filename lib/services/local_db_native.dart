// lib/services/local_db_native.dart
//
// Implementación nativa de LocalDb (Android / iOS / Desktop).
// No importar directamente — usar local_db.dart que lo selecciona
// con import condicional.

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();
  static Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'autech_offline_v1.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE pending_ops (
        id                   INTEGER PRIMARY KEY AUTOINCREMENT,
        op_type              TEXT    NOT NULL,
        payload              TEXT    NOT NULL,
        session_server_ms    INTEGER NOT NULL,
        session_client_ms    INTEGER NOT NULL,
        action_client_ms     INTEGER NOT NULL,
        created_local        TEXT    NOT NULL,
        retry_count          INTEGER NOT NULL DEFAULT 0,
        last_error           TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE session_anchor (
        id        INTEGER PRIMARY KEY,
        server_ms INTEGER NOT NULL,
        client_ms INTEGER NOT NULL,
        saved_at  TEXT    NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE node_progress_cache (
        student_uid TEXT NOT NULL,
        group_id    TEXT NOT NULL,
        node_key    TEXT NOT NULL,
        pct         REAL NOT NULL DEFAULT 0,
        passed      INTEGER NOT NULL DEFAULT 0,
        updated_at  TEXT NOT NULL,
        PRIMARY KEY (student_uid, group_id, node_key)
      )
    ''');

    await db.execute('''
      CREATE TABLE group_cache (
        group_id      TEXT PRIMARY KEY,
        student_uid   TEXT NOT NULL,
        group_name    TEXT NOT NULL,
        group_code    TEXT NOT NULL,
        enabled_units TEXT NOT NULL,
        cached_at     TEXT NOT NULL
      )
    ''');
  }

  // ── Ancla de sesión ───────────────────────────────────────────────────────

  Future<void> saveSessionAnchor({required int serverMs, required int clientMs}) async {
    final d = await db;
    await d.insert('session_anchor', {
      'id': 1, 'server_ms': serverMs,
      'client_ms': clientMs, 'saved_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<({int serverMs, int clientMs})?> getSessionAnchor() async {
    try {
      final d    = await db;
      final rows = await d.query('session_anchor', where: 'id = 1');
      if (rows.isEmpty) return null;
      return (
        serverMs: rows.first['server_ms'] as int,
        clientMs: rows.first['client_ms'] as int,
      );
    } catch (_) { return null; }
  }

  // ── Cola de operaciones pendientes ────────────────────────────────────────

  Future<int> enqueue({
    required String opType,
    required String payloadJson,
    required int    sessionServerMs,
    required int    sessionClientMs,
    required int    actionClientMs,
  }) async {
    final d = await db;
    return d.insert('pending_ops', {
      'op_type':           opType,
      'payload':           payloadJson,
      'session_server_ms': sessionServerMs,
      'session_client_ms': sessionClientMs,
      'action_client_ms':  actionClientMs,
      'created_local':     DateTime.now().toIso8601String(),
      'retry_count':       0,
    });
  }

  Future<List<Map<String, dynamic>>> getPendingOps() async {
    final d = await db;
    return d.query('pending_ops', orderBy: 'id ASC');
  }

  Future<void> deleteOp(int id) async {
    final d = await db;
    await d.delete('pending_ops', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markRetry(int id, String error) async {
    final d = await db;
    await d.rawUpdate(
      'UPDATE pending_ops SET retry_count = retry_count + 1, last_error = ? WHERE id = ?',
      [error, id],
    );
  }

  Future<int> pendingCount() async {
    final d = await db;
    final r = await d.rawQuery('SELECT COUNT(*) AS c FROM pending_ops');
    return (r.first['c'] as int?) ?? 0;
  }

  // ── Caché de progreso ─────────────────────────────────────────────────────

  Future<void> upsertNodeProgress({
    required String studentUid,
    required String groupId,
    required String nodeKey,
    required double pct,
    required bool   passed,
  }) async {
    final d = await db;
    await d.insert('node_progress_cache', {
      'student_uid': studentUid, 'group_id': groupId,
      'node_key': nodeKey, 'pct': pct, 'passed': passed ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, bool>> getPassedNodes({
    required String studentUid,
    required String groupId,
  }) async {
    final d    = await db;
    final rows = await d.query('node_progress_cache',
        where: 'student_uid = ? AND group_id = ? AND passed = 1',
        whereArgs: [studentUid, groupId]);
    return { for (final r in rows) r['node_key'] as String: true };
  }

  Future<Map<String, bool>> getPassedNodesForUser({
    required String studentUid,
  }) async {
    final d    = await db;
    final rows = await d.query('node_progress_cache',
        where: 'student_uid = ? AND passed = 1',
        whereArgs: [studentUid]);
    return { for (final r in rows) r['node_key'] as String: true };
  }

  // ── Caché del grupo ───────────────────────────────────────────────────────

  Future<void> upsertGroupCache({
    required String groupId,
    required String studentUid,
    required String groupName,
    required String groupCode,
    required String enabledUnitsJson,
  }) async {
    final d = await db;
    await d.insert('group_cache', {
      'group_id': groupId, 'student_uid': studentUid,
      'group_name': groupName, 'group_code': groupCode,
      'enabled_units': enabledUnitsJson,
      'cached_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> getGroupCache(String studentUid) async {
    final d    = await db;
    final rows = await d.query('group_cache',
        where: 'student_uid = ?', whereArgs: [studentUid], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }
}