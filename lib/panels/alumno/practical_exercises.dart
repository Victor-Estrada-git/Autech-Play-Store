import 'dart:math' as math;
import 'package:flutter/material.dart';

// ═════════════════════════════════════════════════════════════════════════════
// 1. DRAG & DROP — arrastrar fichas a columnas de categoría
// ═════════════════════════════════════════════════════════════════════════════

/// Un ítem arrastrable con su categoría correcta
class DragItem {
  final String text;
  final String correctCategory;
  const DragItem({required this.text, required this.correctCategory});
}

/// Widget completo de Drag & Drop
class DragDropExerciseWidget extends StatefulWidget {
  final String question;
  final List<String> categories;
  final List<DragItem> items;
  final Color color;
  final void Function(bool correct) onResult;

  const DragDropExerciseWidget({
    super.key,
    required this.question,
    required this.categories,
    required this.items,
    required this.color,
    required this.onResult,
  });

  @override
  State<DragDropExerciseWidget> createState() => _DragDropExerciseWidgetState();
}

class _DragDropExerciseWidgetState extends State<DragDropExerciseWidget> {
  // Asignaciones: texto del ítem → categoría donde fue soltado
  final Map<String, String> _assignments = {};
  bool _answered = false;

  List<DragItem> get _unassigned =>
      widget.items.where((i) => !_assignments.containsKey(i.text)).toList();

  bool get _allAssigned => _assignments.length == widget.items.length;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Instrucción
      _Instruction('Arrastra cada elemento a su categoría correcta.', widget.color),
      const SizedBox(height: 12),

      // Pool de ítems sin asignar
      if (_unassigned.isNotEmpty) ...[
        Text('ELEMENTOS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
            color: widget.color, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _unassigned.map((item) {
          return Draggable<DragItem>(
            data: item,
            feedback: Material(
              color: Colors.transparent,
              elevation: 4,
              child: _DragChip(text: item.text, color: widget.color, dragging: true),
            ),
            childWhenDragging: _DragChip(
                text: item.text, color: widget.color, dragging: false, ghost: true),
            child: _DragChip(text: item.text, color: widget.color, dragging: false),
          );
        }).toList()),
        const SizedBox(height: 16),
      ],

      // Zonas de destino por categoría
      ...widget.categories.asMap().entries.map((e) {
        final catIdx  = e.key;
        final catName = e.value;
        final colors  = [widget.color, const Color(0xFF0EA5E9), const Color(0xFF10B981),
                         const Color(0xFFF59E0B), const Color(0xFFEC4899)];
        final catColor = colors[catIdx % colors.length];

        final assignedItems = widget.items
            .where((i) => _assignments[i.text] == catName)
            .toList();

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: DragTarget<DragItem>(
          onWillAcceptWithDetails: (d) => !_answered,
          onAcceptWithDetails: (d) {
            setState(() {
              _assignments.removeWhere((k, v) => v == catName && k != d.data.text);
              _assignments[d.data.text] = catName;
            });
          },
          builder: (context2, candidateData, _) {
            final isHovered = candidateData.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isHovered
                    ? catColor.withValues(alpha: 0.15)
                    : (_answered ? _getBgColor(catName, assignedItems) : Colors.white),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isHovered ? catColor : catColor.withValues(alpha: 0.3),
                  width: isHovered ? 2 : 1.5,
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 8, height: 8,
                      decoration: BoxDecoration(color: catColor, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(catName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
                      color: catColor)),
                  const Spacer(),
                  if (_answered)
                    Icon(_categoryCorrect(catName) ? Icons.check_circle : Icons.cancel,
                        color: _categoryCorrect(catName)
                            ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                        size: 16),
                ]),
                if (assignedItems.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: assignedItems.map((item) {
                    final isRight = _answered && item.correctCategory == catName;
                    final isWrong = _answered && item.correctCategory != catName;
                    return GestureDetector(
                      onTap: _answered ? null : () => setState(() => _assignments.remove(item.text)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isRight ? const Color(0xFFDCFCE7)
                              : isWrong ? const Color(0xFFFEE2E2)
                              : catColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isRight ? const Color(0xFF22C55E)
                                : isWrong ? const Color(0xFFEF4444)
                                : catColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(item.text,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                                color: isRight ? const Color(0xFF166534)
                                    : isWrong ? const Color(0xFF991B1B)
                                    : catColor)),
                      ),
                    );
                  }).toList()),
                ] else
                  Padding(padding: const EdgeInsets.only(top: 6),
                    child: Text('Suelta aquí…', style: TextStyle(fontSize: 11,
                        color: isHovered ? catColor : Colors.grey.shade400))),
              ]),
            );
          },
        )); // DragTarget + ConstrainedBox
      }),

      if (_allAssigned && !_answered)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _SubmitBtn(
            label: 'Comprobar clasificación',
            color: widget.color,
            onTap: () {
              final ok = widget.items.every(
                  (i) => _assignments[i.text] == i.correctCategory);
              setState(() => _answered = true);
              widget.onResult(ok);
            },
          ),
        ),
    ]);
  }

  Color _getBgColor(String cat, List<DragItem> items) {
    if (items.isEmpty) return Colors.white;
    final allRight = items.every((i) => i.correctCategory == cat);
    return allRight
        ? const Color(0xFFDCFCE7).withValues(alpha: 0.5)
        : const Color(0xFFFEE2E2).withValues(alpha: 0.5);
  }

  bool _categoryCorrect(String cat) {
    final inCat = widget.items.where((i) => _assignments[i.text] == cat);
    final correct = widget.items.where((i) => i.correctCategory == cat);
    return inCat.length == correct.length &&
        inCat.every((i) => i.correctCategory == cat);
  }
}

class _DragChip extends StatelessWidget {
  final String text;
  final Color color;
  final bool dragging;
  final bool ghost;
  const _DragChip({required this.text, required this.color,
      required this.dragging, this.ghost = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: ghost ? Colors.transparent : (dragging ? color : Colors.white),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: ghost ? Colors.grey.shade300 : color, width: ghost ? 1 : 1.5),
      boxShadow: dragging ? [BoxShadow(color: color.withValues(alpha: 0.4),
          blurRadius: 10, offset: const Offset(0, 4))] : [],
    ),
    child: Text(text, style: TextStyle(
      fontSize: 13, fontWeight: FontWeight.w700,
      color: ghost ? Colors.grey.shade400 : (dragging ? Colors.white : color),
    )),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
// 2. MATCHING — emparejar término con definición (toca izquierda → toca derecha)
// ═════════════════════════════════════════════════════════════════════════════

class MatchPair {
  final String left;   // término
  final String right;  // definición
  const MatchPair({required this.left, required this.right});
}

class MatchingExerciseWidget extends StatefulWidget {
  final String question;
  final List<MatchPair> pairs;
  final Color color;
  final void Function(bool correct) onResult;

  const MatchingExerciseWidget({
    super.key,
    required this.question,
    required this.pairs,
    required this.color,
    required this.onResult,
  });

  @override
  State<MatchingExerciseWidget> createState() => _MatchingExerciseWidgetState();
}

class _MatchingExerciseWidgetState extends State<MatchingExerciseWidget> {
  int? _selectedLeft;
  // userPairs[leftIdx] = rightIdx en la lista shuffled
  final Map<int, int> _userPairs = {};
  late final List<String> _rightShuffled;
  bool _answered = false;

  @override
  void initState() {
    super.initState();
    _rightShuffled = widget.pairs.map((p) => p.right).toList()..shuffle(math.Random(42));
  }

  bool get _allPaired => _userPairs.length == widget.pairs.length;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Instruction('Toca un término y luego su definición para emparejarlos.', widget.color),
      const SizedBox(height: 12),

      // Instrucción de desemparejar
      if (!_answered && _userPairs.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('Toca un emparejado para quitarlo.',
              style: TextStyle(fontSize: 11, color: widget.color.withValues(alpha: 0.7))),
        ),

      // Tabla de dos columnas
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Columna izquierda: términos
        Expanded(child: Column(children: widget.pairs.asMap().entries.map((e) {
          final li        = e.key;
          final term      = e.value.left;
          final isPaired  = _userPairs.containsKey(li);
          final isSelected = _selectedLeft == li;

          Color bg = Colors.white;
          Color border = Colors.grey.shade200;
          if (_answered) {
            final ri = _userPairs[li];
            final correct = ri != null && _rightShuffled[ri] == widget.pairs[li].right;
            bg = correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
            border = correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
          } else if (isSelected) {
            bg = widget.color.withValues(alpha: 0.15);
            border = widget.color;
          } else if (isPaired) {
            bg = widget.color.withValues(alpha: 0.06);
            border = widget.color.withValues(alpha: 0.35);
          }

          return GestureDetector(
            onTap: _answered ? null : () {
              setState(() {
                if (isPaired) {
                  // Desemparejar
                  _userPairs.remove(li);
                  _selectedLeft = null;
                } else {
                  _selectedLeft = isSelected ? null : li;
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border, width: isSelected ? 2 : 1.2)),
              child: Row(children: [
                Expanded(child: Text(term, style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700))),
                if (isPaired && !_answered)
                  Icon(Icons.link_rounded, color: widget.color, size: 14),
                if (_answered)
                  Icon(_userPairs[li] != null &&
                          _rightShuffled[_userPairs[li]!] == widget.pairs[li].right
                      ? Icons.check_circle : Icons.cancel,
                      color: _userPairs[li] != null &&
                              _rightShuffled[_userPairs[li]!] == widget.pairs[li].right
                          ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                      size: 14),
              ]),
            ),
          );
        }).toList())),

        const SizedBox(width: 10),

        // Conector visual (flechas)
        SizedBox(width: 24, child: Column(children: List.generate(widget.pairs.length, (i) {
          final paired = _userPairs.containsKey(i);
          return Container(
            height: 50, // approximate item height
            alignment: Alignment.center,
            child: Icon(
              paired ? Icons.arrow_forward_rounded : Icons.more_horiz_rounded,
              color: paired ? widget.color : Colors.grey.shade300,
              size: 16,
            ),
          );
        }))),

        const SizedBox(width: 10),

        // Columna derecha: definiciones (shuffled)
        Expanded(child: Column(children: _rightShuffled.asMap().entries.map((e) {
          final ri  = e.key;
          final def = e.value;
          final isLinked = _userPairs.values.contains(ri);

          Color bg = Colors.white;
          Color border = Colors.grey.shade200;
          bool correct = false;

          if (_answered) {
            final li = _userPairs.entries
                .where((p) => p.value == ri)
                .map((p) => p.key)
                .firstOrNull;
            if (li != null) {
              correct = _rightShuffled[ri] == widget.pairs[li].right;
              bg = correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
              border = correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
            }
          } else if (isLinked) {
            bg = widget.color.withValues(alpha: 0.06);
            border = widget.color.withValues(alpha: 0.35);
          } else if (_selectedLeft != null) {
            bg = const Color(0xFFFFF7ED);
            border = Colors.amber.shade300;
          }

          return GestureDetector(
            onTap: _answered || _selectedLeft == null ? null : () {
              setState(() {
                // Quitar enlace previo de este right si existe
                _userPairs.removeWhere((_, v) => v == ri);
                _userPairs[_selectedLeft!] = ri;
                _selectedLeft = null;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border, width: 1.2)),
              child: Text(def, style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w500)),
            ),
          );
        }).toList())),
      ]),

      if (_allPaired && !_answered)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _SubmitBtn(
            label: 'Verificar emparejamiento',
            color: widget.color,
            onTap: () {
              bool ok = true;
              for (final e in _userPairs.entries) {
                if (_rightShuffled[e.value] != widget.pairs[e.key].right) {
                  ok = false;
                  break;
                }
              }
              setState(() => _answered = true);
              widget.onResult(ok);
            },
          ),
        ),

      // Mostrar respuestas correctas si erró
      if (_answered) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pares correctos:',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                    color: Color(0xFF1E40AF))),
            const SizedBox(height: 6),
            ...widget.pairs.map((p) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('${p.left}  →  ${p.right}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF1E3A8A))),
            )),
          ]),
        ),
      ],
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 3. AUTOMATA SANDBOX — construir un AFD simple y probarlo contra strings
// ═════════════════════════════════════════════════════════════════════════════

/// Definición de un ejercicio de sandbox
class SandboxExercise {
  final String question;
  final String description;         // qué autómata debe construirse
  final List<String> alphabet;      // símbolos disponibles
  final List<String> testAccept;    // strings que deben aceptarse
  final List<String> testReject;    // strings que deben rechazarse
  final String hint;
  const SandboxExercise({
    required this.question,
    required this.description,
    required this.alphabet,
    required this.testAccept,
    required this.testReject,
    required this.hint,
  });
}

/// Estado interno de un estado del autómata construido por el alumno
class _SbState {
  final int id;
  String label;
  bool isAccepting;
  Offset position;
  _SbState({required this.id, required this.label,
      this.isAccepting = false, required this.position});
}

class _SbTransition {
  final int fromId, toId;
  final String symbol;
  _SbTransition({required this.fromId, required this.toId, required this.symbol});
}

class AutomataSandboxWidget extends StatefulWidget {
  final SandboxExercise exercise;
  final Color color;
  final void Function(bool correct) onResult;

  const AutomataSandboxWidget({
    super.key,
    required this.exercise,
    required this.color,
    required this.onResult,
  });

  @override
  State<AutomataSandboxWidget> createState() => _AutomataSandboxWidgetState();
}

class _AutomataSandboxWidgetState extends State<AutomataSandboxWidget> {
  final List<_SbState>      _states      = [];
  final List<_SbTransition> _transitions = [];
  int  _nextId     = 0;
  int? _initialId;
  int? _selectedId; // estado seleccionado para trazar transiciones

  // Modo de edición
  _SandboxMode _mode = _SandboxMode.addState;

  // Resultados de prueba
  Map<String, bool?> _testResults = {}; // string → aceptado?
  bool _tested   = false;
  bool _answered = false;

  // Agregar estado al tap en canvas
  void _addStateAt(Offset pos) {
    setState(() {
      final s = _SbState(id: _nextId, label: 'q$_nextId',
          position: pos, isAccepting: false);
      _states.add(s);
      if (_nextId == 0) _initialId = s.id;
      _nextId++;
    });
  }

  // Trazar transición entre dos estados
  void _addTransition(int fromId, int toId, String symbol) {
    setState(() {
      // Evitar duplicados
      final exists = _transitions.any((t) =>
          t.fromId == fromId && t.toId == toId && t.symbol == symbol);
      if (!exists) {
        _transitions.add(_SbTransition(fromId: fromId, toId: toId, symbol: symbol));
      }
    });
  }

  void _toggleAccepting(int id) {
    setState(() {
      final s = _states.firstWhere((s) => s.id == id);
      s.isAccepting = !s.isAccepting;
    });
  }

  // Simular el AFD en una cadena
  bool _simulate(String input) {
    if (_initialId == null) return false;
    int current = _initialId!;
    for (final ch in input.split('')) {
      final t = _transitions.where((t) =>
          t.fromId == current && t.symbol == ch).firstOrNull;
      if (t == null) return false; // transición indefinida = rechazo
      current = t.toId;
    }
    return _states.firstWhere((s) => s.id == current,
        orElse: () => _SbState(id: -1, label: '', position: Offset.zero)).isAccepting;
  }

  void _runTests() {
    final results = <String, bool?>{};
    for (final s in widget.exercise.testAccept) { results[s] = _simulate(s); }
    for (final s in widget.exercise.testReject)  { results[s] = _simulate(s); }
    setState(() { _testResults = results; _tested = true; });
  }

  void _submit() {
    // Correcto si acepta todo lo que debe aceptar y rechaza lo que debe rechazar
    final ok = widget.exercise.testAccept.every((s) => _testResults[s] == true) &&
               widget.exercise.testReject.every((s) => _testResults[s] == false);
    setState(() => _answered = true);
    widget.onResult(ok);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Descripción del problema
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.color.withValues(alpha: 0.25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.exercise.description,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                  color: widget.color)),
          const SizedBox(height: 4),
          Text('Alfabeto: Σ = {${widget.exercise.alphabet.join(", ")}}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
        ]),
      ),
      const SizedBox(height: 10),

      // Barra de herramientas
      _SandboxToolbar(
        mode: _mode,
        color: widget.color,
        onMode: (m) => setState(() { _mode = m; _selectedId = null; }),
        onClear: () => setState(() {
          _states.clear(); _transitions.clear();
          _nextId = 0; _initialId = null; _tested = false;
          _testResults.clear(); _selectedId = null;
        }),
      ),
      const SizedBox(height: 8),

      // Canvas
      Container(
        height: 240,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: widget.color.withValues(alpha: 0.3)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: GestureDetector(
          onTapDown: (d) {
            if (_answered) return;
            if (_mode == _SandboxMode.addState) {
              _addStateAt(d.localPosition);
            } else if (_mode == _SandboxMode.setInitial && _selectedId != null) {
              setState(() { _initialId = _selectedId; _selectedId = null; });
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children: [
              // Grid de puntos
              CustomPaint(painter: _GridPainter(), child: const SizedBox.expand()),
              // Transiciones (flechas)
              CustomPaint(
                painter: _TransitionPainter(
                  states: _states, transitions: _transitions, color: widget.color),
                child: const SizedBox.expand(),
              ),
              // Estados (arrastables)
              ..._states.map((s) {
                final isInitial   = s.id == _initialId;
                final isSelected  = s.id == _selectedId;
                return Positioned(
                  left: s.position.dx - 24,
                  top:  s.position.dy - 24,
                  child: GestureDetector(
                    onTap: () {
                      if (_answered) return;
                      if (_mode == _SandboxMode.toggle) {
                        _toggleAccepting(s.id);
                      } else if (_mode == _SandboxMode.addTransition) {
                        if (_selectedId == null) {
                          setState(() => _selectedId = s.id);
                        } else if (_selectedId != s.id) {
                          _showSymbolPicker(context, _selectedId!, s.id);
                          setState(() => _selectedId = null);
                        }
                      } else if (_mode == _SandboxMode.setInitial) {
                        setState(() { _initialId = s.id; });
                      } else if (_mode == _SandboxMode.delete) {
                        setState(() {
                          _states.removeWhere((st) => st.id == s.id);
                          _transitions.removeWhere(
                              (t) => t.fromId == s.id || t.toId == s.id);
                          if (_initialId == s.id) _initialId = null;
                        });
                      }
                    },
                    onPanUpdate: _mode == _SandboxMode.addState ? (d) {
                      setState(() => s.position += d.delta);
                    } : null,
                    child: _StateCircle(
                      state: s,
                      isInitial: isInitial,
                      isSelected: isSelected,
                      color: widget.color,
                    ),
                  ),
                );
              }),
              // Hint cuando vacío
              if (_states.isEmpty)
                Center(child: Text(
                  'Toca aquí para agregar estados',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                )),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text('💡 ${widget.exercise.hint}',
          style: TextStyle(fontSize: 11, color: widget.color, fontStyle: FontStyle.italic)),

      const SizedBox(height: 12),

      // Panel de prueba de cadenas
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Prueba de cadenas', style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF334155))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            ...widget.exercise.testAccept.map((s) => _TestChip(
              label: s.isEmpty ? 'λ' : s, expected: true,
              result: _testResults[s], color: widget.color)),
            ...widget.exercise.testReject.map((s) => _TestChip(
              label: s.isEmpty ? 'λ' : s, expected: false,
              result: _testResults[s], color: widget.color)),
          ]),
        ]),
      ),

      const SizedBox(height: 10),

      // Botones
      Row(children: [
        Expanded(child: _SubmitBtn(
          label: 'Probar autómata',
          color: const Color(0xFF0EA5E9),
          disabled: _states.isEmpty || _answered,
          onTap: _runTests,
        )),
        const SizedBox(width: 8),
        if (_tested && !_answered)
          Expanded(child: _SubmitBtn(
            label: 'Enviar',
            color: widget.color,
            onTap: _submit,
          )),
      ]),
    ]);
  }

  void _showSymbolPicker(BuildContext ctx, int fromId, int toId) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Símbolo de la transición',
              style: TextStyle(fontWeight: FontWeight.w800, color: widget.color)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, children: widget.exercise.alphabet.map((sym) =>
            GestureDetector(
              onTap: () { Navigator.pop(ctx); _addTransition(fromId, toId, sym); },
              child: Container(
                width: 52, height: 52,
                decoration: BoxDecoration(color: widget.color,
                    borderRadius: BorderRadius.circular(12)),
                child: Center(child: Text(sym,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                        color: Colors.white))),
              ),
            )).toList()),
          const SizedBox(height: 8),
          // λ (epsilon)
          GestureDetector(
            onTap: () { Navigator.pop(ctx); _addTransition(fromId, toId, 'λ'); },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12)),
              child: const Text('λ (vacía)',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF334155))),
            ),
          ),
        ]),
      ),
    );
  }
}

enum _SandboxMode { addState, addTransition, toggle, setInitial, delete }

class _SandboxToolbar extends StatelessWidget {
  final _SandboxMode mode;
  final Color color;
  final void Function(_SandboxMode) onMode;
  final VoidCallback onClear;
  const _SandboxToolbar({required this.mode, required this.color,
      required this.onMode, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _ToolBtn(icon: Icons.add_circle_outline, label: 'Add/mover',
            active: mode == _SandboxMode.addState, color: color,
            onTap: () => onMode(_SandboxMode.addState)),
        const SizedBox(width: 6),
        _ToolBtn(icon: Icons.arrow_forward_rounded, label: 'Transición',
            active: mode == _SandboxMode.addTransition, color: color,
            onTap: () => onMode(_SandboxMode.addTransition)),
        const SizedBox(width: 6),
        _ToolBtn(icon: Icons.donut_large_rounded, label: 'Aceptación',
            active: mode == _SandboxMode.toggle, color: color,
            onTap: () => onMode(_SandboxMode.toggle)),
        const SizedBox(width: 6),
        _ToolBtn(icon: Icons.play_arrow_rounded, label: 'Inicial',
            active: mode == _SandboxMode.setInitial, color: color,
            onTap: () => onMode(_SandboxMode.setInitial)),
        const SizedBox(width: 6),
        _ToolBtn(icon: Icons.delete_outline, label: 'Borrar',
            active: mode == _SandboxMode.delete, color: const Color(0xFFEF4444),
            onTap: () => onMode(_SandboxMode.delete)),
        const SizedBox(width: 6),
        _ToolBtn(icon: Icons.clear_all_rounded, label: 'Limpiar',
            active: false, color: Colors.grey,
            onTap: onClear),
      ]),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  const _ToolBtn({required this.icon, required this.label,
      required this.active, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? color : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: active ? color : Colors.grey.shade300),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: active ? Colors.white : Colors.grey.shade600),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
            color: active ? Colors.white : Colors.grey.shade600)),
      ]),
    ),
  );
}

class _StateCircle extends StatelessWidget {
  final _SbState state;
  final bool isInitial, isSelected;
  final Color color;
  const _StateCircle({required this.state, required this.isInitial,
      required this.isSelected, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48, height: 48,
    child: Stack(children: [
      // Flecha de estado inicial
      if (isInitial)
        Positioned(left: -16, top: 14,
          child: Icon(Icons.arrow_forward_rounded, size: 16, color: color)),
      // Círculo exterior (si es de aceptación)
      if (state.isAccepting)
        Container(
          width: 48, height: 48,
          decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.5)),
        ),
      // Círculo interior
      Center(child: Container(
        width: 38, height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSelected ? color : Colors.white,
          border: Border.all(color: color, width: 2),
          boxShadow: isSelected ? [
            BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 8)
          ] : [],
        ),
        child: Center(child: Text(state.label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                color: isSelected ? Colors.white : color))),
      )),
    ]),
  );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.grey.shade100;
    const step = 24.0;
    for (double x = step; x < size.width; x += step) {
      for (double y = step; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }
  @override bool shouldRepaint(_) => false;
}

class _TransitionPainter extends CustomPainter {
  final List<_SbState>      states;
  final List<_SbTransition> transitions;
  final Color color;
  const _TransitionPainter({required this.states, required this.transitions, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (final t in transitions) {
      final from = states.firstWhere((s) => s.id == t.fromId, orElse: () => _SbState(id: -1, label: '', position: Offset.zero));
      final to   = states.firstWhere((s) => s.id == t.toId,   orElse: () => _SbState(id: -1, label: '', position: Offset.zero));
      if (from.id < 0 || to.id < 0) continue;

      final isSelf = t.fromId == t.toId;
      if (isSelf) {
        // Bucle sobre el mismo estado
        final center = from.position;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(center.dx, center.dy - 28), radius: 18),
          math.pi * 0.8, math.pi * 1.4, false, paint,
        );
        // Etiqueta
        _drawLabel(canvas, t.symbol, Offset(center.dx, center.dy - 50));
      } else {
        // Flecha entre estados
        final dx = to.position.dx - from.position.dx;
        final dy = to.position.dy - from.position.dy;
        final angle = math.atan2(dy, dx);
        final start = Offset(from.position.dx + 20 * math.cos(angle),
                             from.position.dy + 20 * math.sin(angle));
        final end   = Offset(to.position.dx   - 20 * math.cos(angle),
                             to.position.dy   - 20 * math.sin(angle));

        canvas.drawLine(start, end, paint);
        // Punta de flecha
        final tipAngle1 = angle + math.pi * 0.8;
        final tipAngle2 = angle - math.pi * 0.8;
        final tipLen = 10.0;
        canvas.drawLine(end,
            Offset(end.dx + tipLen * math.cos(tipAngle1), end.dy + tipLen * math.sin(tipAngle1)), paint);
        canvas.drawLine(end,
            Offset(end.dx + tipLen * math.cos(tipAngle2), end.dy + tipLen * math.sin(tipAngle2)), paint);

        // Etiqueta en el centro de la flecha
        final mid = Offset((start.dx + end.dx) / 2 - 10 * math.sin(angle),
                           (start.dy + end.dy) / 2 + 10 * math.cos(angle));
        _drawLabel(canvas, t.symbol, mid);
      }
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset pos) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(
          color: color, fontSize: 12, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  @override bool shouldRepaint(_TransitionPainter o) => true;
}

class _TestChip extends StatelessWidget {
  final String label;
  final bool expected;
  final bool? result;
  final Color color;
  const _TestChip({required this.label, required this.expected,
      required this.result, required this.color});

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.grey.shade100;
    Color border = Colors.grey.shade300;
    Color fg = Colors.grey.shade600;
    IconData? icon;

    if (result != null) {
      final correct = result == expected;
      bg = correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
      border = correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
      fg = correct ? const Color(0xFF166534) : const Color(0xFF991B1B);
      icon = correct ? Icons.check_rounded : Icons.close_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(expected ? '✓' : '✗',
            style: TextStyle(fontSize: 10, color: fg, fontWeight: FontWeight.w800)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
        if (icon != null) ...[const SizedBox(width: 4), Icon(icon, size: 12, color: fg)],
      ]),
    );
  }
}

// ─── Widgets auxiliares compartidos ──────────────────────────────────────────

class _Instruction extends StatelessWidget {
  final String text;
  final Color color;
  const _Instruction(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(children: [
      Icon(Icons.info_outline_rounded, size: 14, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(fontSize: 12, color: color))),
    ]),
  );
}

class _SubmitBtn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool disabled;
  const _SubmitBtn({required this.label, required this.color, this.onTap, this.disabled = false});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: disabled ? null : onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: disabled ? Colors.grey.shade200 : color,
        borderRadius: BorderRadius.circular(14),
        boxShadow: disabled ? [] : [BoxShadow(
            color: color.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: Text(label, style: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w800,
          color: disabled ? Colors.grey.shade400 : Colors.white)),
    ),
  );
}