import 'package:flutter/material.dart';
import '../../services/supabase_services.dart';
import '../../theme.dart';
import '../../widgets/streak_badge.dart';

// Modelo simple para la info de un grupo
class GroupStat {
  final String id;
  final String name;
  const GroupStat({required this.id, required this.name});
}

class StatsScreen extends StatefulWidget {
  /// UID del alumno (obligatorio para cargar sus stats)
  final String? studentUid;

  /// Grupo actualmente activo (puede ser null si no está en ningún grupo)
  final String? activeGroupId;

  /// Lista de grupos en los que está inscrito el alumno
  /// Formato: [{'id': '...', 'name': '...'}]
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

  // Grupo seleccionado actualmente
  String? _selectedGroupId;
  String _selectedGroupName = 'Todos los grupos';

  // Estadísticas del alumno
  int    _ejerciciosCompletados = 0;
  double _tasaAciertos          = 0.0;
  // ignore: prefer_final_fields
  int    _rachaDias             = 0;
  List<double> _unitProgress    = List.filled(8, 0.0);
  List<int>    _unitActivity    = List.filled(4, 0);
  List<Map<String, dynamic>> _recentActivity = [];
  List<Map<String, dynamic>> _achievements   = [];


  @override
  void initState() {
    super.initState();
    // Preseleccionar el grupo activo
    _selectedGroupId = widget.activeGroupId;
    _selectedGroupName = _getGroupName(widget.activeGroupId);
    _loadStats();
  }

  /// Carga los grupos del alumno si no se pasaron como parámetro.
  Future<List<Map<String, dynamic>>> _fetchUserGroupsIfNeeded() async {
    if (widget.userGroups.isNotEmpty) return widget.userGroups;
    try {
      final uid = widget.studentUid ?? SupabaseService.instance.currentUser?.id;
      if (uid == null) return [];
      return await SupabaseService.instance.getStudentGroups(uid);
    } catch (_) {
      return [];
    }
  }

  /// Cuando el widget se reconstruye con nuevos parámetros (por ejemplo, al
  /// volver de una sesión de ejercicios), actualiza las estadísticas.
  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeGroupId != widget.activeGroupId) {
      _selectedGroupId = widget.activeGroupId;
      _selectedGroupName = _getGroupName(widget.activeGroupId);
      _loadStats();
    }
  }

  String _getGroupName(String? groupId) {
    if (groupId == null) return 'Todos los grupos';
    final source = _loadedGroups.isNotEmpty ? _loadedGroups : widget.userGroups;
    try {
      final g = source.firstWhere(
        (g) => g['id'] == groupId,
        orElse: () => {},
      );
      return (g['nombre'] as String?) ?? (g['name'] as String?) ?? 'Grupo';
    } catch (_) {
      return 'Grupo';
    }
  }

  // Lista de grupos cargados (puede venir de parámetros o de Firebase)
  List<Map<String, dynamic>> _loadedGroups = [];

  List<GroupStat> get _availableGroups {
    final source = _loadedGroups.isNotEmpty ? _loadedGroups : widget.userGroups;
    return source
        .map((g) => GroupStat(
              id: g['id'] as String? ?? '',
              name: (g['nombre'] as String?) ??
                    (g['name'] as String?) ??
                    'Grupo sin nombre',
            ))
        .where((g) => g.id.isNotEmpty)
        .toList();
  }

  Future<void> _loadStats() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final fb  = SupabaseService.instance;
      final uid = widget.studentUid ?? fb.currentUser?.id;
      if (uid == null) throw Exception('Sin sesión activa');

      // ─ Cargar grupos si no se pasaron como parámetro ─────────────────────
      final groups = await _fetchUserGroupsIfNeeded();
      if (mounted) setState(() => _loadedGroups = groups);

      // ─ Auto-detectar grupo activo si no se pasó como parámetro ───────────
      if (_selectedGroupId == null && widget.activeGroupId == null) {
        final currentGroup = await fb.getStudentCurrentGroup(uid);
        if (currentGroup != null && mounted) {
          setState(() {
            _selectedGroupId   = currentGroup['id'] as String?;
            _selectedGroupName = (currentGroup['nombre'] as String?) ?? 'Mi grupo';
          });
        }
      }

      // ─ Cargar stats filtradas por grupo ─────────────────────────────────
      final Map<String, dynamic> stats;
      final List<dynamic> recent;
      final List<dynamic> achieve;

      if (_selectedGroupId != null) {
        stats   = await fb.getStudentStatsByGroup(uid, _selectedGroupId!);
        recent  = await fb.getStudentRecentActivityByGroup(uid, _selectedGroupId!);
        achieve = await fb.getStudentAchievements(uid);
      } else {
        stats   = await fb.getStudentStats(uid);
        recent  = await fb.getStudentRecentActivity(uid);
        achieve = await fb.getStudentAchievements(uid);
      }

      setState(() {
        _ejerciciosCompletados = stats['ejerciciosCompletados'] as int? ?? 0;
        _tasaAciertos          = (stats['tasaAciertos'] as num?)?.toDouble() ?? 0.0;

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
        _achievements   = List<Map<String, dynamic>>.from(achieve);
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/images/pug_pose4.png', height: 100,
              errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 50))),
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
          Image.asset('assets/images/pug_pose3.png', height: 100,
            errorBuilder: (_, _, _) => const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.textHint)),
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
            // ── App Bar con pug mascot ──────────────────────────────────────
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
                  child: Stack(
                    children: [
                      // Pug mascot en el header
                      Positioned(
                        right: 16, bottom: 30,
                        child: Image.asset(
                          'assets/images/pug_pose6.png',
                          height: 90,
                          errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 40)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 60, 120, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '¡Sigue practicando!',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _ejerciciosCompletados > 0
                                  ? '$_ejerciciosCompletados ejercicios completados'
                                  : 'Completa tu primer ejercicio',
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([

                  // ── Selector de grupo ──────────────────────────────────────
                  if (_availableGroups.isNotEmpty) ...[
                    _buildGroupSelector(),
                    const SizedBox(height: 16),
                  ] else if (widget.activeGroupId == null) ...[
                    _buildNoGroupBanner(),
                    const SizedBox(height: 16),
                  ],

                  // ── Resumen de estadísticas ────────────────────────────────
                  Row(children: [
                    Expanded(child: _StatCard(
                        value: '$_ejerciciosCompletados',
                        label: 'Ejercicios\ncompletados',
                        icon: Icons.check_circle_outline,
                        color: AppColors.success)),
                    const SizedBox(width: 10),
                    Expanded(child: _StatCard(
                        value: '${(_tasaAciertos * 100).toInt()}%',
                        label: 'Tasa de\naciertos',
                        icon: Icons.percent,
                        color: AppColors.primary)),
                  ]),
                  if (_rachaDias > 0) ...[
                    const SizedBox(height: 10),
                    StreakBadge(days: _rachaDias),
                  ],
                  const SizedBox(height: 20),

                  // ── Progreso por unidad ────────────────────────────────────
                  _SectionTitle(
                    _selectedGroupId != null
                        ? 'Progreso en $_selectedGroupName'
                        : 'Progreso general por Unidad',
                  ),
                  const SizedBox(height: 10),
                  ..._buildUnitProgressList(),
                  const SizedBox(height: 20),

                  // ── Actividad por tipo ─────────────────────────────────────
                  const _SectionTitle('Actividad por Categoría'),
                  const SizedBox(height: 10),
                  _TopicBarChart(data: _unitActivity),
                  const SizedBox(height: 20),

                  // ── Actividad reciente ─────────────────────────────────────
                  if (_recentActivity.isNotEmpty) ...[
                    const _SectionTitle('Actividad Reciente'),
                    const SizedBox(height: 10),
                    ..._recentActivity.take(5).map((a) => _ActivityTile(
                      title:    a['title'] as String? ?? 'Ejercicio',
                      subtitle: a['subtitle'] as String? ?? '',
                      result:   a['result'] as String? ?? '',
                      icon:     Icons.check_circle_outline,
                      color:    AppColors.success,
                    )),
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

                  // Botón de recarga manual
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

  // ── Selector de grupo ─────────────────────────────────────────────────────

  Widget _buildGroupSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Row(children: [
            const Icon(Icons.group_outlined, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            const Text('Ver estadísticas del grupo:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ]),
        ),
        // Chips de selección de grupo
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: Row(children: [
            // Opción "Todos"
            _GroupChip(
              label: 'Todos',
              isSelected: _selectedGroupId == null,
              onTap: () {
                setState(() {
                  _selectedGroupId = null;
                  _selectedGroupName = 'Todos los grupos';
                });
                _loadStats();
              },
            ),
            const SizedBox(width: 8),
            // Un chip por cada grupo
            ..._availableGroups.map((g) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _GroupChip(
                label: g.name,
                isSelected: _selectedGroupId == g.id,
                onTap: () {
                  setState(() {
                    _selectedGroupId = g.id;
                    _selectedGroupName = g.name;
                  });
                  _loadStats();
                },
              ),
            )),
          ]),
        ),
      ]),
    );
  }

  Widget _buildNoGroupBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Image.asset('assets/images/pug_pose3.png', height: 50,
          errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 30))),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sin grupo asignado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          SizedBox(height: 2),
          Text('Únete a un grupo para ver tus estadísticas detalladas por unidad.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ])),
      ]),
    );
  }

  List<Widget> _buildUnitProgressList() {
    // Si hay grupo seleccionado, mostrar solo las unidades habilitadas en ese grupo
    // (por ahora mostramos todas con su progreso)
    return _unitNames.asMap().entries.map((e) {
      final i = e.key;
      final name = e.value;
      final progress = i < _unitProgress.length ? _unitProgress[i] : 0.0;
      final color = _unitColors[i % _unitColors.length];

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _UnitProgress(unit: 'U${i+1} – $name', progress: progress, color: color),
      );
    }).toList();
  }

  IconData _iconFromString(String name) {
    switch (name) {
      case 'star':       return Icons.star_rounded;
      case 'fire':       return Icons.local_fire_department;
      case 'trophy':     return Icons.emoji_events;
      case 'lightning':  return Icons.bolt;
      case 'check':      return Icons.check_circle;
      default:           return Icons.star_rounded;
    }
  }
}

// ─── Widgets auxiliares ───────────────────────────────────────────────────────

class _GroupChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  const _GroupChip({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value, label;
  final IconData icon;
  final Color color;
  const _StatCard({required this.value, required this.label, required this.icon, required this.color});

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
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary));
  }
}

class _UnitProgress extends StatelessWidget {
  final String unit;
  final double progress;
  final Color color;
  const _UnitProgress({required this.unit, required this.progress, required this.color});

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
    AppColors.primary, AppColors.success,
    AppColors.warning, AppColors.error
  ];

  @override
  Widget build(BuildContext context) {
    final maxV = data.isEmpty ? 1 : data.reduce((a, b) => a > b ? a : b);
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
            final l = i < _labels.length ? _labels[i] : 'Cat ${i+1}';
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
        Text('$value', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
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
          Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ])),
        Text(result, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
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