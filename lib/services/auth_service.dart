// lib/services/auth_service.dart
// Autenticación simplificada para pruebas de usabilidad.
//  • El usuario solo escribe un nombre de usuario + contraseña.
//  • Internamente se usa nombre@example.com como email (invisible al usuario).
//  • Sin verificación de correo, sin roles adicionales.

import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_user.dart';

class AppException implements Exception {
  final String message;
  const AppException(this.message);
  @override String toString() => message;
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // ── Conversión nombre → email interno ────────────────────────────────────

  static final _emailRegex = RegExp(
      r"^[a-zA-Z0-9.!#\$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}"
      r"[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$");

  static bool isValidEmail(String email) =>
      _emailRegex.hasMatch(email.trim());

  static String usernameToEmail(String username) {
    final clean = username
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_\-]'), '_');
    return '$clean@example.com'; // dominio RFC 2606, siempre aceptado por Supabase
  }

  static String normalizeEmailInput(String input) {
    final trimmed = input.trim();
    if (trimmed.contains('@') && isValidEmail(trimmed)) {
      return trimmed.toLowerCase();
    }
    return usernameToEmail(trimmed);
  }

  // ── Registro ──────────────────────────────────────────────────────────────

  Future<AppUser> register({
    required String name,
    required String password,
    String? email,
  }) async {
    final emailInput = email?.trim();
    final emailToUse = emailInput != null && emailInput.isNotEmpty
        ? (isValidEmail(emailInput)
            ? emailInput.toLowerCase()
            : throw const AppException('Correo no válido.'))
        : usernameToEmail(name);
    try {
      final res = await _client.auth.signUp(
        email: emailToUse,
        password: password,
        data: {'name': name.trim()},
      );
      final uid = res.user?.id;
      if (uid == null) throw const AppException('No se pudo crear la cuenta.');

      await _client.from('users').upsert({
        'id':    uid,
        'name':  name.trim(),
        'email': emailToUse,
      });

      return AppUser(
        uid: uid, name: name.trim(),
        email: emailToUse, createdAt: DateTime.now(),
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(_mapError(e.toString()));
    }
  }

  // ── Login ─────────────────────────────────────────────────────────────────

  Future<AppUser> login(String usernameOrEmail, String password) async {
    final email = normalizeEmailInput(usernameOrEmail);
    try {
      final res = await _client.auth.signInWithPassword(
        email: email, password: password,
      );
      final uid = res.user?.id;
      if (uid == null) throw const AppException('Error al iniciar sesión.');

      final data = await _client
          .from('users').select().eq('id', uid).maybeSingle();

      if (data == null) {
        await _client.from('users').upsert({
          'id': uid, 'name': usernameOrEmail.trim(), 'email': email,
        });
        return AppUser(uid: uid, name: usernameOrEmail.trim(),
            email: email, createdAt: DateTime.now());
      }
      return AppUser.fromMap(uid, data);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(_mapError(e.toString()));
    }
  }

  // ── Logout ────────────────────────────────────────────────────────────────

  Future<void> logout() => _client.auth.signOut();

  // ── Actualizar nombre ─────────────────────────────────────────────────────

  Future<void> updateUserName({required String uid, required String name}) =>
      _client.from('users').update({'name': name.trim()}).eq('id', uid);

  // ── Cambiar contraseña ────────────────────────────────────────────────────

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = currentUser;
    if (user == null) throw const AppException('Sin sesión activa.');
    await _client.auth.signInWithPassword(
      email: user.email ?? '', password: currentPassword,
    );
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  // ── Mapeo de errores ──────────────────────────────────────────────────────

  String _mapError(String raw) {
    if (raw.contains('already registered') ||
        raw.contains('User already registered')) {
      return 'Ese nombre de usuario ya está en uso. Elige otro.';
    }
    if (raw.contains('Invalid login') ||
        raw.contains('invalid_credentials') ||
        raw.contains('invalid-login-credentials')) {
      return 'Usuario o contraseña incorrectos.';
    }
    if (raw.contains('Password should')) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    if (raw.contains('network') || raw.contains('SocketException')) {
      return 'Sin conexión a internet.';
    }
    if (raw.contains('too many requests')) {
      return 'Demasiados intentos. Espera unos minutos.';
    }
    return 'Error al conectar. Intenta de nuevo.';
  }
}