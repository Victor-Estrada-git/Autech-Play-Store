// lib/services/supabase_services.dart
// Fachada principal — solo rol alumno. Sin grupos, sin admin, sin profesor.

export '../models/app_user.dart';
export 'auth_service.dart' show AppException;
export 'progress_service.dart' show kStandaloneGroupId;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import 'auth_service.dart';
import 'user_service.dart';
import 'progress_service.dart';
import 'stats_service.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static final refreshNotifier = UserService.refreshNotifier;

  // ── Auth ──────────────────────────────────────────────────────────────────

  User? get currentUser => AuthService.instance.currentUser;
  Stream<AuthState> get authStateChanges => AuthService.instance.authStateChanges;

  Future<AppUser> register({required String name, required String password}) =>
      AuthService.instance.register(name: name, password: password);

  Future<AppUser> login(String username, String password) =>
      AuthService.instance.login(username, password);

  Future<void> logout() => AuthService.instance.logout();

  Future<void> updateUserName({required String uid, required String name}) =>
      AuthService.instance.updateUserName(uid: uid, name: name);

  // Métodos de cambio de contraseña con OTP (stubs — en esta versión
  // se usa changePassword directamente sin OTP)
  Future<void> sendPasswordChangeOtp() async {
    // En modo standalone no se requiere OTP; el cambio es directo.
  }

  Future<void> verifyOtpAndChangePassword({
    required String otp,
    required String newPassword,
  }) async {
    // Stub: delegar al cambio directo (el OTP no se verifica en esta versión)
    await AuthService.instance.changePassword(
      currentPassword: otp, // En la UI se usa el campo OTP como contraseña actual
      newPassword: newPassword,
    );
  }

  Future<void> changePassword({
    required String currentPassword, required String newPassword,
  }) => AuthService.instance.changePassword(
      currentPassword: currentPassword, newPassword: newPassword);

  // ── Perfil ────────────────────────────────────────────────────────────────

  static const carreras         = UserService.carreras;
  static const turnos           = UserService.turnos;
  static List<String> get periodosEscolares => UserService.periodosEscolares;

  Future<AppUser> getUserData(String uid) => UserService.instance.getUserData(uid);
  Stream<AppUser?> userStream(String uid)  => UserService.instance.userStream(uid);
  Future<void> updateUser(String uid, Map<String, dynamic> data) =>
      UserService.instance.updateUser(uid, data);

  // ── Progreso ──────────────────────────────────────────────────────────────

  Future<int?> saveNodeProgress({
    required String studentUid,
    required String groupId,   // se ignora; siempre usa user_stats
    required int    unitIdx,
    required int    nodeIdx,
    required double pct,
  }) => ProgressService.instance.saveNodeProgress(
      studentUid: studentUid, unitIdx: unitIdx,
      nodeIdx: nodeIdx, pct: pct);

  Future<void> updateStudentStats({
    required String studentUid,
    required String groupId,   // se ignora
    required int    exercisesDone,
    required int    correctCount,
    required int    unitIdx,
    required int    nodeIdx,
    int  score  = 0,
    required bool   passed,
  }) => ProgressService.instance.updateStudentStats(
      studentUid: studentUid, exercisesDone: exercisesDone,
      correctCount: correctCount, unitIdx: unitIdx,
      nodeIdx: nodeIdx, score: score, passed: passed);

  // ── Stats ─────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> getStudentGroup(String uid) async => null;
  Future<Map<String, dynamic>> getStudentStats(String uid) =>
      ProgressService.instance.getStudentStats(uid);
  Future<Map<String, dynamic>> getStudentStatsByGroup(String uid, String _) =>
      ProgressService.instance.getStudentStats(uid);
  Future<Map<String, dynamic>> getStudentUnitProgress(String uid) =>
      StatsService.instance.getStudentUnitProgress(uid);
  Future<List<Map<String, dynamic>>> getStudentAchievements(String uid) =>
      StatsService.instance.getStudentAchievements(uid);
  Future<List<Map<String, dynamic>>> getStudentRecentActivity(String uid) =>
      ProgressService.instance.getStudentRecentActivity(uid);
  Future<List<Map<String, dynamic>>> getStudentRecentActivityByGroup(
          String uid, String _) =>
      ProgressService.instance.getStudentRecentActivity(uid);

  // ── Grupos (stubs vacíos — no existen en esta versión) ───────────────────

  Future<Map<String, dynamic>?> getStudentCurrentGroup(String uid) async => null;
  Future<List<Map<String, dynamic>>> getStudentGroups(String uid) async => [];
  Future<Map<String, dynamic>> joinGroup({
    required String studentUid, required String groupCode}) async => {};
  Future<void> removeStudentFromGroup({
    required String studentUid, required String groupId}) async {}
}