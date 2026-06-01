import 'dart:math';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../services/supabase_services.dart';
import '../../models/unit_models.dart';

// ─── Modelo de datos de ejercicio ─────────────────────────────────────────────

class _AState {
  final String id, label;
  final bool isInitial, isAccepting;
  final double x, y; // coordenadas relativas (0-1)
  const _AState({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
    this.isInitial = false,
    this.isAccepting = false,
  });
}

class _ATransition {
  final String from, to, symbol;
  const _ATransition({required this.from, required this.to, required this.symbol});
}

class _MissingTransition {
  final String from, to;
  final String correctSymbol;
  final List<String> options;
  String? chosen;
  _MissingTransition({
    required this.from,
    required this.to,
    required this.correctSymbol,
    required this.options,
  });
  _MissingTransition copyWith({String? chosen}) => _MissingTransition(
    from: from, to: to, correctSymbol: correctSymbol, options: options,
  )..chosen = chosen ?? this.chosen;
}

class _TestStr {
  final String value;
  final bool expected;
  const _TestStr(this.value, this.expected);
}

class _AutomatonExercise {
  final String id, question, explanation, hint;
  final List<_AState> states;
  final List<_ATransition> given;
  final List<_MissingTransition> missing;
  final List<_TestStr> tests;
  final String alphabet;

  const _AutomatonExercise({
    required this.id,
    required this.question,
    required this.explanation,
    required this.hint,
    required this.states,
    required this.given,
    required this.missing,
    required this.tests,
    required this.alphabet,
  });
}

// ─── Pool de 10 ejercicios (reutilizables por unidad) ─────────────────────────

final _kAutomataExercises = <_AutomatonExercise>[
  // 1 ─ AFD que acepta cadenas que terminan en 'a'
  _AutomatonExercise(
    id: 'af01', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta toda cadena sobre {a,b} que TERMINE en "a".',
    explanation: 'El estado q1 es de aceptación. Con "a" en cualquier estado vamos a q1; con "b" regresamos a q0.',
    hint: '💡 El estado q0 rechaza, q1 acepta. ¿Qué símbolo lleva a q1?',
    states: [
      _AState(id:'q0', label:'q0', x:0.20, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1', x:0.75, y:0.45, isAccepting:true),
    ],
    given: [
      _ATransition(from:'q1', to:'q1', symbol:'a'),
    ],
    missing: [
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q0', to:'q0', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q0', correctSymbol:'b', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('ba',true),_TestStr('ab',false),_TestStr('a',true),_TestStr('bb',false)],
  ),

  // 2 ─ AFD que acepta cadenas con número par de 'b'
  _AutomatonExercise(
    id: 'af02', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas con un número PAR de "b" (0 incluido).',
    explanation: 'q0 lleva la cuenta par (acepta), q1 lleva la cuenta impar. "a" no cambia de estado.',
    hint: '💡 Con "b" alternamos entre par e impar. "a" mantiene el estado.',
    states: [
      _AState(id:'q0', label:'q0 (par)', x:0.20, y:0.45, isInitial:true, isAccepting:true),
      _AState(id:'q1', label:'q1 (impar)', x:0.75, y:0.45),
    ],
    given: [
      _ATransition(from:'q0', to:'q0', symbol:'a'),
    ],
    missing: [
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q0', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q1', correctSymbol:'a', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('aa',true),_TestStr('b',false),_TestStr('bb',true),_TestStr('bba',true)],
  ),

  // 3 ─ AFD que acepta cadenas que empiezan con 'ab'
  _AutomatonExercise(
    id: 'af03', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas que EMPIEZAN con "ab".',
    explanation: 'q0→q1 con "a", q1→q2 con "b". q2 es el estado de aceptación (trampa positiva). q3 es trampa de rechazo.',
    hint: '💡 Necesitas un estado "trampa" (q3) para las cadenas que no arrancan con "ab".',
    states: [
      _AState(id:'q0', label:'q0', x:0.10, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1', x:0.38, y:0.45),
      _AState(id:'q2', label:'q2', x:0.65, y:0.45, isAccepting:true),
      _AState(id:'q3', label:'q3', x:0.38, y:0.80),
    ],
    given: [
      _ATransition(from:'q0', to:'q1', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'b'),
      _ATransition(from:'q3', to:'q3', symbol:'a'),
      _ATransition(from:'q3', to:'q3', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q0', to:'q3', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q2', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q3', correctSymbol:'a', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('ab',true),_TestStr('aba',true),_TestStr('ba',false),_TestStr('a',false)],
  ),

  // 4 ─ AFD número de 'a' múltiplo de 3
  _AutomatonExercise(
    id: 'af04', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas donde el número de "a" es múltiplo de 3 (incluyendo 0).',
    explanation: 'q0 (0 mod 3), q1 (1 mod 3), q2 (2 mod 3). "b" no cambia el estado.',
    hint: '💡 Tres estados, uno por cada residuo mod 3. "b" hace un bucle en el mismo estado.',
    states: [
      _AState(id:'q0', label:'q0', x:0.20, y:0.35, isInitial:true, isAccepting:true),
      _AState(id:'q1', label:'q1', x:0.75, y:0.35),
      _AState(id:'q2', label:'q2', x:0.48, y:0.75),
    ],
    given: [
      _ATransition(from:'q0', to:'q0', symbol:'b'),
      _ATransition(from:'q1', to:'q1', symbol:'b'),
      _ATransition(from:'q2', to:'q2', symbol:'b'),
      _ATransition(from:'q0', to:'q1', symbol:'a'),
    ],
    missing: [
      _MissingTransition(from:'q1', to:'q2', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q2', to:'q0', correctSymbol:'a', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('aaa',true),_TestStr('aa',false),_TestStr('b',true),_TestStr('aaab',true)],
  ),

  // 5 ─ AFD que rechaza cadenas con 'aa' como subcadena
  _AutomatonExercise(
    id: 'af05', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas que NO contienen "aa" como subcadena.',
    explanation: 'q0 (inicio), q1 (último símbolo fue "a"), q2 (trampa, ya vimos "aa").',
    hint: '💡 q2 es trampa: una vez que entramos, el autómata nunca acepta.',
    states: [
      _AState(id:'q0', label:'q0', x:0.15, y:0.45, isInitial:true, isAccepting:true),
      _AState(id:'q1', label:'q1', x:0.52, y:0.45, isAccepting:true),
      _AState(id:'q2', label:'q2', x:0.85, y:0.45),
    ],
    given: [
      _ATransition(from:'q0', to:'q0', symbol:'b'),
      _ATransition(from:'q1', to:'q0', symbol:'b'),
      _ATransition(from:'q2', to:'q2', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q2', correctSymbol:'a', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('aba',true),_TestStr('aa',false),_TestStr('bab',true),_TestStr('aab',false)],
  ),

  // 6 ─ AFD cadenas que contienen exactamente una 'b'
  _AutomatonExercise(
    id: 'af06', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas con EXACTAMENTE una "b".',
    explanation: 'q0 (cero "b"), q1 (una "b", acepta), q2 (dos o más "b", trampa).',
    hint: '💡 Después de la segunda "b" ya no hay vuelta atrás.',
    states: [
      _AState(id:'q0', label:'q0', x:0.15, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1', x:0.52, y:0.45, isAccepting:true),
      _AState(id:'q2', label:'q2', x:0.85, y:0.45),
    ],
    given: [
      _ATransition(from:'q0', to:'q0', symbol:'a'),
      _ATransition(from:'q1', to:'q1', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q2', correctSymbol:'b', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('ab',true),_TestStr('aaba',true),_TestStr('bb',false),_TestStr('a',false)],
  ),

  // 7 ─ AFD longitud par
  _AutomatonExercise(
    id: 'af07', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas de longitud PAR (incluyendo λ).',
    explanation: 'q0 acepta (longitud par). Cada símbolo alterna entre q0 y q1.',
    hint: '💡 Solo se necesitan 2 estados. Cada símbolo cambia la paridad.',
    states: [
      _AState(id:'q0', label:'q0 (par)', x:0.25, y:0.45, isInitial:true, isAccepting:true),
      _AState(id:'q1', label:'q1 (impar)', x:0.72, y:0.45),
    ],
    given: [],
    missing: [
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q0', to:'q1', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q0', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q0', correctSymbol:'b', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('ab',true),_TestStr('a',false),_TestStr('abab',true),_TestStr('aba',false)],
  ),

  // 8 ─ AFD cadenas que empiezan y terminan igual
  _AutomatonExercise(
    id: 'af08', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas que EMPIEZAN y TERMINAN con el mismo símbolo.',
    explanation: 'q0 inicio, q1 empezó con "a" y va bien, q2 empezó con "b" y va bien, q3 acepta (mismo inicio/fin).',
    hint: '💡 Necesitas rastrear el primer símbolo para compararlo con el último.',
    states: [
      _AState(id:'q0', label:'q0', x:0.10, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1\nempezó a', x:0.40, y:0.20),
      _AState(id:'q2', label:'q2\nempezó b', x:0.40, y:0.70),
      _AState(id:'q3', label:'q3', x:0.80, y:0.45, isAccepting:true),
    ],
    given: [
      _ATransition(from:'q0', to:'q1', symbol:'a'),
      _ATransition(from:'q0', to:'q2', symbol:'b'),
      _ATransition(from:'q1', to:'q1', symbol:'a'),
      _ATransition(from:'q2', to:'q2', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q1', to:'q3', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q2', to:'q3', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q1', to:'q1', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q2', to:'q2', correctSymbol:'a', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('aba',true),_TestStr('bab',true),_TestStr('ab',false),_TestStr('ba',false)],
  ),

  // 9 ─ AFD que acepta solo 'ab' o 'ba'
  _AutomatonExercise(
    id: 'af09', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta EXACTAMENTE las cadenas "ab" y "ba".',
    explanation: 'Solo dos cadenas son aceptadas. Cualquier otra va a una trampa.',
    hint: '💡 El autómata debe reconocer solo esas dos palabras específicas.',
    states: [
      _AState(id:'q0', label:'q0', x:0.10, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1', x:0.40, y:0.20),
      _AState(id:'q2', label:'q2', x:0.40, y:0.70),
      _AState(id:'q3', label:'q3', x:0.75, y:0.45, isAccepting:true),
      _AState(id:'qT', label:'qT', x:0.75, y:0.80),
    ],
    given: [
      _ATransition(from:'q0', to:'q1', symbol:'a'),
      _ATransition(from:'q0', to:'q2', symbol:'b'),
      _ATransition(from:'q1', to:'q3', symbol:'b'),
      _ATransition(from:'q2', to:'q3', symbol:'a'),
      _ATransition(from:'qT', to:'qT', symbol:'a'),
      _ATransition(from:'qT', to:'qT', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q1', to:'qT', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q2', to:'qT', correctSymbol:'b', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q3', to:'qT', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q3', to:'qT', correctSymbol:'b', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('ab',true),_TestStr('ba',true),_TestStr('a',false),_TestStr('aba',false)],
  ),

  // 10 ─ AFD que acepta cadenas con 'aba' como subcadena
  _AutomatonExercise(
    id: 'af10', alphabet: '{a,b}',
    question: 'Completa el AFD que acepta cadenas que CONTIENEN "aba" como subcadena.',
    explanation: 'q0 (inicio), q1 (vimos a), q2 (vimos ab), q3 (vimos aba, acepta).',
    hint: '💡 Después de q3 quedamos en aceptación permanente.',
    states: [
      _AState(id:'q0', label:'q0', x:0.10, y:0.45, isInitial:true),
      _AState(id:'q1', label:'q1', x:0.38, y:0.45),
      _AState(id:'q2', label:'q2', x:0.63, y:0.45),
      _AState(id:'q3', label:'q3', x:0.88, y:0.45, isAccepting:true),
    ],
    given: [
      _ATransition(from:'q0', to:'q1', symbol:'a'),
      _ATransition(from:'q0', to:'q0', symbol:'b'),
      _ATransition(from:'q1', to:'q2', symbol:'b'),
      _ATransition(from:'q2', to:'q3', symbol:'a'),
      _ATransition(from:'q3', to:'q3', symbol:'a'),
      _ATransition(from:'q3', to:'q3', symbol:'b'),
    ],
    missing: [
      _MissingTransition(from:'q1', to:'q1', correctSymbol:'a', options:['a','b','a,b','ε']),
      _MissingTransition(from:'q2', to:'q0', correctSymbol:'b', options:['a','b','a,b','ε']),
    ],
    tests: [_TestStr('aba',true),_TestStr('baba',true),_TestStr('ab',false),_TestStr('b',false)],
  ),
];

// ─── Screen principal ─────────────────────────────────────────────────────────

class FlameAutomataScreen extends StatefulWidget {
  final UnitDef unitDef;
  final int nodeIdx;
  final String? groupId;
  final String? studentUid;

  const FlameAutomataScreen({
    super.key,
    required this.unitDef,
    required this.nodeIdx,
    this.groupId,
    this.studentUid,
  });

  @override
  State<FlameAutomataScreen> createState() => _FlameAutomataScreenState();
}

class _FlameAutomataScreenState extends State<FlameAutomataScreen>
    with TickerProviderStateMixin {
  late final List<_AutomatonExercise> _exercises;
  int _exerciseIdx = 0;
  int _score = 0;
  int _correctCount = 0;
  int _lives = 3;
  bool _sessionOver = false;
  bool _progressSaved = false;
  bool _showHint = false;
  bool _validated = false;
  bool _lastCorrect = false;
  String _testResult = '';

  // Estado mutable de las transiciones faltantes
  late List<_MissingTransition> _currentMissing;

  late AnimationController _bounceCtrl;
  late Animation<double> _bounce;

  @override
  void initState() {
    super.initState();
    final all = List<_AutomatonExercise>.from(_kAutomataExercises)..shuffle(Random());
    _exercises = all.take(10).toList();
    _resetCurrentMissing();

    _bounceCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _bounce = CurvedAnimation(parent: _bounceCtrl, curve: Curves.elasticOut);
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _resetCurrentMissing() {
    final ex = _exercises[_exerciseIdx];
    _currentMissing = ex.missing
        .map((m) => _MissingTransition(
              from: m.from,
              to: m.to,
              correctSymbol: m.correctSymbol,
              options: m.options,
            ))
        .toList();
    _validated = false;
    _showHint = false;
    _lastCorrect = false;
    _testResult = '';
  }

  bool get _allFilled => _currentMissing.every((m) => m.chosen != null);

  void _selectTransition(int idx, String symbol) {
    if (_validated) return;
    setState(() {
      _currentMissing[idx].chosen = symbol;
    });
  }

  void _validate() {
    if (!_allFilled || _validated) return;
    final ex = _exercises[_exerciseIdx];
    bool allCorrect = true;
    for (final m in _currentMissing) {
      if (m.chosen != m.correctSymbol) { allCorrect = false; break; }
    }

    // Run test strings against the completed automaton
    final sb = StringBuffer();
    if (allCorrect) {
      for (final t in ex.tests) {
        final accepted = _runAutomaton(ex, t.value);
        final ok = accepted == t.expected;
        sb.write('"${t.value}" → ${accepted ? '✅' : '❌'}  ');
        if (!ok) { allCorrect = false; }
      }
    }

    setState(() {
      _validated = true;
      _lastCorrect = allCorrect;
      _testResult = sb.toString();
      if (allCorrect) {
        _score += 20;
        _correctCount++;
      } else {
        _lives--;
      }
    });
    _bounceCtrl.forward(from: 0);
  }

  // Simula el AFD con las transiciones dadas + las del alumno
  bool _runAutomaton(_AutomatonExercise ex, String input) {
    final allTransitions = <String, Map<String, String>>{};
    for (final s in ex.states) { allTransitions[s.id] = {}; }
    for (final t in ex.given) { allTransitions[t.from]?[t.symbol] = t.to; }
    for (final m in _currentMissing) {
      if (m.chosen != null) allTransitions[m.from]?[m.chosen!] = m.to;
    }
    final initial = ex.states.firstWhere((s) => s.isInitial, orElse: () => ex.states.first);
    String current = initial.id;
    for (final ch in input.split('')) {
      final next = allTransitions[current]?[ch];
      if (next == null) return false;
      current = next;
    }
    return ex.states.any((s) => s.id == current && s.isAccepting);
  }

  void _nextExercise() {
    if (_exerciseIdx < _exercises.length - 1) {
      setState(() {
        _exerciseIdx++;
        _resetCurrentMissing();
      });
    } else {
      setState(() => _sessionOver = true);
    }
  }

  void _retry() {
    setState(() {
      _exerciseIdx = 0;
      _score = 0;
      _correctCount = 0;
      _lives = 3;
      _sessionOver = false;
      _progressSaved = false;
      _exercises.shuffle(Random());
      _resetCurrentMissing();
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final color = widget.unitDef.color;
    if (_sessionOver) return _buildSessionOver(color);
    if (_lives <= 0) return _buildSessionOver(color);

    final ex = _exercises[_exerciseIdx];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(color, ex),
          LinearProgressIndicator(
            value: (_exerciseIdx + 1) / _exercises.length,
            backgroundColor: AppColors.border,
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: 4,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                // Pregunta
                _buildQuestionCard(ex, color),
                const SizedBox(height: 14),
                // Canvas del autómata (Flame o CustomPaint)
                _AutomatonCanvas(
                  exercise: ex,
                  currentMissing: _currentMissing,
                  color: color,
                  validated: _validated,
                  onTapMissing: _validated ? null : _showTransitionPicker,
                ),
                const SizedBox(height: 14),
                // Estado de transiciones faltantes
                _buildMissingPanel(ex, color),
                if (_showHint) ...[
                  const SizedBox(height: 10),
                  _buildHintCard(ex, color),
                ],
                if (_validated) ...[
                  const SizedBox(height: 14),
                  ScaleTransition(scale: _bounce, child: _buildFeedback(color)),
                ],
                const SizedBox(height: 80),
              ]),
            ),
          ),
          _buildBottomBar(color),
        ]),
      ),
    );
  }

  Widget _buildHeader(Color color, _AutomatonExercise ex) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
    ),
    child: Row(children: [
      GestureDetector(
        onTap: () => showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('¿Salir del ejercicio?'),
            content: const Text('Se perderá tu progreso actual.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () { Navigator.pop(context); Navigator.pop(context); },
                child: const Text('Salir'),
              ),
            ],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Práctica: Autómatas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        Text('Ejercicio ${_exerciseIdx + 1} de ${_exercises.length}',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ])),
      Row(children: List.generate(3, (i) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Icon(i < _lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: i < _lives ? const Color(0xFFEF4444) : AppColors.border, size: 20),
      ))),
      const SizedBox(width: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Text('$_score pts',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
      ),
    ]),
  );

  Widget _buildQuestionCard(_AutomatonExercise ex, Color color) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
          child: Text('AUTÓMATA · Σ = ${ex.alphabet}',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => setState(() => _showHint = !_showHint),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: const Row(children: [
              Icon(Icons.lightbulb_outline, color: Colors.amber, size: 12),
              SizedBox(width: 4),
              Text('Pista', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.amber)),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      Text(ex.question,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4)),
    ]),
  );

  Widget _buildHintCard(_AutomatonExercise ex, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.amber.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.lightbulb, color: Colors.amber, size: 14),
      const SizedBox(width: 8),
      Expanded(child: Text(ex.hint,
          style: const TextStyle(fontSize: 12, color: Colors.amber, height: 1.4))),
    ]),
  );

  Widget _buildMissingPanel(_AutomatonExercise ex, Color color) => Column(children: [
    Row(children: [
      Icon(Icons.edit_note_rounded, size: 15, color: color),
      const SizedBox(width: 6),
      Text('Transiciones faltantes (toca el "?" en el diagrama)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    ]),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _currentMissing.asMap().entries.map((entry) {
        final i = entry.key;
        final m = entry.value;
        final filled = m.chosen != null;
        final correct = _validated ? m.chosen == m.correctSymbol : null;
        Color chipColor = filled
            ? (correct == null ? color : (correct ? AppColors.success : AppColors.error))
            : AppColors.textHint;
        return GestureDetector(
          onTap: _validated ? null : () => _showTransitionPicker(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: chipColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: chipColor.withValues(alpha: 0.4)),
            ),
            child: Text(
              '${m.from} —${filled ? m.chosen! : '?'}→ ${m.to}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: chipColor,
                  fontFamily: 'monospace'),
            ),
          ),
        );
      }).toList(),
    ),
  ]);

  Widget _buildFeedback(Color color) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: (_lastCorrect ? AppColors.success : AppColors.error).withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
          color: (_lastCorrect ? AppColors.success : AppColors.error).withValues(alpha: 0.3)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(_lastCorrect ? Icons.check_circle_outline : Icons.cancel_outlined,
            color: _lastCorrect ? AppColors.success : AppColors.error, size: 20),
        const SizedBox(width: 8),
        Text(_lastCorrect ? '¡Correcto! +20 pts' : 'Incorrecto — revisa las transiciones',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _lastCorrect ? AppColors.success : AppColors.error)),
      ]),
      if (_testResult.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Cadenas de prueba: $_testResult',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
      ],
      const SizedBox(height: 8),
      Text(_exercises[_exerciseIdx].explanation,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
    ]),
  );

  Widget _buildBottomBar(Color color) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, -2))],
    ),
    child: Row(children: [
      if (!_validated) ...[
        Expanded(child: OutlinedButton(
          onPressed: _allFilled ? _validate : null,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            side: BorderSide(color: _allFilled ? color : AppColors.border),
            foregroundColor: color,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(_allFilled ? 'Verificar autómata' : 'Completa las transiciones',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        )),
      ] else ...[
        if (!_lastCorrect)
          Expanded(child: OutlinedButton.icon(
            onPressed: () { setState(_resetCurrentMissing); },
            icon: const Icon(Icons.replay, size: 16),
            label: const Text('Reintentar'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              side: BorderSide(color: AppColors.error),
              foregroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )),
        if (!_lastCorrect) const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: ElevatedButton.icon(
            onPressed: _nextExercise,
            icon: Icon(_exerciseIdx < _exercises.length - 1
                ? Icons.arrow_forward_rounded : Icons.check_rounded, size: 16),
            label: Text(_exerciseIdx < _exercises.length - 1 ? 'Siguiente' : 'Terminar',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: color, foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    ]),
  );

  void _showTransitionPicker(int idx) {
    final m = _currentMissing[idx];
    final color = widget.unitDef.color;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Text('${m.from} —?→ ${m.to}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color, fontFamily: 'monospace')),
          const SizedBox(height: 6),
          const Text('Selecciona el símbolo de transición:',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: m.options.map((opt) => GestureDetector(
              onTap: () {
                Navigator.pop(context);
                _selectTransition(idx, opt);
              },
              child: Container(
                width: 72, height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Center(child: Text(opt,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color,
                        fontFamily: 'monospace'))),
              ),
            )).toList(),
          ),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  Widget _buildSessionOver(Color color) {
    final total = _exercises.length * 20;
    final pct = total > 0 ? _score / total : 0.0;
    final passed = pct >= 0.7;
    final resultColor = passed ? AppColors.success : AppColors.error;

    if (!_progressSaved && widget.groupId != null && widget.studentUid != null) {
      _progressSaved = true;
      _saveProgress(pct);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const SizedBox(height: 20),
            Image.asset(
              passed ? 'assets/images/pug_pose2.png' : 'assets/images/pug_pose3.png',
              height: 160,
              errorBuilder: (_, _, _) =>
                  Text(passed ? '🎉' : '😔', style: const TextStyle(fontSize: 70)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: resultColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: resultColor.withValues(alpha: 0.3)),
              ),
              child: Text(
                passed
                    ? '¡Excelente! ¡Dominas los autómatas! 🐾'
                    : '¡Sigue practicando! Los autómatas son la base de la computación.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: resultColor),
              ),
            ),
            const SizedBox(height: 20),
            Text(passed ? '¡Nodo Flame superado!' : 'Necesitas 70% para avanzar',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: resultColor),
                textAlign: TextAlign.center),
            const SizedBox(height: 28),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _Stat(label:'Puntos', value:'$_score/$total', icon:Icons.star_rounded, color:Colors.amber),
              _Stat(label:'Precisión', value:'${(pct*100).toInt()}%', icon:Icons.analytics_rounded, color:resultColor),
              _Stat(label:'Correctas', value:'$_correctCount/${_exercises.length}', icon:Icons.check_circle_outline, color:color),
            ]),
            const SizedBox(height: 32),
            if (!passed) ...[
              ElevatedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Intentar de nuevo', style: TextStyle(fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: resultColor, foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 10),
            ],
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('VOLVER', style: TextStyle(fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: passed ? resultColor : AppColors.textSecondary,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _saveProgress(double pct) async {
    try {
      await SupabaseService.instance.saveNodeProgress(
        studentUid: widget.studentUid!,
        groupId: widget.groupId!,
        unitIdx: widget.unitDef.index,
        nodeIdx: widget.nodeIdx,
        pct: pct,
      );
      await SupabaseService.instance.updateStudentStats(
        studentUid: widget.studentUid!,
        groupId: widget.groupId!,
        exercisesDone: _exercises.length,
        correctCount: _correctCount,
        unitIdx: widget.unitDef.index,
        nodeIdx: widget.nodeIdx,
        score: _score,
        passed: pct >= 0.7,
      );
    } catch (e) {
      debugPrint('[FlameAutomata] Error guardando progreso: $e');
    }
  }
}

// ─── Widget: Stat Card ────────────────────────────────────────────────────────

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _Stat({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, color: color, size: 26),
    const SizedBox(height: 4),
    Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
    Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
  ]);
}

// ─── Widget: Autómata Canvas (CustomPainter con overlay Flame-style) ─────────

class _AutomatonCanvas extends StatelessWidget {
  final _AutomatonExercise exercise;
  final List<_MissingTransition> currentMissing;
  final Color color;
  final bool validated;
  final void Function(int)? onTapMissing;

  const _AutomatonCanvas({
    required this.exercise,
    required this.currentMissing,
    required this.color,
    required this.validated,
    this.onTapMissing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.15), blurRadius: 16)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: CustomPaint(
          painter: _AutomatonPainter(
            exercise: exercise,
            currentMissing: currentMissing,
            color: color,
            validated: validated,
          ),
          child: Stack(children: [
            // Overlays para "?" de transiciones faltantes
            ...currentMissing.asMap().entries.map((entry) {
              final i = entry.key;
              final m = entry.value;
              final from = exercise.states.firstWhere((s) => s.id == m.from);
              final to = exercise.states.firstWhere((s) => s.id == m.to);
              // Posición media del arco
              final mx = ((from.x + to.x) / 2.0);
              final my = ((from.y + to.y) / 2.0);
              return Positioned(
                left: 0, right: 0, top: 0, bottom: 0,
                child: LayoutBuilder(builder: (ctx, box) {
                  final px = mx * box.maxWidth - 18;
                  final py = my * box.maxHeight - 18;
                  return Stack(children: [
                    Positioned(
                      left: px.clamp(4, box.maxWidth - 40),
                      top: py.clamp(4, box.maxHeight - 40),
                      child: GestureDetector(
                        onTap: validated ? null : () => onTapMissing?.call(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: m.chosen != null
                                ? (validated
                                    ? (m.chosen == m.correctSymbol ? AppColors.success : AppColors.error)
                                    : color)
                                : const Color(0xFFEF4444),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [BoxShadow(
                              color: (m.chosen != null ? color : const Color(0xFFEF4444)).withValues(alpha: 0.5),
                              blurRadius: 8,
                            )],
                          ),
                          child: Center(child: Text(
                            m.chosen ?? '?',
                            style: const TextStyle(color: Colors.white, fontSize: 12,
                                fontWeight: FontWeight.w800, fontFamily: 'monospace'),
                          )),
                        ),
                      ),
                    ),
                  ]);
                }),
              );
            }),
          ]),
        ),
      ),
    );
  }
}

// ─── CustomPainter: renderiza el grafo del autómata ──────────────────────────

class _AutomatonPainter extends CustomPainter {
  final _AutomatonExercise exercise;
  final List<_MissingTransition> currentMissing;
  final Color color;
  final bool validated;

  const _AutomatonPainter({
    required this.exercise,
    required this.currentMissing,
    required this.color,
    required this.validated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Fondo con grid sutil (estilo Flame)
    _drawGrid(canvas, size);

    // Transiciones dadas
    for (final t in exercise.given) {
      final from = exercise.states.firstWhere((s) => s.id == t.from);
      final to   = exercise.states.firstWhere((s) => s.id == t.to);
      _drawTransition(canvas, size, from, to, t.symbol, color, false);
    }

    // Transiciones faltantes (dashed)
    for (final m in currentMissing) {
      final from = exercise.states.firstWhere((s) => s.id == m.from);
      final to   = exercise.states.firstWhere((s) => s.id == m.to);
      Color mColor = const Color(0xFFEF4444);
      if (m.chosen != null) {
        mColor = validated
            ? (m.chosen == m.correctSymbol ? AppColors.success : AppColors.error)
            : color;
      }
      _drawTransition(canvas, size, from, to, m.chosen ?? '?', mColor, true);
    }

    // Estados
    for (final s in exercise.states) {
      _drawState(canvas, size, s, color);
    }
  }

  void _drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    const step = 24.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  Offset _stateCenter(_AState s, Size size) =>
      Offset(s.x * size.width, s.y * size.height);

  void _drawState(Canvas canvas, Size size, _AState s, Color baseColor) {
    final center = _stateCenter(s, size);
    const r = 26.0;

    // Glow
    canvas.drawCircle(center, r + 4,
        Paint()..color = (s.isAccepting ? AppColors.success : baseColor).withValues(alpha: 0.2)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));

    // Círculo
    canvas.drawCircle(center, r,
        Paint()..color = s.isAccepting ? AppColors.success.withValues(alpha: 0.2) : baseColor.withValues(alpha: 0.15));
    canvas.drawCircle(center, r,
        Paint()..color = s.isAccepting ? AppColors.success : baseColor..style = PaintingStyle.stroke..strokeWidth = 2.5);

    // Estado de aceptación: doble círculo
    if (s.isAccepting) {
      canvas.drawCircle(center, r - 5,
          Paint()..color = AppColors.success..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }

    // Etiqueta
    final tp = TextPainter(
      text: TextSpan(text: s.label.split('\n').first,
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));

    // Flecha de estado inicial
    if (s.isInitial) {
      final paint = Paint()..color = Colors.white70..strokeWidth = 2..style = PaintingStyle.stroke;
      final start = Offset(center.dx - r - 22, center.dy);
      final end = Offset(center.dx - r - 2, center.dy);
      canvas.drawLine(start, end, paint);
      _drawArrowHead(canvas, start, end, Colors.white70);
    }
  }

  void _drawTransition(Canvas canvas, Size size, _AState from, _AState to,
      String symbol, Color tColor, bool dashed) {
    final fCenter = _stateCenter(from, size);
    final tCenter = _stateCenter(to, size);
    const r = 26.0;

    final paint = Paint()
      ..color = tColor.withValues(alpha: dashed ? 0.7 : 0.9)
      ..strokeWidth = dashed ? 1.5 : 2.0
      ..style = PaintingStyle.stroke;

    if (from.id == to.id) {
      // Self-loop
      final loopCenter = Offset(fCenter.dx, fCenter.dy - r - 20);
      if (dashed) {
        _drawDashedArc(canvas, loopCenter, 20, 0, 2 * pi, paint);
      } else {
        canvas.drawCircle(loopCenter, 20, paint);
      }
      final labelPos = Offset(loopCenter.dx, loopCenter.dy - 24);
      _drawLabel(canvas, symbol, labelPos, tColor);
      return;
    }

    final dir = (tCenter - fCenter);
    final length = dir.distance;
    final norm = dir / length;
    final start = fCenter + norm * (r + 2);
    final end = tCenter - norm * (r + 2);

    // Curva ligera para evitar solapamiento
    final mid = (start + end) / 2;
    final perp = Offset(-norm.dy, norm.dx) * 18;
    final ctrl = mid + perp;

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);

    if (dashed) {
      _drawDashedPath(canvas, path, paint);
    } else {
      canvas.drawPath(path, paint);
    }

    _drawArrowHead(canvas, ctrl, end, tColor.withValues(alpha: 0.9));

    // Etiqueta del símbolo
    final labelPos = Offset(ctrl.dx, ctrl.dy);
    _drawLabel(canvas, symbol, labelPos, tColor);
  }

  void _drawArrowHead(Canvas canvas, Offset from, Offset to, Color c) {
    final dir = (to - from);
    if (dir.distance == 0) return;
    final norm = dir / dir.distance;
    final perp = Offset(-norm.dy, norm.dx);
    const arrowSize = 9.0;
    final p1 = to - norm * arrowSize + perp * (arrowSize * 0.5);
    final p2 = to - norm * arrowSize - perp * (arrowSize * 0.5);
    canvas.drawPath(
        Path()..moveTo(to.dx, to.dy)..lineTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..close(),
        Paint()..color = c..style = PaintingStyle.fill);
  }

  void _drawLabel(Canvas canvas, String text, Offset pos, Color c) {
    // Fondo del label
    final tp = TextPainter(
      text: TextSpan(text: text,
          style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
      textDirection: TextDirection.ltr,
    )..layout();
    const pad = 3.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: tp.width + pad * 2 + 4, height: tp.height + pad * 2),
          const Radius.circular(4)),
      Paint()..color = const Color(0xFF0D1117).withValues(alpha: 0.85),
    );
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dashLen = 6.0;
    const gapLen = 4.0;
    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double dist = 0;
      bool drawing = true;
      while (dist < metric.length) {
        final len = drawing ? dashLen : gapLen;
        if (drawing) {
          canvas.drawPath(metric.extractPath(dist, (dist + len).clamp(0, metric.length)), paint);
        }
        dist += len;
        drawing = !drawing;
      }
    }
  }

  void _drawDashedArc(Canvas canvas, Offset center, double radius,
      double startAngle, double sweepAngle, Paint paint) {
    const dashLen = 0.3;
    const gapLen = 0.2;
    double angle = startAngle;
    bool drawing = true;
    while (angle < startAngle + sweepAngle) {
      final step = drawing ? dashLen : gapLen;
      if (drawing) {
        canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
            angle, step.clamp(0, startAngle + sweepAngle - angle), false, paint);
      }
      angle += step;
      drawing = !drawing;
    }
  }

  @override
  bool shouldRepaint(covariant _AutomatonPainter old) =>
      old.currentMissing != currentMissing || old.validated != validated;
}