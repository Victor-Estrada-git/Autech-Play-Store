
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'local_db.dart';
import 'offline_sync_service.dart';

const String kStandaloneGroupId = 'STANDALONE';

class ProgressService {
  ProgressService._();
  static final ProgressService instance = ProgressService._();

  SupabaseClient get _client => Supabase.instance.client;

  // ── Leer datos del alumno ─────────────────────────────────────────────────

  Future<Map<String, dynamic>> getMemberData(String uid) async {
    try {
      final d = await _client
          .from('user_stats').select().eq('student_uid', uid).maybeSingle();
      if (d != null) return Map<String, dynamic>.from(d);
      return await _ensureStatsRow(uid);
    } catch (e) {
      debugPrint('[ProgressService] getMemberData error: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> getStudentUnitProgress(String uid) async {
    try {
      final d = await _client
          .from('user_stats')
          .select('node_completed')
          .eq('student_uid', uid)
          .maybeSingle();
      if (d == null) return {};
      return Map<String, dynamic>.from(d['node_completed'] as Map? ?? {});
    } catch (e) {
      debugPrint('[ProgressService] getStudentUnitProgress offline fallback: $e');
      final local = await LocalDb.instance.getPassedNodesForUser(studentUid: uid);
      return {for (final k in local.keys) k: true};
    }
  }

  Future<Map<String, dynamic>> getStudentStats(String uid) async {
    try {
      final d = await _client
          .from('user_stats').select().eq('student_uid', uid).maybeSingle();
      final stats = d != null ? _mapStats(d) : _emptyStats();
      stats['_isOffline'] = false;
      return stats;
    } catch (e) {
      debugPrint('[ProgressService] getStudentStats offline fallback: $e');
      final stats = await _buildOfflineStats(uid);
      stats['_isOffline'] = true;
      return stats;
    }
  }

  Future<List<Map<String, dynamic>>> getStudentRecentActivity(String uid) async {
    try {
      final d = await _client
          .from('user_stats')
          .select('recent_activity')
          .eq('student_uid', uid)
          .maybeSingle();
      if (d == null) return [];
      return List<Map<String, dynamic>>.from(
          (d['recent_activity'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map)));
    } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> getStudentAchievements(String uid) async {
    try {
      final stats = await getStudentStats(uid);
      final streak = List<int>.from(
          (stats['streak'] as List? ?? List.filled(9, 0))
              .map((e) => (e as num).toInt()));
      final achievements = <Map<String, dynamic>>[];
      for (int i = 0; i < streak.length; i++) {
        if (streak[i] >= 4) {
          achievements.add({
            'tipo': 'medalla_unidad', 'unidad': i,
            'obtenido_en': DateTime.now().toIso8601String(),
          });
        }
      }
      return achievements;
    } catch (_) { return []; }
  }

  // ── Guardar progreso de nodo ──────────────────────────────────────────────

  Future<int?> saveNodeProgress({
    required String studentUid,
    required String groupId,
    required int    unitIdx,
    required int    nodeIdx,
    required double pct,
  }) async {
    final nodeKey = unitIdx < 0 ? 'u_intro_n$nodeIdx' : 'u${unitIdx}_n$nodeIdx';
    final passed  = pct >= 0.70;
    try {
      final d = await getMemberData(studentUid);
      if (d.isEmpty) return null;

      final unitProgress = _listDouble(d['unit_progress'], 8);
      final streak       = _listInt(d['streak'], 9);
      final nodeCompleted    = _mapOf(d['node_completed']);
      final nodeCompletedAt  = _mapOf(d['node_completed_at']);
      final themeCompletedAt = _mapOf(d['theme_completed_at']);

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

      final overall    = unitProgress.fold(0.0, (a, b) => a + b) / unitProgress.length;
      final prevDone   = d['ejercicios_completados'] as int? ?? 0;
      final todayStr   = _dateOnly(DateTime.now());

      final activityDates = List<String>.from(
          (d['activity_dates'] as List? ?? []).map((e) => e.toString()));
      if (!activityDates.contains(todayStr)) activityDates.add(todayStr);
      activityDates.sort((a, b) => b.compareTo(a));
      final rachaDias = _calcStreak(activityDates);

      final recentActivity = List<Map<String, dynamic>>.from(
          (d['recent_activity'] as List? ?? [])
              .map((a) => Map<String, dynamic>.from(a as Map)));
      final unitLabel = unitIdx < 0 ? 'Unidad 0 (Intro)' : 'Unidad ${unitIdx + 1}';
      recentActivity.insert(0, {
        'titulo':    'Nodo completado',
        'subtitulo': '$unitLabel · Nodo ${nodeIdx + 1}',
        'resultado': passed ? '✅ ${(pct * 100).toInt()}%' : '❌ ${(pct * 100).toInt()}%',
        'topic':     unitIdx < 0 ? 'unit_intro' : 'unit_$unitIdx',
        'ts':        DateTime.now().millisecondsSinceEpoch,
      });
      final trimmed = recentActivity.take(20).toList();

      await _client.from('user_stats').upsert({
        'student_uid':             studentUid,
        'unit_progress':           unitProgress,
        'streak':                  streak,
        'node_completed':          nodeCompleted,
        'node_completed_at':       nodeCompletedAt,
        'theme_completed_at':      themeCompletedAt,
        'progreso':                overall,
        'ejercicios_completados':  wasFirst ? prevDone + 1 : prevDone,
        'ultima_actividad':        DateTime.now().toIso8601String(),
        'activity_dates':          activityDates,
        'racha_dias':              rachaDias,
        'recent_activity':         trimmed,
        'updated_at':              DateTime.now().toIso8601String(),
      });
      return rachaDias;
    } catch (e) {
      debugPrint('[ProgressService] saveNodeProgress offline fallback: $e');
      try {
        await LocalDb.instance.upsertNodeProgress(
          studentUid: studentUid,
          groupId: groupId,
          nodeKey: nodeKey,
          pct: pct,
          passed: passed,
        );
        await OfflineSyncService.instance.enqueueNodeProgress(
          studentUid: studentUid,
          groupId: groupId,
          unitIdx: unitIdx,
          nodeIdx: nodeIdx,
          pct: pct,
          actionClientMs: DateTime.now().millisecondsSinceEpoch,
        );
      } catch (inner) {
        debugPrint('[ProgressService] offline save fallback failed: $inner');
      }
      return null;
    }
  }

  // ── Actualizar estadísticas globales ──────────────────────────────────────

  Future<void> updateStudentStats({
    required String studentUid,
    required String groupId,
    required int    exercisesDone,
    required int    correctCount,
    required int    unitIdx,
    required int    nodeIdx,
    int  score  = 0,
    required bool   passed,
  }) async {
    try {
      final d = await getMemberData(studentUid);
      if (d.isEmpty) return;

      final totalCorrect   = (d['total_correct']   as int? ?? 0) + correctCount;
      final totalQuestions = (d['total_questions'] as int? ?? 0) + exercisesDone;
      final totalScore     = (d['total_score']     as int? ?? 0) + score;
      final tasa = totalQuestions > 0 ? totalCorrect / totalQuestions : 0.0;

      final unitActivity = _listInt(d['unit_activity'], 4);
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
    } catch (e) {
      debugPrint('[ProgressService] updateStudentStats offline fallback: $e');
      try {
        await OfflineSyncService.instance.enqueueStudentStats(
          studentUid: studentUid,
          groupId: groupId,
          exercisesDone: exercisesDone,
          correctCount: correctCount,
          unitIdx: unitIdx,
          nodeIdx: nodeIdx,
          score: score,
          passed: passed,
          actionClientMs: DateTime.now().millisecondsSinceEpoch,
        );
      } catch (inner) {
        debugPrint('[ProgressService] offline stats enqueue failed: $inner');
      }
    }
  }

  // ── isMilestone (compatibilidad con exercise_player_screen) ──────────────

  static bool isMilestone(int previousStreak, int newStreak) {
    if (newStreak < 10) return false;
    if (newStreak % 10 != 0) return false;
    return newStreak > previousStreak;
  }

  // ── Helpers privados ──────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _ensureStatsRow(String uid) async {
    final empty = {
      'student_uid':            uid,
      'unit_progress':          List<double>.filled(8, 0.0),
      'streak':                 List<int>.filled(9, 0),
      'node_completed':         <String, dynamic>{},
      'node_completed_at':      <String, dynamic>{},
      'theme_completed_at':     <String, dynamic>{},
      'total_correct':          0,
      'total_questions':        0,
      'total_score':            0,
      'tasa_aciertos':          0.0,
      'ejercicios_completados': 0,
      'ultima_actividad':       null,
      'activity_dates':         <String>[],
      'racha_dias':             0,
      'recent_activity':        <Map<String, dynamic>>[],
      'unit_activity':          [0, 0, 0, 0],
      'progreso':               0.0,
    };
    await _client.from('user_stats').upsert(empty);
    return empty;
  }

  List<double> _listDouble(dynamic raw, int size) {
    final base = (raw as List? ?? List.filled(size, 0.0))
        .map((v) => (v as num).toDouble()).toList();
    while (base.length < size) { base.add(0.0); }
    return base;
  }

  List<int> _listInt(dynamic raw, int size) {
    final base = (raw as List? ?? List.filled(size, 0))
        .map((v) => (v as num).toInt()).toList();
    while (base.length < size) { base.add(0); }
    return base;
  }

  Map<String, dynamic> _mapOf(dynamic raw) =>
      Map<String, dynamic>.from(raw as Map? ?? {});

  String _dateOnly(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';

  int _calcStreak(List<String> sortedDesc) {
    if (sortedDesc.isEmpty) return 0;
    final today = _dateOnly(DateTime.now());
    if (sortedDesc.first != today) return 0;
    int streak = 1;
    for (int i = 1; i < sortedDesc.length; i++) {
      final prev = DateTime.parse(sortedDesc[i - 1]);
      final curr = DateTime.parse(sortedDesc[i]);
      if (prev.difference(curr).inDays == 1) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  Map<String, dynamic> _mapStats(Map<String, dynamic> d) => {
    'unitProgress':           d['unit_progress']         ?? List.filled(8, 0.0),
    'streak':                 d['streak']                ?? List.filled(9, 0),
    'nodeCompleted':         d['node_completed']        ?? {},
    'node_completed':         d['node_completed']        ?? {},
    'nodeCompletedAt':       d['node_completed_at']     ?? {},
    'themeCompletedAt':      d['theme_completed_at']    ?? {},
    'totalCorrect':          d['total_correct']         ?? 0,
    'totalQuestions':        d['total_questions']       ?? 0,
    'totalScore':            d['total_score']           ?? 0,
    'tasaAciertos':          d['tasa_aciertos']         ?? 0.0,
    'ejerciciosCompletados': d['ejercicios_completados']?? 0,
    'ultimaActividad':       d['ultima_actividad'],
    'activityDates':         d['activity_dates']        ?? [],
    'rachaDias':             d['racha_dias']            ?? 0,
    'recentActivity':        d['recent_activity']       ?? [],
    'unitActivity':          d['unit_activity']         ?? [0, 0, 0, 0],
    'progreso':               d['progreso']              ?? 0.0,
  };

  Map<String, dynamic> _emptyStats() => {
    'unitProgress':          List.filled(8, 0.0),
    'streak':               List.filled(9, 0),
    'nodeCompleted':        {},
    'node_completed':        {},
    'nodeCompletedAt':      {},
    'themeCompletedAt':     {},
    'totalCorrect':         0,
    'totalQuestions':       0,
    'totalScore':           0,
    'tasaAciertos':         0.0,
    'ejerciciosCompletados':0,
    'ultimaActividad':      null,
    'activityDates':        [],
    'rachaDias':            0,
    'recentActivity':       [],
    'unitActivity':         [0, 0, 0, 0],
    'progreso':             0.0,
  };

  Future<Map<String, dynamic>> _buildOfflineStats(String studentUid) async {
    try {
      final passedNodes = await LocalDb.instance.getPassedNodesForUser(studentUid: studentUid);
      final unitProgress = List<double>.filled(8, 0.0);
      final nodeCounts = List<int>.filled(8, 0);
      for (final nodeKey in passedNodes.keys) {
        final match = RegExp(r'^u(\d+)_n(\d+)\$').firstMatch(nodeKey);
        if (match != null) {
          final unitIdx = int.parse(match.group(1)!);
          if (unitIdx >= 0 && unitIdx < 8) {
            nodeCounts[unitIdx] += 1;
          }
        }
      }
      for (var i = 0; i < 8; i++) {
        unitProgress[i] = nodeCounts[i] / 4.0;
      }
      final overall = unitProgress.fold(0.0, (sum, v) => sum + v) / unitProgress.length;

      return {
        'unitProgress':           unitProgress,
        'streak':                 List.filled(9, 0),
        'nodeCompleted':         passedNodes,
        'node_completed':         passedNodes,
        'nodeCompletedAt':       {},
        'themeCompletedAt':      {},
        'totalCorrect':          0,
        'totalQuestions':        0,
        'totalScore':            0,
        'tasaAciertos':          0.0,
        'ejerciciosCompletados': passedNodes.length,
        'ultimaActividad':       null,
        'activityDates':         [],
        'rachaDias':             0,
        'recentActivity':        [],
        'unitActivity':          [0, 0, 0, 0],
        'progreso':              overall,
      };
    } catch (e) {
      debugPrint('[ProgressService] buildOfflineStats failed: $e');
      return _emptyStats();
    }
  }
}