import 'package:flutter/material.dart';
import '../../services/supabase_services.dart';
import '../../theme.dart';
import '../../general/auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;
  bool _loadingProfile = true;

  String _nombre = '';
  String _email  = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loadingProfile = true);
    try {
      final uid = SupabaseService.instance.currentUser?.id;
      if (uid == null) return;
      final user = await SupabaseService.instance.getUserData(uid);
      setState(() {
        _nombre = user.name;
        _email  = user.email;
      });
    } catch (_) {
      // Datos vacíos si falla
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Se cerrará tu sesión actual.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await SupabaseService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
        (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        slivers: [
          const SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            title: Text('Perfil y Ajustes',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700)),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Perfil ───────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      AppColors.primary.withValues(alpha: 0.08),
                      AppColors.primary.withValues(alpha: 0.03)
                    ]),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: _loadingProfile
                      ? const Center(
                          child: Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(strokeWidth: 2)))
                      : Row(children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.15),
                            child: Text(
                              _nombre.isNotEmpty
                                  ? _nombre[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(
                                _nombre.isNotEmpty ? _nombre : '—',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _email,
                                style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13),
                              ),
                              const Text('ESCOM – IPN',
                                  style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ]),
                          ),
                        ]),
                ),
                const SizedBox(height: 20),

                _sectionTitle('Cuenta'),
                _tile(Icons.person_outline, 'Editar Perfil',
                    'Nombre, correo y foto',
                    () => _showEditNameDialog()),
                _tile(Icons.lock_outline, 'Seguridad',
                    'Cambiar contraseña',
                    () => _showChangePasswordStep1()),
                const SizedBox(height: 16),

                _sectionTitle('Aplicación'),
                _switchTile(
                    Icons.notifications_none,
                    'Notificaciones',
                    'Alertas de tareas y ejercicios',
                    _notifications,
                    (v) => setState(() => _notifications = v)),
                const SizedBox(height: 16),

                _sectionTitle('Acerca de'),
                _tile(Icons.info_outline, 'Versión', '1.0.0', () {}),
                _tile(Icons.help_outline, 'Ayuda y soporte',
                    'Documentación y contacto', () {}),
                const SizedBox(height: 28),

                OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('CERRAR SESIÓN',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    side: const BorderSide(color: AppColors.error),
                    foregroundColor: AppColors.error,
                  ),
                ),
                const SizedBox(height: 20),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t,
            style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.5)),
      );

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) =>
      Container(
        margin: const EdgeInsets.only(bottom: 1),
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          title: Text(title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(sub,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary)),
          trailing: const Icon(Icons.chevron_right,
              size: 16, color: AppColors.textHint),
          onTap: onTap,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        ),
      );

  Widget _switchTile(IconData icon, String title, String sub, bool val,
          ValueChanged<bool> onChanged) =>
      ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        title: Text(title,
            style:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: Text(sub,
            style: const TextStyle(
                fontSize: 12, color: AppColors.textSecondary)),
        trailing: Switch.adaptive(
            value: val,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      );

  void _showEditNameDialog() {
    final ctrl = TextEditingController(text: _nombre);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Editar nombre'),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: 'Nombre completo',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              try {
                final uid = SupabaseService.instance.currentUser?.id;
                if (uid != null) {
                  await SupabaseService.instance
                      .updateUserName(uid: uid, name: ctrl.text.trim());
                  setState(() => _nombre = ctrl.text.trim());
                }
                if (!mounted) return;
                Navigator.pop(context);
              } catch (e) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CAMBIO DE CONTRASEÑA — PASO 1
  // El usuario ingresa su nueva contraseña y confirma.
  // Al presionar "Enviar código", se manda el OTP a su correo.
  // ─────────────────────────────────────────────────────────────────────────
  void _showChangePasswordStep1() {
    final newCtrl     = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey     = GlobalKey<FormState>();
    bool  loading     = false;
    bool  obscNew     = true;
    bool  obscConfirm = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(children: const [
            Icon(Icons.lock_reset, color: AppColors.primary, size: 22),
            SizedBox(width: 8),
            Text('Nueva contraseña'),
          ]),
          content: Form(
            key: formKey,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                'Ingresa tu nueva contraseña. Te enviaremos un código de verificación a $_email para confirmar el cambio.',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: newCtrl,
                obscureText: obscNew,
                decoration: InputDecoration(
                  labelText: 'Nueva contraseña',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  suffixIcon: IconButton(
                    icon: Icon(
                        obscNew ? Icons.visibility_off : Icons.visibility,
                        size: 18),
                    onPressed: () => setS(() => obscNew = !obscNew),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.length < 6) {
                    return 'Mínimo 6 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmCtrl,
                obscureText: obscConfirm,
                decoration: InputDecoration(
                  labelText: 'Confirmar contraseña',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  suffixIcon: IconButton(
                    icon: Icon(
                        obscConfirm ? Icons.visibility_off : Icons.visibility,
                        size: 18),
                    onPressed: () => setS(() => obscConfirm = !obscConfirm),
                  ),
                ),
                validator: (v) {
                  if (v != newCtrl.text) return 'Las contraseñas no coinciden';
                  return null;
                },
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: loading ? null : () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary),
              onPressed: loading
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setS(() => loading = true);
                      final nav = Navigator.of(ctx);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await SupabaseService.instance
                            .sendPasswordChangeOtp();
                        if (!mounted) return;
                        nav.pop();
                        // Pasar al paso 2 con la nueva contraseña guardada
                        _showChangePasswordStep2(newCtrl.text);
                      } catch (e) {
                        setS(() => loading = false);
                        messenger.showSnackBar(
                            SnackBar(content: Text('Error: $e')));
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Enviar código'),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CAMBIO DE CONTRASEÑA — PASO 2
  // El usuario ingresa el código OTP de 6 dígitos recibido en su correo.
  // Al confirmar, se verifica el OTP y se actualiza la contraseña.
  // ─────────────────────────────────────────────────────────────────────────
  void _showChangePasswordStep2(String newPassword) {
    final otpCtrl = TextEditingController();
    bool  loading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(children: const [
            Icon(Icons.verified_outlined, color: AppColors.primary, size: 22),
            SizedBox(width: 8),
            Text('Verificar código'),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                const Icon(Icons.email_outlined,
                    color: AppColors.primary, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Código enviado a $_email',
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: otpCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8),
              decoration: InputDecoration(
                labelText: 'Código de 6 dígitos',
                counterText: '',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Revisa tu bandeja de entrada. El código expira en 10 minutos.',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textHint,
                  height: 1.4),
              textAlign: TextAlign.center,
            ),
          ]),
          actions: [
            TextButton(
                onPressed: loading ? null : () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary),
              onPressed: loading
                  ? null
                  : () async {
                      if (otpCtrl.text.trim().length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Ingresa el código de 6 dígitos')),
                        );
                        return;
                      }
                      setS(() => loading = true);
                      final nav = Navigator.of(ctx);
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await SupabaseService.instance
                            .verifyOtpAndChangePassword(
                          otp:         otpCtrl.text.trim(),
                          newPassword: newPassword,
                        );
                        if (!mounted) return;
                        nav.pop();
                        messenger.showSnackBar(const SnackBar(
                          content: Text('✅ Contraseña actualizada correctamente'),
                          backgroundColor: AppColors.success,
                        ));
                      } catch (e) {
                        setS(() => loading = false);
                        messenger.showSnackBar(
                          SnackBar(
                              content: Text(
                                  'Código incorrecto o expirado. Intenta de nuevo.')),
                        );
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Confirmar cambio'),
            ),
          ],
        ),
      ),
    );
  }
}