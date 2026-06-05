// lib/general/auth_screen.dart
// Login y registro simplificados: nombre de usuario + contraseña.
// Sin correo, sin verificación, sin roles.

import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../layout/main_layout.dart';
import '../simulador/simulator_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  @override void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override void dispose()   { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(child: SingleChildScrollView(child: Column(children: [
        // Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(28, 48, 28, 32),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF4F46E5)],
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
          ),
          child: Column(children: [
            Image.asset('assets/images/logo_log.png', width: 80, height: 80),
            const SizedBox(height: 14),
            const Text('AUTECH', style: TextStyle(color: Colors.white, fontSize: 28,
                fontWeight: FontWeight.w900, letterSpacing: 4)),
            const SizedBox(height: 4),
            const Text('Teoría de la Computación',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
          ]),
        ),
        // Tabs
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Container(
            decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14)),
            child: TabBar(
              controller: _tab,
              indicator: BoxDecoration(
                  color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textSecondary,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              dividerColor: Colors.transparent,
              tabs: const [Tab(text: 'Iniciar sesión'), Tab(text: 'Registrarse')],
            ),
          ),
        ),
        SizedBox(
          height: 380,
          child: TabBarView(controller: _tab,
              children: const [_LoginForm(), _RegisterForm()]),
        ),
        // Invitado
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: TextButton.icon(
            onPressed: () => Navigator.pushReplacement(context,
                MaterialPageRoute(builder: (_) => const SimulatorScreen())),
            icon: const Icon(Icons.explore_outlined, size: 18),
            label: const Text('Explorar simulador sin cuenta'),
            style: TextButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              foregroundColor: AppColors.textSecondary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border)),
            ),
          ),
        ),
      ]))),
    );
  }
}

// ── Login ─────────────────────────────────────────────────────────────────────

class _LoginForm extends StatefulWidget {
  const _LoginForm();
  @override State<_LoginForm> createState() => _LoginFormState();
}
class _LoginFormState extends State<_LoginForm> {
  final _key  = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true, _busy = false;
  String _err = '';

  @override void dispose() { _name.dispose(); _pass.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    setState(() { _busy = true; _err = ''; });
    try {
      await AuthService.instance.login(_name.text.trim(), _pass.text);
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => const MainLayout()));
    } on AppException catch (e) {
      setState(() => _err = e.message);
    } catch (_) {
      setState(() => _err = 'Error al iniciar sesión. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
    child: Form(key: _key, child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
      _field('Usuario o correo', Icons.person_outline_rounded, _name,
          TextInputAction.next, false,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Campo requerido';
            if (v.contains('@') && !AuthService.isValidEmail(v.trim())) {
              return 'Correo no válido';
            }
            return null;
          }),
      const SizedBox(height: 14),
      _field('Contraseña', Icons.lock_outline_rounded, _pass,
          TextInputAction.done, _hide,
          suffix: IconButton(
            icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 18, color: AppColors.textHint),
            onPressed: () => setState(() => _hide = !_hide),
          ),
          onSubmit: _submit),
      if (_err.isNotEmpty) ...[const SizedBox(height: 12), _ErrBox(_err)],
      const SizedBox(height: 20),
      _btn('ENTRAR', _busy, _submit),
    ])),
  );
}

// ── Registro ──────────────────────────────────────────────────────────────────

class _RegisterForm extends StatefulWidget {
  const _RegisterForm();
  @override State<_RegisterForm> createState() => _RegisterFormState();
}
class _RegisterFormState extends State<_RegisterForm> {
  final _key   = GlobalKey<FormState>();
  final _name  = TextEditingController();
  final _email = TextEditingController();
  final _pass  = TextEditingController();
  final _pass2 = TextEditingController();
  bool _hide = true, _busy = false;
  String _err = '';

  @override void dispose() { _name.dispose(); _email.dispose(); _pass.dispose(); _pass2.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    setState(() { _busy = true; _err = ''; });
    try {
      await AuthService.instance.register(
          name: _name.text.trim(),
          password: _pass.text,
          email: _email.text.trim(),
      );
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => const MainLayout()));
    } on AppException catch (e) {
      setState(() => _err = e.message);
    } catch (_) {
      setState(() => _err = 'Error al registrarse. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
    child: Form(key: _key, child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
      _field('Elige un nombre de usuario', Icons.person_outline_rounded, _name,
          TextInputAction.next, false,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Campo requerido';
            if (v.trim().length < 3) return 'Mínimo 3 caracteres';
            return null;
          }),
      const SizedBox(height: 14),
      _field('Correo electrónico', Icons.email_outlined, _email,
          TextInputAction.next, false,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Campo requerido';
            if (!AuthService.isValidEmail(v.trim())) return 'Correo no válido';
            return null;
          }),
      const SizedBox(height: 14),
      _field('Contraseña', Icons.lock_outline_rounded, _pass,
          TextInputAction.next, _hide,
          suffix: IconButton(
            icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 18, color: AppColors.textHint),
            onPressed: () => setState(() => _hide = !_hide),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return 'Campo requerido';
            if (v.length < 6) return 'Mínimo 6 caracteres';
            return null;
          }),
      const SizedBox(height: 14),
      _field('Confirmar contraseña', Icons.lock_outline_rounded, _pass2,
          TextInputAction.done, _hide,
          onSubmit: _submit,
          validator: (v) => v != _pass.text ? 'Las contraseñas no coinciden' : null),
      if (_err.isNotEmpty) ...[const SizedBox(height: 12), _ErrBox(_err)],
      const SizedBox(height: 20),
      _btn('CREAR CUENTA', _busy, _submit),
    ])),
  );
}

// ── Helpers ───────────────────────────────────────────────────────────────────

Widget _field(
  String label, IconData icon, TextEditingController ctrl,
  TextInputAction action, bool obscure, {
  Widget? suffix,
  VoidCallback? onSubmit,
  String? Function(String?)? validator,
}) =>
    TextFormField(
      controller: ctrl,
      obscureText: obscure,
      textInputAction: action,
      autocorrect: false,
      onFieldSubmitted: onSubmit != null ? (_) => onSubmit() : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
        suffixIcon: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
        filled: true, fillColor: AppColors.surface,
      ),
      validator: validator ??
          (v) => (v?.trim().isEmpty ?? true) ? 'Campo requerido' : null,
    );

Widget _btn(String label, bool busy, VoidCallback onTap) =>
    ElevatedButton(
      onPressed: busy ? null : onTap,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        backgroundColor: AppColors.primary, foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
      child: busy
          ? const SizedBox(width: 22, height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label, style: const TextStyle(
              fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 15)),
    );

class _ErrBox extends StatelessWidget {
  final String msg;
  const _ErrBox(this.msg);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
    ),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(msg, style: const TextStyle(
          color: AppColors.error, fontSize: 13, height: 1.4))),
    ]),
  );
}
