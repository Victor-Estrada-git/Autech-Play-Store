// lib/services/supabase_services.dart
// Fachada principal — solo rol alumno. Sin grupos, sin admin, sin profesor.

export '../models/app_user.dart';
export 'auth_service.dart' show AppException;
export 'progress_service.dart' show kStandaloneGroupId;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import 'auth_service.dart';
import 'cache_service.dart';
import 'offline_sync_service.dart';
import 'progress_service.dart';
import 'stats_service.dart';
import 'user_service.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static final refreshNotifier = UserService.refreshNotifier;

  // ── Auth ──────────────────────────────────────────────────────────────────

  User? get currentUser => AuthService.instance.currentUser;
  Stream<AuthState> get authStateChanges => AuthService.instance.authStateChanges;

  Future<AppUser> register({required String name, required String password}) =>
      AuthService.instance.register(name: name, password: password);

  Future<AppUser> login(String username, String password) async {
    final user = await AuthService.instance.login(username, password);
    // Inicializar caché en background tras login (sin bloquear la UI)
    final uid = currentUser?.id;
    if (uid != null) _warmUpCacheForUser(uid);
    return user;
  }

  Future<void> logout() async {
    final uid = currentUser?.id;
    if (uid != null) await CacheService.instance.clearForUser(uid);
    await AuthService.instance.logout();
  }

  Future<void> updateUserName({required String uid, required String name}) =>
      AuthService.instance.updateUserName(uid: uid, name: name);

  Future<void> sendPasswordChangeOtp() async {}

  Future<void> verifyOtpAndChangePassword({
    required String otp,
    required String newPassword,
  }) async {
    await AuthService.instance.changePassword(
      currentPassword: otp,
      newPassword: newPassword,
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      AuthService.instance.changePassword(
          currentPassword: currentPassword, newPassword: newPassword);

  // ── Precarga de caché tras login ──────────────────────────────────────────

  Future<void> _warmUpCacheForUser(String uid) async {
    try {
      // Cargar caché persistida del disco primero (instantáneo)
      await CacheService.instance.loadFromDisk(uid);
      // Luego refrescar desde servidor en background
      await Future.wait([
        ProgressService.instance.getStudentStats(uid),
        ProgressService.instance.getStudentRecentActivity(uid),
      ]);
      // Sincronizar operaciones pendientes offline
      await OfflineSyncService.instance.sync();
    } catch (_) {}
  }

  // ── Perfil ────────────────────────────────────────────────────────────────

  static const carreras         = UserService.carreras;
  static const turnos           = UserService.turnos;
  static List<String> get periodosEscolares => UserService.periodosEscolares;

  Future<AppUser> getUserData(String uid) =>
      UserService.instance.getUserData(uid);

  Stream<AppUser?> userStream(String uid) => UserService.instance.userStream(uid);

  Future<void> updateUser(String uid, Map<String, dynamic> data) =>
      UserService.instance.updateUser(uid, data);

  // ── Progreso ──────────────────────────────────────────────────────────────

  Future<int?> saveNodeProgress({
    required String studentUid,
    required String groupId,
    required int unitIdx,
    required int nodeIdx,
    required double pct,
  }) =>
      ProgressService.instance.saveNodeProgress(
          studentUid: studentUid,
          groupId: groupId,
          unitIdx: unitIdx,
          nodeIdx: nodeIdx,
          pct: pct);

  Future<void> updateStudentStats({
    required String studentUid,
    required String groupId,
    required int exercisesDone,
    required int correctCount,
    required int unitIdx,
    required int nodeIdx,
    int score = 0,
    required bool passed,
  }) =>
      ProgressService.instance.updateStudentStats(
          studentUid: studentUid,
          groupId: groupId,
          exercisesDone: exercisesDone,
          correctCount: correctCount,
          unitIdx: unitIdx,
          nodeIdx: nodeIdx,
          score: score,
          passed: passed);

  // ── Stats ─────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> getStudentGroup(String uid) async => null;

  Future<Map<String, dynamic>> getStudentStats(String uid) =>
      ProgressService.instance.getStudentStats(uid);

  Future<Map<String, dynamic>> getStudentStatsByGroup(String uid, String groupId) =>
      ProgressService.instance.getStudentStats(uid);

  Future<Map<String, dynamic>> getStudentUnitProgress(String uid) =>
      StatsService.instance.getStudentUnitProgress(uid);

  Future<List<Map<String, dynamic>>> getStudentAchievements(String uid) =>
      StatsService.instance.getStudentAchievements(uid);

  Future<List<Map<String, dynamic>>> getStudentRecentActivity(String uid) =>
      ProgressService.instance.getStudentRecentActivity(uid);

  Future<List<Map<String, dynamic>>> getStudentRecentActivityByGroup(
          String uid, String groupId) =>
      ProgressService.instance.getStudentRecentActivity(uid);

  // ── Grupos (stubs vacíos) ─────────────────────────────────────────────────

  Future<Map<String, dynamic>?> getStudentCurrentGroup(String uid) async => null;
  Future<List<Map<String, dynamic>>> getStudentGroups(String uid) async => [];
  Future<Map<String, dynamic>> joinGroup({
    required String studentUid,
    required String groupCode,
  }) async =>
      {};
  Future<void> removeStudentFromGroup({
    required String studentUid,
    required String groupId,
  }) async {}
}
