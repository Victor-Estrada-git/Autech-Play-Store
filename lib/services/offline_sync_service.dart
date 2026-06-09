// lib/services/offline_sync_service.dart
//
// Sincronización offline completa.
// Encola operaciones fallidas en SQLite y las re-intenta cuando hay conexión.

import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'local_db.dart';

class OfflineSyncService {
  OfflineSyncService._();
  static final OfflineSyncService instance = OfflineSyncService._();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _syncing = false;

  SupabaseClient get _client => Supabase.instance.client;

  // ── Inicialización ────────────────────────────────────────────────────────

  Future<void> init() async {
    debugPrint('[OfflineSyncService] inicializando DB local...');
    await LocalDb.instance.db;
    final pending = await LocalDb.instance.pendingCount();
    debugPrint('[OfflineSyncService] pending ops al inicio: $pending');

    // Intentar sync inmediato si hay conexión
    await sync();

    // Escuchar cambios de conectividad y sincronizar automáticamente
    _connectivitySub = Connectivity()
        .onConnectivityChanged
        .listen((results) async {
      final hasNet = results.any((r) => r != ConnectivityResult.none);
      if (hasNet) {
        debugPrint('[OfflineSyncService] conexión recuperada — sincronizando...');
        await sync();
      }
    });
  }

  void dispose() {
    _connectivitySub?.cancel();
  }

  // ── Verificar conectividad ────────────────────────────────────────────────

  Future<bool> get isOnline async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  // ── Encolar operaciones ───────────────────────────────────────────────────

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

  // ── Sincronización real ───────────────────────────────────────────────────

  Future<void> sync() async {
    if (_syncing) return;
    if (!await isOnline) {
      debugPrint('[OfflineSyncService] sin conexión — sync pospuesto');
      return;
    }

    _syncing = true;
    try {
      final ops = await LocalDb.instance.getPendingOps();
      if (ops.isEmpty) return;
      debugPrint('[OfflineSyncService] sincronizando ${ops.length} ops pendientes...');

      for (final op in ops) {
        final id = op['id'] as int;
        final opType = op['op_type'] as String;
        final payloadJson = op['payload_json'] as String;

        try {
          final payload = jsonDecode(payloadJson) as Map<String, dynamic>;

          if (opType == 'node_progress') {
            await _syncNodeProgress(payload);
          } else if (opType == 'student_stats') {
            await _syncStudentStats(payload);
          }

          await LocalDb.instance.markOpDone(id);
          debugPrint('[OfflineSyncService] op $id ($opType) sincronizada');
        } catch (e) {
          debugPrint('[OfflineSyncService] op $id ($opType) falló: $e');
          // Se reintentará en el próximo sync
        }
      }
    } finally {
      _syncing = false;
    }
  }

  // ── Aplicar node_progress en Supabase ────────────────────────────────────

  Future<void> _syncNodeProgress(Map<String, dynamic> p) async {
    final studentUid = p['studentUid'] as String;
    final unitIdx    = p['unitIdx'] as int;
    final nodeIdx    = p['nodeIdx'] as int;
    final pct        = (p['pct'] as num).toDouble();

    final nodeKey = unitIdx < 0 ? 'u_intro_n$nodeIdx' : 'u${unitIdx}_n$nodeIdx';
    final passed  = pct >= 0.70;

    // Leer estado actual del servidor
    final d = await _client
        .from('user_stats')
        .select()
        .eq('student_uid', studentUid)
        .maybeSingle();

    if (d == null) return; // Si no existe la fila, ignorar (el servidor la creará al reabrir sesión)

    final nodeCompleted    = Map<String, dynamic>.from(d['node_completed'] as Map? ?? {});
    final nodeCompletedAt  = Map<String, dynamic>.from(d['node_completed_at'] as Map? ?? {});
    final themeCompletedAt = Map<String, dynamic>.from(d['theme_completed_at'] as Map? ?? {});
    final unitProgress     = _listDouble(d['unit_progress'], 8);
    final streak           = _listInt(d['streak'], 9);

    final wasFirst = passed && nodeCompleted[nodeKey] != true;
    if (wasFirst) {
      nodeCompleted[nodeKey]   = true;
      nodeCompletedAt[nodeKey] = DateTime.now().toIso8601String();
      if (unitIdx >= 0) {
        streak[unitIdx] = streak[unitIdx] + 1;
        final topicIdx = nodeIdx ~/ 4;
        final themeKey = 'u${unitIdx}_t$topicIdx';
        if (!themeCompletedAt.containsKey(themeKey)) {
          final start   = topicIdx * 4;
          final allDone = List.generate(4,
              (n) => nodeCompleted['u${unitIdx}_n${start + n}'] == true)
              .every((v) => v);
          if (allDone) themeCompletedAt[themeKey] = DateTime.now().toIso8601String();
        }
      } else {
        themeCompletedAt.putIfAbsent('u_intro_t0', () => DateTime.now().toIso8601String());
      }
    }

    if (unitIdx >= 0) {
      int done = List.generate(4,
          (n) => nodeCompleted['u${unitIdx}_n$n'] == true ? 1 : 0)
          .fold(0, (s, v) => s + v);
      unitProgress[unitIdx] = done / 4.0;
    }

    final overall = unitProgress.fold(0.0, (a, b) => a + b) / unitProgress.length;

    await _client.from('user_stats').upsert({
      'student_uid':        studentUid,
      'unit_progress':      unitProgress,
      'streak':             streak,
      'node_completed':     nodeCompleted,
      'node_completed_at':  nodeCompletedAt,
      'theme_completed_at': themeCompletedAt,
      'progreso':           overall,
      'updated_at':         DateTime.now().toIso8601String(),
    });
  }

  // ── Aplicar student_stats en Supabase ─────────────────────────────────────

  Future<void> _syncStudentStats(Map<String, dynamic> p) async {
    final studentUid    = p['studentUid'] as String;
    final exercisesDone = p['exercisesDone'] as int;
    final correctCount  = p['correctCount'] as int;
    final nodeIdx       = p['nodeIdx'] as int;
    final score         = (p['score'] as num?)?.toInt() ?? 0;

    final d = await _client
        .from('user_stats')
        .select()
        .eq('student_uid', studentUid)
        .maybeSingle();

    if (d == null) return;

    final totalCorrect   = (d['total_correct']   as int? ?? 0) + correctCount;
    final totalQuestions = (d['total_questions'] as int? ?? 0) + exercisesDone;
    final totalScore     = (d['total_score']     as int? ?? 0) + score;
    final tasa           = totalQuestions > 0 ? totalCorrect / totalQuestions : 0.0;
    final unitActivity   = _listInt(d['unit_activity'], 4);
    unitActivity[nodeIdx % 4] += 1;

    await _client.from('user_stats').upsert({
      'student_uid':     studentUid,
      'total_correct':   totalCorrect,
      'total_questions': totalQuestions,
      'total_score':     totalScore,
      'tasa_aciertos':   tasa,
      'unit_activity':   unitActivity,
      'updated_at':      DateTime.now().toIso8601String(),
    });
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  List<double> _listDouble(dynamic raw, int size) {
    final base = (raw as List? ?? List.filled(size, 0.0))
        .map((v) => (v as num).toDouble())
        .toList();
    while (base.length < size) { base.add(0.0); }
    return base;
  }

  List<int> _listInt(dynamic raw, int size) {
    final base = (raw as List? ?? List.filled(size, 0))
        .map((v) => (v as num).toInt())
        .toList();
    while (base.length < size) { base.add(0); }
    return base;
  }
}
