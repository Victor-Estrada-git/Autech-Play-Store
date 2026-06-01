import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../services/supabase_services.dart';
import '../../models/unit_models.dart';
import 'exercise_player_screen.dart';
import 'theory_lesson_screen.dart';
import 'unit_theory_content.dart';

// ─── Tipos de nodo ────────────────────────────────────────────────────────────

enum _NodeKind { theory, theoryEx, practicalEx, miniExam }

class _NodeDef {
  final String title, subtitle;
  final IconData icon;
  final _NodeKind kind;
  final int topicIdx, xpReward;
  const _NodeDef({
    required this.title, required this.subtitle, required this.icon,
    required this.kind,  required this.topicIdx,  this.xpReward = 40,
  });
}

List<_NodeDef> _nodesForTopic(int topicIdx, UnitTopicDef topic) => [
  _NodeDef(title: '📚 ${topic.name}', subtitle: 'Lección teórica',
      icon: Icons.auto_stories_rounded, kind: _NodeKind.theory, topicIdx: topicIdx, xpReward: 25),
  _NodeDef(title: '🔬 Teoría: ${topic.name}', subtitle: '10 ejercicios conceptuales',
      icon: Icons.quiz_rounded, kind: _NodeKind.theoryEx, topicIdx: topicIdx, xpReward: 50),
  _NodeDef(title: '⚙️ Práctica: ${topic.name}', subtitle: '10 ejercicios aplicados',
      icon: Icons.extension_rounded, kind: _NodeKind.practicalEx, topicIdx: topicIdx, xpReward: 60),
  _NodeDef(title: '🏆 Examen: ${topic.name}', subtitle: '5 ejercicios mixtos',
      icon: Icons.workspace_premium_rounded, kind: _NodeKind.miniExam, topicIdx: topicIdx, xpReward: 80),
];

const _kPugMessages = {
  _NodeKind.theory:      '¡Hora de aprender! Lee con calma. 📚',
  _NodeKind.theoryEx:    '¡Pon a prueba los conceptos! 10 preguntas. 🧠',
  _NodeKind.practicalEx: '¡Aplica lo aprendido! Ejercicios prácticos. 💪',
  _NodeKind.miniExam:    '¡Mini examen! 5 preguntas mixtas. 🏆',
};
const _kPugPoses = {
  _NodeKind.theory:      'assets/images/pug_pose4.png',
  _NodeKind.theoryEx:    'assets/images/pug_pose3.png',
  _NodeKind.practicalEx: 'assets/images/pug_pose5.png',
  _NodeKind.miniExam:    'assets/images/pug_pose6.png',
};

// Posiciones X en zigzag (0.0 = borde izq, 1.0 = borde der)
const _kXAligns = [0.22, 0.78, 0.22, 0.50];

// ─────────────────────────────────────────────────────────────────────────────

class UnitNodesScreen extends StatefulWidget {
  final UnitDef unitDef;
  final bool darkMode;
  final String? groupId, studentUid;

  const UnitNodesScreen({
    super.key, required this.unitDef, this.darkMode = false,
    this.groupId, this.studentUid,
  });

  @override
  State<UnitNodesScreen> createState() => _UnitNodesScreenState();
}

class _UnitNodesScreenState extends State<UnitNodesScreen>
    with TickerProviderStateMixin {

  // ── Caché estático: persiste entre navegaciones (no rebuild completo) ──────
  static final _cache   = <String, Map<String, dynamic>>{};
  static final _cacheTs = <String, DateTime>{};
  static const _cacheTTL = Duration(seconds: 10); // reducir TTL para mejor sincronía

  late AnimationController _pulseCtrl, _floatCtrl;
  late Animation<double> _pulse, _float;
  late bool _darkMode;

  Map<String, dynamic> _nodeCompleted = {};
  bool _loadingProgress = true;
  bool _bgRefreshing    = false;

  late final List<_NodeDef> _nodes;
  // Unit 0 tiene 1 nodo; las demás 16
  int get _totalNodes => widget.unitDef.index < 0 ? 1 : 16;

  String get _cacheKey => '${widget.studentUid}_u${widget.unitDef.index}';

  int get _completedNodes {
    if (widget.unitDef.index < 0) {
      return _nodeCompleted['u_intro_n0'] == true ? 1 : 0;
    }
    int c = 0;
    for (int n = 0; n < _totalNodes; n++) {
      if (_nodeCompleted['u${widget.unitDef.index}_n$n'] == true) c++;
    }
    return c;
  }

  int get _currentNode =>
      _completedNodes < _totalNodes ? _completedNodes : _totalNodes - 1;

  @override
  void initState() {
    super.initState();
    _darkMode = widget.darkMode;

    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.93, end: 1.07)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    _floatCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
      ..repeat(reverse: true);
    _float = Tween<double>(begin: -5.0, end: 5.0)
        .animate(CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut));

    final topics = widget.unitDef.index < 0
        ? <UnitTopicDef>[]
        : kUnitTopics[widget.unitDef.index] ?? [];
    _nodes = [for (int t = 0; t < topics.length; t++) ..._nodesForTopic(t, topics[t])];

    _loadNodeProgress();
  }

  // ── Carga de progreso con caché ────────────────────────────────────────────
  Future<void> _loadNodeProgress({bool forceRefresh = false}) async {
    if (widget.groupId == null || widget.studentUid == null) {
      if (mounted) setState(() => _loadingProgress = false);
      return;
    }

    // 1. Mostrar datos cacheados inmediatamente (sin spinner)
    if (_cache.containsKey(_cacheKey) && !forceRefresh) {
      if (mounted) {
        setState(() {
          _nodeCompleted   = Map.from(_cache[_cacheKey]!);
          _loadingProgress = false;
        });
      }
      final age = DateTime.now().difference(_cacheTs[_cacheKey]!);
      if (age < _cacheTTL) return;
    }
    // forceRefresh=true: invalidar caché para obtener datos frescos de Supabase
    if (forceRefresh) _cache.remove(_cacheKey);

    // 2. Refrescar en background sin bloquear la UI
    if (!_loadingProgress && mounted) setState(() => _bgRefreshing = true);

    try {
      final progressMap = await SupabaseService.instance
          .getStudentUnitProgress(widget.studentUid!);
      final nc = <String, dynamic>{};
      for (final k in progressMap.keys) {
        if (k.startsWith('u') && k.contains('_n')) nc[k] = progressMap[k];
      }
      _cache[_cacheKey]  = nc;
      _cacheTs[_cacheKey] = DateTime.now();
      if (mounted) setState(() { _nodeCompleted = nc; _loadingProgress = false; _bgRefreshing = false; });
    } catch (_) {
      if (mounted) setState(() { _loadingProgress = false; _bgRefreshing = false; });
    }
  }

  @override
  void dispose() { _pulseCtrl.dispose(); _floatCtrl.dispose(); super.dispose(); }

  // ── Navegación ────────────────────────────────────────────────────────────

  void _onNodeTap(int idx) {
    if (idx >= _nodes.length) return;
    final unlocked = idx <= _completedNodes;
    if (!unlocked) { _showLockedSnack(idx); return; }
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
      builder: (_) => _NodeDetailSheet(
        node: _nodes[idx], nodeIdx: idx, unitDef: widget.unitDef,
        completedNodes: _completedNodes, totalNodes: _totalNodes,
        onStart: () { Navigator.pop(context); _launchNode(_nodes[idx], idx); },
      ),
    );
  }

  void _showLockedSnack(int idx) {
    final prev = idx > 0 ? _nodes[idx - 1].title : 'el nodo anterior';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Image.asset('assets/images/pug_pose3.png', height: 32,
            errorBuilder: (_, _, _) => const Text('🐾')),
        const SizedBox(width: 10),
        Expanded(child: Text('Completa "$prev" primero.',
            style: const TextStyle(fontSize: 13))),
      ]),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
  }

  void _launchNode(_NodeDef node, int nodeIdx) {
    final topics = kUnitTopics[widget.unitDef.index] ?? [];
    if (topics.isEmpty) return;
    final topic  = topics[node.topicIdx];
    Future<void> afterReturn(_) => _loadNodeProgress(forceRefresh: true);

    switch (node.kind) {
      case _NodeKind.theory:
        Navigator.push(context, MaterialPageRoute(builder: (_) => TheoryLessonScreen(
          unitDef: widget.unitDef, nodeIdx: nodeIdx, topicIdx: node.topicIdx,
          topicName: topic.name, groupId: widget.groupId, studentUid: widget.studentUid,
        ))).then(afterReturn);

      case _NodeKind.theoryEx:
        Navigator.push(context, MaterialPageRoute(builder: (_) => ExercisePlayerScreen(
          unitDef: widget.unitDef, nodeTitle: node.title,
          nodeType: 'theory_ex|${topic.theoreticalTopics.join(',')}',
          nodeIdx: nodeIdx, groupId: widget.groupId, studentUid: widget.studentUid,
        ))).then(afterReturn);

      case _NodeKind.practicalEx:
        Navigator.push(context, MaterialPageRoute(builder: (_) => ExercisePlayerScreen(
          unitDef: widget.unitDef, nodeTitle: node.title,
          nodeType: 'practical_ex|${topic.practicalTopics.join(',')}',
          nodeIdx: nodeIdx, groupId: widget.groupId, studentUid: widget.studentUid,
        ))).then(afterReturn);

      case _NodeKind.miniExam:
        final all = [...topic.theoreticalTopics, ...topic.practicalTopics].join(',');
        Navigator.push(context, MaterialPageRoute(builder: (_) => ExercisePlayerScreen(
          unitDef: widget.unitDef, nodeTitle: node.title, nodeType: 'mini_exam|$all',
          nodeIdx: nodeIdx, groupId: widget.groupId, studentUid: widget.studentUid,
        ))).then(afterReturn);
    }
  }

  // ── Build principal ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final color = widget.unitDef.color;
    return Scaffold(
      backgroundColor: _darkMode ? const Color(0xFF080618) : const Color(0xFFF0F7FF),
      body: Stack(children: [
        _darkMode ? _DarkBg(color: color) : _LightBg(color: color),
        SafeArea(child: Column(children: [
          _buildAppBar(color),
          _buildProgressBanner(color),
          // Barra de refresco background (sin bloquear UI)
          if (_bgRefreshing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation(color.withValues(alpha: 0.5)),
                ),
              ),
            ),
          const SizedBox(height: 4),
          Expanded(
            child: _loadingProgress
                ? Center(child: CircularProgressIndicator(color: color, strokeWidth: 2.5))
                : widget.unitDef.index < 0
                    ? _buildUnit0Screen(color)
                    : _buildPath(color),
          ),
        ])),
      ]),
    );
  }

  // ── App bar ───────────────────────────────────────────────────────────────

  Widget _buildAppBar(Color color) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Row(children: [
      _Pill(dark: _darkMode, onTap: () => Navigator.pop(context),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.arrow_back_ios_new_rounded, size: 13,
              color: _darkMode ? Colors.white60 : Colors.black45),
          const SizedBox(width: 4),
          Text('Volver', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
              color: _darkMode ? Colors.white60 : Colors.black45)),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('UNIDAD ${widget.unitDef.unitNum}',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                letterSpacing: 1.2, color: color)),
        Text(widget.unitDef.title,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900,
                color: _darkMode ? Colors.white : const Color(0xFF1A1A2E)),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ])),
      _Pill(dark: _darkMode, onTap: () => setState(() => _darkMode = !_darkMode),
        child: Text(_darkMode ? '☀️' : '🌙', style: const TextStyle(fontSize: 17)),
      ),
    ]),
  );

  // ── Banner de progreso ─────────────────────────────────────────────────────

  Widget _buildProgressBanner(Color color) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.15)!],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(children: [
        AnimatedBuilder(
          animation: _float,
          builder: (_, child) =>
              Transform.translate(offset: Offset(0, _float.value * 0.4), child: child),
          child: Image.asset('assets/images/pug_pose4.png', height: 48,
              errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 32))),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('$_completedNodes/$_totalNodes nodos',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20)),
              child: Text('${((_completedNodes / _totalNodes) * 100).toInt()}%',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _completedNodes / _totalNodes,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
              minHeight: 7,
            ),
          ),
        ])),
      ]),
    ),
  );

  // ── Ruta de nodos ─────────────────────────────────────────────────────────

  // ── Pantalla especial para Unidad 0 (botón directo a ejercicios) ─────────
  Widget _buildUnit0Screen(Color color) {
    final isDone = _completedNodes >= 1;
    return Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: _floatCtrl,
          builder: (_, child) => Transform.translate(
              offset: Offset(0, _float.value), child: child),
          child: Container(
            width: 110, height: 110,
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: isDone ? color : Colors.white.withValues(alpha: 0.15),
              boxShadow: [BoxShadow(color: color.withValues(alpha: isDone ? 0.5 : 0.2),
                  blurRadius: 24, spreadRadius: 4)]),
            child: Center(child: isDone
                ? const Text('🏆', style: TextStyle(fontSize: 48))
                : Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 48)),
          ),
        ),
        const SizedBox(height: 28),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25),
                  blurRadius: 16, offset: const Offset(0, 6))]),
          child: Column(children: [
            Text(isDone ? '✅ ¡Completado!' : '🚀 Bienvenido',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 8),
            Text(
              isDone
                  ? '¡Completaste la Unidad 0! Ahora prueba las unidades de tu curso.'
                  : 'Esta unidad tiene un banco de 60 preguntas de introducción. Cada sesión selecciona 10 distintas. ¡No necesitas conocimientos previos!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF475569), height: 1.5),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _introStat('Preguntas', '10', Icons.quiz_rounded, color),
              _introStat('Tipo', 'Múltiple', Icons.check_box_rounded, const Color(0xFF0EA5E9)),
              _introStat('Estado', isDone ? 'Hecho ✓' : 'Pendiente',
                  Icons.flag_rounded, isDone ? const Color(0xFF22C55E) : const Color(0xFFF59E0B)),
            ]),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _launchUnit0,
              icon: Icon(isDone ? Icons.refresh_rounded : Icons.play_arrow_rounded, size: 20),
              label: Text(isDone ? 'Repetir' : '¡Comenzar ahora!',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: color, foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
            ),
          ]),
        ),
      ]),
    ));
  }

  void _launchUnit0() {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ExercisePlayerScreen(
        unitDef:    widget.unitDef,
        nodeTitle:  'Unidad 0: Fundamentos',
        nodeType:   'intro_ex',
        nodeIdx:    0,
        groupId:    widget.groupId,
        studentUid: widget.studentUid,
      ),
    )).then((_) => _loadNodeProgress(forceRefresh: true));
  }

  // Helper inline para los stats de Unit 0 (evita clase top-level no usada)
  Widget _introStat(String label, String value, IconData icon, Color color) =>
    Column(children: [
      Container(width: 44, height: 44,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Center(child: Icon(icon, color: color, size: 22))),
      const SizedBox(height: 5),
      Text(value, textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
    ]);

  Widget _buildPath(Color color) {
    final topics = kUnitTopics[widget.unitDef.index] ?? [];
    if (topics.isEmpty) {
      return Center(child: Text('Sin contenido aún',
          style: TextStyle(color: _darkMode ? Colors.white38 : Colors.black38)));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 100),
      itemCount: topics.length,
      itemBuilder: (_, ti) {
        final topic   = topics[ti];
        final baseIdx = ti * 4;
        final done    = List.generate(4, (o) {
          final ni = baseIdx + o;
          return ni < _nodes.length &&
              (_nodeCompleted['u${widget.unitDef.index}_n$ni'] == true);
        }).where((b) => b).length;

        return Column(children: [
          _buildSectionCard(ti, topic, color, done),
          ...List.generate(4, (offset) {
            final ni = baseIdx + offset;
            if (ni >= _nodes.length) return const SizedBox.shrink();
            final isLast = offset == 3 && ti == topics.length - 1;
            return Column(children: [
              _buildNode(_nodes[ni], ni, offset, color),
              if (!isLast) _buildConnector(offset, (offset + 1) % 4, color, ni),
            ]);
          }),
          const SizedBox(height: 8),
        ]);
      },
    );
  }

  // ── Card de sección ───────────────────────────────────────────────────────

  Widget _buildSectionCard(int ti, UnitTopicDef topic, Color color, int done) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      decoration: BoxDecoration(
        color: _darkMode
            ? Color.lerp(const Color(0xFF14112E), color, 0.12)
            : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: _darkMode ? 0.25 : 0.12),
              blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(children: [
              // Número en círculo de gradiente
              Container(
                width: 42, height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.2)!],
                      begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 3))],
                ),
                child: Center(child: Text('${ti + 1}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SECCIÓN ${ti + 1}',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                        letterSpacing: 1.1, color: color)),
                const SizedBox(height: 2),
                Text(topic.name,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                        color: _darkMode ? Colors.white : const Color(0xFF1A1A2E)),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              if (done > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: done == 4
                        ? const Color(0xFF22C55E).withValues(alpha: 0.12)
                        : color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: done == 4
                          ? const Color(0xFF22C55E).withValues(alpha: 0.3)
                          : color.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (done == 4)
                      const Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF22C55E)),
                    if (done == 4) const SizedBox(width: 4),
                    Text('$done/4',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
                            color: done == 4 ? const Color(0xFF22C55E) : color)),
                  ]),
                ),
            ]),
          ),
          // Barra de progreso de sección
          Container(
            height: 3,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.4)],
                  stops: [done / 4, done / 4]),
              color: color.withValues(alpha: 0.1),
            ),
            child: LinearProgressIndicator(
              value: done / 4,
              backgroundColor: color.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 3,
            ),
          ),
        ]),
      ),
    );
  }

  // ── Nodo individual ───────────────────────────────────────────────────────

  Widget _buildNode(_NodeDef node, int ni, int offset, Color color) {
    final isCompleted = _nodeCompleted['u${widget.unitDef.index}_n$ni'] == true;
    final isCurrent   = ni == _currentNode && _completedNodes < _totalNodes;
    final isLocked    = ni > _completedNodes;
    final isTrophy    = offset == 3;

    // Colores según estado
    final Color fill, ring, shadow;
    if (isCompleted) {
      fill = const Color(0xFF22C55E); ring = const Color(0xFF15803D);
      shadow = const Color(0xFF15803D);
    } else if (isLocked) {
      fill = _darkMode ? const Color(0xFF1C1940) : const Color(0xFFEBEFF8);
      ring = _darkMode ? const Color(0xFF282550) : const Color(0xFFCBD5E1);
      shadow = Colors.transparent;
    } else {
      fill = color; ring = Color.lerp(color, Colors.black, 0.25)!;
      shadow = color;
    }

    final nodeSize = isTrophy ? 76.0 : 68.0;
    final xFrac    = _kXAligns[offset];
    final xAlign   = xFrac * 2 - 1;

    // ── Círculo base ──────────────────────────────────────────────────────
    Widget circle = Container(
      width: nodeSize, height: nodeSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle, color: fill,
        border: Border.all(color: ring, width: 4),
        boxShadow: isLocked ? null : [
          BoxShadow(color: ring, offset: const Offset(0, 5), blurRadius: 0),
          BoxShadow(color: shadow.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 8)),
        ],
      ),
      child: Center(
        child: isCompleted
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 34)
            : isLocked
                ? Icon(Icons.lock_rounded, size: 26,
                      color: _darkMode ? Colors.white.withValues(alpha: 0.2) : const Color(0xFFAAB4C8))
                : isTrophy
                    ? const Text('🏆', style: TextStyle(fontSize: 30))
                    : Icon(node.icon, color: Colors.white, size: 30),
      ),
    );

    // ── Anillo pulsante + mascota para nodo actual ─────────────────────
    if (isCurrent) {
      circle = AnimatedBuilder(
        animation: _pulse,
        builder: (_, child) => Transform.scale(scale: _pulse.value, child: child),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          // Anillo exterior con glow
          Container(
            width: nodeSize + 24, height: nodeSize + 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.4), width: 2.5),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 22, spreadRadius: 5)],
            ),
          ),
          circle,
        ]),
      );

      final mascotLeft = xFrac >= 0.5; // mascota a la izquierda si nodo está a la derecha
      circle = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        circle,
        Positioned(
          left:  mascotLeft ? -62 : null,
          right: mascotLeft ? null : -62,
          top: -8,
          child: AnimatedBuilder(
            animation: _float,
            builder: (_, child) =>
                Transform.translate(offset: Offset(0, _float.value), child: child),
            child: Image.asset(
              _kPugPoses[node.kind] ?? 'assets/images/pug_pose4.png',
              height: 50,
              errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 26)),
            ),
          ),
        ),
      ]);
    }

    // ── XP badge para nodos activos no completados ────────────────────
    Widget nodeWithBadge = circle;
    if (!isLocked && !isCompleted) {
      nodeWithBadge = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        circle,
        Positioned(
          top: -12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.amber.shade600,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.45), blurRadius: 6)],
            ),
            child: Text('+${node.xpReward} XP',
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ),
      ]);
    }

    return SizedBox(
      height: 136,
      child: Align(
        alignment: Alignment(xAlign, 0),
        child: GestureDetector(
          onTap: () => _onNodeTap(ni),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            nodeWithBadge,
            const SizedBox(height: 7),
            // Estrellas
            if (!isLocked)
              Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i) {
                final filled = isCompleted ? 3 : (isCurrent ? 1 : 0);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Icon(
                    i < filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i < filled
                        ? Colors.amber.shade500
                        : (_darkMode ? Colors.white.withValues(alpha: 0.2) : Colors.black12),
                    size: 13,
                  ),
                );
              })),
            const SizedBox(height: 3),
            // Label
            Text(_nodeLabel(node.kind), style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6,
              color: isLocked
                  ? (_darkMode ? Colors.white.withValues(alpha: 0.18) : Colors.black26)
                  : (_darkMode ? Colors.white60 : const Color(0xFF475569)),
            )),
          ]),
        ),
      ),
    );
  }

  String _nodeLabel(_NodeKind k) {
    switch (k) {
      case _NodeKind.theory:      return 'LECCIÓN';
      case _NodeKind.theoryEx:    return 'CONCEPTOS';
      case _NodeKind.practicalEx: return 'PRÁCTICA';
      case _NodeKind.miniExam:    return 'EXAMEN';
    }
  }

  // ── Conector ──────────────────────────────────────────────────────────────

  Widget _buildConnector(int fromOff, int toOff, Color color, int fromNi) {
    final done = _nodeCompleted['u${widget.unitDef.index}_n$fromNi'] == true;
    return SizedBox(
      width: double.infinity, height: 38,
      child: CustomPaint(
        painter: _ConnectorPainter(
          fromX:  _kXAligns[fromOff],
          toX:    _kXAligns[toOff % 4],
          color:  done ? const Color(0xFF22C55E) : color,
          dotted: !done,
          isDark: _darkMode,
        ),
      ),
    );
  }
}

// ─── Widgets auxiliares ───────────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool dark;
  const _Pill({required this.child, required this.onTap, required this.dark});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.09) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: dark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 6, offset: const Offset(0, 2))],
        border: Border.all(color: dark ? Colors.white.withValues(alpha: 0.13) : Colors.transparent),
      ),
      child: child,
    ),
  );
}

// ─── Conector painter ─────────────────────────────────────────────────────────

class _ConnectorPainter extends CustomPainter {
  final double fromX, toX;
  final Color color;
  final bool dotted, isDark;
  const _ConnectorPainter({
    required this.fromX, required this.toX, required this.color,
    this.dotted = false, required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = fromX * size.width;
    final ex = toX   * size.width;
    final start = Offset(sx, 0);
    final end   = Offset(ex, size.height);

    final paint = Paint()..strokeCap = StrokeCap.round..style = PaintingStyle.stroke..strokeWidth = 3;

    if (dotted) {
      paint.color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.15);
      final dx = end.dx - start.dx, dy = end.dy - start.dy;
      final dist = math.sqrt(dx * dx + dy * dy);
      const d = 5.0, g = 5.0;
      for (int i = 0; i < (dist / (d + g)).floor(); i++) {
        final t1 = (i * (d + g)) / dist;
        final t2 = ((i * (d + g)) + d) / dist;
        canvas.drawLine(
          Offset(start.dx + dx * t1, start.dy + dy * t1),
          Offset(start.dx + dx * t2.clamp(0, 1), start.dy + dy * t2.clamp(0, 1)),
          paint,
        );
      }
    } else {
      paint.shader = LinearGradient(
        colors: [color, color.withValues(alpha: 0.45)],
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
      ).createShader(Rect.fromPoints(start, end));
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(_ConnectorPainter o) =>
      o.fromX != fromX || o.toX != toX || o.color != color || o.dotted != dotted;
}

// ─── Fondos ───────────────────────────────────────────────────────────────────

class _LightBg extends StatelessWidget {
  final Color color;
  const _LightBg({required this.color});

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    return Stack(children: [
      // Gradiente cielo + tierra
      Container(decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFDCEEFF), Color(0xFFEEF6FF), Color(0xFFF6F0FF), Color(0xFFEFFAF0)],
        stops: [0.0, 0.32, 0.65, 1.0],
      ))),

      // Sol con halo
      Positioned(top: s.height * 0.03, right: s.width * 0.07,
        child: CustomPaint(painter: _SunPainterLightBg(), child: const SizedBox(width: 72, height: 72))),

      // Nubes en distintas profundidades
      Positioned(top: s.height * 0.03, left: -s.width * 0.04,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.44, opacity: 0.88),
            child: SizedBox(width: s.width * 0.44, height: s.width * 0.22))),
      Positioned(top: s.height * 0.10, right: -s.width * 0.04,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.37, opacity: 0.72),
            child: SizedBox(width: s.width * 0.37, height: s.width * 0.19))),
      Positioned(top: s.height * 0.22, left: s.width * 0.14,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.27, opacity: 0.52),
            child: SizedBox(width: s.width * 0.27, height: s.width * 0.14))),
      Positioned(top: s.height * 0.38, right: s.width * 0.04,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.30, opacity: 0.44),
            child: SizedBox(width: s.width * 0.30, height: s.width * 0.15))),
      Positioned(top: s.height * 0.53, left: -s.width * 0.03,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.24, opacity: 0.35),
            child: SizedBox(width: s.width * 0.24, height: s.width * 0.12))),
      Positioned(top: s.height * 0.68, right: s.width * 0.08,
        child: CustomPaint(painter: _CloudPainterLightBg(width: s.width * 0.22, opacity: 0.3),
            child: SizedBox(width: s.width * 0.22, height: s.width * 0.11))),

      // Orb de color del tema (sutil)
      Positioned(top: s.height * 0.10, left: -s.width * 0.18,
          child: _Orb(size: s.width * 0.5, color: color.withValues(alpha: 0.08))),
      Positioned(top: s.height * 0.50, right: -s.width * 0.15,
          child: _Orb(size: s.width * 0.42, color: color.withValues(alpha: 0.06))),

      // Moteado decorativo (como polvillo de luz)
      CustomPaint(painter: _DotGrid(color: color.withValues(alpha: 0.045)),
          child: const SizedBox.expand()),

      // Colinas onduladas en la base
      Positioned(bottom: 0, left: 0, right: 0,
        child: CustomPaint(painter: _NodeScreenHillsPainter(color: color),
            child: SizedBox(height: s.height * 0.20))),

      // Arbolitos decorativos
      Positioned(bottom: s.height * 0.16, left: s.width * 0.03,
        child: CustomPaint(painter: _MiniTreePainter(color: const Color(0xFF22C55E).withValues(alpha: 0.55)),
            child: const SizedBox(width: 26, height: 42))),
      Positioned(bottom: s.height * 0.18, left: s.width * 0.11,
        child: CustomPaint(painter: _MiniTreePainter(color: const Color(0xFF16A34A).withValues(alpha: 0.45)),
            child: const SizedBox(width: 20, height: 32))),
      Positioned(bottom: s.height * 0.15, right: s.width * 0.05,
        child: CustomPaint(painter: _MiniTreePainter(color: const Color(0xFF22C55E).withValues(alpha: 0.50)),
            child: const SizedBox(width: 28, height: 45))),
      Positioned(bottom: s.height * 0.17, right: s.width * 0.15,
        child: CustomPaint(painter: _MiniTreePainter(color: const Color(0xFF4ADE80).withValues(alpha: 0.38)),
            child: const SizedBox(width: 18, height: 28))),
    ]);
  }
}

// Painters específicos para el fondo claro de nodes screen

class _SunPainterLightBg extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r  = size.width / 2;
    canvas.drawCircle(Offset(cx, cy), r,
        Paint()..shader = RadialGradient(colors: [
          const Color(0xFFFDE68A).withValues(alpha: 0.45),
          const Color(0xFFF59E0B).withValues(alpha: 0.12),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)));
    canvas.drawCircle(Offset(cx, cy), r * 0.62,
        Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.65));
    canvas.drawCircle(Offset(cx, cy), r * 0.40,
        Paint()..color = const Color(0xFFF59E0B));
  }
  @override bool shouldRepaint(_) => false;
}

class _CloudPainterLightBg extends CustomPainter {
  final double width, opacity;
  const _CloudPainterLightBg({required this.width, required this.opacity});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: opacity);
    final r = size.height * 0.38;
    canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * 0.38, size.width, size.height * 0.62), Radius.circular(r)), paint);
    canvas.drawCircle(Offset(size.width * 0.22, size.height * 0.42), r * 1.1, paint);
    canvas.drawCircle(Offset(size.width * 0.48, size.height * 0.18), r * 1.4, paint);
    canvas.drawCircle(Offset(size.width * 0.75, size.height * 0.38), r * 1.0, paint);
  }
  @override bool shouldRepaint(_CloudPainterLightBg o) => o.opacity != opacity;
}

class _NodeScreenHillsPainter extends CustomPainter {
  final Color color;
  const _NodeScreenHillsPainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Path()
      ..moveTo(0, size.height)
      ..cubicTo(size.width * 0.15, size.height * 0.28, size.width * 0.38, size.height * 0.10, size.width * 0.52, size.height * 0.42)
      ..cubicTo(size.width * 0.68, size.height * 0.72, size.width * 0.84, size.height * 0.18, size.width, size.height * 0.48)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p1, Paint()..color = const Color(0xFFBBF7D0).withValues(alpha: 0.55));

    final p2 = Path()
      ..moveTo(0, size.height)
      ..cubicTo(size.width * 0.20, size.height * 0.50, size.width * 0.38, size.height * 0.30, size.width * 0.58, size.height * 0.58)
      ..cubicTo(size.width * 0.74, size.height * 0.80, size.width * 0.88, size.height * 0.38, size.width, size.height * 0.62)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p2, Paint()..color = const Color(0xFF86EFAC).withValues(alpha: 0.65));
  }
  @override bool shouldRepaint(_) => false;
}

class _MiniTreePainter extends CustomPainter {
  final Color color;
  const _MiniTreePainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.38, size.height * 0.70, size.width * 0.24, size.height * 0.30),
        const Radius.circular(2)), paint);
    canvas.drawCircle(Offset(size.width * 0.5, size.height * 0.42), size.width * 0.43, paint);
  }
  @override bool shouldRepaint(_) => false;
}

class _DarkBg extends StatelessWidget {
  final Color color;
  const _DarkBg({required this.color});

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    return Stack(children: [
      Container(decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF080618), Color(0xFF0F0B2A), Color(0xFF12093A)],
      ))),
      // Aurora superior
      Positioned(top: 0, left: 0, right: 0,
        child: Container(height: s.height * 0.32,
          decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.1), Colors.transparent],
          )),
        ),
      ),
      CustomPaint(painter: _StarField(), child: const SizedBox.expand()),
      Positioned(top: s.height * 0.08, left: -s.width * 0.18,
          child: _Orb(size: s.width * 0.55, color: color.withValues(alpha: 0.07))),
      Positioned(top: s.height * 0.48, right: -s.width * 0.15,
          child: _Orb(size: s.width * 0.45, color: const Color(0xFF8B5CF6).withValues(alpha: 0.08))),
      Positioned(bottom: s.height * 0.08, left: s.width * 0.1,
          child: _Orb(size: s.width * 0.38, color: const Color(0xFF0EA5E9).withValues(alpha: 0.07))),
      Positioned(bottom: 0, left: 0, right: 0,
        child: CustomPaint(
          painter: _Mountains(color: Colors.white.withValues(alpha: 0.04)),
          child: SizedBox(height: s.height * 0.14),
        ),
      ),
    ]);
  }
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  const _Orb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, Colors.transparent]),
    ),
  );
}

class _DotGrid extends CustomPainter {
  final Color color;
  const _DotGrid({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    const sp = 28.0;
    for (double x = sp; x < size.width; x += sp) {
      for (double y = sp; y < size.height; y += sp) {
        canvas.drawCircle(Offset(x, y), 1.4, p);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGrid o) => o.color != color;
}

class _StarField extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void drawStars(math.Random r, int count, double maxR, double minOp, double maxOp) {
      for (int i = 0; i < count; i++) {
        final x  = r.nextDouble() * size.width;
        final y  = r.nextDouble() * size.height;
        final ra = r.nextDouble() * maxR + 0.3;
        final op = r.nextDouble() * (maxOp - minOp) + minOp;
        canvas.drawCircle(Offset(x, y), ra, Paint()..color = Colors.white.withValues(alpha: op));
      }
    }

    drawStars(math.Random(42),  35, 1.8, 0.30, 0.70);
    drawStars(math.Random(17),  90, 0.8, 0.08, 0.28);

    // Destellos
    final sp = Paint()..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 1.0..strokeCap = StrokeCap.round;
    final r3 = math.Random(99);
    for (int i = 0; i < 9; i++) {
      final x = r3.nextDouble() * size.width;
      final y = r3.nextDouble() * size.height * 0.75;
      canvas.drawLine(Offset(x - 5, y), Offset(x + 5, y), sp);
      canvas.drawLine(Offset(x, y - 5), Offset(x, y + 5), sp);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _Mountains extends CustomPainter {
  final Color color;
  const _Mountains({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path  = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.65)
      ..lineTo(size.width * 0.10, size.height * 0.32)
      ..lineTo(size.width * 0.22, size.height * 0.58)
      ..lineTo(size.width * 0.34, size.height * 0.12)
      ..lineTo(size.width * 0.47, size.height * 0.48)
      ..lineTo(size.width * 0.57, size.height * 0.25)
      ..lineTo(size.width * 0.68, size.height * 0.54)
      ..lineTo(size.width * 0.80, size.height * 0.35)
      ..lineTo(size.width * 0.91, size.height * 0.60)
      ..lineTo(size.width,        size.height * 0.42)
      ..lineTo(size.width,        size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_) => false;
}

// ─── Bottom sheet ─────────────────────────────────────────────────────────────

class _NodeDetailSheet extends StatelessWidget {
  final _NodeDef node;
  final int nodeIdx, completedNodes, totalNodes;
  final UnitDef unitDef;
  final VoidCallback onStart;

  const _NodeDetailSheet({
    required this.node, required this.nodeIdx, required this.completedNodes,
    required this.totalNodes, required this.unitDef, required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final isCompleted = nodeIdx < completedNodes;
    final color       = unitDef.color;
    final pugPose     = _kPugPoses[node.kind] ?? 'assets/images/pug_pose4.png';
    final pugMsg      = _kPugMessages[node.kind] ?? '';

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 24)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 36, height: 4,
            decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        Image.asset(pugPose, height: 88,
            errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 56))),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
          child: Text(pugMsg, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 18),
        Text(node.title, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(node.subtitle, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _Stat('Nodo', '${nodeIdx + 1}/$totalNodes', Icons.route_rounded, color),
          _Stat('XP', '+${node.xpReward}', Icons.star_rounded, Colors.amber),
          _Stat('Estado', isCompleted ? 'Completo' : 'Pendiente',
              isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              isCompleted ? AppColors.success : AppColors.textSecondary),
        ]),
        const SizedBox(height: 22),
        ElevatedButton.icon(
          onPressed: onStart,
          icon: Icon(_kindIcon(node.kind), size: 18),
          label: Text(isCompleted ? 'Repetir' : _kindLabel(node.kind),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color, foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0,
          ),
        ),
        const SizedBox(height: 6),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      ]),
    );
  }

  IconData _kindIcon(_NodeKind k) {
    switch (k) {
      case _NodeKind.theory:      return Icons.auto_stories_rounded;
      case _NodeKind.theoryEx:    return Icons.quiz_rounded;
      case _NodeKind.practicalEx: return Icons.extension_rounded;
      case _NodeKind.miniExam:    return Icons.workspace_premium_rounded;
    }
  }
  String _kindLabel(_NodeKind k) {
    switch (k) {
      case _NodeKind.theory:      return 'Estudiar lección';
      case _NodeKind.theoryEx:    return 'Iniciar ejercicios';
      case _NodeKind.practicalEx: return 'Iniciar práctica';
      case _NodeKind.miniExam:    return 'Iniciar examen';
    }
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _Stat(this.label, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) => Column(children: [
    Container(width: 44, height: 44,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Center(child: Icon(icon, color: color, size: 22))),
    const SizedBox(height: 5),
    Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
    Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
  ]);
}