// lib/services/local_db_native.dart
//
// Implementación SQLite real para Android/iOS/Desktop.
// Usa sqflite.

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  // ── Abrir / crear ─────────────────────────────────────────────────────────

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'autech.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_ops (
        id               INTEGER PRIMARY KEY AUTOINCREMENT,
        op_type          TEXT    NOT NULL,
        payload_json     TEXT    NOT NULL,
        session_server_ms INTEGER NOT NULL DEFAULT 0,
        session_client_ms INTEGER NOT NULL DEFAULT 0,
        action_client_ms  INTEGER NOT NULL DEFAULT 0,
        created_at        INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
        done              INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS node_progress (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        student_uid  TEXT    NOT NULL,
        group_id     TEXT    NOT NULL,
        node_key     TEXT    NOT NULL,
        pct          REAL    NOT NULL DEFAULT 0.0,
        passed       INTEGER NOT NULL DEFAULT 0,
        updated_at   INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
        UNIQUE(student_uid, node_key)
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS node_progress (
          id           INTEGER PRIMARY KEY AUTOINCREMENT,
          student_uid  TEXT    NOT NULL,
          group_id     TEXT    NOT NULL,
          node_key     TEXT    NOT NULL,
          pct          REAL    NOT NULL DEFAULT 0.0,
          passed       INTEGER NOT NULL DEFAULT 0,
          updated_at   INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
          UNIQUE(student_uid, node_key)
        )
      ''');
    }
    if (oldVersion < 3) {
      try {
        await db.execute(
            'ALTER TABLE pending_ops ADD COLUMN done INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
    }
  }

  // ── pending_ops ───────────────────────────────────────────────────────────

  Future<void> enqueue({
    required String opType,
    required String payloadJson,
    required int sessionServerMs,
    required int sessionClientMs,
    required int actionClientMs,
  }) async {
    final d = await db;
    await d.insert('pending_ops', {
      'op_type':           opType,
      'payload_json':      payloadJson,
      'session_server_ms': sessionServerMs,
      'session_client_ms': sessionClientMs,
      'action_client_ms':  actionClientMs,
      'done':              0,
    });
    debugPrint('[LocalDb] enqueued op: $opType');
  }

  Future<List<Map<String, dynamic>>> getPendingOps() async {
    final d = await db;
    return d.query('pending_ops',
        where: 'done = ?', whereArgs: [0], orderBy: 'action_client_ms ASC');
  }

  Future<int> pendingCount() async {
    final d = await db;
    final result = await d.rawQuery(
        'SELECT COUNT(*) as count FROM pending_ops WHERE done = 0');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Marca una operación como completada (ya sincronizada con el servidor).
  Future<void> markOpDone(int id) async {
    final d = await db;
    await d.update('pending_ops', {'done': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Elimina todas las operaciones completadas (limpieza periódica).
  Future<void> clearDoneOps() async {
    final d = await db;
    await d.delete('pending_ops', where: 'done = ?', whereArgs: [1]);
  }

  // ── node_progress ─────────────────────────────────────────────────────────

  Future<void> upsertNodeProgress({
    required String studentUid,
    required String groupId,
    required String nodeKey,
    required double pct,
    required bool passed,
  }) async {
    final d = await db;
    await d.insert(
      'node_progress',
      {
        'student_uid': studentUid,
        'group_id':    groupId,
        'node_key':    nodeKey,
        'pct':         pct,
        'passed':      passed ? 1 : 0,
        'updated_at':  DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Devuelve todos los nodos completados (passed=1) del alumno como un Map
  /// nodeKey → true, para uso offline.
  Future<Map<String, bool>> getPassedNodesForUser({
    required String studentUid,
  }) async {
    try {
      final d    = await db;
      final rows = await d.query(
        'node_progress',
        where: 'student_uid = ? AND passed = 1',
        whereArgs: [studentUid],
      );
      return {for (final r in rows) r['node_key'] as String: true};
    } catch (e) {
      debugPrint('[LocalDb] getPassedNodesForUser error: $e');
      return {};
    }
  }
}
