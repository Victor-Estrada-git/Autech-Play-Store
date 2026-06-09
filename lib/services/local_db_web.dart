// lib/services/local_db_web.dart
//
// Stub vacío para Web: SQLite no está disponible en el navegador.
// Las operaciones pendientes no se persisten entre sesiones en Web.

import 'package:flutter/foundation.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  // Simula la DB con listas en memoria (se pierden al recargar)
  final List<Map<String, dynamic>> _pendingOps    = [];
  final List<Map<String, dynamic>> _nodeProgress  = [];
  int _nextId = 1;

  // Getter ficticio para compatibilidad con código que hace `await LocalDb.instance.db`
  Future<Object?> get db async => null;

  // ── pending_ops ───────────────────────────────────────────────────────────

  Future<void> enqueue({
    required String opType,
    required String payloadJson,
    required int sessionServerMs,
    required int sessionClientMs,
    required int actionClientMs,
  }) async {
    _pendingOps.add({
      'id':                _nextId++,
      'op_type':           opType,
      'payload_json':      payloadJson,
      'session_server_ms': sessionServerMs,
      'session_client_ms': sessionClientMs,
      'action_client_ms':  actionClientMs,
      'done':              0,
    });
  }

  Future<List<Map<String, dynamic>>> getPendingOps() async =>
      _pendingOps.where((o) => o['done'] == 0).toList();

  Future<int> pendingCount() async =>
      _pendingOps.where((o) => o['done'] == 0).length;

  Future<void> markOpDone(int id) async {
    final idx = _pendingOps.indexWhere((o) => o['id'] == id);
    if (idx >= 0) _pendingOps[idx] = {..._pendingOps[idx], 'done': 1};
  }

  Future<void> clearDoneOps() async =>
      _pendingOps.removeWhere((o) => o['done'] == 1);

  // ── node_progress ─────────────────────────────────────────────────────────

  Future<void> upsertNodeProgress({
    required String studentUid,
    required String groupId,
    required String nodeKey,
    required double pct,
    required bool passed,
  }) async {
    final idx = _nodeProgress.indexWhere(
        (r) => r['student_uid'] == studentUid && r['node_key'] == nodeKey);
    final row = {
      'student_uid': studentUid,
      'group_id':    groupId,
      'node_key':    nodeKey,
      'pct':         pct,
      'passed':      passed ? 1 : 0,
    };
    if (idx >= 0) {
      _nodeProgress[idx] = row;
    } else {
      _nodeProgress.add(row);
    }
  }

  Future<Map<String, bool>> getPassedNodesForUser({
    required String studentUid,
  }) async {
    return {
      for (final r in _nodeProgress
          .where((r) => r['student_uid'] == studentUid && r['passed'] == 1))
        r['node_key'] as String: true
    };
  }
}
