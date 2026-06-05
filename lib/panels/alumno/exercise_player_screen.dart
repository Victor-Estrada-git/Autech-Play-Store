import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/supabase_services.dart';
import '../../services/progress_service.dart';

import '../../theme.dart';
import '../../models/unit_models.dart';
import '../../widgets/streak_badge.dart';
import 'practical_exercises.dart';
import 'package:audioplayers/audioplayers.dart';
import 'unit_nodes_screen.dart';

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
  bool _darkMode = false;
  bool _loading = true;
  String _error = '';

  bool _showTutorial = false;
  int _tutorialStep = 0;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulse;

  GroupInfo _group = const GroupInfo();
  List<UnitDef> _allUnits = [];
  String? _studentUid;

  // ── Listener en tiempo real para cambios del profesor (Supabase) ────────

  List<UnitDef> get _enabledUnits =>
      _allUnits.where((u) => _group.enabledUnits.contains(u.index)).toList();

  @override
  void initState() {
    super.initState();
    _studentUid = SupabaseService.instance.currentUser?.id;
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.95, end: 1.05)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _loadData();
    _checkIfFirstVisit();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── Tutorial: solo una vez por UID ────────────────────────────────────

  Future<void> _checkIfFirstVisit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = SupabaseService.instance.currentUser?.id ?? '';
      final key = 'tutorial_seen_v2_$uid'; // v2 para no reusar claves viejas
      final seen = prefs.getBool(key) ?? false;
      if (!seen && mounted) {
        await Future.delayed(const Duration(milliseconds: 900));
        if (mounted) setState(() { _showTutorial = true; _tutorialStep = 0; });
      }
    } catch (_) {}
  }

  Future<void> _dismissTutorial() async {
    setState(() => _showTutorial = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = SupabaseService.instance.currentUser?.id ?? '';
      await prefs.setBool('tutorial_seen_v2_$uid', true);
    } catch (_) {}
  }

  // ── Carga inicial + suscripción a cambios del profesor ─────────────────

  Future<void> _loadData() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final fb  = SupabaseService.instance;
      final uid = _studentUid;
      if (uid == null) throw Exception('Sin sesión activa');

      // Modo standalone: cargar progreso de user_stats, grupo virtual
      final progressMap = await fb.getStudentUnitProgress(uid);

      const GroupInfo group = GroupInfo(
        groupId:      kStandaloneGroupId,
        groupName:    'Modo libre',
        enabledUnits: [0,1,2,3,4,5,6,7],
      );

      // 16 nodos por unidad (4 temas × 4 nodos cada uno)
      const totalNodes = 16;
      final units = _kAllUnitsDefs.asMap().entries.map((entry) {
        final i = entry.key;
        final d = entry.value;
        final nodesPassed = List.generate(totalNodes,
            (n) => progressMap['u${i}_n$n'] == true ? 1 : 0)
            .fold(0, (s, v) => s + v);
        return UnitDef(
          index:    i,
          unitNum:  d.unitNum,
          title:    d.title,
          subtitle: d.subtitle,
          icon:     d.icon,
          color:    d.color,
          progress: nodesPassed / totalNodes.toDouble(),
          streak:   nodesPassed,
        );
      }).toList();

      if (mounted) {
        setState(() {
          _group    = group;
          _allUnits = units;
          _loading  = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _changeGroup() async {} // no-op standalone




  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // ── Pantalla principal (SIN FloatingActionButton de prueba) ─────
        Scaffold(
          backgroundColor:
              _darkMode ? const Color(0xFF0A0520) : const Color(0xFF1E90FF),
          // Sin FAB — se eliminó el botón de "Prueba ejercicios"
          body: Stack(
            children: [
              _darkMode ? const _StarsBg() : const _SkyBg(),
              _buildContent(),
            ],
          ),
        ),
        // ── Tutorial overlay ────────────────────────────────────────────
        if (_showTutorial)
          _PugTutorialOverlay(
            step: _tutorialStep,
            onNext: () {
              if (_tutorialStep < _kTutorialSteps.length - 1) {
                setState(() => _tutorialStep++);
              } else {
                _dismissTutorial();
              }
            },
            onSkip: _dismissTutorial,
          ),
      ],
    );
  }

  Widget _buildContent() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Colors.white));

    if (_error.isNotEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, color: Colors.white60, size: 60),
        const SizedBox(height: 12),
        Text(_error, textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _loadData, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
      ]));
    }

    final enabledUnits = _enabledUnits;
    return SafeArea(
      child: Column(children: [
        _buildTopBar(),
        _buildGroupHeader(),
        Expanded(
          child: enabledUnits.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: enabledUnits.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _buildUnitCard(enabledUnits[i]),
                  ),
                ),
        ),
      ]),
    );
  }

  // ── Top bar SIN racha ────────────────────────────────────────────────────

  Widget _buildTopBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Row(children: [
      Expanded(
        child: Text(
          'Ruta de Aprendizaje',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16,
              shadows: [Shadow(color: Colors.black38, blurRadius: 4)]),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      // ── Racha eliminada ──────────────────────────────────────────────
      const SizedBox(width: 8),
      GestureDetector(
        onTap: () => setState(() => _darkMode = !_darkMode),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: Text(_darkMode ? '☀️' : '🌙', style: const TextStyle(fontSize: 16)),
        ),
      ),
    ]),
  );

  Widget _buildGroupHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        const Icon(Icons.group_rounded, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(
          '${_group.groupName} · ${_enabledUnits.length} unidades activas',
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        )),
        if (_group.groupCode != null)
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: _group.groupCode!));
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Código copiado'), duration: Duration(seconds: 1)));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
              child: Text(_group.groupCode!,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: _changeGroup,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 14),
              SizedBox(width: 4),
              Text('Cambiar', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ]),
    ),
  );



  Widget _buildUnitCard(UnitDef unit) {
    final pct = unit.progress;
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => UnitNodesScreen(
          unitDef: unit, darkMode: _darkMode,
          groupId: _group.groupId, studentUid: _studentUid,
        )),
      ).then((_) => _loadData()),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (_, child) {
          final isCurrent = _enabledUnits.indexOf(unit) == 0 && pct < 1.0;
          return Transform.scale(scale: isCurrent ? _pulse.value : 1.0, child: child);
        },
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: unit.color.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4))],
            border: Border.all(color: unit.color.withValues(alpha: 0.3), width: 2),
          ),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                  color: unit.color,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18))),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                  child: Icon(unit.icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('UNIDAD ${unit.unitNum}',
                      style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
                  Text(unit.title,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  Text(unit.subtitle,
                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ])),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                  child: SizedBox(width: 48, height: 48, child: Stack(alignment: Alignment.center, children: [
                    CircularProgressIndicator(
                      value: pct,
                      backgroundColor: Colors.white.withValues(alpha: 0.3),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                      strokeWidth: 4,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('${(pct * 100).toInt()}%',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ])),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(children: [
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    backgroundColor: unit.color.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation(unit.color),
                    minHeight: 6,
                  ),
                )),
                const SizedBox(width: 10),
                Text('${unit.streak}/16 nodos',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: unit.color)),
                const SizedBox(width: 10),
                Icon(Icons.chevron_right_rounded, color: unit.color, size: 20),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildEmptyState() => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
        child: const Icon(Icons.lock_clock_rounded, color: Colors.white, size: 56),
      ),
      const SizedBox(height: 16),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 32),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(20)),
        child: const Text(
          'Tu maestro aún no ha habilitado unidades.\n¡Pronto tendrás contenido para estudiar!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.4),
        ),
      ),
    ]),
  );
}

// ─── Tutorial ─────────────────────────────────────────────────────────────────

const _kTutorialSteps = [
  (pose: 'assets/images/pug_pose1.png',
   message: '¡Hola! Soy Byte, tu compañero de aprendizaje. 🐾\nTe voy a ayudar a convertirte en un experto en Teoría de la Computación. ¡Primero déjame darte un tour!',
   btnLabel: 'Siguiente'),
  (pose: 'assets/images/pug_pose4.png',
   message: 'Aquí puedes ver las unidades que tu maestro ha habilitado para ti. Cada tarjeta es un tema que estudiarás.',
   btnLabel: 'Siguiente'),
  (pose: 'assets/images/pug_pose3.png',
   message: 'Al tocar una unidad, verás su mapa de 5 nodos. Cada nodo es un tipo de ejercicio distinto. ¡Completa los nodos en orden!',
   btnLabel: 'Siguiente'),
  (pose: 'assets/images/pug_pose5.png',
   message: '¡El tercer nodo es especial! 🔥 Ahí construirás y completarás autómatas reales de forma interactiva.',
   btnLabel: 'Siguiente'),
  (pose: 'assets/images/pug_pose2.png',
   message: 'Necesitas al menos 70% de aciertos para superar cada nodo y desbloquear el siguiente. ¡Tú puedes! 🚀',
   btnLabel: '¡Vamos a empezar! 🚀'),
];

class _PugTutorialOverlay extends StatelessWidget {
  final int step;
  final VoidCallback onNext, onSkip;
  const _PugTutorialOverlay({required this.step, required this.onNext, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    final tutStep = _kTutorialSteps[step.clamp(0, _kTutorialSteps.length - 1)];
    final isLast = step >= _kTutorialSteps.length - 1;
    return Material(
      color: Colors.black.withValues(alpha: 0.7),
      child: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Image.asset(tutStep.pose, key: ValueKey(step), height: 180,
                errorBuilder: (_, _, _) => const Text('🐾', style: TextStyle(fontSize: 80))),
          ),
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(
                _kTutorialSteps.length, (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == step ? 20 : 6, height: 6,
                  decoration: BoxDecoration(
                    color: i == step ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              )),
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
                  child: Text(tutStep.message, key: ValueKey(step),
                      textAlign: TextAlign.center,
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
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary, foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text(tutStep.btnLabel),
                )),
              ]),
            ]),
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}



// ─── Fondos decorativos (usados por LearningPathScreen) ─────────────────────

class _SkyBg extends StatelessWidget {
  const _SkyBg();
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF1E90FF), Color(0xFF4FC3F7)],
    )),
  );
}

class _StarsBg extends StatelessWidget {
  const _StarsBg();
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF0A0520), Color(0xFF1A0A4A)],
    )),
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
// EXERCISE PLAYER — todos los tipos + carga local JSON (offline)
// ═══════════════════════════════════════════════════════════════════════════════

// ─────────────────────────────────────────────────────────────────────────────
// PARTE 2: ExercisePlayerScreen — todos los tipos de ejercicio
// Carga desde assets/exercises/ (offline).
// Agregar en pubspec.yaml:
//   flutter:
//     assets:
//       - assets/exercises/unit_01_exercises.json
//       - assets/exercises/unit_02_exercises.json
//       - assets/exercises/unit_03_exercises.json
//       - assets/exercises/unit_04_exercises.json
//       - assets/exercises/unit_05_exercises.json
//       - assets/exercises/unit_06_exercises.json
//       - assets/exercises/unit_07_exercises.json
//       - assets/exercises/unit_08_exercises.json
// ─────────────────────────────────────────────────────────────────────────────

// (imports ya declarados al inicio del archivo)

// ─── Modelo unificado de ejercicio ───────────────────────────────────────────

class _ExData {
  final String type;       // multipleChoice | trueOrFalse | multiSelect | flashcard
                           // fillBlank | matchPairs | dragSort | classify | sequence
  final String question;
  final String? explanation;
  final String? hint;
  final String category;   // theoretical | practical
  final String difficulty;

  // multipleChoice, trueOrFalse, multiSelect
  final List<String> options;

  // correctAnswer como string raw del JSON
  final String correctAnswer;

  // fillBlank: respuestas alternativas aceptadas
  final List<String> alternativeAnswers;

  // matchPairs: {"izquierda": "derecha"}
  final Map<String, String> pairs;

  // dragSort: ítems en orden original, correctAnswer = "1,2,0,3"
  final List<String> dragItems;

  // classify
  final List<String> categories;
  final List<({String text, String category})> classifyItems;

  // sequence: [{label, value}, ...]
  final List<({String label, String value})> steps;

  // flashcard: correctAnswer es la respuesta de la tarjeta

  const _ExData({
    required this.type,
    required this.question,
    this.explanation,
    this.hint,
    this.category  = 'theoretical',
    this.difficulty = 'medium',
    this.options    = const [],
    this.correctAnswer = '',
    this.alternativeAnswers = const [],
    this.pairs      = const {},
    this.dragItems  = const [],
    this.categories = const [],
    this.classifyItems = const [],
    this.steps      = const [],
  });

  factory _ExData.fromJson(Map<String, dynamic> j) {
    final type = j['type'] as String? ?? 'multipleChoice';

    List<String> opts = [];
    if (type == 'trueOrFalse') {
      opts = ['Verdadero', 'Falso'];
    } else if (j['options'] != null) {
      opts = (j['options'] as List).map((e) => e.toString()).toList();
      // Mezclar opciones para evitar memorización (SIEMPRE, no solo en unit 0)
      // La respuesta correcta se identifica por VALOR, no por índice
      // Fisher-Yates con semilla mixta (evita que siempre salga el mismo orden)
      final rng = math.Random(DateTime.now().microsecondsSinceEpoch ^ (j.hashCode & 0xFFFF));
      for (int i = opts.length - 1; i > 0; i--) {
        final j2 = rng.nextInt(i + 1);
        final tmp = opts[i]; opts[i] = opts[j2]; opts[j2] = tmp;
      }
    }

    Map<String, String> pairs = {};
    if (j['pairs'] is Map) {
      (j['pairs'] as Map).forEach((k, v) => pairs[k.toString()] = v.toString());
    }

    List<String> dragItems = [];
    if (j['dragItems'] is List) {
      dragItems = (j['dragItems'] as List).map((e) => e.toString()).toList();
    }

    List<String> categories = [];
    if (j['categories'] is List) {
      categories = (j['categories'] as List).map((e) => e.toString()).toList();
    }

    List<({String text, String category})> classifyItems = [];
    if (j['items'] is List) {
      classifyItems = (j['items'] as List)
          .map((e) => (text: e['text'].toString(), category: e['category'].toString()))
          .toList();
    }

    List<({String label, String value})> steps = [];
    if (j['steps'] is List) {
      steps = (j['steps'] as List)
          .map((e) => (label: e['label'].toString(), value: e['value'].toString()))
          .toList();
    }

    return _ExData(
      type:               type,
      question:           j['question']     as String? ?? '',
      explanation:        j['explanation']  as String?,
      hint:               j['hint']         as String?,
      category:           j['category']     as String? ?? 'theoretical',
      difficulty:         j['difficulty']   as String? ?? 'medium',
      options:            opts,
      correctAnswer:      j['correctAnswer']?.toString() ?? '',
      alternativeAnswers: j['alternativeAnswers'] is List
          ? (j['alternativeAnswers'] as List).map((e) => e.toString()).toList()
          : [],
      pairs:              pairs,
      dragItems:          dragItems,
      categories:         categories,
      classifyItems:      classifyItems,
      steps:              steps,
    );
  }

  // ── Helpers de validación ─────────────────────────────────────────────────

  /// multipleChoice / trueOrFalse: índice correcto
  int get mcCorrectIdx {
    if (type == 'trueOrFalse') {
      return correctAnswer.toLowerCase() == 'true' ? 0 : 1;
    }
    final i = options.indexOf(correctAnswer);
    return i >= 0 ? i : 0;
  }

  /// multiSelect: índices correctos
  Set<int> get msCorrectIndices {
    final correct = correctAnswer.split(',').map((s) => s.trim()).toSet();
    return options.asMap().entries
        .where((e) => correct.contains(e.value))
        .map((e) => e.key)
        .toSet();
  }

  /// fillBlank: normalizar y verificar respuesta
  bool checkFillBlank(String answer) {
    final norm = _norm(answer);
    if (norm == _norm(correctAnswer)) return true;
    return alternativeAnswers.any((a) => norm == _norm(a));
  }

  String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '').trim();

  /// dragSort: orden correcto como lista de índices
  List<int> get sortCorrectOrder {
    if (correctAnswer.isEmpty) return List.generate(dragItems.length, (i) => i);
    return correctAnswer.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
  }

  /// dragSort: verifica si un orden de índices es correcto
  bool checkDragSort(List<int> userOrder) {
    final correct = sortCorrectOrder;
    if (userOrder.length != correct.length) return false;
    for (int i = 0; i < correct.length; i++) {
      if (userOrder[i] != correct[i]) return false;
    }
    return true;
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class ExercisePlayerScreen extends StatefulWidget {
  final UnitDef unitDef;
  final String nodeTitle;
  final String nodeType; // 'theory_ex|...' | 'practical_ex|...' | 'mini_exam|...'
  final int nodeIdx;
  final String? groupId;
  final String? studentUid;

  const ExercisePlayerScreen({
    super.key,
    required this.unitDef,
    required this.nodeTitle,
    required this.nodeType,
    required this.nodeIdx,
    this.groupId,
    this.studentUid,
  });

  @override
  State<ExercisePlayerScreen> createState() => _ExercisePlayerScreenState();
}

class _ExercisePlayerScreenState extends State<ExercisePlayerScreen>
    with TickerProviderStateMixin {

  List<_ExData> _exercises = [];
  bool _loading = true;
  String _error = '';

  // ── Audio — precargado para eliminar retraso ────────────────────────────────
  // Lazy: se crea solo la primera vez que se reproduce un sonido
  // Evita el 'pop' de inicialización de SoundPool en Android (lowLatency).
  AudioPlayer? _player;

  int _currentIdx    = 0;
  bool _answered     = false;
  bool _finished     = false;
  int  _correctCount = 0;
  // ignore: unused_field
  bool _showReview   = false;

  // Historial de respuestas del último intento (para revisión)
  // Cada entrada: {question, userAnswer, correctAnswer, isCorrect, type}
  final List<Map<String, dynamic>> _answerHistory = [];

  // ── Último intento persistido en SharedPreferences ───────────────────────
  List<Map<String, dynamic>> _lastAttemptHistory = [];
  bool _showLastAttempt = false;

  // ── Clave única del nodo ─────────────────────────────────────────────────
  String get _nodeKey {
    final idx = widget.unitDef.index;
    return idx < 0 ? 'u_intro_n${widget.nodeIdx}' : 'u${idx}_n${widget.nodeIdx}';
  }

  // ── Flashcard flip controller (dedicated — avoids mirror bug) ─────────────
  late AnimationController _flipCtrl;
  late Animation<double> _flipAnim;

  // ── Estado por tipo ────────────────────────────────────────────────────────
  // MC / TF
  int? _selectedOption;

  // MultiSelect
  Set<int> _selectedOptions = {};

  // FillBlank / Sequence
  final _textCtrl = TextEditingController();
  final _textFocus = FocusNode();
  bool _fillCorrect = false;

  // Sequence: un controller por step
  List<TextEditingController> _stepControllers = [];
  List<bool> _stepCorrect = [];

  // Flashcard
  bool _flipped     = false;
  bool? _selfKnew;  // true = lo sabía

  // MatchPairs: pares seleccionados {leftIdx → rightIdx}
  int? _leftSelected;
  Map<int, int> _pairings = {}; // leftIdx → rightIdx (de la lista shuffled)
  List<String> _rightShuffled = [];

  // DragSort
  List<int> _currentOrder = []; // índices de dragItems en el orden actual

  // Classify: assignments[itemText] = categoryName
  Map<String, String> _assignments = {};
  String? _selectedItem; // item text being assigned

  late AnimationController _feedbackCtrl;
  late Animation<double>   _feedbackAnim;

  // ── Getters ────────────────────────────────────────────────────────────────
  String get _kind => widget.nodeType.split('|').first;
  int    get _total  => _exercises.length;
  double get _score  => _total == 0 ? 0 : _correctCount / _total;
  bool   get _passed => _score >= 0.7;

  @override
  void initState() {
    super.initState();
    _feedbackCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _flipCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _flipAnim = Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(parent: _flipCtrl, curve: Curves.easeInOutCubic));
    _feedbackAnim = CurvedAnimation(parent: _feedbackCtrl, curve: Curves.elasticOut);
    // Audio: baja latencia + precarga para evitar delay en primera reproducción
    // Audio se inicializa la primera vez que se reproduce (lazy)
    _loadLastAttemptData();
    _loadExercises();
  }

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    _flipCtrl.dispose();
    _textCtrl.dispose();
    _textFocus.dispose();
    for (final c in _stepControllers) { c.dispose(); }
    _player?.dispose();
    super.dispose();
  }

  // ── Persistencia: último intento ────────────────────────────────────────

  Future<void> _loadLastAttemptData() async {
    try {
      final uid   = widget.studentUid ?? 'anon';
      final prefs = await SharedPreferences.getInstance();
      final json  = prefs.getString('last_attempt_${uid}_$_nodeKey');
      if (json != null && mounted) {
        setState(() {
          _lastAttemptHistory = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveLastAttemptData() async {
    if (_answerHistory.isEmpty) return;
    try {
      final uid   = widget.studentUid ?? 'anon';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_attempt_${uid}_$_nodeKey', jsonEncode(_answerHistory));
    } catch (_) {}
  }

  // ── Carga desde assets JSON (offline) ────────────────────────────────────

  Future<void> _loadExercises() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final unitNum  = widget.unitDef.index + 1;
      final padded   = unitNum.toString().padLeft(2, '0');
      final path     = 'assets/exercises/unit_${padded}_exercises.json';

      final jsonStr  = await rootBundle.loadString(path);
      final decoded  = jsonDecode(jsonStr);
      final raw = decoded is List
          ? (decoded as List).cast<Map<String, dynamic>>()
          : (decoded is Map<String, dynamic>)
              ? ((decoded['exercises'] is List ? decoded['exercises'] : <dynamic>[]) as List)
                  .cast<Map<String, dynamic>>()
              : <Map<String, dynamic>>[];

      // Filtrar por categoría según tipo de nodo
      List<Map<String, dynamic>> filtered = raw;
      if (_kind == 'theory_ex') {
        filtered = raw.where((e) => e['category'] == 'theoretical').toList();
      } else if (_kind == 'practical_ex') {
        filtered = raw.where((e) => e['category'] == 'practical').toList();
      }
      // mini_exam: mezcla de todos

      // Semilla aleatoria diferente en cada intento
      filtered.shuffle(math.Random(DateTime.now().millisecondsSinceEpoch));
      final limit  = _kind == 'mini_exam' ? 5 : 10; // 10 por sesión; banco de 60+ da variedad
      final exList = filtered.take(limit).map(_ExData.fromJson).toList();

      if (mounted) setState(() { _exercises = exList; _loading = false; });
      _initExerciseState();
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  // ── Inicializar estado para el ejercicio actual ───────────────────────────

  void _initExerciseState() {
    if (_exercises.isEmpty) return;
    if (_currentIdx == 0) _answerHistory.clear(); // limpiar al comenzar nuevo intento
    final ex = _exercises[_currentIdx];

    _selectedOption  = null;
    _selectedOptions = {};
    _textCtrl.clear();
    _fillCorrect     = false;
    _flipped         = false;
    _selfKnew        = null;
    _flipCtrl.reset();
    _leftSelected    = null;
    _pairings        = {};
    _answered        = false;

    // MatchPairs: shuffle right column
    if (ex.type == 'matchPairs') {
      _rightShuffled = ex.pairs.values.toList()..shuffle();
    }

    // DragSort: shuffle order
    if (ex.type == 'dragSort') {
      _currentOrder = List.generate(ex.dragItems.length, (i) => i)..shuffle();
    }

    // Classify: clear assignments
    if (ex.type == 'classify') {
      _assignments  = {};
      _selectedItem = null;
    }

    // Sequence: create controllers
    if (ex.type == 'sequence') {
      for (final c in _stepControllers) { c.dispose(); }
      _stepControllers = List.generate(ex.steps.length, (_) => TextEditingController());
      _stepCorrect     = List.filled(ex.steps.length, false);
    }

    _feedbackCtrl.reset();
  }

  // ── Avanzar al siguiente ejercicio ───────────────────────────────────────



  // ── Reproducir sonido de resultado ──────────────────────────────────────────
  Future<void> _playResultSound({required bool passed}) async {
    try {
      // Inicializar el player la primera vez (evita pop de SoundPool en Android)
      _player ??= AudioPlayer();
      final soundFile = passed ? 'sounds/success.mp3' : 'sounds/fail.mp3';
      await _player!.stop();
      await _player!.play(AssetSource(soundFile));
    } catch (e) {
      debugPrint('[ExercisePlayer] sound error: $e');
    }
  }
void _next() {
    if (_currentIdx < _exercises.length - 1) {
      setState(() { _currentIdx++; });
      _initExerciseState();
    } else {
      _saveLastAttemptData(); // Persistir respuestas antes de mostrar resultados
      setState(() => _finished = true);
      
      // CAMBIADO: Invocamos al motor final extendido para que no se corte el audio
      _playFinalNodeSound(passed: _passed);  
      _saveProgress();
    }
  }
Future<void> _playFinalNodeSound({required bool passed}) async {
    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      if (passed) {
        // Reproduce el himno de éxito/desbloqueo de nodo de la ESCOM
        await _player!.play(AssetSource('sounds/medals/medal.mp3'));
      } else {
        // Mantiene el sonido de fallo general extendido
        await _player!.play(AssetSource('sounds/fail.mp3'));
      }
    } catch (e) {
      debugPrint('[AUTECH Sound Engine] Error en audio final del nodo: $e');
    }
  }
  void _markCorrect(bool correct, {String? userAnswer}) {
    if (correct) {
      _correctCount++;
      _playExerciseSound(passed: true); // 🔊 Sonido de acierto inmediato
      HapticFeedback.mediumImpact();    // ⚡ Vibración ligera de confirmación
    } else {
      _playExerciseSound(passed: false); // 🔊 Sonido roto/error inmediato
      _triggerStrongWrongHaptic();       // ⚡ Doble ráfaga háptica pesada
    }

    // Guardar historial de respuestas para revisión final
    if (_currentIdx < _exercises.length) {
      final ex = _exercises[_currentIdx];
      _answerHistory.add({
        'question':      ex.question,
        'correctAnswer': ex.correctAnswer,
        'userAnswer':    userAnswer ?? (correct ? '✅ Correcto' : '❌ Incorrecto'),
        'isCorrect':     correct,
        'type':          ex.type,
        'explanation':   ex.explanation ?? '',
      });
    }
    setState(() => _answered = true);
    _feedbackCtrl.forward(from: 0);
  }

  Future<void> _playExerciseSound({required bool passed}) async {
    try {
      _player ??= AudioPlayer();
      final soundFile = passed ? 'sounds/success.mp3' : 'sounds/fail.mp3';
      await _player!.stop();
      await _player!.setReleaseMode(ReleaseMode.stop);
      await _player!.play(AssetSource(soundFile));
      
      Future.delayed(const Duration(milliseconds: 550), () {
        if (mounted) _player?.stop();
      });
    } catch (e) {
      debugPrint('[AUTECH Sound Engine] Error en audio individual: $e');
    }
  }

  Future<void> _triggerStrongWrongHaptic() async {
    try {
      // Primer impacto pesado instantáneo
      await HapticFeedback.heavyImpact();
      // Retraso milimétrico para simular una ráfaga doble continua
      await Future.delayed(const Duration(milliseconds: 80));
      // Vibración extendida del sistema operativo
      await HapticFeedback.vibrate();
    } catch (_) {
      // Fail-safe si el dispositivo del alumno no tiene hardware háptico
    }
  }


  Future<void> _saveProgress() async {
    final uid     = widget.studentUid;
    final groupId = widget.groupId;
    if (uid == null || groupId == null) return;
    try {
      final unitIdx = widget.unitDef.index < 0 ? -1 : widget.unitDef.index;

      // 1. Guardar progreso — retorna la nueva racha de días
      final prevStreak = await _getPrevStreak(uid, groupId);
      final newStreak  = await SupabaseService.instance.saveNodeProgress(
        studentUid: uid, groupId: groupId,
        unitIdx: unitIdx, nodeIdx: widget.nodeIdx, pct: _score,
      );

      // 2. Mostrar animación si se alcanzó un hito de racha (10, 20, 30…)
      if (newStreak != null &&
          ProgressService.isMilestone(prevStreak, newStreak) &&
          mounted) {
        await StreakMilestoneOverlay.show(context, days: newStreak);
      }

      // 3. Registrar estadísticas del intento (acumulativo)
      await SupabaseService.instance.updateStudentStats(
        studentUid:    uid, groupId: groupId,
        exercisesDone: _total, correctCount: _correctCount,
        unitIdx: widget.unitDef.index, nodeIdx: widget.nodeIdx,
        score: (_score * 100).toInt(), passed: _passed,
      );
    } catch (e) {
      debugPrint('[ExercisePlayer] saveProgress error: $e');
    }
  }

  /// Lee la racha actual antes de guardar para detectar si hay un salto.
  Future<int> _getPrevStreak(String uid, String groupId) async {
    try {
      final d = await ProgressService.instance.getMemberData(uid);
      return d['racha_dias'] as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ── Build principal ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final color = widget.unitDef.color;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        // ── Fondo degradado personalizado por color de unidad ───────────────
        _ExerciseBg(color: color),
        SafeArea(
          child: _loading
              ? _buildLoading()
              : _error.isNotEmpty
                  ? _buildError()
                  : _exercises.isEmpty
                      ? _buildEmpty()
                      : _finished
                          ? _buildResults(color)
                          : _showReview
                              ? _buildReview(color)
                              : _buildExercise(color),
        ),
      ]),
    );
  }

  // ── Estados de carga / error / vacío ──────────────────────────────────────

  Widget _buildLoading() => const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    CircularProgressIndicator(color: Colors.white),
    SizedBox(height: 16),
    Text('Cargando ejercicios…', style: TextStyle(color: Colors.white, fontSize: 15)),
  ]));

  Widget _buildError() => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.cloud_off_outlined, color: Colors.white, size: 60),
      const SizedBox(height: 16),
      Text(_error, textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 13)),
      const SizedBox(height: 8),
      const Text('Asegúrate de tener los JSON en assets/exercises/',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 11)),
      const SizedBox(height: 16),
      ElevatedButton.icon(onPressed: _loadExercises,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white, foregroundColor: widget.unitDef.color)),
    ]),
  ));

  Widget _buildEmpty() => Center(child: Padding(
    padding: const EdgeInsets.all(32),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('🐶', style: TextStyle(fontSize: 70)),
      const SizedBox(height: 16),
      const Text('No hay ejercicios para este nodo.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
      const SizedBox(height: 24),
      ElevatedButton(onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white, foregroundColor: widget.unitDef.color),
          child: const Text('Volver')),
    ]),
  ));

  // ── Ejercicio activo ────────────────────────────────────────────────────────

  Widget _buildExercise(Color color) {
    final ex = _exercises[_currentIdx];
    return Column(children: [
      _buildHeader(color),
      Expanded(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(children: [
          _buildQuestionCard(ex, color),
          const SizedBox(height: 14),
          _buildExerciseBody(ex, color),
          if (_answered && ex.explanation != null) ...[
            const SizedBox(height: 12),
            ScaleTransition(scale: _feedbackAnim, child: _buildExplanation(ex, color)),
          ],
          const SizedBox(height: 80),
        ]),
      )),
      if (_shouldShowNextButton(ex)) _buildNextButton(color),
    ]);
  }

  bool _shouldShowNextButton(_ExData ex) {
    if (!_answered) return false;
    return true;
  }

  // ── Header ─────────────────────────────────────────────────────────────────

  Widget _buildHeader(Color color) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Row(children: [
      GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.nodeTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _total == 0 ? 0 : (_currentIdx + (_answered ? 1 : 0)) / _total,
            backgroundColor: Colors.white.withValues(alpha: 0.3),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
            minHeight: 5,
          ),
        ),
      ])),
      const SizedBox(width: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(10)),
        child: Text('$_correctCount/${_answered ? _currentIdx + 1 : _currentIdx}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
      ),
    ]),
  );

  // ── Tarjeta de pregunta ────────────────────────────────────────────────────

  Widget _buildQuestionCard(_ExData ex, Color color) {
    final typeLabel = _typeLabel(ex.type);
    final typeIcon  = _typeIcon(ex.type);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(typeIcon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(typeLabel, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)),
            ]),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
            child: Text('${_currentIdx + 1}/$_total',
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 12),
        Text(ex.question, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A2E), height: 1.45)),
        if (ex.hint != null && !_answered) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              const Text('💡', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Expanded(child: Text(_cleanHint(ex.hint!),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF92710A)))),
            ]),
          ),
        ],
      ]),
    );
  }

  String _cleanHint(String h) => h.replaceAll(RegExp(r'[🤖👽🐶💡]'), '').trim();

  // ── Cuerpo del ejercicio por tipo ─────────────────────────────────────────

  Widget _buildExerciseBody(_ExData ex, Color color) {
    switch (ex.type) {
      case 'multipleChoice': return _buildMC(ex, color);
      case 'trueOrFalse':    return _buildTF(ex, color);
      case 'multiSelect':    return _buildMS(ex, color);
      case 'flashcard':      return _buildFlashcard(ex, color);
      case 'fillBlank':      return _buildFillBlank(ex, color);
      case 'matchPairs':     return _buildMatchPairs(ex, color);
      case 'dragSort':       return _buildDragSort(ex, color);
      case 'classify':       return _buildClassify(ex, color);
      case 'sequence':       return _buildSequence(ex, color);
      case 'dragdrop':       return _buildDragDrop(ex, color);
      case 'matching':       return _buildMatching(ex, color);
      case 'sandbox':        return _buildSandbox(ex, color);
      default:               return _buildMC(ex, color);
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 1. MULTIPLE CHOICE
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildMC(_ExData ex, Color color) => Column(
    children: ex.options.asMap().entries.map((e) {
      final isCorrect  = e.key == ex.mcCorrectIdx;
      final isSelected = e.key == _selectedOption;
      return _OptionTile(
        label: ['A', 'B', 'C', 'D'][e.key],
        text: e.value,
        isCorrect: isCorrect,
        isSelected: isSelected,
        answered: _answered,
        color: color,
        onTap: _answered ? null : () {
          setState(() => _selectedOption = e.key);
          _markCorrect(e.key == ex.mcCorrectIdx, userAnswer: e.value);
        },
      );
    }).toList(),
  );

  // ──────────────────────────────────────────────────────────────────────────
  // 2. TRUE OR FALSE
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildTF(_ExData ex, Color color) => Row(children: [
    Expanded(child: _TFButton(
      label: '✓ Verdadero', idx: 0, correctIdx: ex.mcCorrectIdx,
      selected: _selectedOption, answered: _answered, color: const Color(0xFF22C55E),
      onTap: _answered ? null : () {
        setState(() => _selectedOption = 0);
        _markCorrect(0 == ex.mcCorrectIdx, userAnswer: 'Verdadero');
      },
    )),
    const SizedBox(width: 12),
    Expanded(child: _TFButton(
      label: '✗ Falso', idx: 1, correctIdx: ex.mcCorrectIdx,
      selected: _selectedOption, answered: _answered, color: const Color(0xFFEF4444),
      onTap: _answered ? null : () {
        setState(() => _selectedOption = 1);
        _markCorrect(1 == ex.mcCorrectIdx, userAnswer: 'Falso');
      },
    )),
  ]);

  // ──────────────────────────────────────────────────────────────────────────
  // 3. MULTI-SELECT
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildMS(_ExData ex, Color color) => Column(children: [
    ...ex.options.asMap().entries.map((e) {
      final isCorrect  = ex.msCorrectIndices.contains(e.key);
      final isSelected = _selectedOptions.contains(e.key);
      Color bg = Colors.white;
      Color border = Colors.white.withValues(alpha: 0.5);
      if (_answered) {
        if (isCorrect) { bg = const Color(0xFFDCFCE7); border = const Color(0xFF22C55E); }
        else if (isSelected) { bg = const Color(0xFFFEE2E2); border = const Color(0xFFEF4444); }
      } else if (isSelected) {
        bg = color.withValues(alpha: 0.12);
        border = color;
      }
      return GestureDetector(
        onTap: _answered ? null : () => setState(() {
          if (_selectedOptions.contains(e.key)) {
            _selectedOptions.remove(e.key);
          } else {
            _selectedOptions.add(e.key);
          }
        }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border, width: 1.5)),
          child: Row(children: [
            Container(
              width: 22, height: 22,
              decoration: BoxDecoration(
                color: isSelected ? (_answered ? (isCorrect ? const Color(0xFF22C55E) : const Color(0xFFEF4444)) : color) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: isSelected ? Colors.transparent : Colors.grey.shade300, width: 1.5),
              ),
              child: isSelected ? const Icon(Icons.check_rounded, color: Colors.white, size: 14) : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(e.value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
            if (_answered && isCorrect)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 18),
          ]),
        ),
      );
    }),
    if (!_answered)
      _ActionButton(
        label: 'Comprobar',
        color: color,
        disabled: _selectedOptions.isEmpty,
        onTap: () {
          final correct = _selectedOptions.length == ex.msCorrectIndices.length &&
              _selectedOptions.every(ex.msCorrectIndices.contains);
          final selectedText = _selectedOptions
              .map((i) => ex.options[i])
              .join(', ');
          _markCorrect(correct, userAnswer: selectedText.isNotEmpty ? selectedText : '(sin selección)');
        },
      ),
  ]);

  // ──────────────────────────────────────────────────────────────────────────
  // 4. FLASHCARD
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildFlashcard(_ExData ex, Color color) => Column(children: [
    GestureDetector(
      onTap: () {
        if (_answered) return;
        setState(() => _flipped = !_flipped);
        if (_flipped) {
          _flipCtrl.forward();
        } else {
          _flipCtrl.reverse();
        }
      },
      child: AnimatedBuilder(
        animation: _flipAnim,
        builder: (_, _) {
          // Ángulo de rotación 0→π
          final angle = _flipAnim.value * math.pi;
          // Cuándo mostrar el reverso (> 90°)
          final showBack = _flipAnim.value >= 0.5;
          // Counter-rotate el lado trasero para que no quede espejado
          final displayAngle = showBack ? angle - math.pi : angle;

          return Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(displayAngle),
            alignment: Alignment.center,
            child: showBack
                ? _FlashcardSide(text: ex.correctAnswer,
                    label: 'RESPUESTA', color: color, isBack: true)
                : _FlashcardSide(text: 'Toca para ver la respuesta',
                    label: 'TOCA LA TARJETA', color: color, isBack: false),
          );
        },
      ),
    ),
    const SizedBox(height: 16),
    if (_flipped && !_answered)
      Row(children: [
        Expanded(child: _ActionButton(
          label: '✗  No lo sabía',
          color: const Color(0xFFEF4444),
          onTap: () { setState(() => _selfKnew = false); _markCorrect(false); },
        )),
        const SizedBox(width: 10),
        Expanded(child: _ActionButton(
          label: '✓  Lo sabía',
          color: const Color(0xFF22C55E),
          onTap: () { setState(() => _selfKnew = true); _markCorrect(true); },
        )),
      ]),
    if (_answered && _selfKnew != null)
      Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _selfKnew!
                ? const Color(0xFF22C55E).withValues(alpha: 0.5)
                : const Color(0xFFEF4444).withValues(alpha: 0.5),
            width: 1.5,
          ),
          boxShadow: [BoxShadow(
            color: (_selfKnew! ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.2),
            blurRadius: 10, offset: const Offset(0, 3),
          )],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(_selfKnew! ? '🎉' : '💪', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(child: Text(
            _selfKnew! ? '¡Genial! Sigue así, vas muy bien.' : '¡Estudia este concepto! ¡Lo lograrás!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700,
              color: _selfKnew! ? const Color(0xFF166534) : const Color(0xFF991B1B),
            ),
          )),
        ]),
      ),
  ]);

  // ──────────────────────────────────────────────────────────────────────────
  // 5. FILL BLANK
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildFillBlank(_ExData ex, Color color) => Column(children: [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _answered
              ? (_fillCorrect ? const Color(0xFF22C55E) : const Color(0xFFEF4444))
              : color.withValues(alpha: 0.4),
          width: 2,
        ),
      ),
      child: Row(children: [
        Expanded(child: TextField(
          controller: _textCtrl,
          focusNode: _textFocus,
          readOnly: _answered,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: 'Escribe tu respuesta aquí…',
            hintStyle: TextStyle(color: Colors.grey.shade400),
            border: InputBorder.none,
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: _answered ? null : (_) => _submitFillBlank(ex),
        )),
        if (_answered)
          Icon(
            _fillCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: _fillCorrect ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
          ),
      ]),
    ),
    // Teclado de símbolos
    const SizedBox(height: 10),
    _SymbolKeyboard(
      onSymbol: _answered ? null : (s) {
        final sel = _textCtrl.selection;
        final text = _textCtrl.text;
        final newText = text.substring(0, sel.baseOffset.clamp(0, text.length)) +
            s + text.substring(sel.extentOffset.clamp(0, text.length));
        _textCtrl.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: sel.baseOffset.clamp(0, text.length) + s.length),
        );
        setState(() {});
      },
      onDelete: _answered ? null : () {
        final text = _textCtrl.text;
        if (text.isNotEmpty) {
          _textCtrl.text = text.substring(0, text.length - 1);
          _textCtrl.selection = TextSelection.collapsed(offset: _textCtrl.text.length);
          setState(() {});
        }
      },
    ),
    const SizedBox(height: 10),
    if (!_answered) _ActionButton(
      label: 'Comprobar',
      color: color,
      disabled: _textCtrl.text.trim().isEmpty,
      onTap: () => _submitFillBlank(ex),
    ),
    if (_answered && !_fillCorrect)
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Row(children: [
          const Text('✅', style: TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(child: Text('¡Sigue practicando para mejorar!',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF92400E)))),
        ]),
      ),
  ]);

  void _submitFillBlank(_ExData ex) {
    final input = _textCtrl.text.trim();
    final correct = ex.checkFillBlank(input);
    setState(() => _fillCorrect = correct);
    _markCorrect(correct, userAnswer: input.isNotEmpty ? input : '(vacío)');
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 6. MATCH PAIRS
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildMatchPairs(_ExData ex, Color color) {
    final leftItems  = ex.pairs.keys.toList();
    final allPaired  = _pairings.length == leftItems.length;

    return Column(children: [
      // Instrucción
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text('Toca un elemento izquierdo y luego el derecho que le corresponde.',
            style: TextStyle(fontSize: 12, color: Color(0xFF475569)), textAlign: TextAlign.center),
      ),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Columna izquierda
        Expanded(child: Column(children: leftItems.asMap().entries.map((e) {
          final li = e.key;
          final isPaired  = _pairings.containsKey(li);
          final isSelected = _leftSelected == li;
          Color bg = Colors.white;
          if (_answered) {
            final ri = _pairings[li];
            final correct = ri != null && _rightShuffled[ri] == ex.pairs[leftItems[li]];
            bg = correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
          } else if (isPaired) {
            bg = color.withValues(alpha: 0.12);
          } else if (isSelected) {
            bg = color.withValues(alpha: 0.2);
          }
          return GestureDetector(
            onTap: _answered ? null : () => setState(() {
              _leftSelected = isSelected ? null : li;
            }),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? color : (isPaired ? color.withValues(alpha: 0.5) : Colors.grey.shade200),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Text(e.value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center),
            ),
          );
        }).toList())),
        const SizedBox(width: 10),
        // Columna derecha
        Expanded(child: Column(children: _rightShuffled.asMap().entries.map((e) {
          final ri = e.key;
          final isPaired = _pairings.values.contains(ri);
          Color bg = Colors.white;
          if (_answered) {
            final li = _pairings.entries.firstWhere((p) => p.value == ri, orElse: () => const MapEntry(-1,-1)).key;
            if (li >= 0) {
              final correct = _rightShuffled[ri] == ex.pairs[leftItems[li]];
              bg = correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
            }
          } else if (isPaired) {
            bg = color.withValues(alpha: 0.12);
          }
          return GestureDetector(
            onTap: _answered || _leftSelected == null ? null : () {
              setState(() {
                // Si el right ya tiene un par, quitarlo
                _pairings.removeWhere((_, v) => v == ri);
                _pairings[_leftSelected!] = ri;
                _leftSelected = null;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isPaired ? color.withValues(alpha: 0.5) : Colors.grey.shade200),
              ),
              child: Text(e.value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center),
            ),
          );
        }).toList())),
      ]),
      if (!_answered && allPaired)
        _ActionButton(
          label: 'Comprobar',
          color: color,
          onTap: () {
            bool allCorrect = true;
            final leftList = ex.pairs.keys.toList();
            for (final entry in _pairings.entries) {
              if (_rightShuffled[entry.value] != ex.pairs[leftList[entry.key]]) {
                allCorrect = false;
                break;
              }
            }
            final summary = _pairings.entries.map((e) {
              final left  = leftList[e.key];
              final right = _rightShuffled[e.value];
              return '$left → $right';
            }).join('  |  ');
            _markCorrect(allCorrect, userAnswer: summary);
          },
        ),
    ]);
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 7. DRAG SORT (ReorderableListView)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildDragSort(_ExData ex, Color color) {
    return Column(children: [
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: const Text('Mantén presionado y arrastra para reordenar los elementos.',
            style: TextStyle(fontSize: 12, color: Color(0xFF475569)), textAlign: TextAlign.center),
      ),
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        onReorder: _answered ? (_, _) {} : (oldIdx, newIdx) {
          setState(() {
            if (newIdx > oldIdx) newIdx--;
            final item = _currentOrder.removeAt(oldIdx);
            _currentOrder.insert(newIdx, item);
          });
        },
        children: _currentOrder.asMap().entries.map((e) {
          final pos  = e.key;
          final origIdx = e.value;
          bool? correct;
          if (_answered) {
            correct = ex.sortCorrectOrder[pos] == origIdx;
          }
          return Container(
            key: ValueKey('drag_$origIdx'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _answered
                  ? (correct! ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2))
                  : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _answered
                    ? (correct! ? const Color(0xFF22C55E) : const Color(0xFFEF4444))
                    : Colors.grey.shade200,
              ),
            ),
            child: Row(children: [
              Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(child: Text('${pos + 1}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color))),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(ex.dragItems[origIdx],
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
              if (!_answered)
                Icon(Icons.drag_handle_rounded, color: Colors.grey.shade400, size: 20)
              else
                Icon(correct! ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                    size: 18),
            ]),
          );
        }).toList(),
      ),
      if (!_answered)
        _ActionButton(
          label: 'Comprobar orden',
          color: color,
          onTap: () {
          final orderedText = _currentOrder
              .asMap()
              .entries
              .map((e) => '${e.key + 1}. ${ex.dragItems[e.value]}')
              .join('  ·  ');
          _markCorrect(ex.checkDragSort(_currentOrder), userAnswer: orderedText);
        },
        ),
    ]);
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 8. CLASSIFY
  // ──────────────────────────────────────────────────────────────────────────

  // ══════════════════════════════════════════════════════════════════════════
  // CLASSIFY — Drag-and-drop con fallback táctil
  // ══════════════════════════════════════════════════════════════════════════

  Widget _buildClassify(_ExData ex, Color color) {
    final unassigned = ex.classifyItems
        .where((item) => !_assignments.containsKey(item.text))
        .toList();
    final allAssigned = _assignments.length == ex.classifyItems.length;
    final catColors = [color, const Color(0xFF0EA5E9), const Color(0xFFF59E0B),
                       const Color(0xFFEC4899), const Color(0xFF8B5CF6)];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Pool de elementos ────────────────────────────────────────────────
      if (!_answered) ...[
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.drag_indicator_rounded, size: 13, color: color),
              const SizedBox(width: 4),
              Text('ELEMENTOS', style: TextStyle(fontSize: 10,
                  fontWeight: FontWeight.w900, color: color, letterSpacing: 0.6)),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text('Arrastra o toca un elemento, luego toca la categoría',
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500))),
        ]),
        const SizedBox(height: 10),

        // Drop zone para devolver elementos al pool
        DragTarget<String>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (details) =>
              setState(() => _assignments.remove(details.data)),
          builder: (ctx, candidateData, _) {
            final hovering = candidateData.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: double.infinity,
              padding: EdgeInsets.all(hovering ? 14 : 10),
              decoration: BoxDecoration(
                color: hovering
                    ? color.withValues(alpha: 0.08)
                    : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: hovering ? color : Colors.grey.shade200,
                  width: hovering ? 2 : 1.5,
                ),
                boxShadow: hovering
                    ? [BoxShadow(color: color.withValues(alpha: 0.12),
                        blurRadius: 8, offset: const Offset(0, 2))]
                    : [],
              ),
              child: unassigned.isEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.check_circle_rounded, size: 16, color: color),
                        const SizedBox(width: 6),
                        Text('Todos clasificados',
                            style: TextStyle(fontSize: 12, color: color,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ))
                  : Wrap(spacing: 8, runSpacing: 8,
                      children: unassigned.map((item) {
                        final selected = _selectedItem == item.text;
                        return Draggable<String>(
                          data: item.text,
                          onDragStarted: () =>
                              setState(() => _selectedItem = null),
                          feedback: Material(
                            color: Colors.transparent,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [BoxShadow(
                                    color: color.withValues(alpha: 0.45),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4))],
                              ),
                              child: Text(item.text,
                                  style: const TextStyle(fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white)),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.25,
                            child: _clsItemChip(item.text, color, false),
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() =>
                                _selectedItem = selected ? null : item.text),
                            child: _clsItemChip(item.text, color, selected),
                          ),
                        );
                      }).toList()),
            );
          },
        ),
        const SizedBox(height: 18),

        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('CATEGORÍAS', style: TextStyle(fontSize: 10,
                fontWeight: FontWeight.w900, color: Colors.grey.shade500,
                letterSpacing: 0.6)),
          ),
        ]),
        const SizedBox(height: 8),
      ],

      if (_answered)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8)),
              child: Text('CLASIFICACIÓN', style: TextStyle(fontSize: 10,
                  fontWeight: FontWeight.w900, color: Colors.grey.shade500,
                  letterSpacing: 0.6)),
            ),
          ]),
        ),

      // ── Buckets de categorías ──────────────────────────────────────────────
      ...ex.categories.asMap().entries.map((entry) {
        final catIdx   = entry.key;
        final catName  = entry.value;
        final catColor = catColors[catIdx % catColors.length];
        final correct  = ex.classifyItems
            .where((i) => i.category == catName)
            .map((i) => i.text)
            .toSet();
        final assigned = _answered
            ? correct.toList()
            : ex.classifyItems
                .where((i) => _assignments[i.text] == catName)
                .map((i) => i.text)
                .toList();

        if (_answered) {
          // Mostrar también los mal clasificados
          final wrong = ex.classifyItems
              .where((i) => _assignments[i.text] == catName && i.category != catName)
              .map((i) => i.text)
              .toList();
          final allShown = [...correct, ...wrong];
          return _clsAnsweredBucket(catName, catColor, allShown, correct);
        }

        return DragTarget<String>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (details) {
            setState(() {
              _assignments[details.data] = catName;
              if (_selectedItem == details.data) _selectedItem = null;
            });
          },
          builder: (ctx, candidateData, _) {
            final hovering = candidateData.isNotEmpty;
            final tapActive = _selectedItem != null && !_answered;
            return GestureDetector(
              onTap: tapActive ? () {
                setState(() {
                  _assignments[_selectedItem!] = catName;
                  _selectedItem = null;
                });
              } : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.all(hovering ? 14 : 12),
                decoration: BoxDecoration(
                  color: hovering
                      ? catColor.withValues(alpha: 0.1)
                      : tapActive
                          ? catColor.withValues(alpha: 0.06)
                          : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: hovering
                        ? catColor
                        : tapActive
                            ? catColor.withValues(alpha: 0.5)
                            : catColor.withValues(alpha: 0.25),
                    width: hovering ? 2.5 : 1.5,
                  ),
                  boxShadow: hovering
                      ? [BoxShadow(color: catColor.withValues(alpha: 0.18),
                          blurRadius: 10, offset: const Offset(0, 3))]
                      : [BoxShadow(color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 4, offset: const Offset(0, 1))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: catColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(catName, style: TextStyle(fontSize: 12,
                          fontWeight: FontWeight.w800, color: catColor)),
                    ),
                    const Spacer(),
                    if (assigned.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('${assigned.length}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                                color: catColor)),
                      ),
                  ]),

                  if (assigned.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6,
                      children: assigned.map((text) => Draggable<String>(
                        data: text,
                        onDragStarted: () =>
                            setState(() => _assignments.remove(text)),
                        feedback: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: catColor,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [BoxShadow(
                                  color: catColor.withValues(alpha: 0.4),
                                  blurRadius: 8)],
                            ),
                            child: Text(text, style: const TextStyle(fontSize: 12,
                                fontWeight: FontWeight.w700, color: Colors.white)),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.25,
                          child: _clsAssignedChip(text, catColor, false, false),
                        ),
                        child: GestureDetector(
                          // Tap to return to pool
                          onTap: () =>
                              setState(() => _assignments.remove(text)),
                          child: _clsAssignedChip(text, catColor, false, false),
                        ),
                      )).toList()),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        Icon(
                          hovering
                              ? Icons.add_circle_rounded
                              : tapActive
                                  ? Icons.touch_app_rounded
                                  : Icons.drag_indicator_rounded,
                          size: 14,
                          color: catColor.withValues(
                              alpha: hovering || tapActive ? 0.85 : 0.35)),
                        const SizedBox(width: 4),
                        Text(
                          hovering ? '¡Suelta aquí!'
                              : tapActive ? '¡Toca para colocar!'
                              : 'Arrastra elementos aquí',
                          style: TextStyle(fontSize: 11,
                            fontWeight: hovering || tapActive
                                ? FontWeight.w700 : FontWeight.w400,
                            color: catColor.withValues(
                                alpha: hovering || tapActive ? 0.85 : 0.35)),
                        ),
                      ]),
                    ),
                ]),
              ),
            );
          },
        );
      }),

      if (!_answered && allAssigned) ...[
        const SizedBox(height: 4),
        _ActionButton(
          label: 'Comprobar',
          color: color,
          onTap: () {
            final allCorrect = ex.classifyItems
                .every((item) => _assignments[item.text] == item.category);
            final summary = ex.classifyItems
                .map((item) => '${item.text} → ${_assignments[item.text] ?? '?'}')
                .join('  |  ');
            _markCorrect(allCorrect, userAnswer: summary);
          },
        ),
      ],
    ]);
  }

  // ── Chip: elemento en el pool ──────────────────────────────────────────────
  Widget _clsItemChip(String text, Color color, bool selected) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: selected ? color : Colors.grey.shade300,
              width: selected ? 2 : 1.5),
          boxShadow: selected
              ? [BoxShadow(color: color.withValues(alpha: 0.3),
                  blurRadius: 10, offset: const Offset(0, 3))]
              : [BoxShadow(color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Text(text,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF1A1A2E))),
      );

  // ── Chip: elemento asignado a un bucket ───────────────────────────────────
  Widget _clsAssignedChip(
      String text, Color catColor, bool correct, bool answered) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: answered
              ? (correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2))
              : catColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: answered
                ? (correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444))
                : catColor.withValues(alpha: 0.35),
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (answered) ...[
            Icon(correct ? Icons.check_rounded : Icons.close_rounded,
                size: 12,
                color: correct ? const Color(0xFF166534) : const Color(0xFF991B1B)),
            const SizedBox(width: 4),
          ],
          Text(text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                  color: answered
                      ? (correct ? const Color(0xFF166534) : const Color(0xFF991B1B))
                      : catColor)),
        ]),
      );

  // ── Bucket en modo respuesta ───────────────────────────────────────────────
  Widget _clsAnsweredBucket(
      String catName, Color catColor, List<String> shown, Set<String> correct) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: catColor.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4, offset: const Offset(0, 1))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Container(
          decoration: BoxDecoration(
            color: catColor.withValues(alpha: 0.08),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Text(catName, style: TextStyle(fontSize: 13,
                fontWeight: FontWeight.w800, color: catColor)),
            const Spacer(),
            Text('${correct.length} elemento${correct.length != 1 ? 's' : ''}',
                style: TextStyle(fontSize: 11, color: catColor.withValues(alpha: 0.7))),
          ]),
        ),
        // Items
        Padding(
          padding: const EdgeInsets.all(12),
          child: shown.isEmpty
              ? Text('Sin elementos en esta categoría',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade400))
              : Wrap(spacing: 6, runSpacing: 6,
                  children: shown.map((text) =>
                      _clsAssignedChip(text, catColor,
                          correct.contains(text), true)).toList()),
        ),
      ]),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 9. SEQUENCE (paso a paso con teclado de símbolos)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildSequence(_ExData ex, Color color) {
    final allFilled = _stepControllers.every((c) => c.text.trim().isNotEmpty);

    return Column(children: [
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: const Text('Completa cada paso con el valor correcto.',
            style: TextStyle(fontSize: 12, color: Color(0xFF475569)), textAlign: TextAlign.center),
      ),
      ...ex.steps.asMap().entries.map((entry) {
        final si   = entry.key;
        final step = entry.value;
        final ctrl = _stepControllers[si];
        final isCorrect = _answered ? _stepCorrect[si] : null;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCorrect == null
                  ? Colors.grey.shade200
                  : (isCorrect ? const Color(0xFF22C55E) : const Color(0xFFEF4444)),
              width: 1.5,
            ),
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(step.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                  color: Color(0xFF334155))),
              const SizedBox(height: 6),
              TextField(
                controller: ctrl,
                readOnly: _answered,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color),
                decoration: InputDecoration(
                  hintText: '= ?',
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: color.withValues(alpha: 0.3))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: color)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: color.withValues(alpha: 0.2))),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ])),
            if (isCorrect != null) ...[
              const SizedBox(width: 10),
              Icon(isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: isCorrect ? const Color(0xFF22C55E) : const Color(0xFFEF4444), size: 22),
            ],
          ]),
        );
      }),
      const SizedBox(height: 8),
      // Teclado de símbolos (insertará en el último campo enfocado)
      _SymbolKeyboard(
        onSymbol: _answered ? null : (s) {
          // Insertar en el controller activo (el último, o usar un índice seleccionado)
          // Por simplicidad, buscamos el que tiene foco o usamos el último
          final active = _stepControllers.lastWhere(
              (c) => c.text.isNotEmpty || _stepControllers.indexOf(c) == _stepControllers.length - 1,
              orElse: () => _stepControllers.first);
          active.text += s;
          active.selection = TextSelection.collapsed(offset: active.text.length);
          setState(() {});
        },
        onDelete: _answered ? null : () {
          final active = _stepControllers.lastWhere(
              (c) => c.text.isNotEmpty,
              orElse: () => _stepControllers.last);
          if (active.text.isNotEmpty) {
            active.text = active.text.substring(0, active.text.length - 1);
            active.selection = TextSelection.collapsed(offset: active.text.length);
            setState(() {});
          }
        },
      ),
      const SizedBox(height: 10),
      if (!_answered && allFilled)
        _ActionButton(
          label: 'Comprobar pasos',
          color: color,
          onTap: () {
            int correct = 0;
            final steps = ex.steps;
            for (int i = 0; i < steps.length; i++) {
              final userVal = _stepControllers[i].text.trim().toLowerCase().replaceAll(' ', '');
              final corrVal = steps[i].value.trim().toLowerCase().replaceAll(' ', '');
              _stepCorrect[i] = userVal == corrVal;
              if (_stepCorrect[i]) correct++;
            }
            final allCorrect = correct == steps.length;
            final summary = steps.asMap().entries
                .map((e) => '${e.value.label} = ${_stepControllers[e.key].text.trim()}')
                .join('  |  ');
            _markCorrect(allCorrect, userAnswer: summary);
          },
        ),
      if (_answered)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Valores correctos:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF1E40AF))),
            const SizedBox(height: 6),
            ...ex.steps.map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('${s.label} = ${s.value}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF1E3A8A))),
            )),
          ]),
        ),
    ]);
  }

  // ── Explicación después de responder ──────────────────────────────────────

  Widget _buildExplanation(_ExData ex, Color color) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      const Icon(Icons.lightbulb_outline_rounded, color: Colors.amber, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(ex.explanation!,
          style: const TextStyle(fontSize: 13, color: Color(0xFF1E1E1E), height: 1.4))),
    ]),
  );

  // ── Botón siguiente ────────────────────────────────────────────────────────

  Widget _buildNextButton(Color color) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: ElevatedButton(
      onPressed: _next,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white, foregroundColor: color,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0,
      ),
      child: Text(
        _currentIdx < _exercises.length - 1 ? 'Siguiente  →' : 'Ver resultados',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
  );

  // ── Resultados ─────────────────────────────────────────────────────────────

  Widget _buildDragDrop(_ExData ex, Color color) {
    final items = ex.classifyItems
        .map((ci) => DragItem(text: ci.text, correctCategory: ci.category))
        .toList();
    return DragDropExerciseWidget(
      question:   ex.question,
      categories: ex.categories.isNotEmpty ? ex.categories : ['Grupo A', 'Grupo B'],
      items:      items,
      color:      color,
      onResult:   (ok) { if (!_answered) _markCorrect(ok, userAnswer: ok ? 'Completado correctamente ✓' : 'Intento incompleto'); },
    );
  }

  Widget _buildMatching(_ExData ex, Color color) {
    final pairs = ex.pairs.entries
        .map((e) => MatchPair(left: e.key, right: e.value))
        .toList();
    if (pairs.isEmpty) return _buildMC(ex, color);
    return MatchingExerciseWidget(
      question: ex.question,
      pairs:    pairs,
      color:    color,
      onResult: (ok) { if (!_answered) _markCorrect(ok, userAnswer: ok ? 'Emparejado correctamente ✓' : 'Emparejamiento incorrecto'); },
    );
  }

  Widget _buildSandbox(_ExData ex, Color color) {
    final accept = (ex.pairs['accept'] ?? '').split(',')
        .map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final reject = (ex.pairs['reject'] ?? '').split(',')
        .map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final alphabet = ex.categories.isNotEmpty ? ex.categories : ['a', 'b'];
    return AutomataSandboxWidget(
      exercise: SandboxExercise(
        question:    ex.question,
        description: ex.correctAnswer.isNotEmpty ? ex.correctAnswer
            : 'Construye un AFD para el lenguaje indicado.',
        alphabet:    alphabet,
        testAccept:  accept,
        testReject:  reject,
        hint:        ex.hint ?? 'Agrega estados tocando el canvas. Arrastra para moverlos.',
      ),
      color:    color,
      onResult: (ok) { if (!_answered) _markCorrect(ok, userAnswer: ok ? 'Autómata construido correctamente ✓' : 'Autómata incompleto'); },
    );
  }

  Widget _buildResults(Color color) {
    if (_showLastAttempt && _lastAttemptHistory.isNotEmpty) {
      return _buildHistoryReview(color);
    }
    final pct = (_score * 100).toInt();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_passed ? '🎉' : '😅', style: const TextStyle(fontSize: 60)),
            const SizedBox(height: 10),
            Text(_passed ? '¡Nodo completado! 🏆' : 'Casi lo logras…',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('$_correctCount de $_total respuestas correctas',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            // ── Círculo de puntuación ────────────────────────────────────
            SizedBox(
              width: 120, height: 120,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: _score,
                  backgroundColor: const Color(0xFFE5E7EB),
                  valueColor: AlwaysStoppedAnimation(
                      _passed ? const Color(0xFF22C55E) : const Color(0xFFEF4444)),
                  strokeWidth: 10,
                ),
                // FittedBox garantiza que "100%" nunca sobrepase el área interior
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: _passed
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Text(
              _passed ? '¡Excelente! Superaste el umbral del 70%.'
                      : 'Necesitas al menos 70% para aprobar.\n¡Inténtalo de nuevo!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            if (!_passed)
              ElevatedButton.icon(
                onPressed: () {
                  setState(() { _currentIdx = 0; _answered = false; _correctCount = 0; _finished = false; _showReview = false; });
                  _loadExercises();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Intentar de nuevo', style: TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              )
            else
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.check_rounded),
                label: const Text('¡Continuar!', style: TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            const SizedBox(height: 8),
            // Solo mostrar si hay al menos una respuesta correcta (sin contar flashcards)
            if (_answerHistory.any((h) =>
                (h['isCorrect'] as bool? ?? false) &&
                h['type'] != 'flashcard'))
              TextButton.icon(
                onPressed: () => setState(() => _showReview = true),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                label: const Text('Ver mis respuestas correctas'),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF22C55E)),
              ),
            // Revisión del último intento guardado
            if (_lastAttemptHistory.any((h) =>
                (h['isCorrect'] as bool? ?? false) &&
                h['type'] != 'flashcard'))
              TextButton.icon(
                onPressed: () => setState(() => _showLastAttempt = true),
                icon: const Icon(Icons.history_rounded, size: 16),
                label: const Text('Ver correctas del intento anterior'),
                style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
              ),
            const SizedBox(height: 4),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver al mapa')),
          ]),
        ),
      ),
    );
  }

  // ── Pantalla de revisión de respuestas ────────────────────────────────────

  Widget _buildReview(Color color) {
    // Solo correctas, sin flashcards
    final correct = _answerHistory
        .where((h) => (h['isCorrect'] as bool? ?? false) && h['type'] != 'flashcard')
        .toList();

    return Column(children: [
      // Header
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(children: [
          GestureDetector(
            onTap: () => setState(() => _showReview = false),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Respuestas correctas',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            Text('${correct.length} de $_total en este intento',
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
        ]),
      ),
      if (correct.isEmpty)
        Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.sentiment_neutral_rounded, color: Colors.white54, size: 48),
          const SizedBox(height: 12),
          const Text('No tuviste respuestas correctas\nen este intento.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ])))
      else
        Expanded(child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          itemCount: correct.length,
          itemBuilder: (_, i) => _correctAnswerCard(correct[i], i, color),
        )),
    ]);
  }

  // ── Helpers UI ─────────────────────────────────────────────────────────────

  String _typeLabel(String type) {
    const map = {
      'multipleChoice': 'Opción múltiple', 'trueOrFalse': 'Verdadero / Falso',
      'multiSelect': 'Selección múltiple', 'flashcard': 'Tarjeta de memoria',
      'fillBlank': 'Completar espacio', 'matchPairs': 'Relacionar pares',
      'dragSort': 'Ordenar elementos', 'classify': 'Clasificar',
      'sequence': 'Secuencia de pasos',
      'dragdrop': 'Arrastrar y soltar',
      'matching': 'Emparejar',
      'sandbox':  'Construye el autómata',
    };
    return map[type] ?? type;
  }

  IconData _typeIcon(String type) {
    const map = {
      'multipleChoice': Icons.radio_button_checked_rounded,
      'trueOrFalse':    Icons.balance_rounded,
      'multiSelect':    Icons.checklist_rounded,
      'flashcard':      Icons.style_rounded,
      'fillBlank':      Icons.edit_rounded,
      'matchPairs':     Icons.compare_arrows_rounded,
      'dragSort':        Icons.swap_vert_rounded,
      'classify':       Icons.category_rounded,
      'sequence':       Icons.format_list_numbered_rounded,
      'dragdrop':        Icons.drag_indicator_rounded,
      'matching':        Icons.compare_arrows_rounded,
      'sandbox':         Icons.construction_rounded,
    };
    return map[type] ?? Icons.quiz_rounded;
  }
  // ── Tarjeta compartida: respuesta correcta ───────────────────────────────

  Widget _correctAnswerCard(Map<String, dynamic> item, int displayIdx, Color color) {
    final userAns = item['userAnswer'] as String? ?? '';
    final explanation = item['explanation'] as String? ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF22C55E), width: 1.5),
        boxShadow: [BoxShadow(
            color: const Color(0xFF22C55E).withValues(alpha: 0.08),
            blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header de la tarjeta
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            color: Color(0xFFF0FDF4),
            borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
          ),
          child: Row(children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 16),
            const SizedBox(width: 6),
            Text('Pregunta ${displayIdx + 1}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                    color: Color(0xFF166534))),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('✅ Correcta',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                      color: Color(0xFF166534))),
            ),
          ]),
        ),
        // Cuerpo
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item['question'] as String? ?? '',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A2E))),
            if (userAns.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Tu respuesta:', style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w800,
                      color: Color(0xFF166534), letterSpacing: 0.4)),
                  const SizedBox(height: 4),
                  Text(userAns, style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600,
                      color: Color(0xFF15803D))),
                ]),
              ),
            ],
            if (explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(children: [
                  Icon(Icons.lightbulb_outline, color: color, size: 14),
                  const SizedBox(width: 6),
                  Expanded(child: Text(explanation,
                      style: TextStyle(fontSize: 11, color: color))),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  // ── Revisión del último intento guardado ─────────────────────────────────

  Widget _buildHistoryReview(Color color) {
    // Solo correctas, sin flashcards
    final correct = _lastAttemptHistory
        .where((h) => (h['isCorrect'] as bool? ?? false) && h['type'] != 'flashcard')
        .toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(children: [
          GestureDetector(
            onTap: () => setState(() => _showLastAttempt = false),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Correctas del intento anterior',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            Text('${correct.length} respuesta${correct.length != 1 ? 's' : ''} correcta${correct.length != 1 ? 's' : ''}',
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
        ]),
      ),
      if (correct.isEmpty)
        Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.sentiment_neutral_rounded, color: Colors.white54, size: 48),
          const SizedBox(height: 12),
          const Text('No hubo respuestas correctas\nen el intento anterior.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14)),
        ])))
      else
        Expanded(child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          itemCount: correct.length,
          itemBuilder: (_, i) => _correctAnswerCard(correct[i], i, color),
        )),
    ]);
  }

}

// ─── Widgets de opción (MC) ───────────────────────────────────────────────────

class _OptionTile extends StatelessWidget {
  final String label, text;
  final bool isCorrect, isSelected, answered;
  final Color color;
  final VoidCallback? onTap;

  const _OptionTile({
    required this.label, required this.text, required this.isCorrect,
    required this.isSelected, required this.answered, required this.color, this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color bg     = Colors.white;
    Color border = Colors.white.withValues(alpha: 0.5);
    Color txtColor = const Color(0xFF1E1E1E);
    Widget? trailing;

    if (answered) {
      if (isCorrect) {
        bg = const Color(0xFF22C55E); border = const Color(0xFF16A34A); txtColor = Colors.white;
        trailing = const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20);
      } else if (isSelected) {
        bg = const Color(0xFFEF4444); border = const Color(0xFFDC2626); txtColor = Colors.white;
        trailing = const Icon(Icons.cancel_rounded, color: Colors.white, size: 20);
      }
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.5)),
        child: Row(children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
              color: (answered && (isCorrect || isSelected))
                  ? Colors.white.withValues(alpha: 0.28)
                  : color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: Text(label,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: txtColor))),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: txtColor))),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ]),
      ),
    );
  }
}

// ─── Botón V/F ────────────────────────────────────────────────────────────────

class _TFButton extends StatelessWidget {
  final String label;
  final int idx, correctIdx;
  final int? selected;
  final bool answered;
  final Color color;
  final VoidCallback? onTap;

  const _TFButton({required this.label, required this.idx, required this.correctIdx,
    required this.selected, required this.answered, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isSelected = selected == idx;
    final isCorrect  = idx == correctIdx;
    Color bg = Colors.white;
    if (answered) {
      if (isCorrect) { bg = const Color(0xFF22C55E); }
      else if (isSelected) { bg = const Color(0xFFEF4444); }
    } else if (isSelected) {
      bg = color.withValues(alpha: 0.15);
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: isSelected ? color : Colors.white.withValues(alpha: 0.5), width: 2),
        ),
        child: Text(label, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                color: answered && (isCorrect || isSelected) ? Colors.white : const Color(0xFF1E1E1E))),
      ),
    );
  }
}

// ─── Botón de acción ──────────────────────────────────────────────────────────

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool disabled;

  const _ActionButton({required this.label, required this.color, this.onTap, this.disabled = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: ElevatedButton(
      onPressed: disabled ? null : onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: disabled ? Colors.grey.shade300 : color,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
    ),
  );
}

// ─── Flashcard side ───────────────────────────────────────────────────────────

// ─── Fondo degradado para ExercisePlayerScreen ───────────────────────────────
// Diseño original: gradiente oscuro-claro + formas geométricas + partículas.

class _ExerciseBg extends StatelessWidget {
  final Color color;
  const _ExerciseBg({required this.color});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // Color más oscuro para el degradado superior
    final darkColor  = Color.lerp(color, const Color(0xFF000000), 0.55)!;
    final midColor   = Color.lerp(color, const Color(0xFF000000), 0.30)!;
    final lightColor = Color.lerp(color, const Color(0xFF1A1A2E), 0.50)!;

    return Stack(children: [
      // ── Gradiente base ────────────────────────────────────────────────────
      Container(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [darkColor, midColor, lightColor],
        stops: const [0.0, 0.45, 1.0],
      ))),

      // ── Círculo grande decorativo (arriba-derecha) ────────────────────────
      Positioned(top: -size.width * 0.18, right: -size.width * 0.18,
        child: Container(
          width: size.width * 0.65, height: size.width * 0.65,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              Colors.white.withValues(alpha: 0.07),
              Colors.transparent,
            ]),
          ),
        ),
      ),

      // ── Círculo mediano (abajo-izquierda) ─────────────────────────────────
      Positioned(bottom: -size.width * 0.1, left: -size.width * 0.12,
        child: Container(
          width: size.width * 0.55, height: size.width * 0.55,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              Colors.white.withValues(alpha: 0.05),
              Colors.transparent,
            ]),
          ),
        ),
      ),

      // ── Líneas geométricas decorativas ────────────────────────────────────
      CustomPaint(
        painter: _BgGeoPainter(color: Colors.white.withValues(alpha: 0.06)),
        child: const SizedBox.expand(),
      ),

      // ── Partículas / puntos flotantes ─────────────────────────────────────
      CustomPaint(
        painter: _BgParticlesPainter(color: Colors.white.withValues(alpha: 0.12)),
        child: const SizedBox.expand(),
      ),

      // ── Panel inferior semitransparente (base de las tarjetas) ────────────
      Positioned(bottom: 0, left: 0, right: 0,
        child: Container(
          height: size.height * 0.62,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.25)],
            ),
          ),
        ),
      ),
    ]);
  }
}

class _BgGeoPainter extends CustomPainter {
  final Color color;
  const _BgGeoPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..strokeWidth = 1.0..style = PaintingStyle.stroke;

    // Líneas diagonales cruzadas
    canvas.drawLine(Offset(0, size.height * 0.25), Offset(size.width * 0.45, 0), paint);
    canvas.drawLine(Offset(size.width, size.height * 0.18), Offset(size.width * 0.55, 0), paint);
    canvas.drawLine(Offset(0, size.height * 0.70), Offset(size.width * 0.30, size.height), paint);
    canvas.drawLine(Offset(size.width, size.height * 0.55), Offset(size.width * 0.72, size.height), paint);

    // Arco decorativo (cuarto de círculo, esquina superior izquierda)
    final arcPaint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(0, 0), radius: size.width * 0.55),
      0, math.pi / 2, false, arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width, size.height), radius: size.width * 0.42),
      math.pi, math.pi / 2, false, arcPaint,
    );
  }

  @override bool shouldRepaint(_BgGeoPainter o) => o.color != color;
}

class _BgParticlesPainter extends CustomPainter {
  final Color color;
  const _BgParticlesPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(31);
    final paint = Paint()..color = color;
    for (int i = 0; i < 28; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height * 0.5; // Solo mitad superior
      final r = rng.nextDouble() * 2.2 + 0.5;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
    // Pequeños cuadrados
    final sqPaint = Paint()..color = color.withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 1.0;
    final rng2 = math.Random(77);
    for (int i = 0; i < 8; i++) {
      final x = rng2.nextDouble() * size.width;
      final y = rng2.nextDouble() * size.height * 0.45;
      final s = rng2.nextDouble() * 5 + 3;
      canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: s, height: s), sqPaint);
    }
  }

  @override bool shouldRepaint(_) => false;
}

class _FlashcardSide extends StatelessWidget {
  final String text, label;
  final Color color;
  final bool isBack;

  // ignore: unused_element_parameter
  const _FlashcardSide({super.key, required this.text, required this.label,
    required this.color, required this.isBack});

  @override
  Widget build(BuildContext context) {
    // Cara frontal: blanca. Cara trasera: siempre blanca con borde color.
    // (El fondo oscuro del ejercicio hacía la cara trasera invisible con alpha:0.08)
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 160),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isBack ? color : Colors.grey.shade200,
          width: isBack ? 2.5 : 1.5,
        ),
        boxShadow: isBack ? [
          BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 4)),
        ] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isBack ? color : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: TextStyle(
            fontSize: 10, fontWeight: FontWeight.w800,
            color: isBack ? Colors.white : Colors.grey.shade500,
            letterSpacing: 0.8,
          )),
        ),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isBack ? 15 : 14,
              fontWeight: isBack ? FontWeight.w700 : FontWeight.w500,
              color: isBack ? const Color(0xFF1A1A2E) : Colors.grey.shade500,
              height: 1.5,
            )),
        if (!isBack) ...[
          const SizedBox(height: 16),
          Icon(Icons.touch_app_rounded, color: Colors.grey.shade300, size: 32),
        ],
      ]),
    );
  }
}

// ─── Teclado de símbolos ──────────────────────────────────────────────────────

const _kSymbolRows = [
  // Letras griegas frecuentes en Teoría de la Computación
  ['λ', 'Σ', 'ε', 'δ', 'α', 'β', 'γ', 'ω', 'π', 'φ', 'μ', 'ρ'],
  // Operadores de conjuntos y lógica
  ['∈', '∉', '⊆', '⊂', '⊇', '∪', '∩', '∅', '¬', '∧', '∨', '→'],
  // Relaciones y cuantificadores
  ['∀', '∃', '↔', '≡', '≠', '≤', '≥', '⊢', '⊨', '∴', '∵', '…'],
  // Superíndices
  ['⁰', '¹', '²', '³', '⁴', '⁵', '⁶', '⁷', '⁸', '⁹', 'ⁿ'],
  // Subíndices
  ['₀', '₁', '₂', '₃', '₄', '₅', '₆', '₇', '₈', '₉', 'ₙ'],
  // Símbolos de autómatas y expresiones regulares
  ['*', '+', '?', '|', '^', '#', '{', '}', '(', ')', ',', '='],
];

const _kSymbolLabels = [
  'Letras griegas',
  'Conjuntos y lógica',
  'Cuantificadores',
  'Superíndices',
  'Subíndices',
  'ER y autómatas',
];

class _SymbolKeyboard extends StatefulWidget {
  final void Function(String)? onSymbol;
  final VoidCallback? onDelete;

  const _SymbolKeyboard({this.onSymbol, this.onDelete});

  @override
  State<_SymbolKeyboard> createState() => _SymbolKeyboardState();
}

class _SymbolKeyboardState extends State<_SymbolKeyboard> {
  int _activeRow = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Selector de categoría
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(children: List.generate(_kSymbolLabels.length, (i) {
            final active = i == _activeRow;
            return GestureDetector(
              onTap: () => setState(() => _activeRow = i),
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF334155) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_kSymbolLabels[i],
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                        color: active ? Colors.white : const Color(0xFF94A3B8))),
              ),
            );
          })),
        ),
        const SizedBox(height: 8),
        // Símbolos de la fila activa
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Wrap(spacing: 6, runSpacing: 6,
            children: [
              ..._kSymbolRows[_activeRow].map((s) => _SymKey(
                symbol: s,
                onTap: widget.onSymbol == null ? null : () => widget.onSymbol!(s),
              )),
              // Botón borrar
              _SymKey(
                symbol: '⌫',
                isDelete: true,
                onTap: widget.onDelete,
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _SymKey extends StatelessWidget {
  final String symbol;
  final VoidCallback? onTap;
  final bool isDelete;

  const _SymKey({required this.symbol, this.onTap, this.isDelete = false});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 40, height: 38,
      decoration: BoxDecoration(
        color: isDelete ? const Color(0xFFFFEDED) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isDelete ? const Color(0xFFEF4444).withValues(alpha: 0.4) : const Color(0xFFE2E8F0)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1))],
      ),
      child: Center(child: Text(symbol,
          style: TextStyle(
            fontSize: isDelete ? 16 : 17,
            fontWeight: FontWeight.w600,
            color: isDelete ? const Color(0xFFEF4444) : const Color(0xFF1A1A2E),
          ))),
    ),
  );
}