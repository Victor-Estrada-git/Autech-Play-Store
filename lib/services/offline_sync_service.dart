// lib/services/offline_sync_service.dart
//
// Stub simplificado — en esta versión de prueba no se implementa
// sincronización offline completa. Las operaciones fallidas se almacenan localmente.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'local_db.dart';

class OfflineSyncService {
  OfflineSyncService._();
  static final OfflineSyncService instance = OfflineSyncService._();

  Future<void> init() async {
    debugPrint('[OfflineSyncService] inicializando DB local...');
    await LocalDb.instance.db;
    final pending = await LocalDb.instance.pendingCount();
    debugPrint('[OfflineSyncService] pending ops: $pending');
  }

  Future<void> enqueueNodeProgress({
    required String studentUid,
    required String groupId,
    required int unitIdx,
    required int nodeIdx,
    required double pct,
    required int actionClientMs,
  }) async {
    final payload = jsonEncode({
      'type': 'node_progress',
      'studentUid': studentUid,
      'groupId': groupId,
      'unitIdx': unitIdx,
      'nodeIdx': nodeIdx,
      'pct': pct,
    });
    await LocalDb.instance.enqueue(
      opType: 'node_progress',
      payloadJson: payload,
      sessionServerMs: 0,
      sessionClientMs: DateTime.now().millisecondsSinceEpoch,
      actionClientMs: actionClientMs,
    );
  }

  Future<void> enqueueStudentStats({
    required String studentUid,
    required String groupId,
    required int exercisesDone,
    required int correctCount,
    required int unitIdx,
    required int nodeIdx,
    required int score,
    required bool passed,
    required int actionClientMs,
  }) async {
    final payload = jsonEncode({
      'type': 'student_stats',
      'studentUid': studentUid,
      'groupId': groupId,
      'exercisesDone': exercisesDone,
      'correctCount': correctCount,
      'unitIdx': unitIdx,
      'nodeIdx': nodeIdx,
      'score': score,
      'passed': passed,
    });
    await LocalDb.instance.enqueue(
      opType: 'student_stats',
      payloadJson: payload,
      sessionServerMs: 0,
      sessionClientMs: DateTime.now().millisecondsSinceEpoch,
      actionClientMs: actionClientMs,
    );
  }

  Future<void> sync() async {
    final ops = await LocalDb.instance.getPendingOps();
    debugPrint('[OfflineSyncService] sync called with ${ops.length} pending ops');
  }
}
