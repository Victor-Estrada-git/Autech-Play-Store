// lib/services/platform_db_init.dart
//
// Inicializa sqflite_common_ffi en plataformas desktop/Android donde
// es necesario antes de abrir la base de datos.

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter/foundation.dart';

Future<void> initDatabaseFactory() async {
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    // sqflite nativo ya funciona; no se necesita ffi
    return;
  }
  // Desktop (Windows, Linux, macOS)
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
