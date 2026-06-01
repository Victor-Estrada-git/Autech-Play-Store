import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme.dart';
import '../../services/supabase_services.dart';
import '../../models/unit_models.dart';
import 'unit_theory_content.dart';

// ─────────────────────────────────────────────────────────────────────────────

class TheoryLessonScreen extends StatefulWidget {
  final UnitDef unitDef;
  final int nodeIdx;   // índice absoluto del nodo en la unidad (0–15)
  final int topicIdx;  // índice del tema dentro de la unidad (0–3)
  final String topicName;
  final String? groupId;
  final String? studentUid;

  const TheoryLessonScreen({
    super.key,
    required this.unitDef,
    required this.nodeIdx,
    required this.topicIdx,
    required this.topicName,
    this.groupId,
    this.studentUid,
  });

  @override
  State<TheoryLessonScreen> createState() => _TheoryLessonScreenState();
}

class _TheoryLessonScreenState extends State<TheoryLessonScreen>
    with SingleTickerProviderStateMixin {
  late final PageController _pageCtrl;
  late final List<TheoryCard> _cards;
  late final AnimationController _fadeCtrl;

  int _currentPage = 0;
  int _skipSeconds = 0;
  bool _skipEnabled = false;
  bool _saving = false;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
    _fadeCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400),
    )..forward();

    final key = 'u${widget.unitDef.index}_t${widget.topicIdx}';
    _cards = kUnitTheoryContent[key] ?? _fallbackCards();
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pageCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Temporizador de lectura ───────────────────────────────────────────────

  void _startCountdown() {
    // Estimar tiempo de lectura: ~160 palabras por minuto para contenido técnico
    final totalWords = _cards.fold(0, (s, c) => s + _wordCount(c));
    final secs = ((totalWords / 160) * 60).round().clamp(12, 120);
    _skipSeconds = secs;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_skipSeconds > 0) {
          _skipSeconds--;
        } else {
          _skipEnabled = true;
          _countdownTimer?.cancel();
        }
      });
    });
  }

  int _wordCount(TheoryCard card) {
    int n = card.title.split(' ').length;
    for (final b in card.blocks) {
      if (b is TextBlock)       n += b.text.split(' ').length;
      if (b is DefinitionBlock) n += b.text.split(' ').length;
      if (b is FormulaBlock)    n += 8;
      if (b is BulletBlock)     n += b.items.fold(0, (s, i) => s + i.split(' ').length);
      if (b is ExampleBlock)    n += b.items.length * 6;
    }
    return n;
  }

  // ── Completar / guardar ───────────────────────────────────────────────────

  Future<void> _complete() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (widget.groupId != null && widget.studentUid != null) {
        final uid    = widget.studentUid!;
        final uIdx   = widget.unitDef.index;
        final nIdx   = widget.nodeIdx;
        // Guardar nodo (siempre)
        await SupabaseService.instance.saveNodeProgress(
          studentUid: uid, groupId: widget.groupId!,
          unitIdx: uIdx, nodeIdx: nIdx, pct: 1.0,
        );
        // Solo contar stats la PRIMERA vez que se completa este nodo de teoría
        final nodeKey = uIdx < 0 ? 'u_intro_n$nIdx' : 'u${uIdx}_n$nIdx';
        final fcKey   = 'node_fc_${uid}_$nodeKey';
        final prefs   = await SharedPreferences.getInstance();
        final isFirst = !(prefs.getBool(fcKey) ?? false);
        if (isFirst) {
          await prefs.setBool(fcKey, true);
          await SupabaseService.instance.updateStudentStats(
            studentUid:    uid, groupId: widget.groupId!,
            exercisesDone: 1, correctCount: 1,
            unitIdx: uIdx, nodeIdx: nIdx,
            score: 100, passed: true,
          );
        }
      }
    } catch (e) {
      debugPrint('[TheoryLessonScreen] error guardando: $e');
    }
    if (mounted) Navigator.pop(context, true);
  }

  void _nextPage() {
    if (_currentPage < _cards.length - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _complete();
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageCtrl.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  // ── Build principal ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final color = widget.unitDef.color;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          _buildHeader(color),
          _buildProgressBar(color),
          Expanded(
            child: PageView.builder(
              controller: _pageCtrl,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (i) {
                setState(() => _currentPage = i);
                _fadeCtrl.forward(from: 0);
              },
              itemCount: _cards.length,
              itemBuilder: (_, i) => FadeTransition(
                opacity: _fadeCtrl,
                child: _buildCard(_cards[i], color),
              ),
            ),
          ),
          _buildBottomBar(color),
        ]),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(Color color) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: [BoxShadow(
        color: Colors.black.withValues(alpha: 0.05),
        blurRadius: 8, offset: const Offset(0, 2),
      )],
    ),
    child: Row(children: [
      GestureDetector(
        onTap: _confirmExit,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          widget.topicName,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          maxLines: 1, overflow: TextOverflow.ellipsis,
        ),
        Text(
          'Página ${_currentPage + 1} de ${_cards.length}',
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(Icons.auto_stories_rounded, size: 14, color: color),
          const SizedBox(width: 4),
          Text('Teoría', style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: color,
          )),
        ]),
      ),
    ]),
  );

  // ── Barra de progreso con puntos ──────────────────────────────────────────

  Widget _buildProgressBar(Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_cards.length, (i) {
        final isActive = i == _currentPage;
        final isDone   = i < _currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width:  isActive ? 28 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isDone   ? color.withValues(alpha: 0.45)
                : isActive ? color
                : AppColors.border,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    ),
  );

  // ── Tarjeta de contenido ──────────────────────────────────────────────────

  Widget _buildCard(TheoryCard card, Color color) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Cabecera de la tarjeta
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.04)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_stories_rounded, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(
            card.title,
            style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800,
              color: color, height: 1.3,
            ),
          )),
        ]),
      ),
      const SizedBox(height: 16),
      // Bloques de contenido
      ...card.blocks.map((b) => _buildBlock(b, color)),
    ]),
  );

  // ── Renderizado de bloques ────────────────────────────────────────────────

  Widget _buildBlock(ContentBlock block, Color color) {
    if (block is TextBlock) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(block.text,
            style: const TextStyle(fontSize: 14, height: 1.7, color: Color(0xFF1E293B))),
      );
    }

    if (block is DefinitionBlock) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border(left: BorderSide(color: color, width: 4)),
          boxShadow: [BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8, offset: const Offset(0, 2),
          )],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Definición formal',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                  color: color, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Text(block.text,
              style: const TextStyle(fontSize: 13, height: 1.6,
                  fontStyle: FontStyle.italic)),
        ]),
      );
    }

    if (block is FormulaBlock) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (block.label.isNotEmpty) ...[
            Text(block.label, style: TextStyle(
                fontSize: 11, color: color, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
          ],
          Text(block.formula, style: TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700,
            color: color, fontFamily: 'monospace', height: 1.6,
          )),
        ]),
      );
    }

    if (block is ExampleBlock) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.lightbulb_rounded, color: Colors.amber, size: 16),
            const SizedBox(width: 6),
            Text(block.title ?? 'Ejemplo',
                style: const TextStyle(fontSize: 12,
                    fontWeight: FontWeight.w700, color: Colors.amber)),
          ]),
          const SizedBox(height: 10),
          ...block.items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                margin: const EdgeInsets.only(top: 1),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(item.label, style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(item.value,
                  style: const TextStyle(fontSize: 13, height: 1.5,
                      fontFamily: 'monospace'))),
            ]),
          )),
        ]),
      );
    }

    if (block is BulletBlock) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (block.title != null) Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(block.title!,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          ...block.items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                margin: const EdgeInsets.only(top: 7),
                width: 6, height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(item,
                  style: const TextStyle(fontSize: 13, height: 1.5))),
            ]),
          )),
        ]),
      );
    }

    if (block is VisualBlock) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _buildVisual(block, color),
      );
    }

    return const SizedBox.shrink();
  }

  // ── Elementos visuales ────────────────────────────────────────────────────

  Widget _buildVisual(VisualBlock block, Color color) {
    switch (block.type) {
      case VisualType.statesDiagram:   return _buildStatesDiagram(block.data, color);
      case VisualType.transitionTable: return _buildTransitionTable(block.data, color);
      case VisualType.stringProgress:  return _buildStringProgress(block.data, color);
    }
  }

  Widget _buildStatesDiagram(Map<String, dynamic> data, Color color) {
    final states = (data['states'] as List?)
        ?.map((s) => Map<String, dynamic>.from(s as Map)).toList() ?? [];
    final arrows = (data['arrows'] as List?)
        ?.map((a) => Map<String, dynamic>.from(a as Map)).toList() ?? [];
    final title  = data['title'] as String? ?? 'Diagrama de estados';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: [
        Text(title, style: const TextStyle(
            fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: _buildStateWidgets(states, arrows, color),
          ),
        ),
      ]),
    );
  }

  List<Widget> _buildStateWidgets(
    List<Map<String, dynamic>> states,
    List<Map<String, dynamic>> arrows,
    Color color,
  ) {
    final widgets = <Widget>[];
    for (int i = 0; i < states.length; i++) {
      final s          = states[i];
      final isAccept   = s['accepting'] == true;
      final isInitial  = s['initial'] == true;
      final label      = s['label'] as String? ?? 'q$i';

      widgets.add(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isInitial)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('→', style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            )
          else
            const SizedBox(height: 26),
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.08),
              border: Border.all(color: color, width: isAccept ? 3 : 2),
            ),
            child: isAccept
                ? Stack(alignment: Alignment.center, children: [
                    Container(
                      width: 52, height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 1.5),
                      ),
                    ),
                    Text(label, style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: color)),
                  ])
                : Center(child: Text(label, style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: color))),
          ),
          const SizedBox(height: 6),
          Text(
            isAccept ? 'Aceptación' : (isInitial ? 'Inicial' : 'Normal'),
            style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ));

      if (i < states.length - 1) {
        final arrow = (i < arrows.length) ? arrows[i] : null;
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 20),
            if (arrow != null && (arrow['label'] as String?)?.isNotEmpty == true)
              Text(arrow['label'] as String, style: TextStyle(
                  fontSize: 12, color: color, fontWeight: FontWeight.w700)),
            const Icon(Icons.arrow_forward_rounded, size: 20,
                color: AppColors.textSecondary),
          ]),
        ));
      }
    }
    return widgets;
  }

  Widget _buildTransitionTable(Map<String, dynamic> data, Color color) {
    final headers = (data['headers'] as List<dynamic>?)?.cast<String>() ?? [];
    final rows    = (data['rows'] as List<dynamic>?)
        ?.map((r) => (r as List<dynamic>).cast<String>()).toList() ?? [];
    final title   = data['title'] as String? ?? 'Tabla de transición';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(
            fontSize: 11, color: color, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(10),
              ),
              children: [
                TableRow(
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12)),
                  children: headers.map((h) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Text(h, style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: color)),
                  )).toList(),
                ),
                ...rows.map((row) => TableRow(
                  children: row.asMap().entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Text(e.value, style: TextStyle(
                      fontSize: 13,
                      fontWeight: e.key == 0 ? FontWeight.w700 : FontWeight.normal,
                      fontFamily: 'monospace',
                    )),
                  )).toList(),
                )),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildStringProgress(Map<String, dynamic> data, Color color) {
    final chars     = (data['chars'] as List<dynamic>?)?.cast<String>() ?? [];
    final activeIdx = data['activeIdx'] as int? ?? 0;
    final state     = data['state'] as String? ?? 'q0';
    final title     = data['title'] as String? ?? 'Procesamiento';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: [
        Text(title, style: TextStyle(
            fontSize: 11, color: color, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: chars.asMap().entries.map((e) {
              final isActive = e.key == activeIdx;
              final isDone   = e.key < activeIdx;
              return Container(
                margin: const EdgeInsets.only(right: 4),
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: isActive ? color
                      : isDone ? color.withValues(alpha: 0.18)
                      : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isActive ? color : AppColors.border,
                    width: isActive ? 2 : 1,
                  ),
                ),
                child: Center(child: Text(e.value, style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                  color: isActive ? Colors.white
                      : isDone ? color
                      : AppColors.textSecondary,
                ))),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Text('Estado actual: $state',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }

  // ── Bottom bar ────────────────────────────────────────────────────────────

  Widget _buildBottomBar(Color color) {
    final isLastPage = _currentPage == _cards.length - 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 12, offset: const Offset(0, -4),
        )],
      ),
      child: SafeArea(top: false, child: Row(children: [
        // Botón Anterior
        if (_currentPage > 0) ...[
          OutlinedButton(
            onPressed: _prevPage,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Icon(Icons.arrow_back_rounded, size: 18),
          ),
          const SizedBox(width: 8),
        ],

        // Botón Saltar (solo en páginas intermedias, con temporizador)
        if (!isLastPage) ...[
          OutlinedButton(
            onPressed: _skipEnabled ? _complete : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: _skipEnabled
                  ? AppColors.textSecondary
                  : AppColors.textHint,
              side: BorderSide(
                color: _skipEnabled ? AppColors.border : AppColors.border.withValues(alpha: 0.3),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              _skipEnabled ? 'Saltar' : '⏱ ${_skipSeconds}s',
              style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600,
                color: _skipEnabled ? AppColors.textSecondary : AppColors.textHint,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],

        // Botón principal: Siguiente / Completar
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _nextPage,
            icon: _saving
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Icon(isLastPage ? Icons.check_rounded : Icons.arrow_forward_rounded,
                    size: 18),
            label: Text(
              isLastPage ? 'Completar lección' : 'Siguiente',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: color, foregroundColor: Colors.white,
              minimumSize: const Size(0, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
          ),
        ),
      ])),
    );
  }

  // ── Diálogo de salida ─────────────────────────────────────────────────────

  void _confirmExit() {
    showDialog(context: context, builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('¿Salir de la lección?'),
      content: const Text('Tu progreso en esta página no se guardará.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () { Navigator.pop(context); Navigator.pop(context); },
          child: const Text('Salir'),
        ),
      ],
    ));
  }

  // ── Fallback ──────────────────────────────────────────────────────────────

  List<TheoryCard> _fallbackCards() => [
    TheoryCard(
      title: widget.topicName,
      blocks: [
        const TextBlock(
          'El contenido de esta lección está próximamente disponible. '
          'Mientras tanto, puedes revisar los ejercicios del tema.',
        ),
      ],
    ),
  ];
}