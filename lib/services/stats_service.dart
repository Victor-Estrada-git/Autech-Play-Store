// lib/services/stats_service.dart — delega a ProgressService.
import 'progress_service.dart';
export 'progress_service.dart' show kStandaloneGroupId;

class StatsService {
  StatsService._();
  static final StatsService instance = StatsService._();

  Future<Map<String, dynamic>?> getStudentGroup(String uid) async => null;

  Future<Map<String, dynamic>> getStudentUnitProgress(String uid) =>
      ProgressService.instance.getStudentUnitProgress(uid);

  Future<Map<String, dynamic>> getStudentStats(String uid) =>
      ProgressService.instance.getStudentStats(uid);

  Future<Map<String, dynamic>> getStudentStatsByGroup(String uid, String groupId) =>
      ProgressService.instance.getStudentStats(uid);

  Future<List<Map<String, dynamic>>> getStudentRecentActivity(String uid) =>
      ProgressService.instance.getStudentRecentActivity(uid);

  Future<List<Map<String, dynamic>>> getStudentRecentActivityByGroup(
          String uid, String groupId) =>
      ProgressService.instance.getStudentRecentActivity(uid);

  Future<List<Map<String, dynamic>>> getStudentAchievements(String uid) =>
      ProgressService.instance.getStudentAchievements(uid);
}
