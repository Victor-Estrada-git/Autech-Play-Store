// lib/services/ejercicio_service.dart
//
// Stub — los ejercicios están embebidos en archivos JSON locales.
// Este servicio existe para mantener la interfaz de supabase_services.dart.

import '../models/ejercicio.dart';

class EjercicioService {
  EjercicioService._();
  static final EjercicioService instance = EjercicioService._();

  Stream<List<Ejercicio>> ejerciciosStream({String? grupoId}) =>
      Stream.value([]);

  Future<String> createEjercicio(Ejercicio e) async => '';
  Future<void> updateEjercicio(String id, Map<String, dynamic> data) async {}
  Future<void> deleteEjercicio(String id) async {}
  Future<void> publishEjercicio(String id, bool publish) async {}
}
