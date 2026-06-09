import 'package:flutter/material.dart';
import '../../services/cache_service.dart';
import '../../services/supabase_services.dart';
import '../../theme.dart';
import '../../widgets/streak_badge.dart';

class StatsScreen extends StatefulWidget {
  final String? studentUid;
  final String? activeGroupId;
  final List<Map<String, dynamic>> userGroups;

  const StatsScreen({
    super.key,
    this.studentUid,
    this.activeGroupId,
    this.userGroups = const [],
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _loading = true;
  String _error = '';
  bool _isOfflineData = false;

  // Estadísticas del alumno
  int          _ejerciciosCompletados = 0;
  final int    _rachaDias             = 0;
  List<double> _unitProgress          = List.filled(8, 0.0);
  List<int>    _unitActivity          = List.filled(4, 0);
  List<Map<String, dynamic>> _recentActivity = [];
  List<Map<String, dynamic>> _achievements   = [];

  static const _unitNames = [
    'Cadenas y Lenguajes',
    'Autómatas Finitos',
    'AFN y Simplificación',
    'Expresiones Regulares',
    'Gramáticas CFL',
    'Autómatas con Pila',
    'Máquinas de Turing',
    'Computabilidad',
  ];

  static const _unitColors = [
    Color(0xFF4F46E5), Color(0xFF0EA5E9),
    Color(0xFF10B981), Color(0xFFF59E0B),
    Color(0xFFEC4899), Color(0xFFF97316),
    Color(0xFF8B5CF6), Color(0xFF64748B),
  ];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeGroupId != widget.activeGroupId) {
      _loadStats();
    }
  }

  Future<void> _loadStats() async {
    final fb  = SupabaseService.instance;
    final uid = widget.studentUid ?? fb.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() { _error = 'Sin sesión activa'; _loading = false; });
      return;
    }

    // Mostrar caché inmediatamente si está disponible
    final cachedStats    = CacheService.instance.getStats(uid);
    final cachedActivity = CacheService.instance.getRecentActivity(uid);

    if (cachedStats != null) {
      _applyStats(cachedStats, cachedActivity ?? []);
      if (mounted) setState(() => _loading = false);
      _refreshStatsInBackground(uid);
      return;
    }

    // Sin caché: spinner + carga
    setState(() { _loading = true; _error = ''; });
    try {
      final stats   = await fb.getStudentStats(uid);
      final recent  = await fb.getStudentRecentActivity(uid);
      final achieve = await fb.getStudentAchievements(uid);
      _applyStats(stats, recent, achievements: achieve);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyStats(Map<String, dynamic> stats, List<dynamic> recent,
      {List<dynamic>? achievements}) {
    if (!mounted) return;
    setState(() {
      _ejerciciosCompletados = stats['ejerciciosCompletados'] as int? ?? 0;

      final rawProgress = stats['unitProgress'] as List?;
      _unitProgress = List.generate(8, (i) {
        if (rawProgress != null && i < rawProgress.length) {
          return (rawProgress[i] as num).toDouble();
        }
        return 0.0;
      });

      final rawActivity = stats['unitActivity'] as List?;
      _unitActivity = List.generate(4, (i) {
        if (rawActivity != null && i < rawActivity.length) {
          return (rawActivity[i] as num).toInt();
        }
        return 0;
      });

      _recentActivity = List<Map<String, dynamic>>.from(recent);
      if (achievements != null) {
        _achievements = List<Map<String, dynamic>>.from(achievements);
      }
      _isOfflineData = stats['_isOffline'] as bool? ?? false;
    });
  }

  Future<void> _refreshStatsInBackground(String uid) async {
    try {
      final fb      = SupabaseService.instance;
      final stats   = await fb.getStudentStats(uid);
      final recent  = await fb.getStudentRecentActivity(uid);
      final achieve = await fb.getStudentAchievements(uid);
      _applyStats(stats, recent, achievements: achieve);
    } catch (_) {}
  }

  // ── Helpers de UI ─────────────────────────────────────────────────────────

  List<Widget> _buildUnitProgressList() {
    return _unitProgress.asMap().entries.map((e) {
      final i        = e.key;
      final progress = e.value.clamp(0.0, 1.0);
      final name     = i < _unitNames.length ? _unitNames[i] : 'Unidad ${i + 1}';
      final color    = _unitColors[i % _unitColors.length];
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _UnitProgressRow(unit: name, progress: progress, color: color),
      );
    }).toList();
  }

  IconData _iconFromString(String s) {
    switch (s) {
      case 'star':        return Icons.star_rounded;
      case 'trophy':      return Icons.emoji_events_rounded;
      case 'bolt':        return Icons.bolt_rounded;
      case 'fire':        return Icons.local_fire_department_rounded;
      case 'check':       return Icons.check_circle_rounded;
      default:            return Icons.military_tech_rounded;
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.show_chart_outlined, size: 100, color: AppColors.primary),
            const SizedBox(height: 16),
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            const Text('Cargando tus estadísticas...',
                style: TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
      );
    }

    if (_error.isNotEmpty) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_outlined, size: 100, color: AppColors.textHint),
          const SizedBox(height: 12),
          Text(_error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: _loadStats,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar')),
        ])),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 180,
              pinned: true,
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                title: const Text('Mi Desempeño',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18)),
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFEDE9FE), Color(0xFFDBEAFE)],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 120, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('¡Sigue practicando!',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppColors.textPrimary)),
                        const SizedBox(height: 4),
                        Text(
                          _ejerciciosCompletados > 0
                              ? '$_ejerciciosCompletados ejercicios completados'
                              : 'Completa tu primer ejercicio',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([

                  // ── Banner offline ────────────────────────────────────────
                  if (_isOfflineData) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: const Row(children: [
                        Icon(Icons.cloud_off_rounded, size: 16, color: Color(0xFF92400E)),
                        SizedBox(width: 8),
                        Text('Datos cargados en modo offline',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                                color: Color(0xFF92400E))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Resumen ───────────────────────────────────────────────
                  Builder(builder: (context) {
                    final unitsCompleted = _unitProgress.where((p) => p >= 1.0).length;
                    final avgProgress    = _unitProgress.isEmpty
                        ? 0.0
                        : _unitProgress.reduce((a, b) => a + b) / _unitProgress.length;
                    return Row(children: [
                      Expanded(child: _StatCard(
                          value: '$unitsCompleted/${_unitProgress.length}',
                          label: 'Unidades\ncompletadas',
                          icon: Icons.school_rounded,
                          color: AppColors.primary)),
                      const SizedBox(width: 10),
                      Expanded(child: _StatCard(
                          value: '${(avgProgress * 100).toInt()}%',
                          label: 'Progreso\nmedio',
                          icon: Icons.percent,
                          color: AppColors.success)),
                    ]);
                  }),

                  if (_rachaDias > 0) ...[
                    const SizedBox(height: 10),
                    StreakBadge(days: _rachaDias),
                  ],
                  const SizedBox(height: 20),

                  // ── Progreso por unidad ───────────────────────────────────
                  const _SectionTitle('Progreso general por Unidad'),
                  const SizedBox(height: 10),
                  ..._buildUnitProgressList(),
                  const SizedBox(height: 20),

                  // ── Actividad por tipo ────────────────────────────────────
                  const _SectionTitle('Actividad por Categoría'),
                  const SizedBox(height: 10),
                  _TopicBarChart(data: _unitActivity),
                  const SizedBox(height: 20),

                  // ── Actividad reciente ────────────────────────────────────
                  if (_recentActivity.isNotEmpty) ...[
                    const _SectionTitle('Actividad Reciente'),
                    const SizedBox(height: 10),
                    ..._recentActivity.take(5).map((a) {
                      final result  = a['resultado'] as String? ?? a['result'] as String? ?? '';
                      final isPassed = result.contains('✅');
                      return _ActivityTile(
                        title:    a['titulo']    as String? ?? a['title']    as String? ?? 'Ejercicio',
                        subtitle: a['subtitulo'] as String? ?? a['subtitle'] as String? ?? '',
                        result:   result,
                        icon:     isPassed ? Icons.check_circle_outline : Icons.cancel_outlined,
                        color:    isPassed ? AppColors.success : AppColors.error,
                      );
                    }),
                    const SizedBox(height: 20),
                  ],

                  // ── Logros ────────────────────────────────────────────────
                  if (_achievements.isNotEmpty) ...[
                    const _SectionTitle('Logros'),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _achievements.map((a) {
                          final icon = _iconFromString(a['icon'] as String? ?? 'star');
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: _AchievementBadge(
                              icon: icon,
                              label: a['label'] as String? ?? '',
                              unlocked: a['unlocked'] as bool? ?? false,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  Center(
                    child: TextButton.icon(
                      onPressed: _loadStats,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Actualizar estadísticas'),
                    ),
                  ),
                  const SizedBox(height: 20),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Widgets ──────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _StatCard({required this.value, required this.label,
      required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 8)],
      ),
      child: Column(children: [
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.3)),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800,
            color: AppColors.textPrimary));
  }
}

class _UnitProgressRow extends StatelessWidget {
  final String unit;
  final double progress;
  final Color color;
  const _UnitProgressRow({required this.unit, required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 10, height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(unit,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
          Text('${(progress * 100).toInt()}%',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: 7,
          ),
        ),
      ]),
    );
  }
}

class _TopicBarChart extends StatelessWidget {
  final List<int> data;
  const _TopicBarChart({required this.data});

  static const _labels = ['Teórico', 'Práctico', 'Evaluación', 'Simulación'];
  static const _colors = [
    AppColors.primary, AppColors.success, AppColors.warning, AppColors.error
  ];

  @override
  Widget build(BuildContext context) {
    final maxV      = data.isEmpty ? 1 : data.reduce((a, b) => a > b ? a : b);
    final effective = maxV == 0 ? 1 : maxV;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border)),
      child: Column(children: [
        SizedBox(
          height: 100,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: data.asMap().entries.expand((e) {
              final i = e.key;
              final v = e.value;
              final c = _colors[i % _colors.length];
              return [
                Expanded(child: _Bar(value: v, maxValue: effective, color: c)),
                if (i < data.length - 1) const SizedBox(width: 8),
              ];
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: data.asMap().entries.expand((e) {
            final i = e.key;
            final c = _colors[i % _colors.length];
            final l = i < _labels.length ? _labels[i] : 'Cat ${i + 1}';
            return [
              Expanded(child: Column(children: [
                Container(width: 10, height: 10,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                const SizedBox(height: 3),
                Text(l,
                    style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
                    textAlign: TextAlign.center),
              ])),
              if (i < data.length - 1) const SizedBox(width: 8),
            ];
          }).toList(),
        ),
      ]),
    );
  }
}

class _Bar extends StatelessWidget {
  final int value, maxValue;
  final Color color;
  const _Bar({required this.value, required this.maxValue, required this.color});

  @override
  Widget build(BuildContext context) {
    final frac = value / maxValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$value',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        const SizedBox(height: 4),
        Flexible(
          child: FractionallySizedBox(
            heightFactor: frac.clamp(0.05, 1.0),
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  final String title, subtitle, result;
  final IconData icon;
  final Color color;
  const _ActivityTile({
    required this.title, required this.subtitle,
    required this.result, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border)),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if (subtitle.isNotEmpty)
            Text(subtitle,
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ])),
        if (result.isNotEmpty)
          Text(result,
              style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool unlocked;
  const _AchievementBadge({required this.icon, required this.label, required this.unlocked});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 90,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: unlocked ? const Color(0xFFFFFBEB) : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: unlocked ? AppColors.warning : AppColors.border),
      ),
      child: Column(children: [
        Icon(icon, color: unlocked ? AppColors.warning : AppColors.textHint, size: 28),
        const SizedBox(height: 6),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 10,
                color: unlocked ? AppColors.textPrimary : AppColors.textHint,
                fontWeight: FontWeight.w600,
                height: 1.3)),
      ]),
    );
  }
}
