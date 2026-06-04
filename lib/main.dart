import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'general/splash_screen.dart';
import 'theme.dart';
import 'services/local_db.dart';
import 'services/offline_sync_service.dart';
import 'services/platform_db_init.dart';

// ── CONFIGURA TUS CREDENCIALES AQUÍ ──────────────────────────────────────────
const _supabaseUrl  = 'https://ywlzdieiebsjkiufuswk.supabase.co';  // ← reemplaza
const _supabaseAnon = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inl3bHpkaWVpZWJzamtpdWZ1c3drIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODAwMTkxMjIsImV4cCI6MjA5NTU5NTEyMn0.B2JoPcV4AUKHgavpgfsZAr6l8O7WEKw6lrHaX9wDKYU';                       // ← reemplaza
// ─────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) await initDatabaseFactory();
  await LocalDb.instance.db;
  await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseAnon);
  await OfflineSyncService.instance.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AUTECH',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: const SplashScreen(),
  );
}
