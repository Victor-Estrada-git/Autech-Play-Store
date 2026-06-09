// lib/services/cache_service.dart
//
// Caché en memoria + SharedPreferences para carga instantánea offline.
// Evita las demoras de red en cada pantalla al guardar la última respuesta
// conocida del servidor.

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CacheService {
  CacheService._();
  static final CacheService instance = CacheService._();

  // Caché en memoria (válida mientras la app está abierta)
  final Map<String, dynamic> _mem = {};

  // ── Claves de caché ───────────────────────────────────────────────────────

  static String _statsKey(String uid)        => 'cache_stats_$uid';
  static String _unitProgressKey(String uid) => 'cache_unit_progress_$uid';
  static String _recentActivityKey(String uid) => 'cache_recent_activity_$uid';
  static String _userDataKey(String uid)     => 'cache_user_data_$uid';

  // ── Guardar ───────────────────────────────────────────────────────────────

  Future<void> saveStats(String uid, Map<String, dynamic> stats) async {
    _mem[_statsKey(uid)] = stats;
    await _persist(_statsKey(uid), stats);
  }

  Future<void> saveUnitProgress(String uid, Map<String, dynamic> progress) async {
    _mem[_unitProgressKey(uid)] = progress;
    await _persist(_unitProgressKey(uid), progress);
  }

  Future<void> saveRecentActivity(String uid, List<Map<String, dynamic>> activity) async {
    _mem[_recentActivityKey(uid)] = activity;
    await _persist(_recentActivityKey(uid), activity);
  }

  Future<void> saveUserData(String uid, Map<String, dynamic> data) async {
    _mem[_userDataKey(uid)] = data;
    await _persist(_userDataKey(uid), data);
  }

  // ── Leer (memoria → disco → null) ────────────────────────────────────────

  Map<String, dynamic>? getStats(String uid) =>
      _memGet<Map<String, dynamic>>(_statsKey(uid));

  Map<String, dynamic>? getUnitProgress(String uid) =>
      _memGet<Map<String, dynamic>>(_unitProgressKey(uid));

  List<Map<String, dynamic>>? getRecentActivity(String uid) =>
      _memGet<List<Map<String, dynamic>>>(_recentActivityKey(uid));

  Map<String, dynamic>? getUserData(String uid) =>
      _memGet<Map<String, dynamic>>(_userDataKey(uid));

  // ── Carga inicial desde disco (llamar al inicio de la app) ────────────────

  Future<void> loadFromDisk(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        _statsKey(uid),
        _unitProgressKey(uid),
        _recentActivityKey(uid),
        _userDataKey(uid),
      ]) {
        final raw = prefs.getString(key);
        if (raw != null) {
          _mem[key] = jsonDecode(raw);
        }
      }
      debugPrint('[CacheService] caché cargada desde disco para $uid');
    } catch (e) {
      debugPrint('[CacheService] error al leer disco: $e');
    }
  }

  Future<void> clearForUser(String uid) async {
    final keys = [
      _statsKey(uid),
      _unitProgressKey(uid),
      _recentActivityKey(uid),
      _userDataKey(uid),
    ];
    for (final k in keys) { _mem.remove(k); }
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in keys) { await prefs.remove(k); }
    } catch (_) {}
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  T? _memGet<T>(String key) {
    final v = _mem[key];
    return v is T ? v : null;
  }

  Future<void> _persist(String key, dynamic value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(value));
    } catch (e) {
      debugPrint('[CacheService] error al persistir $key: $e');
    }
  }
}
