import 'package:flutter/material.dart';
import '../../services/supabase_services.dart';
import '../../theme.dart';
import '../../widgets/streak_badge.dart';

class DashboardScreen extends StatefulWidget {
  /// Callback para navegar a otro tab del MainLayout.
  /// 0=Inicio, 1=Simulador, 2=Aprender, 3=Stats, 4=Perfil
  final void Function(int tabIndex)? onNavigate;

  const DashboardScreen({super.key, this.onNavigate});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _loading = true;
  String _error = '';
  bool _isOfflineData = false;

  String _nombre = '';
  List<Map<String, dynamic>> _grupos         = [];
  List<Map<String, dynamic>> _recentActivity = [];
  Map<String, dynamic> _stats = {};

  final _joinCodeCtrl = TextEditingController();
  bool _joiningGroup  = false;

  // ── Saludo dinámico ───────────────────────────────────────────────────────

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 18) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String get _greetingEmoji {
    final h = DateTime.now().hour;
    if (h < 12) return '☀️';
    if (h < 18) return '🌤️';
    return '🌙';
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    SupabaseService.refreshNotifier.addListener(_loadDashboard);
  }

  @override
  void dispose() {
    SupabaseService.refreshNotifier.removeListener(_loadDashboard);
    _joinCodeCtrl.dispose();
    super.dispose();
  }

  // ── Carga de datos ────────────────────────────────────────────────────────

  Future<void> _loadDashboard() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = ''; });
    try {
      final fb  = SupabaseService.instance;
      final uid = fb.currentUser?.id;
      if (uid == null) throw Exception('Sin sesión activa');

      // Cargar en paralelo para mayor velocidad
      final results = await Future.wait([
        fb.getUserData(uid),
        fb.getStudentGroups(uid),
        fb.getStudentRecentActivity(uid),  // devuelve title/subtitle/result
        fb.getStudentStats(uid),
      ]);

      final user   = results[0] as dynamic;
      var   grupos = results[1] as List<Map<String, dynamic>>;
      final recent = results[2] as List<Map<String, dynamic>>;
      final stats  = results[3] as Map<String, dynamic>;

      // Fallback si grupos está desincronizado
      if (grupos.isEmpty) {
        final current = await fb.getStudentCurrentGroup(uid);
        if (current != null) {
          grupos = [{
            'id':                  current['groupId'],
            'nombre':              current['groupName'] ?? '',
            'materia':             'Teoría de la Computación',

            'unidadesHabilitadas': (current['enabledUnits'] as List?)?.length ?? 0,
            'progreso':            0.0,
            'enabledUnits':        current['enabledUnits'] ?? [],
          }];
        }
      }

      if (mounted) {
        setState(() {
          _nombre         = user.name;
          _grupos         = grupos;
          _recentActivity = recent;
          _stats          = stats;
          _isOfflineData  = stats['_isOffline'] as bool? ?? false;
          _loading        = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  // ── Diálogo de unirse ─────────────────────────────────────────────────────

  void _showJoinClassDialog() {
    _joinCodeCtrl.clear();
    showDialog(
      context: context,
      barrierDismissible: !_joiningGroup,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(children: [
            Icon(Icons.group_add_rounded, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Unirse a una clase', style: TextStyle(fontSize: 17)),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Center(child: Icon(Icons.school_rounded,
                  color: AppColors.primary, size: 28)),
            ),
            const SizedBox(height: 14),
            const Text(
              'Ingresa el código de acceso a tu clase.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _joinCodeCtrl,
              textCapitalization: TextCapitalization.characters,
              enabled: !_joiningGroup,
              decoration: InputDecoration(
                hintText: 'Ej: TEORIA2024',
                labelText: 'Código del grupo',
                prefixIcon: const Icon(Icons.vpn_key_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary, width: 2)),
              ),
              onSubmitted: (_) => _joinGroup(ctx, setDlg),
            ),
          ]),
          actions: [
            TextButton(onPressed: _joiningGroup ? null : () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton.icon(
              onPressed: _joiningGroup ? null : () => _joinGroup(ctx, setDlg),
              icon: _joiningGroup
                  ? const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.login_rounded, size: 18),
              label: const Text('Unirme'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _joinGroup(BuildContext ctx, StateSetter setDlg) async {
    final code = _joinCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setDlg(() => _joiningGroup = true);
    setState(() => _joiningGroup = true);
    try {
      final uid = SupabaseService.instance.currentUser?.id;
      if (uid == null) throw Exception('Sin sesión activa');
      final nav = Navigator.of(ctx);
      final messenger = ScaffoldMessenger.of(context);
      await SupabaseService.instance.joinGroup(studentUid: uid, groupCode: code);
      if (!mounted) return;
      nav.pop();
      messenger.showSnackBar(const SnackBar(
        content: Text('¡Te uniste al grupo exitosamente! 🎉'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
      await _loadDashboard();
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('Ya eres miembro')) {
        if (ctx.mounted) Navigator.pop(ctx);
        await _loadDashboard();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $msg'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _joiningGroup = false);
      setDlg(() => _joiningGroup = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error.isNotEmpty) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_outlined, size: 52, color: AppColors.textHint),
          const SizedBox(height: 12),
          Text(_error, textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _loadDashboard,
              icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
        ])),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: CustomScrollView(slivers: [
          // ── App Bar ──────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 170,
            pinned: true,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              background: _buildAppBarBg(),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
            sliver: SliverList(delegate: SliverChildListDelegate([
              // ── Stats rápidas ─────────────────────────────────────────
              _buildStatsRow(),
              const SizedBox(height: 22),

              // ── Progreso de aprendizaje ────────────────────────────────
              const _SectionHeader(title: 'Progreso de aprendizaje', icon: Icons.school_rounded),
              const SizedBox(height: 12),
              _buildLearningProgressSection(),

              const SizedBox(height: 22),

              // ── Acceso rápido ─────────────────────────────────────────
              const _SectionHeader(title: 'Acceso rápido', icon: Icons.bolt_rounded),
              const SizedBox(height: 12),
              // Fila 1: acciones principales
              Row(children: [
                Expanded(child: _QuickBtn(
                  icon: Icons.map_rounded,
                  label: 'Aprender',
                  sublabel: 'Ruta de estudio',
                  color: const Color(0xFF4F46E5),
                  onTap: () => widget.onNavigate?.call(2),
                )),
                const SizedBox(width: 10),
                Expanded(child: _QuickBtn(
                  icon: Icons.science_rounded,
                  label: 'Simuladores',
                  sublabel: '4 herramientas',
                  color: const Color(0xFF0EA5E9),
                  onTap: () => widget.onNavigate?.call(1),
                )),
                const SizedBox(width: 10),
                Expanded(child: _QuickBtn(
                  icon: Icons.bar_chart_rounded,
                  label: 'Mis stats',
                  sublabel: 'Progreso',
                  color: const Color(0xFF10B981),
                  onTap: () => widget.onNavigate?.call(3),
                )),
              ]),
              const SizedBox(height: 10),
              // Fila 2: simuladores individuales
              const Text('Simuladores', style: TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w700, color: AppColors.textSecondary,
                  letterSpacing: 0.5)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _SimBtn(
                  icon: Icons.calculate_rounded, label: 'Lenguajes',
                  color: const Color(0xFFD69E2E),
                  onTap: () => widget.onNavigate?.call(1),
                )),
                const SizedBox(width: 8),
                Expanded(child: _SimBtn(
                  icon: Icons.code_rounded, label: 'Regex',
                  color: const Color(0xFF3182CE),
                  onTap: () => widget.onNavigate?.call(1),
                )),
                const SizedBox(width: 8),
                Expanded(child: _SimBtn(
                  icon: Icons.layers_rounded, label: 'PDA',
                  color: const Color(0xFF38A169),
                  onTap: () => widget.onNavigate?.call(1),
                )),
                const SizedBox(width: 8),
                Expanded(child: _SimBtn(
                  icon: Icons.memory_rounded, label: 'Turing',
                  color: const Color(0xFF805AD5),
                  onTap: () => widget.onNavigate?.call(1),
                )),
              ]),

              // ── Actividad reciente ────────────────────────────────────
              const SizedBox(height: 22),
              const _SectionHeader(title: 'Actividad reciente', icon: Icons.history_rounded),
              const SizedBox(height: 12),
              if (_recentActivity.isEmpty)
                _buildNoActivity()
              else
                ..._recentActivity.take(5).map((a) => _RecentTile(data: a)),

              const SizedBox(height: 24),
            ])),
          ),
        ]),
      ),
    );
  }

  // ── App bar background ────────────────────────────────────────────────────

  Widget _buildAppBarBg() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFFEEF2FF), Color(0xFFE0F2FE), Color(0xFFECFDF5)],
      ),
    ),
    padding: const EdgeInsets.fromLTRB(20, 56, 20, 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end, children: [
      Row(children: [
        Text('$_greetingEmoji $_greeting,',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      ]),
      const SizedBox(height: 2),
      Text(
        _nombre.split(' ').first.isEmpty ? 'Estudiante' : _nombre.split(' ').first,
        style: const TextStyle(color: AppColors.textPrimary, fontSize: 26, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 2),
      const Text('Panel de estudiante',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
    ]),
  );

  // ── Stats rápidas ─────────────────────────────────────────────────────────

  Widget _buildStatsRow() {
    final ejercicios = _stats['ejerciciosCompletados'] as int? ?? 0;
    final aciertos   = ((_stats['tasaAciertos'] as double? ?? 0.0) * 100).toInt();
    final progress   = _stats['progreso'] as double? ?? 0.0;
    final progressPct = (progress * 100).toInt();
    final racha      = _stats['rachaDias'] as int? ?? 0;

    return Column(children: [
      Row(children: [
        Expanded(child: _StatTile(value: '$ejercicios', label: 'Nodos\nresueltos',
            icon: Icons.check_circle_rounded, color: const Color(0xFF22C55E))),
        const SizedBox(width: 10),
        Expanded(child: _StatTile(value: '$aciertos%', label: 'Tasa de\naciertos',
            icon: Icons.track_changes_rounded, color: const Color(0xFF4F46E5))),
        const SizedBox(width: 10),
        Expanded(child: _StatTile(value: '$progressPct%', label: 'Progreso\nde aprendizaje',
            icon: Icons.auto_graph_rounded, color: const Color(0xFF0EA5E9))),
      ]),
      if (racha > 0) ...[
        const SizedBox(height: 10),
        StreakBadge(days: racha),
      ],
    ]);
  }

  Widget _buildLearningProgressSection() {
    final rawProgress = _stats['unitProgress'] as List?;
    final unitProgress = rawProgress
        ?.map((item) => (item as num).toDouble())
        .toList(growable: false) ?? [];
    final progressValue = _stats['progreso'] as double? ?? 0.0;
    final nodeCompleted = (_stats['node_completed'] as Map?)?.values
        .where((value) => value == true).length ??
        (_stats['ejerciciosCompletados'] as int? ?? 0);
    final totalNodes = unitProgress.length * 4;

    if (unitProgress.isEmpty) {
      return const _NoLearningProgressCard();
    }

    final averageProgress = unitProgress.isEmpty
        ? 0.0
        : unitProgress.reduce((value, next) => value + next) / unitProgress.length;

    return Column(children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Avance de aprendizaje', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('$nodeCompleted/$totalNodes nodos resueltos',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ]),
            Row(children: [
              Text('${(progressValue * 100).toInt()}%',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              if (_isOfflineData) ...[const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Text('Offline', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                ),
              ],
            ]),
          ]),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: progressValue.clamp(0.0, 1.0),
            minHeight: 8,
            color: AppColors.primary,
            backgroundColor: AppColors.border,
          ),
        ]),
      ),
      const SizedBox(height: 14),
      ...unitProgress.asMap().entries.map((entry) {
        final index = entry.key;
        final progress = entry.value.clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _UnitProgressCard(unit: index + 1, progress: progress),
        );
      }),
    ]);
  }

  Widget _buildNoActivity() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(children: [
      Icon(Icons.history_rounded, size: 40,
          color: AppColors.textHint.withValues(alpha: 0.4)),
      const SizedBox(height: 10),
      const Text('Aún no hay actividad registrada.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
      const SizedBox(height: 3),
      const Text('¡Completa un nodo para verlo aquí!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
    ]),
  );
}

// ─── Widgets ──────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, size: 16, color: AppColors.primary),
    const SizedBox(width: 6),
    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
        color: AppColors.textPrimary)),
  ]);
}

class _StatTile extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _StatTile({required this.value, required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(height: 8),
      Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.3)),
    ]),
  );
}

class _UnitProgressCard extends StatelessWidget {
  final int unit;
  final double progress;
  const _UnitProgressCard({required this.unit, required this.progress});

  @override
  Widget build(BuildContext context) {
    final solvedNodes = (progress * 4).round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Unidad $unit', style: const TextStyle(fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('${(progress * 100).toInt()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Text('$solvedNodes de 4 nodos resueltos',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            color: AppColors.primary,
            backgroundColor: AppColors.border,
          ),
        ),
      ]),
    );
  }
}

class _NoLearningProgressCard extends StatelessWidget {
  const _NoLearningProgressCard();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(children: const [
      Icon(Icons.bar_chart_rounded, size: 40, color: AppColors.textHint),
      SizedBox(height: 12),
      Text('Aún no hay progreso de aprendizaje disponible.',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      SizedBox(height: 8),
      Text('Completa algunos ejercicios para ver tu avance por unidades.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
    ]),
  );
}

class _EmptyGroupCard extends StatelessWidget {
  final VoidCallback? onJoin;
  const _EmptyGroupCard({this.onJoin});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(children: [
      Container(width: 64, height: 64,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
        child: const Center(child: Icon(Icons.school_outlined, size: 32, color: AppColors.primary)),
      ),
      const SizedBox(height: 14),
      const Text('Aún no perteneces a ninguna clase',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          textAlign: TextAlign.center),
      const SizedBox(height: 8),
      const Text('Ingresa el código de acceso a tu clase para ver tu progreso.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
          textAlign: TextAlign.center),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: onJoin,
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Unirse a clase', style: TextStyle(fontWeight: FontWeight.w700)),
        style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
      ),
      const SizedBox(height: 10),
      const Text(
        'Instala la versión de estudiante para habilitarlo',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4),
      ),
    ]),
  );
}

class _ClassCard extends StatelessWidget {
  final String subject, teacher, groupName, info;
  final Color color;
  final double progress;
  final VoidCallback? onTap;

  const _ClassCard({
    required this.subject, required this.teacher, required this.groupName,
    required this.info, required this.color, required this.progress, this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.18)!],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(subject, style: const TextStyle(color: Colors.white, fontSize: 16,
                  fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(teacher.isNotEmpty ? 'Prof. $teacher' : groupName,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.school_outlined, color: Colors.white, size: 24),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(children: [
              Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(child: Text(info,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
              Text('${(progress * 100).toInt()}%',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(
              value: progress,
              backgroundColor: color.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            )),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('Toca para ir a Aprender →',
                  style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
      ]),
    ),
  );
}

class _QuickBtn extends StatelessWidget {
  final IconData icon;
  final String label, sublabel;
  final Color color;
  final VoidCallback? onTap;

  const _QuickBtn({required this.icon, required this.label, required this.sublabel,
      required this.color, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 6, offset: const Offset(0, 3))],
          ),
          child: Center(child: Icon(icon, color: Colors.white, size: 18)),
        ),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
            color: AppColors.textPrimary)),
        const SizedBox(height: 1),
        Text(sublabel, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
      ]),
    ),
  );
}

class _SimBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _SimBtn({required this.icon, required this.label, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
          child: Center(child: Icon(icon, color: Colors.white, size: 16)),
        ),
        const SizedBox(height: 5),
        Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color),
            textAlign: TextAlign.center),
      ]),
    ),
  );
}

class _RecentTile extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RecentTile({required this.data});

  @override
  Widget build(BuildContext context) {
    // ✅ Fix: getStudentRecentActivity devuelve 'title'/'subtitle'/'result'
    // (no 'titulo'/'subtitulo'/'resultado')
    final title  = data['title']    as String? ?? data['titulo']    as String? ?? '';
    final sub    = data['subtitle'] as String? ?? data['subtitulo'] as String? ?? '';
    final result = data['result']   as String? ?? data['resultado'] as String? ?? '';

    final isPassed  = result.contains('✅') || (result.contains('%') && !result.startsWith('❌'));
    final isFailed  = result.startsWith('❌');

    final color = isPassed ? AppColors.success
        : isFailed ? AppColors.error
        : AppColors.primary;

    final icon = isPassed ? Icons.check_circle_outline
        : isFailed ? Icons.cancel_outlined
        : Icons.history_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title.isNotEmpty ? title : 'Actividad',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          if (sub.isNotEmpty)
            Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ])),
        if (result.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(result, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
          ),
      ]),
    );
  }
}