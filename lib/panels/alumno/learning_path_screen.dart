import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/supabase_services.dart';
import '../../theme.dart';
import '../../models/unit_models.dart';
import '../../widgets/streak_badge.dart';
import 'unit_nodes_screen.dart';
import 'medal_screen.dart';
 
// ── Unidad 0: siempre visible, no gestionada por el profesor ────────────────
// index = -1  →  no está en enabled_units  →  siempre se muestra primero
const _kUnit0Def = (
  unitNum: '0', title: 'Intro: Fundamentos', subtitle: '10 preguntas básicas',
  icon: Icons.rocket_launch_rounded, color: Color(0xFFB45309),
);
 
// ── Unidades I–VIII: habilitadas por el profesor ──────────────────────────────
const _kAllUnitsDefs = [
  (unitNum: 'I',    title: 'Cadenas y Lenguajes',   subtitle: 'Σ*, clausuras, operaciones',     icon: Icons.abc_rounded,          color: Color(0xFF4F46E5)),
  (unitNum: 'II',   title: 'Autómatas Finitos',      subtitle: 'AFD, diseño y tablas',           icon: Icons.account_tree_rounded,  color: Color(0xFF0EA5E9)),
  (unitNum: 'III',  title: 'AFN y Simplificación',   subtitle: 'AFN-λ, conversión a AFD',        icon: Icons.device_hub_rounded,    color: Color(0xFF10B981)),
  (unitNum: 'IV',   title: 'Expresiones Regulares',  subtitle: 'Lema de bombeo, gramáticas',     icon: Icons.code_rounded,          color: Color(0xFFF59E0B)),
  (unitNum: 'V',    title: 'Gramáticas CFL',         subtitle: 'GIC, FNC, FNG, derivaciones',    icon: Icons.schema_rounded,        color: Color(0xFFEC4899)),
  (unitNum: 'VI',   title: 'Autómatas con Pila',     subtitle: 'PDA, conversión GIC↔PDA',        icon: Icons.layers_rounded,        color: Color(0xFFF97316)),
  (unitNum: 'VII',  title: 'Máquinas de Turing',     subtitle: 'MT diseño y multicinta',         icon: Icons.memory_rounded,        color: Color(0xFF8B5CF6)),
  (unitNum: 'VIII', title: 'Computabilidad',         subtitle: 'Decidibilidad, NP, reducciones', icon: Icons.functions_rounded,     color: Color(0xFF64748B)),
];
 
// ─────────────────────────────────────────────────────────────────────────────
 
class LearningPathScreen extends StatefulWidget {
  const LearningPathScreen({super.key});
 
  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}
 
class _LearningPathScreenState extends State<LearningPathScreen>
    with TickerProviderStateMixin {
  bool _darkMode       = false;
  bool _loading        = true;
  bool _isOffline      = false;
  int  _rachaDias      = 0;   // racha de días de actividad del alumno
  String _error        = '';
  bool _showTutorial   = false;
  int  _tutorialStep   = 0;
 
  late AnimationController _pulseCtrl, _floatCtrl;
  late Animation<double> _pulse, _float;
 
  GroupInfo _group = const GroupInfo();
  List<UnitDef> _allUnits = [];
  String? _studentUid;
 
 
  // Unit 0 como UnitDef independiente (siempre presente)
  UnitDef _unit0 = UnitDef(
    index: -1, unitNum: _kUnit0Def.unitNum, title: _kUnit0Def.title,
    subtitle: _kUnit0Def.subtitle, icon: _kUnit0Def.icon, color: _kUnit0Def.color,
    progress: 0.0, streak: 0,
  );
 
  // ── Medallero ─────────────────────────────────────────────────────────────
  // earnedMedals[i] = true si la unidad i está completada (progress >= 1.0)
  List<bool> _earnedMedals = List.filled(9, false);
  int? _newMedalIndex; // Índice de la medalla recién ganada (para overlay)
 
  // Unit 0 solo visible cuando el alumno está inscrito en un grupo.
  // Sin grupo, la lista queda vacía y el banner de "únete" explica qué hacer.
  // Todas las unidades siempre activas (modo standalone para pruebas)
  List<UnitDef> get _enabledUnits => [_unit0, ..._allUnits];
 
  @override
  void initState() {
    super.initState();
    _studentUid = SupabaseService.instance.currentUser?.id;
 
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.96, end: 1.04)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
 
    _floatCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
      ..repeat(reverse: true);
    _float = Tween<double>(begin: -6.0, end: 6.0)
        .animate(CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut));
 
    _loadData();
    _checkFirstLogin();
  }
 
  @override
  void dispose() {
    _pulseCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }
 
  // ── Tutorial: solo la PRIMERA vez que el alumno entra a su cuenta nueva ──
  // Clave: 'byte_intro_<uid>' — nunca se borra, nunca vuelve a mostrarse.
 
  Future<void> _checkFirstLogin() async {
    try {
      final uid  = SupabaseService.instance.currentUser?.id ?? '';
      if (uid.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      final seenOld = prefs.getBool('tutorial_seen_v2_$uid') ?? false;
      final seenNew = prefs.getBool('byte_intro_$uid') ?? false;
      final seen    = seenOld || seenNew;
      if (!seen && mounted) {
        await Future.delayed(const Duration(milliseconds: 700));
        if (mounted) setState(() { _showTutorial = true; _tutorialStep = 0; });
      }
      // Siempre migrar/confirmar la clave nueva para que no vuelva a aparecer
      if (!seenNew) {
        await prefs.setBool('byte_intro_$uid', true);
      }
    } catch (_) {}
  }
 
  Future<void> _dismissTutorial() async {
    setState(() => _showTutorial = false);
    try {
      final uid   = SupabaseService.instance.currentUser?.id ?? '';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('byte_intro_$uid', true);
    } catch (_) {}
  }
 
  // ── Carga de datos ─────────────────────────────────────────────────────────
 
  Future<void> _loadData() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final fb  = SupabaseService.instance;
      final uid = _studentUid;
      if (uid == null) throw Exception('Sin sesión activa');
 
      // Modo standalone: cargar progreso directo desde user_stats
      final progressMap = await fb.getStudentUnitProgress(uid);

      // Leer racha desde user_stats
      try {
        final stats = await fb.getStudentStats(uid);
        final racha = stats['racha_dias'] as int? ?? 0;
        if (mounted) setState(() => _rachaDias = racha);
      } catch (_) {}

      // Grupo virtual que siempre tiene todas las unidades
      const GroupInfo group = GroupInfo(
        groupId:      kStandaloneGroupId,
        groupName:    'Modo libre',
        enabledUnits: [0, 1, 2, 3, 4, 5, 6, 7],
      );
 
      const totalNodes = 16;
 
      // ── Unit 0: siempre visible, progreso independiente del grupo ─────────
      // Clave de progreso: 'u_intro_n0' (no choca con u0_n0 de Unit I)
      final u0Done    = progressMap['u_intro_n0'] == true ? 1 : 0;
      final unit0     = UnitDef(
        index: -1, unitNum: _kUnit0Def.unitNum, title: _kUnit0Def.title,
        subtitle: _kUnit0Def.subtitle, icon: _kUnit0Def.icon, color: _kUnit0Def.color,
        progress: u0Done.toDouble(), streak: u0Done,
      );
 
      // ── Unidades I–VIII: habilitadas por el profesor ───────────────────────
      final units = _kAllUnitsDefs.asMap().entries.map((entry) {
        final i = entry.key; // 0=UnitI, 1=UnitII, ...
        final d = entry.value;
        final nodesPassed = List.generate(totalNodes,
            (n) => progressMap['u${i}_n$n'] == true ? 1 : 0).fold(0, (s, v) => s + v);
        return UnitDef(
          index: i, unitNum: d.unitNum, title: d.title, subtitle: d.subtitle,
          icon: d.icon, color: d.color,
          progress: nodesPassed / totalNodes.toDouble(), streak: nodesPassed,
        );
      }).toList();
 
      // Calcular medallas ganadas: Unit0 primero, luego I-VIII
      final newEarned = [unit0, ...units].map((u) => u.progress >= 1.0).toList();
 
      // ── Notificación de medalla: solo mostrar las NUEVAS ────────────────
      // MIGRACIÓN: cuentas que ya tenían medallas antes de este sistema
      // no tienen claves en SharedPrefs. Para evitar mostrar el overlay de
      // medallas ya ganadas, se detecta la primera ejecución por la ausencia
      // de cualquier clave 'medal_notified_{uid}_*' y se marcan en silencio.
      int? newMedalIdx;
      final medalPrefs = await SharedPreferences.getInstance();
      final allPrefsKeys = medalPrefs.getKeys();
      final medalKeyPrefix = 'medal_notified_${uid}_';
      final hasPriorKeys = allPrefsKeys.any((k) => k.startsWith(medalKeyPrefix));
 
      if (!hasPriorKeys) {
        // Primera ejecución con el sistema nuevo (o cuenta migrada):
        // marcar todas las medallas actuales como ya vistas → sin overlay.
        for (int i = 0; i < newEarned.length; i++) {
          if (newEarned[i]) {
            await medalPrefs.setBool('${medalKeyPrefix}u$i', true);
          }
        }
        // newMedalIdx queda null → no se muestra el overlay
      } else {
        // Sistema ya inicializado: mostrar solo medallas verdaderamente nuevas
        for (int i = 0; i < newEarned.length; i++) {
          if (!newEarned[i]) continue;
          final medalKey = '${medalKeyPrefix}u$i';
          final notified = medalPrefs.getBool(medalKey) ?? false;
          if (!notified) {
            newMedalIdx = i;
            await medalPrefs.setBool(medalKey, true);
            break;
          }
        }
      }
 
      if (mounted) {
        setState(() {
        _group            = group;
        _allUnits         = units;
        _unit0            = unit0;
        _loading          = false;
        _isOffline        = false;   // carga online exitosa
        _earnedMedals     = newEarned;
        _newMedalIndex    = newMedalIdx;
      });
      }
 
      // Modo standalone: no hay caché de grupo
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }
 

 

 

 
  // ── Build ─────────────────────────────────────────────────────────────────
 
  @override
  Widget build(BuildContext context) => Stack(children: [
    Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        _darkMode ? _DarkBg(float: _float) : _LightBg(float: _float),
        _buildContent(),
      ]),
    ),
    if (_showTutorial)
      _ByteTutorialOverlay(
        step: _tutorialStep,
        onNext: () => _tutorialStep < _kTutorialSteps.length - 1
            ? setState(() => _tutorialStep++)
            : _dismissTutorial(),
        onSkip: _dismissTutorial,
      ),
    // ── Overlay de medalla ganada ──────────────────────────────────────────
    if (_newMedalIndex != null)
      MedalEarnedOverlay(
        unitIndex: _newMedalIndex!,
        onDismiss: () => setState(() => _newMedalIndex = null),
      ),
  ]);
 
  // ── Contenido ─────────────────────────────────────────────────────────────
 
  Widget _buildContent() {
    if (_loading) { return Center(child: CircularProgressIndicator(
        color: _darkMode ? Colors.white70 : AppColors.primary, strokeWidth: 2.5));
    }
 
    if (_error.isNotEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.cloud_off_outlined, size: 64, color: _darkMode ? Colors.white54 : AppColors.textSecondary),
        const SizedBox(height: 12),
        Text(_error, textAlign: TextAlign.center,
            style: TextStyle(color: _darkMode ? Colors.white70 : AppColors.textSecondary)),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _loadData, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
      ])));
    }
 
    final enabled = _enabledUnits;
    return SafeArea(child: Column(children: [
      _buildTopBar(),
      if (_isOffline) _buildOfflineBanner(),
      _buildGroupHeader(),
      Expanded(
        child: enabled.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      itemCount: enabled.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildUnitCard(enabled[i], i),
                      ),
                    ),
                  ),
      ),
    ]));
  }
 
  // ── Banner: modo offline ──────────────────────────────────────────────────
 
  Widget _buildOfflineBanner() => GestureDetector(
    onTap: _loadData,   // intentar reconectar al tocar
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFC107).withValues(alpha: 0.6)),
      ),
      child: const Row(children: [
        Icon(Icons.cloud_off_rounded, size: 16, color: Color(0xFF856404)),
        SizedBox(width: 8),
        Expanded(child: Text(
          'Sin conexión — mostrando datos guardados. Toca para reintentar.',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
              color: Color(0xFF856404)),
        )),
      ]),
    ),
  );
 
  // ── Top bar — SIN mascota ─────────────────────────────────────────────────
 
  Widget _buildTopBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _darkMode ? Colors.white.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: _darkMode ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Icon(Icons.school_rounded,
            size: 20, color: _darkMode ? Colors.white70 : AppColors.primary),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Teoría de la Computación',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8,
                color: _darkMode ? Colors.white38 : Colors.black38)),
        Text('Ruta de Aprendizaje',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16,
                color: _darkMode ? Colors.white : const Color(0xFF1A1A2E))),
      ])),
      // Racha compacta
      if (_rachaDias > 0) ...[
        StreakBadge(days: _rachaDias, compact: true),
        const SizedBox(width: 8),
      ],
      GestureDetector(
        onTap: () => setState(() => _darkMode = !_darkMode),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _darkMode ? Colors.white.withValues(alpha: 0.09) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: _darkMode ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Text(_darkMode ? '☀️' : '🌙', style: const TextStyle(fontSize: 16)),
        ),
      ),
      const SizedBox(width: 8),
      // Botón de YouTube — canal educativo de AUTECH
      GestureDetector(
        onTap: () async {
          final uri = Uri.parse('https://youtube.com/@autech-w3d?si=6BjUvndK4ZdSTzXr');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _darkMode
                ? const Color(0xFFFF0000).withValues(alpha: 0.18)
                : const Color(0xFFFF0000).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            boxShadow: _darkMode ? null : [BoxShadow(
                color: const Color(0xFFFF0000).withValues(alpha: 0.12),
                blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Icon(Icons.play_circle_filled_rounded,
              size: 20,
              color: _darkMode
                  ? const Color(0xFFFF4444)
                  : const Color(0xFFCC0000)),
        ),
      ),
      const SizedBox(width: 8),
      // Botón de medallero
      GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => MedalScreen(earnedMedals: _earnedMedals),
        )),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _darkMode ? Colors.white.withValues(alpha: 0.09) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: _darkMode ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Stack(children: [
            const Text('🏅', style: TextStyle(fontSize: 16)),
            // Contador de medallas ganadas
            if (_earnedMedals.any((e) => e))
              Positioned(
                right: -2, top: -2,
                child: Container(
                  width: 14, height: 14,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFD700), shape: BoxShape.circle),
                  child: Center(child: Text(
                    '${_earnedMedals.where((e) => e).length}',
                    style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: Colors.black),
                  )),
                ),
              ),
          ]),
        ),
      ),
    ]),
  );
 
  // ── Group header con botón "Salir" ────────────────────────────────────────
 
  Widget _buildGroupHeader() {
    final totalCompleted = _enabledUnits.fold(0, (s, u) => s + u.streak);
    final totalNodes     = _enabledUnits.length * 16;
    final overallPct     = totalNodes == 0 ? 0.0 : totalCompleted / totalNodes;
    const accent = Color(0xFF4F46E5);
 
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: _darkMode
              ? LinearGradient(colors: [const Color(0xFF1E1B4B), const Color(0xFF312E81).withValues(alpha: 0.8)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight)
              : LinearGradient(colors: [Colors.white, const Color(0xFFF5F3FF)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _darkMode ? Colors.white.withValues(alpha: 0.1) : accent.withValues(alpha: 0.2),
            width: 1.5,
          ),
          boxShadow: [BoxShadow(
            color: _darkMode ? accent.withValues(alpha: 0.2) : accent.withValues(alpha: 0.1),
            blurRadius: 16, offset: const Offset(0, 4),
          )],
        ),
        child: Column(children: [
          Row(children: [
            // Ícono grupo
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: const Center(child: Icon(Icons.groups_rounded, color: Colors.white, size: 22)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_group.groupName ?? 'Mi grupo',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                      color: _darkMode ? Colors.white : const Color(0xFF1A1A2E))),
              Text('${_enabledUnits.length} unidades · $totalCompleted/$totalNodes nodos',
                  style: TextStyle(fontSize: 11,
                      color: _darkMode ? Colors.white54 : Colors.black45)),
            ])),

            const SizedBox(width: 6),
            // Menú: Cambiar grupo / Salir del grupo
            
          ]),
          const SizedBox(height: 10),
          // Barra de progreso global
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: overallPct,
              backgroundColor: _darkMode
                  ? Colors.white.withValues(alpha: 0.1) : accent.withValues(alpha: 0.1),
              valueColor: const AlwaysStoppedAnimation(accent),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 5),
          Row(children: [
            Text('Progreso general', style: TextStyle(fontSize: 10,
                color: _darkMode ? Colors.white38 : Colors.black38)),
            const Spacer(),
            Text('${(overallPct * 100).toInt()}%',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent)),
          ]),
        ]),
      ),
    );
  }
 
  // ── Join group banner ──────────────────────────────────────────────────────
 

 
  // ── Unit card ──────────────────────────────────────────────────────────────
 
  Widget _buildUnitCard(UnitDef unit, int idx) {
    final pct       = unit.progress;
    final isCurrent = idx == 0 && pct < 1.0;
    final isDone    = pct >= 1.0;
    final color     = unit.color;
 
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, child) => Transform.scale(scale: isCurrent ? _pulse.value : 1.0, child: child),
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UnitNodesScreen(
          unitDef: unit, darkMode: _darkMode, groupId: kStandaloneGroupId, studentUid: _studentUid,
        ))).then((_) => _loadData()),
        child: Container(
          decoration: BoxDecoration(
            color: _darkMode ? const Color(0xFF12102A) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isCurrent
                  ? color.withValues(alpha: 0.6)
                  : (_darkMode ? Colors.white.withValues(alpha: 0.07) : color.withValues(alpha: 0.15)),
              width: isCurrent ? 2 : 1.5,
            ),
            boxShadow: [BoxShadow(
              color: isCurrent
                  ? color.withValues(alpha: _darkMode ? 0.3 : 0.2)
                  : Colors.black.withValues(alpha: _darkMode ? 0.3 : 0.06),
              blurRadius: isCurrent ? 20 : 12, offset: const Offset(0, 4),
            )],
          ),
          child: Column(children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [color, Color.lerp(color, _darkMode ? Colors.black : Colors.white, 0.18)!],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 8, offset: const Offset(0, 3))]),
                  child: Center(child: Icon(unit.icon, color: Colors.white, size: 24)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('UNIDAD ${unit.unitNum}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10,
                          fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                  const SizedBox(height: 2),
                  Text(unit.title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  Text(unit.subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 11)),
                ])),
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.15), shape: BoxShape.circle),
                  child: Stack(alignment: Alignment.center, children: [
                    CircularProgressIndicator(
                      value: pct,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation(isDone ? Colors.amber : Colors.white),
                      strokeWidth: 4,
                    ),
                    isDone
                        ? const Icon(Icons.star_rounded, color: Colors.amber, size: 22)
                        : Text('${(pct * 100).toInt()}%',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ]),
            ),
            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(children: [
                Row(children: [
                  _StatusChip(
                    label: isDone ? '¡Completado!' : (isCurrent ? 'En progreso' : 'Pendiente'),
                    icon: isDone ? Icons.check_circle_rounded : (isCurrent ? Icons.play_circle_rounded : Icons.lock_outline_rounded),
                    color: isDone ? const Color(0xFF22C55E) : (isCurrent ? color : (_darkMode ? Colors.white24 : Colors.black26)),
                    dark: _darkMode,
                  ),
                  const Spacer(),
                  RichText(text: TextSpan(children: [
                    TextSpan(text: '${unit.streak}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
                    TextSpan(text: '/16', style: TextStyle(fontSize: 12, color: _darkMode ? Colors.white38 : Colors.black38)),
                  ])),
                  const SizedBox(width: 4),
                  Text('nodos', style: TextStyle(fontSize: 10, color: _darkMode ? Colors.white38 : Colors.black38)),
                ]),
                const SizedBox(height: 10),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(
                  value: pct,
                  backgroundColor: _darkMode ? Colors.white.withValues(alpha: 0.07) : color.withValues(alpha: 0.1),
                  valueColor: AlwaysStoppedAnimation(isDone ? const Color(0xFF22C55E) : color),
                  minHeight: 7,
                )),
                const SizedBox(height: 8),
                Row(children: List.generate(unit.index < 0 ? 1 : 16, (n) {
                  final done = n < unit.streak;
                  return Expanded(child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: done
                          ? (isDone ? const Color(0xFF22C55E) : color)
                          : (_darkMode ? Colors.white.withValues(alpha: 0.08) : color.withValues(alpha: 0.1)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ));
                })),
              ]),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: _darkMode ? color.withValues(alpha: 0.12) : color.withValues(alpha: 0.06),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(isDone ? 'Repasar unidad' : (isCurrent ? '¡Continuar!' : 'Ver unidad'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded, size: 14, color: color),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
 
  // ── Empty state — SIN mascota ──────────────────────────────────────────────
 
  Widget _buildEmptyState() => Center(
    child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 80, height: 80,
        decoration: BoxDecoration(
          color: _darkMode ? Colors.white.withValues(alpha: 0.06) : AppColors.primary.withValues(alpha: 0.08),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.hourglass_empty_rounded, size: 40,
            color: _darkMode ? Colors.white38 : AppColors.primary.withValues(alpha: 0.5)),
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _darkMode ? const Color(0xFF1E1B3A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 16)],
        ),
        child: Column(children: [
          Text('Sin unidades activas', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
              color: _darkMode ? Colors.white : const Color(0xFF1A1A2E))),
          const SizedBox(height: 6),
          Text('Tu maestro aún no ha habilitado unidades.\n¡Pronto tendrás contenido para estudiar!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5,
                  color: _darkMode ? Colors.white54 : AppColors.textSecondary)),
        ]),
      ),
    ])),
  );
}
 
// ─── Chip de estado ───────────────────────────────────────────────────────────
 
class _StatusChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool dark;
  const _StatusChip({required this.label, required this.icon, required this.color, required this.dark});
 
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 12, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    ]),
  );
}
 
// ─────────────────────────────────────────────────────────────────────────────
// FONDOS
// ─────────────────────────────────────────────────────────────────────────────
 
class _LightBg extends StatelessWidget {
  final Animation<double> float;
  const _LightBg({required this.float});
 
  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    return Stack(children: [
      // Gradiente cielo → tierra
      Container(decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFDCEEFF), Color(0xFFEEF6FF), Color(0xFFF6F0FF), Color(0xFFEFFAF0)],
        stops: [0.0, 0.32, 0.65, 1.0],
      ))),
      // Sol con halo animado
      Positioned(top: s.height * 0.04, right: s.width * 0.08,
        child: AnimatedBuilder(
          animation: float,
          builder: (_, child) => Transform.translate(offset: Offset(0, float.value * 0.3), child: child),
          child: CustomPaint(painter: _SunPainter(), child: const SizedBox(width: 70, height: 70)),
        ),
      ),
      // Nubes en 5 capas con profundidad
      Positioned(top: s.height * 0.04, left: -s.width * 0.05,
        child: AnimatedBuilder(
          animation: float,
          builder: (_, child) => Transform.translate(offset: Offset(0, float.value * 0.5), child: child),
          child: CustomPaint(painter: _CloudPainter(width: s.width * 0.45, opacity: 0.9),
              child: SizedBox(width: s.width * 0.45, height: s.width * 0.22)),
        ),
      ),
      Positioned(top: s.height * 0.09, right: -s.width * 0.05,
        child: AnimatedBuilder(
          animation: float,
          builder: (_, child) => Transform.translate(offset: Offset(0, -float.value * 0.4), child: child),
          child: CustomPaint(painter: _CloudPainter(width: s.width * 0.38, opacity: 0.75),
              child: SizedBox(width: s.width * 0.38, height: s.width * 0.19)),
        ),
      ),
      Positioned(top: s.height * 0.22, left: s.width * 0.15,
        child: CustomPaint(painter: _CloudPainter(width: s.width * 0.28, opacity: 0.55),
            child: SizedBox(width: s.width * 0.28, height: s.width * 0.14)),
      ),
      Positioned(top: s.height * 0.38, right: s.width * 0.05,
        child: AnimatedBuilder(
          animation: float,
          builder: (_, child) => Transform.translate(offset: Offset(0, float.value * 0.6), child: child),
          child: CustomPaint(painter: _CloudPainter(width: s.width * 0.32, opacity: 0.5),
              child: SizedBox(width: s.width * 0.32, height: s.width * 0.16)),
        ),
      ),
      Positioned(top: s.height * 0.55, left: -s.width * 0.03,
        child: CustomPaint(painter: _CloudPainter(width: s.width * 0.26, opacity: 0.4),
            child: SizedBox(width: s.width * 0.26, height: s.width * 0.13)),
      ),
      // Polvillo decorativo de puntos
      CustomPaint(painter: _SpecklePainter(seed: 77,
          color: const Color(0xFF4F46E5).withValues(alpha: 0.06)),
          child: const SizedBox.expand()),
      // Colinas onduladas al fondo
      Positioned(bottom: 0, left: 0, right: 0,
        child: CustomPaint(painter: _RollingHillsPainter(),
            child: SizedBox(height: s.height * 0.22))),
      // Árboles decorativos
      Positioned(bottom: s.height * 0.16, left: s.width * 0.04,
        child: CustomPaint(painter: _TreePainter(color: const Color(0xFF22C55E).withValues(alpha: 0.6)),
            child: const SizedBox(width: 28, height: 44))),
      Positioned(bottom: s.height * 0.18, left: s.width * 0.13,
        child: CustomPaint(painter: _TreePainter(color: const Color(0xFF16A34A).withValues(alpha: 0.5)),
            child: const SizedBox(width: 22, height: 34))),
      Positioned(bottom: s.height * 0.15, right: s.width * 0.06,
        child: CustomPaint(painter: _TreePainter(color: const Color(0xFF22C55E).withValues(alpha: 0.55)),
            child: const SizedBox(width: 30, height: 48))),
      Positioned(bottom: s.height * 0.17, right: s.width * 0.16,
        child: CustomPaint(painter: _TreePainter(color: const Color(0xFF4ADE80).withValues(alpha: 0.4)),
            child: const SizedBox(width: 20, height: 30))),
    ]);
  }
}
 
class _DarkBg extends StatelessWidget {
  final Animation<double> float;
  const _DarkBg({required this.float});
 
  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    return Stack(children: [
      // Gradiente espacio profundo
      Container(decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF060412), Color(0xFF0F0B2A), Color(0xFF12093A), Color(0xFF0A1628)],
        stops: [0.0, 0.3, 0.65, 1.0],
      ))),
      // Aurora superior
      Positioned(top: 0, left: 0, right: 0,
        child: Container(height: s.height * 0.30,
          decoration: const BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x1A4F46E5), Color(0x0D7C3AED), Colors.transparent],
          )),
        ),
      ),
      // Campo de estrellas rico
      CustomPaint(painter: _RichStarFieldPainter(), child: const SizedBox.expand()),
      // Líneas de constelación
      CustomPaint(painter: _ConstellationPainter(), child: const SizedBox.expand()),
      // Nebulosas en 3 colores
      Positioned(top: s.height * 0.08, left: -s.width * 0.2,
        child: _Nebula(size: s.width * 0.6, color: const Color(0xFF4F46E5).withValues(alpha: 0.09))),
      Positioned(top: s.height * 0.40, right: -s.width * 0.15,
        child: _Nebula(size: s.width * 0.5, color: const Color(0xFFEC4899).withValues(alpha: 0.07))),
      Positioned(bottom: s.height * 0.1, left: s.width * 0.1,
        child: _Nebula(size: s.width * 0.45, color: const Color(0xFF0EA5E9).withValues(alpha: 0.07))),
      // Luna con halo + animación flotante
      Positioned(top: s.height * 0.05, right: s.width * 0.06,
        child: AnimatedBuilder(animation: float,
          builder: (_, child) => Transform.translate(offset: Offset(0, float.value * 0.4), child: child),
          child: CustomPaint(painter: _MoonPainter(), child: const SizedBox(width: 56, height: 56)),
        ),
      ),
      // Estrella/satélite decorativo flotante
      Positioned(top: s.height * 0.15, left: s.width * 0.12,
        child: AnimatedBuilder(animation: float,
          builder: (_, child) => Transform.translate(
              offset: Offset(-float.value * 0.5, float.value), child: child),
          child: const Text('✦', style: TextStyle(fontSize: 18, color: Color(0xAAFFD700))),
        ),
      ),
      // Silueta de montañas oscuras al fondo
      Positioned(bottom: 0, left: 0, right: 0,
        child: CustomPaint(painter: _DarkMountainsPainter(),
            child: SizedBox(height: s.height * 0.18))),
    ]);
  }
}
 
// ─── Painters ─────────────────────────────────────────────────────────────────
 
class _SunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2; final cy = size.height / 2; final r = size.width / 2;
    canvas.drawCircle(Offset(cx, cy), r, Paint()..shader = RadialGradient(
      colors: [const Color(0xFFFDE68A).withValues(alpha: 0.45), const Color(0xFFF59E0B).withValues(alpha: 0.1), Colors.transparent],
    ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)));
    canvas.drawCircle(Offset(cx, cy), r * 0.65, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.6));
    canvas.drawCircle(Offset(cx, cy), r * 0.42, Paint()..color = const Color(0xFFF59E0B));
  }
  @override bool shouldRepaint(_) => false;
}
 
class _CloudPainter extends CustomPainter {
  final double width, opacity;
  const _CloudPainter({required this.width, required this.opacity});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: opacity);
    final r = size.height * 0.38;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height * 0.38, size.width, size.height * 0.62), Radius.circular(r)), paint);
    canvas.drawCircle(Offset(size.width * 0.22, size.height * 0.42), r * 1.1, paint);
    canvas.drawCircle(Offset(size.width * 0.48, size.height * 0.18), r * 1.4, paint);
    canvas.drawCircle(Offset(size.width * 0.75, size.height * 0.38), r * 1.0, paint);
  }
  @override bool shouldRepaint(_CloudPainter o) => o.opacity != opacity;
}
 
class _SpecklePainter extends CustomPainter {
  final int seed;
  final Color color;
  const _SpecklePainter({required this.seed, required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final paint = Paint()..color = color;
    for (int i = 0; i < 80; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = rng.nextDouble() * 2.5 + 0.5;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }
  @override bool shouldRepaint(_) => false;
}
 
class _RollingHillsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Path()
      ..moveTo(0, size.height)
      ..cubicTo(size.width * 0.15, size.height * 0.3, size.width * 0.4, size.height * 0.1, size.width * 0.55, size.height * 0.45)
      ..cubicTo(size.width * 0.7, size.height * 0.75, size.width * 0.85, size.height * 0.2, size.width, size.height * 0.5)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, Paint()..color = const Color(0xFFBBF7D0).withValues(alpha: 0.6));
    final p2 = Path()
      ..moveTo(0, size.height)
      ..cubicTo(size.width * 0.2, size.height * 0.55, size.width * 0.4, size.height * 0.3, size.width * 0.6, size.height * 0.6)
      ..cubicTo(size.width * 0.75, size.height * 0.82, size.width * 0.88, size.height * 0.4, size.width, size.height * 0.65)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, Paint()..color = const Color(0xFF86EFAC).withValues(alpha: 0.7));
  }
  @override bool shouldRepaint(_) => false;
}
 
class _TreePainter extends CustomPainter {
  final Color color;
  const _TreePainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.38, size.height * 0.7, size.width * 0.24, size.height * 0.3),
        const Radius.circular(2)), paint);
    canvas.drawCircle(Offset(size.width * 0.5, size.height * 0.42), size.width * 0.42, paint);
  }
  @override bool shouldRepaint(_) => false;
}
 
class _RichStarFieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r1 = math.Random(42);
    for (int i = 0; i < 35; i++) {
      final x = r1.nextDouble() * size.width; final y = r1.nextDouble() * size.height;
      final r = r1.nextDouble() * 1.8 + 0.6; final op = r1.nextDouble() * 0.5 + 0.35;
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: op));
    }
    final r2 = math.Random(17);
    for (int i = 0; i < 90; i++) {
      final x = r2.nextDouble() * size.width; final y = r2.nextDouble() * size.height;
      final r = r2.nextDouble() * 0.8 + 0.15; final op = r2.nextDouble() * 0.28 + 0.08;
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: op));
    }
    final sp = Paint()..strokeWidth = 1.2..strokeCap = StrokeCap.round;
    final r3 = math.Random(99);
    for (int i = 0; i < 10; i++) {
      final x = r3.nextDouble() * size.width; final y = r3.nextDouble() * size.height * 0.75;
      sp.color = Colors.white.withValues(alpha: r3.nextDouble() * 0.4 + 0.3);
      canvas.drawLine(Offset(x - 5, y), Offset(x + 5, y), sp);
      canvas.drawLine(Offset(x, y - 5), Offset(x, y + 5), sp);
    }
  }
  @override bool shouldRepaint(_) => false;
}
 
class _ConstellationPainter extends CustomPainter {
  static const _nodes = [
    Offset(0.12, 0.10), Offset(0.25, 0.18), Offset(0.18, 0.28),
    Offset(0.35, 0.12), Offset(0.45, 0.22), Offset(0.38, 0.32),
    Offset(0.70, 0.08), Offset(0.82, 0.15), Offset(0.75, 0.25),
    Offset(0.88, 0.30), Offset(0.60, 0.42), Offset(0.72, 0.50),
  ];
  static const _edges = [
    (0, 1), (1, 2), (0, 3), (3, 4), (4, 5), (1, 4),
    (6, 7), (7, 8), (8, 9), (7, 9), (9, 11), (10, 11),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final lp = Paint()..color = Colors.white.withValues(alpha: 0.09)..strokeWidth = 0.8;
    final dp = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (final (a, b) in _edges) {
      canvas.drawLine(
        Offset(_nodes[a].dx * size.width, _nodes[a].dy * size.height),
        Offset(_nodes[b].dx * size.width, _nodes[b].dy * size.height), lp);
    }
    for (final n in _nodes) {
      canvas.drawCircle(Offset(n.dx * size.width, n.dy * size.height), 1.5, dp);
    }
  }
  @override bool shouldRepaint(_) => false;
}
 
class _MoonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2; final cy = size.height / 2; final r = size.width / 2;
    canvas.drawCircle(Offset(cx, cy), r, Paint()..shader = RadialGradient(
      colors: [const Color(0xFFFFF9C4).withValues(alpha: 0.14), Colors.transparent],
    ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)));
    final path = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.72))
      ..addOval(Rect.fromCircle(center: Offset(cx + r * 0.35, cy - r * 0.1), radius: r * 0.58));
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFF9C4)..blendMode = BlendMode.srcOver);
  }
  @override bool shouldRepaint(_) => false;
}
 
class _DarkMountainsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.6)
      ..lineTo(size.width * 0.10, size.height * 0.25)
      ..lineTo(size.width * 0.22, size.height * 0.55)
      ..lineTo(size.width * 0.35, size.height * 0.08)
      ..lineTo(size.width * 0.48, size.height * 0.42)
      ..lineTo(size.width * 0.60, size.height * 0.18)
      ..lineTo(size.width * 0.72, size.height * 0.50)
      ..lineTo(size.width * 0.85, size.height * 0.30)
      ..lineTo(size.width, size.height * 0.55)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, Paint()..color = const Color(0xFF1A1040).withValues(alpha: 0.9));
    final p2 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.75)
      ..cubicTo(size.width * 0.15, size.height * 0.45, size.width * 0.28, size.height * 0.7, size.width * 0.4, size.height * 0.55)
      ..cubicTo(size.width * 0.52, size.height * 0.4, size.width * 0.65, size.height * 0.65, size.width * 0.75, size.height * 0.5)
      ..lineTo(size.width, size.height * 0.7)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, Paint()..color = const Color(0xFF0D0820).withValues(alpha: 0.95));
  }
  @override bool shouldRepaint(_) => false;
}
 
class _Nebula extends StatelessWidget {
  final double size;
  final Color color;
  const _Nebula({required this.size, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, Colors.transparent])),
  );
}
 
// ─── Tutorial Byte — solo una vez ────────────────────────────────────────────
 
const _kTutorialSteps = [
  (pose: 'assets/images/pug_pose1.png',
   msg: '¡Hola! Soy Byte 🐾\nTu guía en Teoría de la Computación. ¡Solo te saludo una vez, así que aprovecha! 👋',
   btn: 'Siguiente'),
  (pose: 'assets/images/pug_pose4.png',
   msg: 'Aquí ves las unidades que tu maestro habilitó. Cada tarjeta es un tema que estudiarás paso a paso.',
   btn: 'Siguiente'),
  (pose: 'assets/images/pug_pose3.png',
   msg: 'Al tocar una unidad, verás su mapa de nodos. Teoría → Conceptos → Práctica → Examen. ¡En ese orden!',
   btn: 'Siguiente'),
  (pose: 'assets/images/pug_pose5.png',
   msg: 'También tienes simuladores interactivos: autómatas, expresiones regulares, PDA y Máquinas de Turing. 🧪',
   btn: 'Siguiente'),
  (pose: 'assets/images/pug_pose2.png',
   msg: 'Necesitas 70% o más para pasar cada nodo. ¡Tú puedes! Ahora me voy — fue un placer conocerte. 🚀',
   btn: '¡Entendido, gracias Byte!'),
];
 
class _ByteTutorialOverlay extends StatelessWidget {
  final int step;
  final VoidCallback onNext, onSkip;
  const _ByteTutorialOverlay({required this.step, required this.onNext, required this.onSkip});
 
  @override
  Widget build(BuildContext context) {
    final s      = _kTutorialSteps[step.clamp(0, _kTutorialSteps.length - 1)];
    final isLast = step >= _kTutorialSteps.length - 1;
 
    return Material(
      color: Colors.black.withValues(alpha: 0.72),
      child: SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: Image.asset(s.pose, key: ValueKey(step), height: 180,
              errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 80))),
        ),
        const SizedBox(height: 8),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Indicadores de paso
            Row(mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_kTutorialSteps.length, (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == step ? 20 : 6, height: 6,
                decoration: BoxDecoration(
                  color: i == step ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              )),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(s.msg, key: ValueKey(step), textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.5)),
              ),
            ),
            const SizedBox(height: 20),
            Row(children: [
              if (!isLast)
                Expanded(child: TextButton(onPressed: onSkip,
                    child: const Text('Saltar', style: TextStyle(color: AppColors.textSecondary)))),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: ElevatedButton(
                onPressed: onNext,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text(s.btn),
              )),
            ]),
          ]),
        ),
        const SizedBox(height: 24),
      ])),
    );
  }
}