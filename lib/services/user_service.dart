// lib/services/user_service.dart
// Servicio de perfil de usuario — solo rol alumno.

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_user.dart';

class UserService {
  UserService._();
  static final UserService instance = UserService._();

  SupabaseClient get _client => Supabase.instance.client;

  // Notificador global para refrescar UI cuando cambia el perfil
  static final refreshNotifier = ValueNotifier<int>(0);
  static void triggerRefresh() =>
      refreshNotifier.value = refreshNotifier.value + 1;

  // Constantes del dominio (mantenidas para compatibilidad)
  static const carreras          = <String>['ISC', 'IIA', 'LCD'];
  static const turnos            = <String>['Matutino', 'Vespertino'];
  static List<String> get periodosEscolares {
    final year = DateTime.now().year;
    return [
      '$year-1 (Enero–Junio)',
      '$year-2 (Julio–Diciembre)',
      '${year + 1}-1 (Enero–Junio)',
    ];
  }

  // ── Leer perfil ───────────────────────────────────────────────────────────

  Future<AppUser> getUserData(String uid) async {
    final data = await _client
        .from('users').select().eq('id', uid).single();
    return AppUser.fromMap(uid, data);
  }

  Stream<AppUser?> userStream(String uid) =>
      _client.from('users').stream(primaryKey: ['id']).eq('id', uid).map(
        (rows) => rows.isEmpty ? null : AppUser.fromMap(uid, rows.first),
      );

  // ── Actualizar perfil ─────────────────────────────────────────────────────

  Future<void> updateUser(String uid, Map<String, dynamic> data) =>
      _client.from('users').update(data).eq('id', uid);
}
