// lib/services/offline_sync_service.dart
//
// Stub simplificado — en esta versión de prueba no se implementa
// sincronización offline completa. Las operaciones fallidas se ignoran.

import 'package:flutter/foundation.dart';

class OfflineSyncService {
  OfflineSyncService._();
  static final OfflineSyncService instance = OfflineSyncService._();

  Future<void> init() async {
    // No-op en esta versión
    debugPrint('[OfflineSyncService] modo standalone, sin cola offline');
  }

  Future<void> enqueueNodeProgress({
    required String studentUid,
    required String groupId,
    required int unitIdx,
    required int nodeIdx,
    required double pct,
    required int actionClientMs,
  }) async {}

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
  }) async {}

  Future<void> sync() async {}
}
