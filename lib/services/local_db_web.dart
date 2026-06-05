// lib/services/local_db_web.dart
//
// Implementación vacía de LocalDb para Flutter Web.
// Todas las operaciones son no-op silenciosos — la app funciona
// normalmente en web, simplemente sin el modo offline/SQLite.

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  Future<void> saveSessionAnchor({required int serverMs, required int clientMs}) async {}

  Future<({int serverMs, int clientMs})?> getSessionAnchor() async => null;

  Future<int> enqueue({
    required String opType,
    required String payloadJson,
    required int    sessionServerMs,
    required int    sessionClientMs,
    required int    actionClientMs,
  }) async => -1;

  Future<List<Map<String, dynamic>>> getPendingOps() async => [];

  Future<void> deleteOp(int id) async {}

  Future<void> markRetry(int id, String error) async {}

  Future<int> pendingCount() async => 0;

  Future<void> upsertNodeProgress({
    required String studentUid,
    required String groupId,
    required String nodeKey,
    required double pct,
    required bool   passed,
  }) async {}

  Future<Map<String, bool>> getPassedNodes({
    required String studentUid,
    required String groupId,
  }) async => {};

  Future<Map<String, bool>> getPassedNodesForUser({
    required String studentUid,
  }) async => {};

  Future<void> upsertGroupCache({
    required String groupId,
    required String studentUid,
    required String groupName,
    required String groupCode,
    required String enabledUnitsJson,
  }) async {}

  Future<Map<String, dynamic>?> getGroupCache(String studentUid) async => null;
}
