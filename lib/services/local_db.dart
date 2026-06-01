// lib/services/local_db.dart
//
// Router de implementación de LocalDb según plataforma.
//
// Dart selecciona automáticamente:
//   • Web     → local_db_web.dart    (no-op, sin SQLite)
//   • Nativo  → local_db_native.dart (sqflite real)
//
// NO uses los archivos _native o _web directamente.
// Siempre importa este archivo.

export 'local_db_native.dart'
    if (dart.library.html) 'local_db_web.dart';
