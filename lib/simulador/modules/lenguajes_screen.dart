import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import './save_methots/file_saver.dart';
import '../../../api_service.dart';
import '../../../theme.dart';
import '../../../widgets/automaton_canvas.dart';

// ════════════════════════════════════════════════════════════════════════════
// Enums & Extensions
// ════════════════════════════════════════════════════════════════════════════

enum _NfaFileAction { saveFsam, loadFsam, saveJff, loadJff }

enum LangOp {
  union,
  concat,
  kleene,
  intersection,
  complement,
  difference,
  reverse,
  homomorphism,
  rightQuotient,
}

extension LangOpX on LangOp {
  String get title => const {
        LangOp.union: 'Unión',
        LangOp.concat: 'Concatenación',
        LangOp.kleene: 'Cierre Kleene',
        LangOp.intersection: 'Intersección',
        LangOp.complement: 'Complemento',
        LangOp.difference: 'Diferencia',
        LangOp.reverse: 'Reversa',
        LangOp.homomorphism: 'Homomorfismo',
        LangOp.rightQuotient: 'Cociente',
      }[this]!;

  String get formula => const {
        LangOp.union: 'L₁ ∪ L₂',
        LangOp.concat: 'L₁ · L₂',
        LangOp.kleene: 'L*',
        LangOp.intersection: 'L₁ ∩ L₂',
        LangOp.complement: 'L̄',
        LangOp.difference: 'L₁ − L₂',
        LangOp.reverse: 'Lᴿ',
        LangOp.homomorphism: 'h(L)',
        LangOp.rightQuotient: 'L/a',
      }[this]!;

  String get description => const {
        LangOp.union: 'Cadenas en L₁ o en L₂',
        LangOp.concat: 'Cadenas de L₁ seguidas de L₂',
        LangOp.kleene: 'Cero o más repeticiones de cadenas de L',
        LangOp.intersection: 'Cadenas en L₁ y en L₂',
        LangOp.complement: 'Cadenas sobre Σ que NO están en L',
        LangOp.difference: 'Cadenas en L₁ pero no en L₂',
        LangOp.reverse: 'Cadenas de L escritas al revés',
        LangOp.homomorphism: 'Sustituye cada símbolo por una cadena',
        LangOp.rightQuotient: '{ w | wa ∈ L } para un símbolo a',
      }[this]!;

  bool get isBinary =>
      this == LangOp.union ||
      this == LangOp.concat ||
      this == LangOp.intersection ||
      this == LangOp.difference;

  bool get needsParam =>
      this == LangOp.homomorphism || this == LangOp.rightQuotient;

  String get category => const {
        LangOp.union: 'Definición',
        LangOp.concat: 'Definición',
        LangOp.kleene: 'Definición',
        LangOp.intersection: 'Cerradura',
        LangOp.complement: 'Cerradura',
        LangOp.difference: 'Cerradura',
        LangOp.reverse: 'Transformación',
        LangOp.homomorphism: 'Transformación',
        LangOp.rightQuotient: 'Transformación',
      }[this]!;

  Color get color => const {
        LangOp.union: Color(0xFF3182CE),
        LangOp.concat: Color(0xFF2B6CB0),
        LangOp.kleene: Color(0xFF2C7A7B),
        LangOp.intersection: Color(0xFF38A169),
        LangOp.complement: Color(0xFFD69E2E),
        LangOp.difference: Color(0xFFE53E3E),
        LangOp.reverse: Color(0xFF805AD5),
        LangOp.homomorphism: Color(0xFFDD6B20),
        LangOp.rightQuotient: Color(0xFF2D3748),
      }[this]!;

  IconData get icon => const {
        LangOp.union: Icons.call_merge_rounded,
        LangOp.concat: Icons.link_rounded,
        LangOp.kleene: Icons.all_inclusive_rounded,
        LangOp.intersection: Icons.join_inner_rounded,
        LangOp.complement: Icons.flip_rounded,
        LangOp.difference: Icons.remove_circle_outline_rounded,
        LangOp.reverse: Icons.swap_horiz_rounded,
        LangOp.homomorphism: Icons.transform_rounded,
        LangOp.rightQuotient: Icons.format_quote_rounded,
      }[this]!;
}

// ════════════════════════════════════════════════════════════════════════════
// Main Screen – 3 modules via TabBar
// ════════════════════════════════════════════════════════════════════════════

class LenguajesScreen extends StatefulWidget {
  const LenguajesScreen({super.key});

  @override
  State<LenguajesScreen> createState() => _LenguajesScreenState();
}

class _LenguajesScreenState extends State<LenguajesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Autómatas y Lenguajes'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        bottom: TabBar(
          controller: _tab,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(icon: Icon(Icons.schema_rounded, size: 15), text: 'AFN → AFD'),
            Tab(icon: Icon(Icons.calculate_rounded, size: 15), text: 'Operaciones'),
            Tab(icon: Icon(Icons.auto_fix_high_rounded, size: 15), text: 'Simplificación'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _ConstructorTab(),
          _OperacionesTab(),
          _SimplificacionTab(),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Tab 1 – Constructor de Autómata (NFA → DFA)
// ════════════════════════════════════════════════════════════════════════════

class _ConstructorTab extends StatefulWidget {
  const _ConstructorTab();

  @override
  State<_ConstructorTab> createState() => _ConstructorTabState();
}

class _ConstructorTabState extends State<_ConstructorTab>
    with AutomaticKeepAliveClientMixin {
  List<StateNode> _states = [];
  List<TransitionEdge> _edges = [];
  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  List<StateNode>? _dfaStates;
  List<TransitionEdge>? _dfaEdges;
  bool _showingDfa = false;

  final _singleCtrl = TextEditingController();
  final _multiCtrl = TextEditingController();
  bool _multiMode = false;
  bool? _singleResult;
  List<_StringResult>? _multiResults;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _singleCtrl.dispose();
    _multiCtrl.dispose();
    super.dispose();
  }

  bool get _isEmpty => _states.isEmpty;
  List<StateNode> get _activeStates => _showingDfa ? (_dfaStates ?? _states) : _states;
  List<TransitionEdge> get _activeEdges => _showingDfa ? (_dfaEdges ?? _edges) : _edges;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  void _clearAll() {
    setState(() {
      _states = [];
      _edges = [];
      _dfaStates = null;
      _dfaEdges = null;
      _showingDfa = false;
      _singleResult = null;
      _multiResults = null;
    });
  }

  void _convertToDfa() {
    if (_states.isEmpty) { _snack('El autómata está vacío'); return; }
    try {
      final nfaTrans = _buildNfaTrans(_states, _edges);
      final alphabet = _extractAlphabet(_edges).where((s) => s != 'ε').toSet();
      if (alphabet.isEmpty) { _snack('El autómata no tiene símbolos en el alfabeto'); return; }
      final initialId = _states.firstWhere((s) => s.isInitial, orElse: () => _states.first).id;
      final acceptIds = _states.where((s) => s.isAccepting).map((s) => s.id).toSet();
      final dfa = _nfaToMinDfa(nfaTrans, alphabet, initialId, acceptIds);
      final (dfaStates, dfaEdges) = _dfaToWidgets(dfa);
      setState(() {
        _dfaStates = dfaStates;
        _dfaEdges = dfaEdges;
        _showingDfa = true;
        _singleResult = null;
        _multiResults = null;
      });
      Future.delayed(const Duration(milliseconds: 100),
          () => _canvasKey.currentState?.fitToScreen());
    } catch (e) {
      _snack('Error en la conversión: $e');
    }
  }

  void _backToNfa() {
    setState(() {
      _showingDfa = false;
      _singleResult = null;
      _multiResults = null;
    });
    Future.delayed(const Duration(milliseconds: 80),
        () => _canvasKey.currentState?.fitToScreen());
  }

  bool _simulate(String input, List<StateNode> states, List<TransitionEdge> edges) {
    if (states.isEmpty) return false;
    if (_showingDfa) {
      final initial = states.firstWhere((s) => s.isInitial, orElse: () => states.first);
      var cur = initial.id;
      bool dead = false;
      for (final ch in input.split('')) {
        final edge = edges.firstWhere(
          (e) => e.from == cur && e.label.split(',').map((l) => l.trim()).contains(ch),
          orElse: () => TransitionEdge(from: '', to: '', label: ''),
        );
        if (edge.from.isEmpty) { dead = true; break; }
        cur = edge.to;
      }
      return !dead && states.any((s) => s.id == cur && s.isAccepting);
    } else {
      final nfaTrans = _buildNfaTrans(states, edges);
      final alphabet = _extractAlphabet(edges).where((s) => s != 'ε').toSet();
      final initialId = states.firstWhere((s) => s.isInitial, orElse: () => states.first).id;
      final acceptIds = states.where((s) => s.isAccepting).map((s) => s.id).toSet();
      final dfa = _nfaToMinDfa(nfaTrans, alphabet, initialId, acceptIds);
      var cur = dfa.initial;
      bool dead = false;
      for (final ch in input.split('')) {
        final nxt = dfa.trans[cur]?[ch];
        if (nxt == null) { dead = true; break; }
        cur = nxt;
      }
      return !dead && dfa.accepting.contains(cur);
    }
  }

  void _testSingle() {
    if (_isEmpty) { _snack('El autómata está vacío'); return; }
    setState(() {
      _singleResult = _simulate(_singleCtrl.text, _activeStates, _activeEdges);
      _multiResults = null;
    });
  }

  void _testMulti() {
    if (_isEmpty) { _snack('El autómata está vacío'); return; }
    final lines = _multiCtrl.text.split('\n').map((l) => l.trim()).toList();
    if (lines.isEmpty) { _snack('Ingresa al menos una cadena'); return; }
    final results = lines.map((line) => _StringResult(
          string: line.isEmpty ? 'ε' : line,
          accepted: _simulate(line, _activeStates, _activeEdges),
        )).toList();
    setState(() {
      _multiResults = results;
      _singleResult = null;
    });
  }

  // ── Import / Export ────────────────────────────────────────────────────────

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  String _buildFsam() {
    // Export whichever view is active: DFA if showing conversion, else NFA
    final src = _activeStates;
    final edg = _activeEdges;
    final statesJson = src.map((s) =>
        {'id': s.id, 'isInitial': s.isInitial, 'isAccepting': s.isAccepting}).toList();
    final edgesJson = edg.map((e) =>
        {'from': e.from, 'to': e.to, 'label': e.label}).toList();
    final alphabet = edg
        .expand((e) => e.label.split(',').map((l) => l.trim()))
        .toSet().toList()..sort();
    const enc = JsonEncoder.withIndent('  ');
    return enc.convert({
      'fsam_version': '1.0',
      'type': 'FA',
      'states': statesJson,
      'alphabet': alphabet,
      'transitions': edgesJson,
    });
  }

  String _buildJff() {
    final src = _activeStates;
    final edg = _activeEdges;
    final stateIds = {for (var i = 0; i < src.length; i++) src[i].id: i};
    final cols = src.length > 4 ? 4 : (src.isEmpty ? 1 : src.length);
    const sp = 120.0;
    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<structure>')
      ..writeln('  <type>fa</type>')
      ..writeln('  <automaton>');
    for (var i = 0; i < src.length; i++) {
      final s = src[i];
      final x = sp + (i % cols) * sp * 2;
      final y = sp + (i ~/ cols) * sp * 2;
      sb.writeln('    <state id="${stateIds[s.id]}" name="${_xmlEsc(s.id)}">');
      sb.writeln('      <x>${x.toStringAsFixed(1)}</x>');
      sb.writeln('      <y>${y.toStringAsFixed(1)}</y>');
      if (s.isInitial)   sb.writeln('      <initial/>');
      if (s.isAccepting) sb.writeln('      <final/>');
      sb.writeln('    </state>');
    }
    for (final e in edg) {
      for (final sym in e.label.split(',').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        if (!stateIds.containsKey(e.from) || !stateIds.containsKey(e.to)) continue;
        sb
          ..writeln('    <transition>')
          ..writeln('      <from>${stateIds[e.from]}</from>')
          ..writeln('      <to>${stateIds[e.to]}</to>')
          ..writeln('      <read>${sym == 'ε' ? '' : _xmlEsc(sym)}</read>')
          ..writeln('    </transition>');
      }
    }
    sb..writeln('  </automaton>')..writeln('</structure>');
    return sb.toString();
  }

  void _loadFromFsam(String text) {
    try {
      final data = jsonDecode(text) as Map<String, dynamic>;
      if (data['fsam_version'] != '1.0' || data['type'] != 'FA') {
        _snack('Archivo FSAM no válido para autómata finito'); return;
      }
      final rawStates = data['states'] as List? ?? [];
      final rawEdges  = data['transitions'] as List? ?? [];
      setState(() {
        _states = rawStates.map((s) => StateNode(
          id: s['id'] as String,
          isInitial:   s['isInitial']   == true,
          isAccepting: s['isAccepting'] == true,
        )).toList();
        _edges = rawEdges.map((e) => TransitionEdge(
          from:  e['from']  as String,
          to:    e['to']    as String,
          label: e['label'] as String,
        )).toList();
        _dfaStates = null; _dfaEdges = null; _showingDfa = false;
        _singleResult = null; _multiResults = null;
      });
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.fitToScreen());
      _snack('✅ Autómata cargado desde FSAM');
    } catch (e) { _snack('Error al parsear FSAM: $e'); }
  }

  void _loadFromJff(String xml) {
    try {
      final stateRx = RegExp(
          r'<state\s+id="(\d+)"\s+name="([^"]+)">(.*?)</state>', dotAll: true);
      final idToName = <String, String>{};
      final newStates = <StateNode>[];
      for (final m in stateRx.allMatches(xml)) {
        final id = m.group(1)!; final name = m.group(2)!; final body = m.group(3)!;
        idToName[id] = name;
        newStates.add(StateNode(
          id: name,
          isInitial:   body.contains('<initial'),
          isAccepting: body.contains('<final'),
        ));
      }
      if (newStates.isEmpty) { _snack('JFF inválido: sin estados'); return; }
      final transRx = RegExp(r'<transition>(.*?)</transition>', dotAll: true);
      final newEdges = <TransitionEdge>[];
      for (final m in transRx.allMatches(xml)) {
        final body = m.group(1)!;
        String tag(String t) =>
            RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(body)?.group(1)?.trim() ?? '';
        final from = idToName[tag('from')] ?? '';
        final to   = idToName[tag('to')]   ?? '';
        if (from.isEmpty || to.isEmpty) continue;
        final sym  = tag('read').isEmpty ? 'ε' : tag('read');
        final idx  = newEdges.indexWhere((e) => e.from == from && e.to == to);
        if (idx >= 0) {
          newEdges[idx] = TransitionEdge(
              from: from, to: to, label: '${newEdges[idx].label},$sym');
        } else {
          newEdges.add(TransitionEdge(from: from, to: to, label: sym));
        }
      }
      setState(() {
        _states = newStates; _edges = newEdges;
        _dfaStates = null; _dfaEdges = null; _showingDfa = false;
        _singleResult = null; _multiResults = null;
      });
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.fitToScreen());
      _snack('✅ Autómata cargado desde JFF');
    } catch (e) { _snack('Error al parsear JFF: $e'); }
  }

  /// Shows a bottom sheet that lets the user choose: share as file OR copy as code.
  Future<void> _exportChoiceDialog(String content, String fileName, String fmt) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Text('Exportar · $fmt',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('¿Cómo deseas exportar "$fileName"?',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.save_rounded, color: AppColors.primary),
            title: Text('Guardar como $fileName'),
            subtitle: const Text(
              'En Windows/Mac/Linux abre "Guardar como…". '
              'En móvil abre el menú de compartir del sistema.',
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () async {
              Navigator.pop(context);
              await _doShareFile(content, fileName);
            },
          ),
          const SizedBox(height: 10),
          ListTile(
            leading: const Icon(Icons.code_rounded, color: AppColors.primary),
            title: const Text('Ver / copiar código'),
            subtitle: const Text(
              'Muestra el contenido del archivo para copiarlo manualmente.',
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () {
              Navigator.pop(context);
              _showCodeDialog(fmt, content, fileName);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doShareFile(String content, String fileName) async {
    final result = await platformSaveFile(content, fileName);
    if (result == null) {
      // Web: download triggered automatically, or mobile share sheet opened.
      // On mobile/share failure we fall through to the code dialog.
      if (mounted) _showCodeDialog(fileName, content, fileName);
    } else if (result.isNotEmpty && mounted) {
      _snack('✅ Guardado en: $result');
    }
    // empty string → user cancelled → do nothing
  }

  void _showCodeDialog(String title, String content, String fileName) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(children: [
          const Icon(Icons.code_rounded, color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          Flexible(child: Text(title, style: const TextStyle(fontSize: 15))),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Copia el contenido y guárdalo como $fileName',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Container(
              height: 200,
              decoration: BoxDecoration(color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: SelectableText(content,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
          FilledButton.icon(
            icon: const Icon(Icons.copy, size: 14),
            label: const Text('Copiar'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: content));
              Navigator.pop(context);
              messenger.showSnackBar(const SnackBar(
                  content: Text('✅ Copiado al portapapeles'),
                  duration: Duration(seconds: 2)));
            },
          ),
        ],
      ),
    );
  }

  /// Shows a bottom sheet that lets the user choose: pick file OR paste code.
  Future<void> _importChoiceDialog(
      String hint, String fmt, void Function(String) onImport) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Text('Importar · $fmt',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('¿Cómo deseas cargar el autómata?',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.upload_file_rounded, color: AppColors.primary),
            title: const Text('Seleccionar archivo'),
            subtitle: const Text('Abre el selector de archivos del sistema'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () async {
              Navigator.pop(context);
              await _doPickFile(onImport);
            },
          ),
          const SizedBox(height: 10),
          ListTile(
            leading: const Icon(Icons.paste_rounded, color: AppColors.primary),
            title: const Text('Pegar código'),
            subtitle: const Text('Escribe o pega el contenido del archivo directamente'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () {
              Navigator.pop(context);
              _showPasteDialog(hint, onImport);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doPickFile(void Function(String) onImport) async {
    try {
      final content = await platformPickFile();
      if (content == null) return; // cancelled
      onImport(content.trim());
    } catch (e) { _snack('Error al abrir archivo: $e'); }
  }

  void _showPasteDialog(String hint, void Function(String) onImport) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.paste_rounded, color: AppColors.primary, size: 18),
          SizedBox(width: 8),
          Text('Pegar contenido', style: TextStyle(fontSize: 15)),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pega el contenido del archivo aquí:',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl, maxLines: 9, minLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 10, color: AppColors.textHint),
                border: const OutlineInputBorder(), isDense: true,
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton.icon(
            icon: const Icon(Icons.check, size: 14),
            label: const Text('Cargar'),
            onPressed: () {
              Navigator.pop(context);
              onImport(ctrl.text.trim());
            },
          ),
        ],
      ),
    );
  }

  Future<void> _onFileAction(_NfaFileAction action) async {
    final suffix = _showingDfa ? 'dfa' : 'nfa';
    final active = _activeStates;
    switch (action) {
      case _NfaFileAction.saveFsam:
        if (active.isEmpty) { _snack('El autómata está vacío'); return; }
        await _exportChoiceDialog(_buildFsam(), 'automata_$suffix.fsam', 'FSAM');
      case _NfaFileAction.loadFsam:
        await _importChoiceDialog(
          '{\n  "fsam_version": "1.0",\n  "type": "FA",\n  ...\n}',
          'FSAM', _loadFromFsam);
      case _NfaFileAction.saveJff:
        if (active.isEmpty) { _snack('El autómata está vacío'); return; }
        await _exportChoiceDialog(_buildJff(), 'automata_$suffix.jff', 'JFF (JFLAP)');
      case _NfaFileAction.loadJff:
        await _importChoiceDialog(
          '<?xml version="1.0"?>\n<structure>\n  <type>fa</type>\n  ...\n</structure>',
          'JFF (JFLAP)', _loadFromJff);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      _buildHeader(),
      Expanded(child: _buildCanvas()),
      _buildTestPanel(),
    ]);
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(children: [
        Icon(Icons.schema_rounded, color: AppColors.primary, size: 15),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _showingDfa
                ? 'AFD  ·  ${_dfaStates?.length ?? 0} estados'
                : '${_states.length} estados · ${_edges.length} transiciones',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!_showingDfa && _states.isNotEmpty) ...[
          const SizedBox(width: 8),
          _AutoTypeBadge(states: _states, edges: _edges),
        ],
        const Spacer(),
        if (!_showingDfa && _states.isNotEmpty)
          _ActionButton(
            label: 'Transformar a AFD',
            icon: Icons.arrow_forward_rounded,
            color: const Color(0xFF805AD5),
            onTap: _convertToDfa,
          ),
        if (_showingDfa)
          _ActionButton(
            label: 'Editar NFA',
            icon: Icons.edit_rounded,
            color: AppColors.primary,
            onTap: _backToNfa,
          ),
        if (_states.isNotEmpty) ...[
          const SizedBox(width: 6),
          TextButton.icon(
            onPressed: _clearAll,
            icon: const Icon(Icons.clear_all, size: 16),
            label: const Text('Limpiar', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade400),
          ),
        ],
        // ── Import / Export ──────────────────────────────────────────────────
        const SizedBox(width: 4),
        PopupMenuButton<_NfaFileAction>(
          icon: const Icon(Icons.folder_rounded, size: 18, color: AppColors.primary),
          tooltip: 'Importar / Exportar',
          onSelected: _onFileAction,
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _NfaFileAction.saveFsam,
              child: Row(children: [
                Icon(Icons.save_alt_rounded, size: 16), SizedBox(width: 8),
                Text('Guardar como FSAM'),
              ]),
            ),
            const PopupMenuItem(
              value: _NfaFileAction.loadFsam,
              child: Row(children: [
                Icon(Icons.upload_file_rounded, size: 16), SizedBox(width: 8),
                Text('Cargar desde FSAM'),
              ]),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _NfaFileAction.saveJff,
              child: Row(children: [
                Icon(Icons.save_alt_rounded, size: 16), SizedBox(width: 8),
                Text('Guardar como JFF (JFLAP)'),
              ]),
            ),
            const PopupMenuItem(
              value: _NfaFileAction.loadJff,
              child: Row(children: [
                Icon(Icons.upload_file_rounded, size: 16), SizedBox(width: 8),
                Text('Cargar desde JFF (JFLAP)'),
              ]),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _buildCanvas() {
    return Stack(children: [
      if (!_showingDfa)
        Positioned(
          top: 8, left: 12, right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
            ),
            child: Row(children: [
              Icon(Icons.touch_app_rounded, color: AppColors.primary, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Toca → agregar estado  ·  Arrastra entre estados → transición  '
                  '·  Mantén presionado → editar  ·  Usa ε para transiciones vacías',
                  style: TextStyle(fontSize: 11, color: AppColors.primary, height: 1.3),
                ),
              ),
            ]),
          ),
        ),
      if (_showingDfa)
        Positioned(
          top: 8, left: 12, right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF805AD5).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF805AD5).withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF805AD5), size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AFD equivalente generado por construcción de subconjuntos  ·  '
                  '${_dfaStates?.length ?? 0} estados  ·  Arrastra para reorganizar',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF805AD5), height: 1.3),
                ),
              ),
            ]),
          ),
        ),
      Positioned.fill(
        top: 52,
        // editable:false → no crear/borrar; draggable:true → sí mover estados
        child: _showingDfa
            ? AutomatonCanvas(
                key: _canvasKey,
                states: _dfaStates ?? [],
                edges: _dfaEdges ?? [],
                editable: false,
                draggable: true,
                onStateAdded:      (node, _) {},
                onStateDeleted:    (_) {},
                onStateUpdated:    (_) {},
                onEdgeAdded:       (_) {},
                onEdgeDeleted:     (f, _) {},
                onPositionsChanged: (_) {},
              )
            : AutomatonCanvas(
                key: _canvasKey,
                states: _states,
                edges: _edges,
                editable: true,
                onStateAdded: (node, _) {
                  setState(() => _states.add(node));
                  Future.delayed(const Duration(milliseconds: 80),
                      () => _canvasKey.currentState?.fitToScreen());
                },
                onStateDeleted: (id) => setState(() {
                  _states.removeWhere((s) => s.id == id);
                  _edges.removeWhere((e) => e.from == id || e.to == id);
                }),
                onStateUpdated: (node) => setState(() {
                  final i = _states.indexWhere((s) => s.id == node.id);
                  if (i != -1) _states[i] = node;
                }),
                onEdgeAdded: (edge) => setState(() => _edges.add(edge)),
                onEdgeDeleted: (from, to) => setState(
                    () => _edges.removeWhere((e) => e.from == from && e.to == to)),
                onPositionsChanged: (_) {},
              ),
      ),
    ]);
  }

  Widget _buildTestPanel() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(children: [
            const Text('Probar cadenas',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary)),
            const Spacer(),
            _ModeToggle(
              multiMode: _multiMode,
              onToggle: (v) => setState(() {
                _multiMode = v;
                _singleResult = null;
                _multiResults = null;
              }),
            ),
          ]),
        ),
        if (!_multiMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _singleCtrl,
                  decoration: InputDecoration(
                    hintText: 'Ingresa una cadena… (vacío = ε)',
                    prefixIcon: const Icon(Icons.play_circle_outline, size: 18),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                  onSubmitted: (_) => _testSingle(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _testSingle,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Probar', style: TextStyle(fontSize: 13)),
              ),
              if (_singleResult != null) ...[
                const SizedBox(width: 8),
                _ResultBadge(accepted: _singleResult!),
              ],
            ]),
          ),
        if (_multiMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _multiCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Una cadena por línea:\nab\naab\nε',
                  isDense: true,
                  contentPadding: const EdgeInsets.all(10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _testMulti,
                    icon: const Icon(Icons.playlist_play_rounded, size: 17),
                    label: const Text('Probar todas', style: TextStyle(fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (_multiResults != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '${_multiResults!.where((r) => r.accepted).length}/${_multiResults!.length} aceptadas',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary),
                  ),
                ],
              ]),
              if (_multiResults != null) ...[
                const SizedBox(height: 8),
                _MultiResultList(results: _multiResults!),
              ],
            ]),
          ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Tab 2 – Operaciones sobre Lenguajes (texto + teclado de símbolos)
// ════════════════════════════════════════════════════════════════════════════

class _OperacionesTab extends StatefulWidget {
  const _OperacionesTab();

  @override
  State<_OperacionesTab> createState() => _OperacionesTabState();
}

class _OperacionesTabState extends State<_OperacionesTab>
    with TickerProviderStateMixin {
  int _langCount = 2;
  final List<TextEditingController> _langCtrls =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _langFocus =
      List.generate(4, (_) => FocusNode());
  late TabController _langTab;
  int _activeLang = 0;

  final _api = ApiService();
  LangOp? _selectedOp;
  int _op1Index = 0;
  int _op2Index = 1;
  String _quotientSymbol = '';
  final Map<String, TextEditingController> _homoCtrl = {};

  // Resultado: ahora guardamos la expresión regular (lo visible) y un AFD
  // interno del lenguaje resultante (usado solo para probar cadenas, nunca
  // se dibuja en la UI de esta pestaña).
  String? _resultRegex;
  _LocalDfa? _resultDfa;
  bool _loading = false;
  String? _error;
  String? _resultInfo;
  final _testCtrl = TextEditingController();
  bool? _testResult;

  static const List<Color> _langColors = [
    Color(0xFF3182CE),
    Color(0xFF38A169),
    Color(0xFF805AD5),
    Color(0xFFD69E2E),
  ];

  @override
  void initState() {
    super.initState();
    _langTab = TabController(length: _langCount, vsync: this);
    _langTab.addListener(() {
      if (_langTab.indexIsChanging) return;
      setState(() => _activeLang = _langTab.index);
    });
    for (int i = 0; i < 4; i++) {
      _langFocus[i].addListener(() {
        if (_langFocus[i].hasFocus) setState(() => _activeLang = i);
      });
    }
  }

  @override
  void dispose() {
    _langTab.dispose();
    _testCtrl.dispose();
    for (final c in _langCtrls) { c.dispose(); }
    for (final f in _langFocus) { f.dispose(); }
    for (final c in _homoCtrl.values) { c.dispose(); }
    super.dispose();
  }

  void _setLangCount(int n) {
    if (n < 1 || n > 4) return;
    _langTab.dispose();
    setState(() {
      _langCount = n;
      _langTab = TabController(length: n, vsync: this);
      _langTab.addListener(() {
        if (_langTab.indexIsChanging) return;
        setState(() => _activeLang = _langTab.index);
      });
      _op1Index = 0;
      _op2Index = n > 1 ? 1 : 0;
      _selectedOp = null;
      _resultRegex = null;
      _resultDfa = null;
      _error = null;
    });
  }

  void _selectOp(LangOp op) {
    for (final c in _homoCtrl.values) { c.dispose(); }
    _homoCtrl.clear();
    if (op == LangOp.homomorphism) {
      final regex = _langCtrls[_op1Index].text;
      if (regex.isNotEmpty) {
        final alpha = _extractAlphabetFromRegex(regex);
        for (final sym in alpha) { _homoCtrl[sym] = TextEditingController(); }
      }
    }
    setState(() {
      _selectedOp = op;
      _resultRegex = null;
      _resultDfa = null;
      _error = null;
      _testResult = null;
    });
  }

  // Insert symbol at cursor in the active language text field
  void _insertSymbol(String sym) {
    final ctrl = _langCtrls[_activeLang];
    final text = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    final newText = text.replaceRange(start, end, sym);
    ctrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + sym.length),
    );
  }

  void _backspaceSymbol() {
    final ctrl = _langCtrls[_activeLang];
    final text = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    if (start == end && start > 0) {
      // Delete one character before cursor
      final newText = text.replaceRange(start - 1, start, '');
      ctrl.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: start - 1),
      );
    } else if (start != end) {
      // Delete selection
      final newText = text.replaceRange(start, end, '');
      ctrl.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: start),
      );
    }
  }

  // ── Apply ─────────────────────────────────────────────────────────────────

  Future<void> _apply() async {
    final op = _selectedOp;
    if (op == null) return;

    final regex1 = _langCtrls[_op1Index].text.trim();
    final regex2 = op.isBinary ? _langCtrls[_op2Index].text.trim() : '';

    if (regex1.isEmpty) {
      setState(() => _error = 'L${_op1Index + 1} está vacío. Ingresa una expresión regular.');
      return;
    }
    if (op.isBinary && regex2.isEmpty) {
      setState(() => _error = 'L${_op2Index + 1} está vacío. Ingresa una expresión regular.');
      return;
    }
    if (op == LangOp.rightQuotient && _quotientSymbol.isEmpty) {
      setState(() => _error = 'Ingresa el símbolo a para el cociente L/a.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _resultRegex = null;
      _resultDfa = null;
      _testResult = null;
    });

    // Función auxiliar: calcula localmente y rellena _resultDfa + _resultRegex
    void computeLocal() {
      final dfa1 = _regexToLocalDfa(regex1);
      final dfa2 = op.isBinary ? _regexToLocalDfa(regex2) : null;

      _LocalDfa result;
      switch (op) {
        case LangOp.union:
          result = _localUnion(dfa1, dfa2!);
        case LangOp.concat:
          result = _localConcat(dfa1, dfa2!);
        case LangOp.kleene:
          result = _localKleene(dfa1);
        case LangOp.intersection:
          result = _localProduct(dfa1, dfa2!, accept: (a, b) => a && b);
        case LangOp.complement:
          result = _localComplement(dfa1);
        case LangOp.difference:
          result = _localProduct(dfa1, dfa2!, accept: (a, b) => a && !b);
        case LangOp.reverse:
          result = _localReverse(dfa1);
        case LangOp.homomorphism:
          result = _localHomomorphism(
              dfa1, {for (final e in _homoCtrl.entries) e.key: e.value.text});
        case LangOp.rightQuotient:
          result = _localRightQuotient(dfa1, _quotientSymbol);
      }
      _resultDfa = result;
      _resultRegex = _localDfaToRegex(result);
    }

    try {
      // Intenta primero la API (online); si falla, calcula offline.
      bool fromApi = false;
      try {
        final payload = <String, dynamic>{
          'operation': _apiOpName(op),
          'regex1': regex1,
          if (op.isBinary) 'regex2': regex2,
          if (op == LangOp.rightQuotient && _quotientSymbol.isNotEmpty)
            'symbol': _quotientSymbol,
          if (op == LangOp.homomorphism)
            'mapping': {for (final e in _homoCtrl.entries) e.key: e.value.text},
        };
        final result = await _api.langOperation(payload);
        final apiRegex = result['regex']?.toString();
        if (apiRegex != null && apiRegex.isNotEmpty) {
          _resultRegex = apiRegex;
          // El AFD interno se necesita para el botón "Probar cadena". Lo
          // calculamos a partir de la regex devuelta por la API para mantener
          // consistencia con la cadena que el usuario está viendo.
          _resultDfa = _regexToLocalDfa(apiRegex);
          fromApi = true;
        }
      } catch (_) {
        // sin internet o API caída → fallback offline
      }

      if (!fromApi) {
        computeLocal();
      }

      setState(() {
        _resultInfo = _buildInfo(op, regex1, regex2);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _buildInfo(LangOp op, String r1, String r2) {
    // Alfabeto: lo derivamos del AFD interno del resultado (el dibujo del
    // autómata ya no se muestra, pero seguimos teniendo el AFD para test).
    final alpha = _resultDfa?.alphabet ?? <String>{};
    final alphaStr =
        alpha.isEmpty ? '∅' : '{${(alpha.toList()..sort()).join(', ')}}';
    final lbl = op.isBinary
        ? '(${_labelForRegex(r1)}) ${op.formula} (${_labelForRegex(r2)})'
        : '${op.formula}(${_labelForRegex(r1)})';
    return '$lbl  ·  Σ = $alphaStr';
  }

  String _labelForRegex(String r) => r.length > 10 ? '${r.substring(0, 10)}…' : r;

  void _testOnResult() {
    final dfa = _resultDfa;
    if (dfa == null || dfa.states.isEmpty) return;
    var cur = dfa.initial;
    bool dead = false;
    for (final ch in _testCtrl.text.split('')) {
      final t = dfa.trans[cur]?[ch];
      if (t == null) { dead = true; break; }
      cur = t;
    }
    setState(() => _testResult = !dead && dfa.accepting.contains(cur));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _buildLangCountHeader(),
      _buildLangInputSection(),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _buildOperandSelector(),
            const SizedBox(height: 12),
            _buildOpGrid(),
            if (_selectedOp != null) ...[
              const SizedBox(height: 4),
              _buildOpDescription(),
              if (_selectedOp!.needsParam) ...[
                const SizedBox(height: 12),
                _buildParamsCard(),
              ],
              const SizedBox(height: 12),
              _buildApplyButton(),
            ],
            if (_loading) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator(color: AppColors.primary)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              _buildErrorCard(),
            ],
            if (_resultRegex != null) ...[
              const SizedBox(height: 14),
              _buildResultSection(),
            ],
            const SizedBox(height: 20),
          ]),
        ),
      ),
    ]);
  }

  Widget _buildLangCountHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(children: [
        const Icon(Icons.layers_rounded, color: AppColors.textSecondary, size: 15),
        const SizedBox(width: 6),
        const Text('Lenguajes:',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600,
                color: AppColors.textSecondary)),
        const SizedBox(width: 10),
        _CountStepper(
          value: _langCount, min: 1, max: 4,
          onDecrement: () => _setLangCount(_langCount - 1),
          onIncrement: () => _setLangCount(_langCount + 1),
        ),
        const Spacer(),
        Text(_langCount == 1 ? 'Solo L₁' : 'L₁ … L$_langCount',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ]),
    );
  }

  Widget _buildLangInputSection() {
    return Container(
      color: AppColors.surface,
      child: Column(children: [
        // Language tabs
        TabBar(
          controller: _langTab,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          isScrollable: _langCount > 2,
          tabs: List.generate(_langCount, (i) => Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8, height: 8,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                    color: _langColors[i], shape: BoxShape.circle),
              ),
              Text('L${i + 1}'),
            ]),
          )),
        ),
        // Active language input
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _langColors[_activeLang].withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: _langColors[_activeLang].withValues(alpha: 0.4)),
              ),
              child: Text(
                'L${_activeLang + 1} =',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: _langColors[_activeLang]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _langCtrls[_activeLang],
                focusNode: _langFocus[_activeLang],
                style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Ej: a+b*  ·  (a|b)*  ·  aa*bb*',
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                        color: _langColors[_activeLang].withValues(alpha: 0.4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _langColors[_activeLang]),
                  ),
                ),
              ),
            ),
          ]),
        ),
        // Symbol keyboard
        _SymbolKeyboard(
          accent: _langColors[_activeLang],
          onSymbol: _insertSymbol,
          onBackspace: _backspaceSymbol,
        ),
        Divider(height: 1, color: AppColors.border),
      ]),
    );
  }

  Widget _buildOperandSelector() {
    if (_selectedOp == null) return const SizedBox.shrink();
    final op = _selectedOp!;
    if (!op.isBinary && !op.needsParam) return const SizedBox.shrink();
    if (_langCount < 2 && op.isBinary) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.orange),
          const SizedBox(width: 8),
          const Text('Necesitas al menos 2 lenguajes para esta operación.',
              style: TextStyle(fontSize: 12, color: Colors.orange)),
          const Spacer(),
          TextButton(onPressed: () => _setLangCount(2), child: const Text('Agregar L₂')),
        ]),
      );
    }
    if (!op.isBinary) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: op.color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: op.color.withValues(alpha: 0.2)),
      ),
      child: Row(children: [
        Text('Operandos:',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: op.color)),
        const SizedBox(width: 10),
        _LangDropdown(
          label: 'L₁', value: _op1Index, count: _langCount, color: op.color,
          onChanged: (v) => setState(() => _op1Index = v),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            op.title.contains('iferencia')
                ? '−'
                : op.title.contains('ntersec')
                    ? '∩'
                    : op.title.contains('nión') ? '∪' : '·',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: op.color),
          ),
        ),
        _LangDropdown(
          label: 'L₂', value: _op2Index, count: _langCount, color: op.color,
          onChanged: (v) => setState(() => _op2Index = v),
        ),
      ]),
    );
  }

  Widget _buildOpGrid() {
    const groups = {
      'Definición': [LangOp.union, LangOp.concat, LangOp.kleene],
      'Cerradura': [LangOp.intersection, LangOp.complement, LangOp.difference],
      'Transformación': [LangOp.reverse, LangOp.homomorphism, LangOp.rightQuotient],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: groups.entries.map((group) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(group.key.toUpperCase(),
                style: const TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary, letterSpacing: 1)),
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.1,
            children: group.value.map((op) => _OpCard(
              op: op,
              selected: _selectedOp == op,
              onTap: () => _selectOp(op),
            )).toList(),
          ),
          const SizedBox(height: 14),
        ],
      )).toList(),
    );
  }

  Widget _buildOpDescription() {
    final op = _selectedOp!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: op.color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: op.color.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Icon(Icons.info_outline_rounded, color: op.color, size: 16),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(op.formula,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14,
                    color: op.color, letterSpacing: 0.3)),
            const SizedBox(height: 2),
            Text(op.description,
                style: TextStyle(
                    fontSize: 11.5,
                    color: op.color.withValues(alpha: 0.85),
                    height: 1.3)),
          ]),
        ),
      ]),
    );
  }

  Widget _buildParamsCard() {
    final op = _selectedOp!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.tune_rounded, size: 15, color: op.color),
          const SizedBox(width: 6),
          Text('Parámetros',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13, color: op.color)),
        ]),
        const SizedBox(height: 12),
        if (op == LangOp.rightQuotient) ...[
          const Text('Símbolo a  (L/a = { w | wa ∈ L })',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.3)),
          const SizedBox(height: 8),
          SizedBox(
            width: 120,
            child: TextField(
              maxLength: 1,
              onChanged: (v) => setState(() => _quotientSymbol = v.trim()),
              decoration: InputDecoration(
                hintText: 'ej: a',
                counterText: '',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: op.color),
                ),
              ),
            ),
          ),
        ],
        if (op == LangOp.homomorphism) ...[
          Row(children: [
            const Expanded(
              child: Text('Define h(símbolo) → cadena del nuevo alfabeto:',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary, height: 1.3)),
            ),
            TextButton.icon(
              onPressed: () {
                final regex = _langCtrls[_op1Index].text;
                for (final c in _homoCtrl.values) { c.dispose(); }
                _homoCtrl.clear();
                if (regex.isNotEmpty) {
                  final alpha = _extractAlphabetFromRegex(regex);
                  for (final sym in alpha) { _homoCtrl[sym] = TextEditingController(); }
                }
                setState(() {});
              },
              icon: const Icon(Icons.refresh, size: 14),
              label: const Text('Recargar', style: TextStyle(fontSize: 11)),
            ),
          ]),
          const SizedBox(height: 10),
          if (_homoCtrl.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.orange),
                const SizedBox(width: 6),
                Text('Ingresa una regex en L${_op1Index + 1} primero.',
                    style: const TextStyle(fontSize: 11, color: Colors.orange)),
              ]),
            )
          else
            ..._homoCtrl.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Container(
                      width: 46, height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: op.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: op.color.withValues(alpha: 0.3)),
                      ),
                      child: Text('h(${entry.key})',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: op.color, fontSize: 11)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('=',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: op.color, fontSize: 16)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: entry.value,
                        decoration: InputDecoration(
                          hintText: 'cadena (vacío = ε)',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: op.color),
                          ),
                        ),
                      ),
                    ),
                  ]),
                )),
        ],
      ]),
    );
  }

  Widget _buildApplyButton() {
    final op = _selectedOp!;
    return ElevatedButton.icon(
      onPressed: _loading ? null : _apply,
      icon: Icon(op.icon, size: 18),
      label: Text('Aplicar  ${op.formula}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      style: ElevatedButton.styleFrom(
        backgroundColor: op.color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: op.color.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
        const SizedBox(width: 8),
        Expanded(
            child: Text(_error!,
                style: const TextStyle(color: Colors.red, fontSize: 12.5))),
      ]),
    );
  }

  Widget _buildResultSection() {
    final op = _selectedOp;
    final accent = op?.color ?? AppColors.primary;
    final regex = _resultRegex ?? '';
    final isEmpty   = regex == '∅';
    final isEpsilon = regex == 'ε';

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // ── Encabezado: fórmula y alfabeto ─────────────────────────────────────
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          Icon(Icons.functions_rounded, color: accent, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _resultInfo ?? 'Lenguaje resultante',
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13, color: accent),
            ),
          ),
        ]),
      ),

      // ── Tarjeta con la regex resultante ────────────────────────────────────
      Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Etiqueta "Lₙᵤₑᵥₒ ="
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'L_resultado =',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: accent),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Copiar regex',
                onPressed: regex.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: regex));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Regex copiada al portapapeles'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                icon: const Icon(Icons.copy_rounded, size: 18),
                color: accent,
                splashRadius: 18,
                visualDensity: VisualDensity.compact,
              ),
            ]),
            const SizedBox(height: 10),

            // La expresión regular (estilo monospace y resaltada)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: SelectableText(
                regex,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isEmpty
                      ? Colors.red.shade700
                      : (isEpsilon ? Colors.orange.shade800 : accent),
                  letterSpacing: 0.4,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            // Pista interpretativa según el caso
            if (isEmpty) ...[
              const SizedBox(height: 8),
              Row(children: [
                Icon(Icons.info_outline, size: 13, color: Colors.red.shade700),
                const SizedBox(width: 6),
                Text('Lenguaje vacío — ninguna cadena pertenece a L.',
                    style: TextStyle(
                        fontSize: 11.5, color: Colors.red.shade700)),
              ]),
            ] else if (isEpsilon) ...[
              const SizedBox(height: 8),
              Row(children: [
                Icon(Icons.info_outline,
                    size: 13, color: Colors.orange.shade800),
                const SizedBox(width: 6),
                Text('Lenguaje { ε } — solo acepta la cadena vacía.',
                    style: TextStyle(
                        fontSize: 11.5, color: Colors.orange.shade800)),
              ]),
            ],
          ],
        ),
      ),

      const SizedBox(height: 12),

      // ── Probar cadena sobre el lenguaje resultante ─────────────────────────
      if (!isEmpty)
        Row(children: [
          Expanded(
            child: TextField(
              controller: _testCtrl,
              decoration: InputDecoration(
                hintText: 'Probar cadena en el lenguaje resultante…',
                prefixIcon: const Icon(Icons.play_circle_outline, size: 18),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: accent),
                ),
              ),
              onSubmitted: (_) => _testOnResult(),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _testOnResult,
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Probar', style: TextStyle(fontSize: 13)),
          ),
          if (_testResult != null) ...[
            const SizedBox(width: 8),
            _ResultBadge(accepted: _testResult!),
          ],
        ]),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Tab 3 – Simplificación de estados  (Hopcroft minimization)
// ════════════════════════════════════════════════════════════════════════════

class _SimplificacionTab extends StatefulWidget {
  const _SimplificacionTab();

  @override
  State<_SimplificacionTab> createState() => _SimplificacionTabState();
}

class _SimplificacionTabState extends State<_SimplificacionTab>
    with AutomaticKeepAliveClientMixin {
  List<StateNode> _states = [];
  List<TransitionEdge> _edges = [];
  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  List<StateNode>? _minStates;
  List<TransitionEdge>? _minEdges;
  bool _showingMin = false;
  int? _savedCount;

  final _singleCtrl = TextEditingController();
  bool? _singleResult;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _singleCtrl.dispose();
    super.dispose();
  }

  bool get _isEmpty => _states.isEmpty;
  List<StateNode> get _activeStates => _showingMin ? (_minStates ?? _states) : _states;
  List<TransitionEdge> get _activeEdges => _showingMin ? (_minEdges ?? _edges) : _edges;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  void _clearAll() {
    setState(() {
      _states = [];
      _edges = [];
      _minStates = null;
      _minEdges = null;
      _showingMin = false;
      _savedCount = null;
      _singleResult = null;
    });
  }

  void _simplify() {
    if (_states.isEmpty) { _snack('El autómata está vacío'); return; }
    try {
      final nfaTrans = _buildNfaTrans(_states, _edges);
      final alphabet = _extractAlphabet(_edges).where((s) => s != 'ε').toSet();
      if (alphabet.isEmpty) { _snack('El autómata no tiene símbolos en el alfabeto'); return; }
      final initialId =
          _states.firstWhere((s) => s.isInitial, orElse: () => _states.first).id;
      final acceptIds =
          _states.where((s) => s.isAccepting).map((s) => s.id).toSet();
      // NFA → DFA → Minimize
      final dfa = _nfaToMinDfa(nfaTrans, alphabet, initialId, acceptIds);
      final minDfa = _minimizeDfa(dfa);
      final (ms, me) = _dfaToWidgets(minDfa);
      setState(() {
        _minStates = ms;
        _minEdges = me;
        _showingMin = true;
        _savedCount = _states.length - ms.length;
        _singleResult = null;
      });
      Future.delayed(const Duration(milliseconds: 100),
          () => _canvasKey.currentState?.fitToScreen());
    } catch (e) {
      _snack('Error en la simplificación: $e');
    }
  }

  void _backToOriginal() {
    setState(() {
      _showingMin = false;
      _singleResult = null;
    });
    Future.delayed(const Duration(milliseconds: 80),
        () => _canvasKey.currentState?.fitToScreen());
  }

  bool _simulate(String input) {
    final states = _activeStates;
    final edges = _activeEdges;
    if (states.isEmpty) return false;
    final nfaTrans = _buildNfaTrans(states, edges);
    final alphabet = _extractAlphabet(edges).where((s) => s != 'ε').toSet();
    final initialId =
        states.firstWhere((s) => s.isInitial, orElse: () => states.first).id;
    final acceptIds = states.where((s) => s.isAccepting).map((s) => s.id).toSet();
    final dfa = _nfaToMinDfa(nfaTrans, alphabet, initialId, acceptIds);
    var cur = dfa.initial;
    bool dead = false;
    for (final ch in input.split('')) {
      final nxt = dfa.trans[cur]?[ch];
      if (nxt == null) { dead = true; break; }
      cur = nxt;
    }
    return !dead && dfa.accepting.contains(cur);
  }

  // ── Import / Export (Simplificación) ─────────────────────────────────────

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  String _buildFsam() {
    final src = _activeStates; final edg = _activeEdges;
    final statesJson = src.map((s) =>
        {'id': s.id, 'isInitial': s.isInitial, 'isAccepting': s.isAccepting}).toList();
    final edgesJson = edg.map((e) =>
        {'from': e.from, 'to': e.to, 'label': e.label}).toList();
    final alphabet = edg
        .expand((e) => e.label.split(',').map((l) => l.trim()))
        .toSet().toList()..sort();
    const enc = JsonEncoder.withIndent('  ');
    return enc.convert({'fsam_version': '1.0', 'type': 'FA',
      'states': statesJson, 'alphabet': alphabet, 'transitions': edgesJson});
  }

  String _buildJff() {
    final src = _activeStates; final edg = _activeEdges;
    final stateIds = {for (var i = 0; i < src.length; i++) src[i].id: i};
    final cols = src.length > 4 ? 4 : (src.isEmpty ? 1 : src.length);
    const sp = 120.0;
    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<structure>')..writeln('  <type>fa</type>')..writeln('  <automaton>');
    for (var i = 0; i < src.length; i++) {
      final s = src[i]; final x = sp + (i % cols) * sp * 2; final y = sp + (i ~/ cols) * sp * 2;
      sb.writeln('    <state id="${stateIds[s.id]}" name="${_xmlEsc(s.id)}">');
      sb.writeln('      <x>${x.toStringAsFixed(1)}</x>');
      sb.writeln('      <y>${y.toStringAsFixed(1)}</y>');
      if (s.isInitial) sb.writeln('      <initial/>');
      if (s.isAccepting) sb.writeln('      <final/>');
      sb.writeln('    </state>');
    }
    for (final e in edg) {
      for (final sym in e.label.split(',').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        if (!stateIds.containsKey(e.from) || !stateIds.containsKey(e.to)) continue;
        sb..writeln('    <transition>')
          ..writeln('      <from>${stateIds[e.from]}</from>')
          ..writeln('      <to>${stateIds[e.to]}</to>')
          ..writeln('      <read>${sym == 'ε' ? '' : _xmlEsc(sym)}</read>')
          ..writeln('    </transition>');
      }
    }
    sb..writeln('  </automaton>')..writeln('</structure>');
    return sb.toString();
  }

  void _loadFromFsam(String text) {
    try {
      final data = jsonDecode(text) as Map<String, dynamic>;
      if (data['fsam_version'] != '1.0' || data['type'] != 'FA') {
        _snack('Archivo FSAM no válido'); return;
      }
      final rawS = data['states'] as List? ?? [];
      final rawE = data['transitions'] as List? ?? [];
      setState(() {
        _states = rawS.map((s) => StateNode(id: s['id'] as String,
            isInitial: s['isInitial'] == true, isAccepting: s['isAccepting'] == true)).toList();
        _edges = rawE.map((e) => TransitionEdge(from: e['from'] as String,
            to: e['to'] as String, label: e['label'] as String)).toList();
        _minStates = null; _minEdges = null; _showingMin = false;
        _savedCount = null; _singleResult = null;
      });
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.fitToScreen());
      _snack('✅ Autómata cargado desde FSAM');
    } catch (e) { _snack('Error al parsear FSAM: $e'); }
  }

  void _loadFromJff(String xml) {
    try {
      final stateRx = RegExp(
          r'<state\s+id="(\d+)"\s+name="([^"]+)">(.*?)</state>', dotAll: true);
      final idToName = <String, String>{}; final newStates = <StateNode>[];
      for (final m in stateRx.allMatches(xml)) {
        final id = m.group(1)!; final name = m.group(2)!; final body = m.group(3)!;
        idToName[id] = name;
        newStates.add(StateNode(id: name, isInitial: body.contains('<initial'),
            isAccepting: body.contains('<final')));
      }
      if (newStates.isEmpty) { _snack('JFF inválido'); return; }
      final transRx = RegExp(r'<transition>(.*?)</transition>', dotAll: true);
      final newEdges = <TransitionEdge>[];
      for (final m in transRx.allMatches(xml)) {
        final body = m.group(1)!;
        String tag(String t) =>
            RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(body)?.group(1)?.trim() ?? '';
        final from = idToName[tag('from')] ?? ''; final to = idToName[tag('to')] ?? '';
        if (from.isEmpty || to.isEmpty) continue;
        final sym = tag('read').isEmpty ? 'ε' : tag('read');
        final idx = newEdges.indexWhere((e) => e.from == from && e.to == to);
        if (idx >= 0) {
          newEdges[idx] = TransitionEdge(
              from: from, to: to, label: '${newEdges[idx].label},$sym');
        } else { newEdges.add(TransitionEdge(from: from, to: to, label: sym)); }
      }
      setState(() {
        _states = newStates; _edges = newEdges;
        _minStates = null; _minEdges = null; _showingMin = false;
        _savedCount = null; _singleResult = null;
      });
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.fitToScreen());
      _snack('✅ Autómata cargado desde JFF');
    } catch (e) { _snack('Error al parsear JFF: $e'); }
  }

  Future<void> _exportChoiceDialog(
      String content, String fileName, String fmt) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Text('Exportar · $fmt',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('¿Cómo deseas exportar "$fileName"?',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.save_rounded, color: AppColors.primary),
            title: Text('Guardar como $fileName'),
            subtitle: const Text(
              'En Windows/Mac/Linux abre "Guardar como…". '
              'En móvil abre el menú de compartir del sistema.',
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () async {
              Navigator.pop(context);
              await _doSaveFile(content, fileName, fmt);
            },
          ),
          const SizedBox(height: 10),
          ListTile(
            leading: const Icon(Icons.code_rounded, color: AppColors.primary),
            title: const Text('Ver / copiar código'),
            subtitle: const Text(
              'Muestra el contenido del archivo para copiarlo manualmente.',
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () { Navigator.pop(context); _showCodeDialog(fmt, content, fileName); },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  /// Smart save: web → browser download, desktop → Save As, mobile → share.
  Future<void> _doSaveFile(String content, String fileName, String fmt) async {
    final result = await platformSaveFile(content, fileName);
    if (result == null) {
      // Web download auto-triggered, or mobile share opened; if both failed show code.
      if (mounted) _showCodeDialog(fmt, content, fileName);
    } else if (result.isNotEmpty && mounted) {
      _snack('✅ Guardado en: $result');
    }
  }

  void _showCodeDialog(String title, String content, String fileName) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(context: context, builder: (_) => AlertDialog(
      title: Row(children: [
        const Icon(Icons.code_rounded, color: AppColors.primary, size: 18),
        const SizedBox(width: 8),
        Flexible(child: Text(title, style: const TextStyle(fontSize: 15))),
      ]),
      content: SizedBox(width: double.maxFinite, child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
        Text('Guárdalo como $fileName',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Container(height: 200,
          decoration: BoxDecoration(color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border)),
          child: SingleChildScrollView(padding: const EdgeInsets.all(10),
            child: SelectableText(content,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11))),
        ),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        FilledButton.icon(
          icon: const Icon(Icons.copy, size: 14), label: const Text('Copiar'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: content));
            Navigator.pop(context);
            messenger.showSnackBar(const SnackBar(
                content: Text('✅ Copiado al portapapeles'),
                duration: Duration(seconds: 2)));
          },
        ),
      ],
    ));
  }

  Future<void> _importChoiceDialog(
      String hint, String fmt, void Function(String) onImport) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Text('Importar · $fmt',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.upload_file_rounded, color: AppColors.primary),
            title: const Text('Seleccionar archivo'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () async {
              Navigator.pop(context);
              try {
                final content = await platformPickFile();
                if (content == null) return;
                onImport(content.trim());
              } catch (e) { _snack('Error al abrir archivo: $e'); }
            },
          ),
          const SizedBox(height: 10),
          ListTile(
            leading: const Icon(Icons.paste_rounded, color: AppColors.primary),
            title: const Text('Pegar código'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () {
              Navigator.pop(context);
              final ctrl = TextEditingController();
              showDialog(context: context, builder: (_) => AlertDialog(
                title: const Row(children: [
                  Icon(Icons.paste_rounded, color: AppColors.primary, size: 18),
                  SizedBox(width: 8),
                  Text('Pegar contenido', style: TextStyle(fontSize: 15)),
                ]),
                content: SizedBox(width: double.maxFinite, child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Pega el contenido del archivo aquí:',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  TextField(controller: ctrl, maxLines: 9, minLines: 6,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    decoration: InputDecoration(hintText: hint,
                      hintStyle: const TextStyle(fontSize: 10, color: AppColors.textHint),
                      border: const OutlineInputBorder(), isDense: true)),
                ])),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton.icon(
                    icon: const Icon(Icons.check, size: 14), label: const Text('Cargar'),
                    onPressed: () { Navigator.pop(context); onImport(ctrl.text.trim()); },
                  ),
                ],
              ));
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _onFileAction(_NfaFileAction action) async {
    final suffix = _showingMin ? 'min' : 'orig';
    final active = _activeStates;
    switch (action) {
      case _NfaFileAction.saveFsam:
        if (active.isEmpty) { _snack('El autómata está vacío'); return; }
        await _exportChoiceDialog(_buildFsam(), 'automata_$suffix.fsam', 'FSAM');
      case _NfaFileAction.loadFsam:
        await _importChoiceDialog(
          '{\n  "fsam_version": "1.0",\n  "type": "FA",\n  ...\n}',
          'FSAM', _loadFromFsam);
      case _NfaFileAction.saveJff:
        if (active.isEmpty) { _snack('El autómata está vacío'); return; }
        await _exportChoiceDialog(_buildJff(), 'automata_$suffix.jff', 'JFF (JFLAP)');
      case _NfaFileAction.loadJff:
        await _importChoiceDialog(
          '<?xml version="1.0"?>\n<structure>\n  <type>fa</type>\n  ...\n</structure>',
          'JFF (JFLAP)', _loadFromJff);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      _buildHeader(),
      Expanded(child: _buildCanvas()),
      _buildTestPanel(),
    ]);
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(children: [
        Icon(Icons.auto_fix_high_rounded, color: AppColors.primary, size: 15),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _showingMin
                ? 'AFD mínimo  ·  ${_minStates?.length ?? 0} estados'
                : '${_states.length} estados · ${_edges.length} transiciones',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!_showingMin && _states.isNotEmpty) ...[
          const SizedBox(width: 8),
          _AutoTypeBadge(states: _states, edges: _edges),
        ],
        if (_showingMin && (_savedCount ?? 0) >= 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
            ),
            child: Text(
              _savedCount == 0 ? '✓ Ya mínimo' : '−$_savedCount estados',
              style: const TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: Colors.green),
            ),
          ),
        ],
        const Spacer(),
        if (!_showingMin && _states.isNotEmpty)
          _ActionButton(
            label: 'Simplificar',
            icon: Icons.auto_fix_high_rounded,
            color: const Color(0xFF38A169),
            onTap: _simplify,
          ),
        if (_showingMin)
          _ActionButton(
            label: 'Editar original',
            icon: Icons.edit_rounded,
            color: AppColors.primary,
            onTap: _backToOriginal,
          ),
        if (_states.isNotEmpty) ...[
          const SizedBox(width: 6),
          TextButton.icon(
            onPressed: _clearAll,
            icon: const Icon(Icons.clear_all, size: 16),
            label: const Text('Limpiar', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade400),
          ),
        ],
        // ── Import / Export ──────────────────────────────────────────────────
        const SizedBox(width: 4),
        PopupMenuButton<_NfaFileAction>(
          icon: const Icon(Icons.folder_rounded, size: 18, color: AppColors.primary),
          tooltip: 'Importar / Exportar',
          onSelected: _onFileAction,
          itemBuilder: (_) => [
            const PopupMenuItem(value: _NfaFileAction.saveFsam,
              child: Row(children: [Icon(Icons.save_alt_rounded, size: 16), SizedBox(width: 8), Text('Guardar como FSAM')])),
            const PopupMenuItem(value: _NfaFileAction.loadFsam,
              child: Row(children: [Icon(Icons.upload_file_rounded, size: 16), SizedBox(width: 8), Text('Cargar desde FSAM')])),
            const PopupMenuDivider(),
            const PopupMenuItem(value: _NfaFileAction.saveJff,
              child: Row(children: [Icon(Icons.save_alt_rounded, size: 16), SizedBox(width: 8), Text('Guardar como JFF (JFLAP)')])),
            const PopupMenuItem(value: _NfaFileAction.loadJff,
              child: Row(children: [Icon(Icons.upload_file_rounded, size: 16), SizedBox(width: 8), Text('Cargar desde JFF (JFLAP)')])),
          ],
        ),
      ]),
    );
  }

  Widget _buildCanvas() {
    final accent = _showingMin ? const Color(0xFF38A169) : AppColors.primary;
    return Stack(children: [
      if (!_showingMin)
        Positioned(
          top: 8, left: 12, right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
            ),
            child: Row(children: [
              Icon(Icons.touch_app_rounded, color: AppColors.primary, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dibuja tu AFN o AFD  ·  luego presiona "Simplificar" '
                  'para obtener el AFD con el mínimo número de estados',
                  style: TextStyle(fontSize: 11, color: AppColors.primary, height: 1.3),
                ),
              ),
            ]),
          ),
        ),
      if (_showingMin)
        Positioned(
          top: 8, left: 12, right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              Icon(Icons.check_circle_outline_rounded, color: accent, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AFD minimizado (algoritmo de llenado de tabla)  ·  '
                  '${_minStates?.length ?? 0} estados  ·  Arrastra para reorganizar',
                  style: TextStyle(fontSize: 11, color: accent, height: 1.3),
                ),
              ),
            ]),
          ),
        ),
      Positioned.fill(
        top: 52,
        // editable:false → no crear/borrar; draggable:true → sí mover estados
        child: _showingMin
            ? AutomatonCanvas(
                key: _canvasKey,
                states: _minStates ?? [],
                edges: _minEdges ?? [],
                editable: false,
                draggable: true,
                onStateAdded:      (node, _) {},
                onStateDeleted:    (_) {},
                onStateUpdated:    (_) {},
                onEdgeAdded:       (_) {},
                onEdgeDeleted:     (f, _) {},
                onPositionsChanged: (_) {},
              )
            : AutomatonCanvas(
                key: _canvasKey,
                states: _states,
                edges: _edges,
                editable: true,
                onStateAdded: (node, _) {
                  setState(() => _states.add(node));
                  Future.delayed(const Duration(milliseconds: 80),
                      () => _canvasKey.currentState?.fitToScreen());
                },
                onStateDeleted: (id) => setState(() {
                  _states.removeWhere((s) => s.id == id);
                  _edges.removeWhere((e) => e.from == id || e.to == id);
                }),
                onStateUpdated: (node) => setState(() {
                  final i = _states.indexWhere((s) => s.id == node.id);
                  if (i != -1) _states[i] = node;
                }),
                onEdgeAdded: (edge) => setState(() => _edges.add(edge)),
                onEdgeDeleted: (from, to) => setState(
                    () => _edges.removeWhere((e) => e.from == from && e.to == to)),
                onPositionsChanged: (_) {},
              ),
      ),
    ]);
  }

  Widget _buildTestPanel() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _singleCtrl,
              decoration: InputDecoration(
                hintText: 'Probar cadena en el autómata…',
                prefixIcon: const Icon(Icons.play_circle_outline, size: 18),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
              onSubmitted: (_) => setState(() {
                if (!_isEmpty) _singleResult = _simulate(_singleCtrl.text);
              }),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _isEmpty
                ? null
                : () => setState(() => _singleResult = _simulate(_singleCtrl.text)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Probar', style: TextStyle(fontSize: 13)),
          ),
          if (_singleResult != null) ...[
            const SizedBox(width: 8),
            _ResultBadge(accepted: _singleResult!),
          ],
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Symbol Keyboard
// ════════════════════════════════════════════════════════════════════════════

class _SymbolKeyboard extends StatelessWidget {
  final Color accent;
  final void Function(String) onSymbol;
  final VoidCallback onBackspace;

  const _SymbolKeyboard({
    required this.accent,
    required this.onSymbol,
    required this.onBackspace,
  });

  static const _row1 = ['ε', '|', '·', '*', '+', '?', '(', ')'];
  static const _row2 = ['a', 'b', 'c', 'd', 'e', 'f', '0', '1'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: AppColors.bg,
      child: Column(children: [
        // Row 1: special symbols
        Row(children: [
          ..._row1.map((s) => Expanded(
                child: _KbdBtn(sym: s, accent: accent, onTap: () => onSymbol(s)),
              )),
          Expanded(
            child: _KbdBtn(
              sym: '⌫',
              accent: Colors.red.shade400,
              isAction: true,
              onTap: onBackspace,
            ),
          ),
        ]),
        const SizedBox(height: 4),
        // Row 2: common letters + ∅
        Row(children: [
          ..._row2.map((s) => Expanded(
                child: _KbdBtn(sym: s, accent: accent, onTap: () => onSymbol(s)),
              )),
          Expanded(
            child: _KbdBtn(sym: '∅', accent: AppColors.textSecondary, onTap: () => onSymbol('∅')),
          ),
        ]),
      ]),
    );
  }
}

class _KbdBtn extends StatelessWidget {
  final String sym;
  final Color accent;
  final bool isAction;
  final VoidCallback onTap;

  const _KbdBtn({
    required this.sym,
    required this.accent,
    required this.onTap,
    this.isAction = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        height: 34,
        decoration: BoxDecoration(
          color: isAction
              ? accent.withValues(alpha: 0.1)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isAction
                ? accent.withValues(alpha: 0.4)
                : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          sym,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isAction ? accent : accent,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Small Widgets
// ════════════════════════════════════════════════════════════════════════════

class _AutoTypeBadge extends StatelessWidget {
  final List<StateNode> states;
  final List<TransitionEdge> edges;
  const _AutoTypeBadge({required this.states, required this.edges});

  @override
  Widget build(BuildContext context) {
    final hasEpsilon =
        edges.any((e) => e.label.split(',').map((s) => s.trim()).contains('ε'));
    final isNfa = hasEpsilon || _hasMultipleTransitions(edges);
    final label = hasEpsilon ? 'NFA-ε' : (isNfa ? 'NFA' : 'DFA');
    final color = hasEpsilon
        ? const Color(0xFFDD6B20)
        : (isNfa ? const Color(0xFF805AD5) : const Color(0xFF38A169));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w800,
              color: color, letterSpacing: 0.5)),
    );
  }

  bool _hasMultipleTransitions(List<TransitionEdge> edges) {
    final seen = <String>{};
    for (final e in edges) {
      for (final sym
          in e.label.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty)) {
        final key = '${e.from}:$sym';
        if (!seen.add(key)) return true;
      }
    }
    return false;
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ActionButton(
      {required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ]),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  final bool multiMode;
  final void Function(bool) onToggle;
  const _ModeToggle({required this.multiMode, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _toggleItem('Una', !multiMode, () => onToggle(false)),
        _toggleItem('Varias', multiMode, () => onToggle(true)),
      ]),
    );
  }

  Widget _toggleItem(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        alignment: Alignment.center,
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppColors.textSecondary)),
      ),
    );
  }
}

class _CountStepper extends StatelessWidget {
  final int value, min, max;
  final VoidCallback onDecrement, onIncrement;
  const _CountStepper(
      {required this.value, required this.min, required this.max,
       required this.onDecrement, required this.onIncrement});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _StepBtn(icon: Icons.remove, enabled: value > min, onTap: onDecrement),
      Container(
        width: 32,
        alignment: Alignment.center,
        child: Text('$value',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
      ),
      _StepBtn(icon: Icons.add, enabled: value < max, onTap: onIncrement),
    ]);
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  const _StepBtn({required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 26, height: 26,
        decoration: BoxDecoration(
          color: enabled ? AppColors.primary.withValues(alpha: 0.1) : AppColors.bg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
              color: enabled
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : AppColors.border),
        ),
        child: Icon(icon,
            size: 14,
            color: enabled ? AppColors.primary : AppColors.textSecondary),
      ),
    );
  }
}

class _LangDropdown extends StatelessWidget {
  final String label;
  final int value, count;
  final Color color;
  final void Function(int) onChanged;
  const _LangDropdown(
      {required this.label, required this.value, required this.count,
       required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isDense: true,
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: color),
          onChanged: (v) { if (v != null) onChanged(v); },
          items: List.generate(count, (i) => DropdownMenuItem(
            value: i,
            child: Text('L${i + 1}'),
          )),
        ),
      ),
    );
  }
}

class _MultiResultList extends StatelessWidget {
  final List<_StringResult> results;
  const _MultiResultList({required this.results});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 140),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: results.length,
          itemBuilder: (_, i) {
            final r = results[i];
            final c = r.accepted ? Colors.green : Colors.red;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: i.isEven ? AppColors.surface : AppColors.bg,
                border: Border(
                    bottom: i < results.length - 1
                        ? BorderSide(color: AppColors.border)
                        : BorderSide.none),
              ),
              child: Row(children: [
                Icon(
                    r.accepted ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: c, size: 15),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('"${r.string}"',
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 12))),
                Text(r.accepted ? 'Acepta' : 'Rechaza',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700, color: c)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _OpCard extends StatelessWidget {
  final LangOp op;
  final bool selected;
  final VoidCallback onTap;
  const _OpCard({required this.op, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? op.color : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? op.color : AppColors.border,
              width: selected ? 2.0 : 1.0),
          boxShadow: selected
              ? [
                  BoxShadow(
                      color: op.color.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3))
                ]
              : [],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(op.icon, color: selected ? Colors.white : op.color, size: 21),
          const SizedBox(height: 4),
          Text(op.title,
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textPrimary),
              textAlign: TextAlign.center, maxLines: 1,
              overflow: TextOverflow.ellipsis),
          Text(op.formula,
              style: TextStyle(
                  fontSize: 10,
                  color: selected ? Colors.white70 : op.color,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final bool accepted;
  const _ResultBadge({required this.accepted});

  @override
  Widget build(BuildContext context) {
    final c = accepted ? Colors.green : Colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
            accepted ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: c, size: 15),
        const SizedBox(width: 4),
        Text(accepted ? 'Acepta' : 'Rechaza',
            style: TextStyle(
                color: c, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Data models
// ════════════════════════════════════════════════════════════════════════════

class _StringResult {
  final String string;
  final bool accepted;
  const _StringResult({required this.string, required this.accepted});
}

// ════════════════════════════════════════════════════════════════════════════
// Local DFA / NFA  –  data structures
// ════════════════════════════════════════════════════════════════════════════

class _LocalDfa {
  final List<String> states;
  final Set<String> alphabet;
  final Map<String, Map<String, String>> trans;
  final String initial;
  final Set<String> accepting;

  const _LocalDfa({
    required this.states,
    required this.alphabet,
    required this.trans,
    required this.initial,
    required this.accepting,
  });

  _LocalDfa complete() {
    const dead = '\u2205';
    bool needs = false;
    final t = <String, Map<String, String>>{
      for (final s in states) s: Map.of(trans[s] ?? {})
    };
    for (final s in states) {
      for (final sym in alphabet) {
        if (!t[s]!.containsKey(sym)) {
          t[s]![sym] = dead;
          needs = true;
        }
      }
    }
    if (needs) {
      t[dead] = {for (final sym in alphabet) sym: dead};
      return _LocalDfa(
          states: [...states, dead],
          alphabet: alphabet,
          trans: t,
          initial: initial,
          accepting: accepting);
    }
    return _LocalDfa(
        states: states, alphabet: alphabet, trans: t,
        initial: initial, accepting: accepting);
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Conversion helpers
// ════════════════════════════════════════════════════════════════════════════

typedef _NfaTrans = Map<String, Map<String, Set<String>>>;

_NfaTrans _buildNfaTrans(List<StateNode> states, List<TransitionEdge> edges) {
  final trans = <String, Map<String, Set<String>>>{};
  for (final e in edges) {
    for (final sym in e.label
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)) {
      trans
          .putIfAbsent(e.from, () => <String, Set<String>>{})
          .putIfAbsent(sym, () => <String>{})
          .add(e.to);
    }
  }
  return trans;
}


(List<StateNode>, List<TransitionEdge>) _dfaToWidgets(_LocalDfa dfa) {
  final stateWidgets = dfa.states
      .map((s) => StateNode(
            id: s,
            isInitial: s == dfa.initial,
            isAccepting: dfa.accepting.contains(s),
          ))
      .toList();
  final edgeMap = <String, Map<String, List<String>>>{};
  for (final from in dfa.trans.keys) {
    for (final entry in dfa.trans[from]!.entries) {
      edgeMap
          .putIfAbsent(from, () => <String, List<String>>{})
          .putIfAbsent(entry.value, () => <String>[])
          .add(entry.key);
    }
  }
  final edges = <TransitionEdge>[];
  for (final from in edgeMap.keys) {
    for (final to in edgeMap[from]!.keys) {
      final syms = edgeMap[from]![to]!..sort();
      edges.add(TransitionEdge(from: from, to: to, label: syms.join(',')));
    }
  }
  return (stateWidgets, edges);
}

Set<String> _extractAlphabet(List<TransitionEdge> edges) => edges
    .expand((e) => e.label.split(',').map((s) => s.trim()))
    .where((s) => s.isNotEmpty)
    .toSet();

/// Extracts symbols from a regex string (non-special chars)
Set<String> _extractAlphabetFromRegex(String regex) {
  final special = {'ε', '@', '∅', '|', '·', '*', '+', '?', '(', ')'};
  return regex.split('').where((c) => !special.contains(c)).toSet();
}

String _apiOpName(LangOp op) => const {
      LangOp.union: 'union',
      LangOp.concat: 'concat',
      LangOp.kleene: 'kleene',
      LangOp.intersection: 'intersection',
      LangOp.complement: 'complement',
      LangOp.difference: 'difference',
      LangOp.reverse: 'reverse',
      LangOp.homomorphism: 'homomorphism',
      LangOp.rightQuotient: 'rightquotient',
    }[op]!;

// ════════════════════════════════════════════════════════════════════════════
// NFA subset construction  (NFA → DFA)
// ════════════════════════════════════════════════════════════════════════════

_LocalDfa _nfaToMinDfa(
    _NfaTrans nfaTrans, Set<String> alphabet, String start, Set<String> accept) {
  Set<String> eClosure(Set<String> s) {
    final c = Set<String>.from(s);
    final stk = List<String>.from(s);
    while (stk.isNotEmpty) {
      for (final t in nfaTrans[stk.removeLast()]?['ε'] ?? <String>{}) {
        if (c.add(t)) stk.add(t);
      }
    }
    return c;
  }

  Set<String> move(Set<String> s, String sym) => {
        for (final st in s) ...nfaTrans[st]?[sym] ?? <String>{}
      };

  int ctr = 0;
  final nameMap = <String, String>{};
  final setMap = <String, Set<String>>{};

  String nameOf(Set<String> set) {
    final key = (set.toList()..sort()).join('\x00');
    return nameMap.putIfAbsent(key, () {
      final n = 'D${ctr++}';
      setMap[n] = set;
      return n;
    });
  }

  final q0 = eClosure({start});
  final q0Name = nameOf(q0);
  final queue = <String>[q0Name];
  final visited = <String>{};
  final dfaTrans = <String, Map<String, String>>{};
  final dfaAcc = <String>{};

  while (queue.isNotEmpty) {
    final cur = queue.removeAt(0);
    if (!visited.add(cur)) continue;
    final curSet = setMap[cur]!;
    if (curSet.any((s) => accept.contains(s))) dfaAcc.add(cur);
    dfaTrans[cur] = {};
    for (final sym in alphabet) {
      final nxt = eClosure(move(curSet, sym));
      if (nxt.isEmpty) continue;
      final nxtName = nameOf(nxt);
      dfaTrans[cur]![sym] = nxtName;
      if (!visited.contains(nxtName)) queue.add(nxtName);
    }
  }

  return _LocalDfa(
      states: visited.toList(),
      alphabet: alphabet,
      trans: dfaTrans,
      initial: q0Name,
      accepting: dfaAcc);
}

// ════════════════════════════════════════════════════════════════════════════
// DFA Minimization – Table-filling (Myhill-Nerode)
// ════════════════════════════════════════════════════════════════════════════

_LocalDfa _minimizeDfa(_LocalDfa dfa) {
  if (dfa.states.isEmpty) return dfa;

  // Step 1: Complete DFA
  final d = dfa.complete();

  // Step 2: Remove unreachable states
  final reachable = <String>{d.initial};
  final queue = [d.initial];
  while (queue.isNotEmpty) {
    final cur = queue.removeLast();
    for (final sym in d.alphabet) {
      final t = d.trans[cur]?[sym];
      if (t != null && reachable.add(t)) queue.add(t);
    }
  }

  final states = reachable.toList()..sort();
  final n = states.length;
  if (n == 0) return dfa;

  final idx = <String, int>{for (int i = 0; i < n; i++) states[i]: i};

  // Step 3: Mark distinguishable pairs
  // marked[i][j] true  ⟺  states[i] and states[j] are distinguishable (i < j)
  final marked = List.generate(n, (_) => List.filled(n, false));

  // Initial: one accepting, other not
  for (int i = 0; i < n; i++) {
    for (int j = i + 1; j < n; j++) {
      if (d.accepting.contains(states[i]) != d.accepting.contains(states[j])) {
        marked[i][j] = true;
      }
    }
  }

  // Iterate until stable
  bool changed = true;
  while (changed) {
    changed = false;
    for (int i = 0; i < n; i++) {
      for (int j = i + 1; j < n; j++) {
        if (marked[i][j]) continue;
        for (final sym in d.alphabet) {
          final ti = d.trans[states[i]]?[sym];
          final tj = d.trans[states[j]]?[sym];
          if (ti == null || tj == null) continue;
          final ii = idx[ti] ?? -1;
          final jj = idx[tj] ?? -1;
          if (ii < 0 || jj < 0 || ii == jj) continue;
          final p = ii < jj ? ii : jj;
          final q = ii < jj ? jj : ii;
          if (marked[p][q]) {
            marked[i][j] = true;
            changed = true;
            break;
          }
        }
      }
    }
  }

  // Step 4: Union-Find to merge equivalent states
  final parent = List<int>.generate(n, (i) => i);

  int findP(int i) {
    while (parent[i] != i) { i = parent[i]; }
    return i;
  }

  void unionP(int a, int b) {
    final pa = findP(a), pb = findP(b);
    if (pa != pb) parent[pa] = pb;
  }

  for (int i = 0; i < n; i++) {
    for (int j = i + 1; j < n; j++) {
      if (!marked[i][j]) unionP(i, j);
    }
  }

  // Step 5: Build partitions
  final groups = <int, List<String>>{};
  for (int i = 0; i < n; i++) {
    final root = findP(i);
    groups.putIfAbsent(root, () => []).add(states[i]);
  }

  int gi = 0;
  final groupNames = <int, String>{};
  for (final root in groups.keys) {
    groupNames[root] = 'M${gi++}';
  }

  final stateToGroup = <String, String>{};
  for (int i = 0; i < n; i++) {
    stateToGroup[states[i]] = groupNames[findP(i)]!;
  }

  // Step 6: Build minimized DFA transitions
  final minTrans = <String, Map<String, String>>{};
  final minAccepting = <String>{};

  for (final entry in groups.entries) {
    final name = groupNames[entry.key]!;
    final rep = entry.value.first;
    minTrans[name] = {};
    for (final sym in d.alphabet) {
      final t = d.trans[rep]?[sym];
      if (t != null && stateToGroup.containsKey(t)) {
        minTrans[name]![sym] = stateToGroup[t]!;
      }
    }
    if (d.accepting.contains(rep)) minAccepting.add(name);
  }

  final initialName = stateToGroup[d.initial] ?? 'M0';
  final minStates = groups.keys.map((k) => groupNames[k]!).toList();

  // Step 7: Remove dead state (self-loop on all symbols, non-accepting)
  final dead = minStates.where((s) =>
      !minAccepting.contains(s) &&
      d.alphabet.every((sym) => minTrans[s]?[sym] == s)).toSet();

  final finalStates = minStates.where((s) => !dead.contains(s)).toList();
  final finalTrans = <String, Map<String, String>>{};
  for (final s in finalStates) {
    finalTrans[s] = {
      for (final e in (minTrans[s] ?? {}).entries)
        if (!dead.contains(e.value)) e.key: e.value
    };
  }

  return _LocalDfa(
    states: finalStates,
    alphabet: d.alphabet,
    trans: finalTrans,
    initial: initialName,
    accepting: minAccepting.difference(dead),
  );
}

// ════════════════════════════════════════════════════════════════════════════
// Thompson construction: Regex string → NFA → LocalDfa
// ════════════════════════════════════════════════════════════════════════════

int _thCtr = 0;
String _thQ() => 'q${_thCtr++}';

typedef _TH = ({String s, String a, _NfaTrans t, Set<String> alpha});

void _thCopyTrans(_NfaTrans src, _NfaTrans dst) {
  for (final from in src.keys) {
    for (final sym in src[from]!.keys) {
      dst
          .putIfAbsent(from, () => <String, Set<String>>{})
          .putIfAbsent(sym, () => <String>{})
          .addAll(src[from]![sym]!);
    }
  }
}

void _thEps(_NfaTrans t, String from, String to) {
  t.putIfAbsent(from, () => <String, Set<String>>{})
   .putIfAbsent('ε', () => <String>{})
   .add(to);
}

_TH _thBasic(String sym) {
  final s = _thQ(), a = _thQ();
  final t = <String, Map<String, Set<String>>>{};
  if (sym == 'ε') {
    _thEps(t, s, a);
  } else {
    t[s] = {sym: {a}};
  }
  return (s: s, a: a, t: t, alpha: sym == 'ε' ? <String>{} : {sym});
}

_TH _thEmpty() {
  // Empty language ∅ – start state, no path to accept
  final s = _thQ(), a = _thQ();
  return (s: s, a: a, t: <String, Map<String, Set<String>>>{}, alpha: <String>{});
}

_TH _thUnion(_TH n1, _TH n2) {
  final s = _thQ(), a = _thQ();
  final t = <String, Map<String, Set<String>>>{};
  _thCopyTrans(n1.t, t);
  _thCopyTrans(n2.t, t);
  _thEps(t, s, n1.s);
  _thEps(t, s, n2.s);
  _thEps(t, n1.a, a);
  _thEps(t, n2.a, a);
  return (s: s, a: a, t: t, alpha: {...n1.alpha, ...n2.alpha});
}

_TH _thConcat(_TH n1, _TH n2) {
  final t = <String, Map<String, Set<String>>>{};
  _thCopyTrans(n1.t, t);
  _thCopyTrans(n2.t, t);
  _thEps(t, n1.a, n2.s);
  return (s: n1.s, a: n2.a, t: t, alpha: {...n1.alpha, ...n2.alpha});
}

_TH _thStar(_TH n) {
  final s = _thQ(), a = _thQ();
  final t = <String, Map<String, Set<String>>>{};
  _thCopyTrans(n.t, t);
  _thEps(t, s, n.s);
  _thEps(t, s, a);
  _thEps(t, n.a, n.s);
  _thEps(t, n.a, a);
  return (s: s, a: a, t: t, alpha: n.alpha);
}

_TH _thPlus(_TH n) {
  final s = _thQ(), a = _thQ();
  final t = <String, Map<String, Set<String>>>{};
  _thCopyTrans(n.t, t);
  _thEps(t, s, n.s);
  _thEps(t, n.a, n.s);
  _thEps(t, n.a, a);
  return (s: s, a: a, t: t, alpha: n.alpha);
}

_TH _thOpt(_TH n) {
  final s = _thQ(), a = _thQ();
  final t = <String, Map<String, Set<String>>>{};
  _thCopyTrans(n.t, t);
  _thEps(t, s, n.s);
  _thEps(t, s, a);
  _thEps(t, n.a, a);
  return (s: s, a: a, t: t, alpha: n.alpha);
}

/// Tokenizes a regex into individual symbols (handles unicode like ε, ∅, ·, |)
List<String> _thTokenize(String r) {
  final toks = <String>[];
  for (int i = 0; i < r.length; i++) {
    final ch = r[i];
    if (ch == '·') continue; // explicit concat → skip (handled implicitly)
    if (ch == '@') {
      toks.add('ε');
    } else {
      toks.add(ch);
    }
  }
  return toks;
}

class _RegexParser {
  final List<String> tokens;
  int pos = 0;

  _RegexParser(String regex) : tokens = _thTokenize(regex);

  _TH parse() {
    if (tokens.isEmpty) return _thBasic('ε');
    final result = _parseExpr();
    return result;
  }

  _TH _parseExpr() {
    var left = _parseTerm();
    while (pos < tokens.length && tokens[pos] == '|') {
      pos++;
      if (pos >= tokens.length) break;
      final right = _parseTerm();
      left = _thUnion(left, right);
    }
    return left;
  }

  _TH _parseTerm() {
    if (pos >= tokens.length) return _thBasic('ε');
    var result = _parseFactor();
    while (pos < tokens.length &&
        tokens[pos] != ')' &&
        tokens[pos] != '|') {
      final next = _parseFactor();
      result = _thConcat(result, next);
    }
    return result;
  }

  _TH _parseFactor() {
    var atom = _parseAtom();
    while (pos < tokens.length &&
        (tokens[pos] == '*' || tokens[pos] == '+' || tokens[pos] == '?')) {
      final op = tokens[pos++];
      atom = switch (op) {
        '*' => _thStar(atom),
        '+' => _thPlus(atom),
        '?' => _thOpt(atom),
        _ => atom,
      };
    }
    return atom;
  }

  _TH _parseAtom() {
    if (pos >= tokens.length) return _thBasic('ε');
    final tok = tokens[pos];
    if (tok == '(') {
      pos++;
      final inner = _parseExpr();
      if (pos < tokens.length && tokens[pos] == ')') pos++;
      return inner;
    } else if (tok == '∅') {
      pos++;
      return _thEmpty();
    } else if (tok == ')' || tok == '|' || tok == '*' || tok == '+' || tok == '?') {
      // Unexpected → treat as ε
      return _thBasic('ε');
    } else {
      pos++;
      return _thBasic(tok);
    }
  }
}

_LocalDfa _regexToLocalDfa(String regex) {
  _thCtr = 0;
  final trimmed = regex.trim();
  if (trimmed.isEmpty) {
    return _LocalDfa(
        states: ['D0'], alphabet: {}, trans: {}, initial: 'D0', accepting: {'D0'});
  }
  if (trimmed == '∅') {
    return _LocalDfa(
        states: ['D0'], alphabet: {}, trans: {}, initial: 'D0', accepting: {});
  }
  try {
    final parser = _RegexParser(trimmed);
    final nfa = parser.parse();
    if (nfa.alpha.isEmpty) {
      // epsilon-only language
      return _LocalDfa(
          states: ['D0'], alphabet: {}, trans: {}, initial: 'D0', accepting: {'D0'});
    }
    return _nfaToMinDfa(nfa.t, nfa.alpha, nfa.s, {nfa.a});
  } catch (_) {
    // Fallback: treat as single-symbol language
    return _LocalDfa(
        states: ['D0'], alphabet: {}, trans: {}, initial: 'D0', accepting: {});
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Language operations  (offline)
// ════════════════════════════════════════════════════════════════════════════

_LocalDfa _localComplement(_LocalDfa dfa) {
  final c = dfa.complete();
  return _LocalDfa(
      states: c.states,
      alphabet: c.alphabet,
      trans: c.trans,
      initial: c.initial,
      accepting: c.states.toSet().difference(c.accepting));
}

_LocalDfa _localProduct(
    _LocalDfa d1, _LocalDfa d2,
    {required bool Function(bool a, bool b) accept}) {
  final alphabet = d1.alphabet.union(d2.alphabet);
  final c1 = d1.complete(), c2 = d2.complete();

  final pairMap = <String, (String, String)>{};
  String pairName(String s1, String s2) {
    final n = '($s1,$s2)';
    pairMap.putIfAbsent(n, () => (s1, s2));
    return n;
  }

  final startN = pairName(c1.initial, c2.initial);
  final queue = <String>[startN];
  final visited = <String>{};
  final trans = <String, Map<String, String>>{};
  final acc = <String>{};

  while (queue.isNotEmpty) {
    final cur = queue.removeAt(0);
    if (!visited.add(cur)) continue;
    final (s1, s2) = pairMap[cur]!;
    if (accept(c1.accepting.contains(s1), c2.accepting.contains(s2))) acc.add(cur);
    trans[cur] = {};
    for (final sym in alphabet) {
      final t1 = c1.trans[s1]?[sym] ?? '\u2205';
      final t2 = c2.trans[s2]?[sym] ?? '\u2205';
      final nxt = pairName(t1, t2);
      trans[cur]![sym] = nxt;
      if (!visited.contains(nxt)) queue.add(nxt);
    }
  }

  return _LocalDfa(
      states: visited.toList(),
      alphabet: alphabet,
      trans: trans,
      initial: startN,
      accepting: acc);
}

_LocalDfa _localUnion(_LocalDfa d1, _LocalDfa d2) =>
    _localProduct(d1, d2, accept: (a, b) => a || b);

_LocalDfa _localRightQuotient(_LocalDfa dfa, String symbol) {
  final newAcc = <String>{};
  for (final s in dfa.states) {
    final t = dfa.trans[s]?[symbol];
    if (t != null && dfa.accepting.contains(t)) newAcc.add(s);
  }
  return _LocalDfa(
      states: dfa.states,
      alphabet: dfa.alphabet,
      trans: dfa.trans,
      initial: dfa.initial,
      accepting: newAcc);
}

_LocalDfa _localReverse(_LocalDfa dfa) {
  final rev = <String, Map<String, Set<String>>>{};
  for (final from in dfa.trans.keys) {
    for (final entry in dfa.trans[from]!.entries) {
      rev
          .putIfAbsent(entry.value, () => <String, Set<String>>{})
          .putIfAbsent(entry.key, () => <String>{})
          .add(from);
    }
  }
  const ns = '__rev__';
  rev[ns] = {'ε': Set.from(dfa.accepting)};
  return _nfaToMinDfa(rev, dfa.alphabet, ns, {dfa.initial});
}

_LocalDfa _localKleene(_LocalDfa dfa) {
  final n = <String, Map<String, Set<String>>>{};
  for (final from in dfa.trans.keys) {
    for (final entry in dfa.trans[from]!.entries) {
      n
          .putIfAbsent(from, () => <String, Set<String>>{})
          .putIfAbsent(entry.key, () => <String>{})
          .add(entry.value);
    }
  }
  const ns = '__k0__', na = '__ka__';
  n[ns] = {'ε': {dfa.initial, na}};
  for (final acc in dfa.accepting) {
    n
        .putIfAbsent(acc, () => <String, Set<String>>{})
        .putIfAbsent('ε', () => <String>{})
        .addAll({dfa.initial, na});
  }
  return _nfaToMinDfa(n, dfa.alphabet, ns, {na});
}

_LocalDfa _localConcat(_LocalDfa d1, _LocalDfa d2) {
  int idx = 0;
  final ren = {for (final s in d2.states) s: 'B${idx++}_$s'};
  final d2r = _LocalDfa(
    states: d2.states.map((s) => ren[s]!).toList(),
    alphabet: d2.alphabet,
    trans: {
      for (final s in d2.trans.keys)
        ren[s]!: {for (final e in d2.trans[s]!.entries) e.key: ren[e.value]!}
    },
    initial: ren[d2.initial]!,
    accepting: d2.accepting.map((s) => ren[s]!).toSet(),
  );
  final n = <String, Map<String, Set<String>>>{};
  for (final from in d1.trans.keys) {
    for (final entry in d1.trans[from]!.entries) {
      n
          .putIfAbsent(from, () => <String, Set<String>>{})
          .putIfAbsent(entry.key, () => <String>{})
          .add(entry.value);
    }
  }
  for (final from in d2r.trans.keys) {
    for (final entry in d2r.trans[from]!.entries) {
      n
          .putIfAbsent(from, () => <String, Set<String>>{})
          .putIfAbsent(entry.key, () => <String>{})
          .add(entry.value);
    }
  }
  for (final acc in d1.accepting) {
    n
        .putIfAbsent(acc, () => <String, Set<String>>{})
        .putIfAbsent('ε', () => <String>{})
        .add(d2r.initial);
  }
  return _nfaToMinDfa(
      n, d1.alphabet.union(d2.alphabet), d1.initial, d2r.accepting);
}

_LocalDfa _localHomomorphism(_LocalDfa dfa, Map<String, String> h) {
  int ctr = 0;
  final n = <String, Map<String, Set<String>>>{};
  final newAlpha = <String>{};
  for (final from in dfa.trans.keys) {
    for (final entry in dfa.trans[from]!.entries) {
      final image = h[entry.key] ?? entry.key;
      for (final c in image.split('')) { newAlpha.add(c); }
      if (image.isEmpty) {
        n
            .putIfAbsent(from, () => <String, Set<String>>{})
            .putIfAbsent('ε', () => <String>{})
            .add(entry.value);
      } else {
        var prev = from;
        for (int i = 0; i < image.length; i++) {
          final c = image[i];
          final nxt = i == image.length - 1 ? entry.value : '__hm${ctr++}__';
          n
              .putIfAbsent(prev, () => <String, Set<String>>{})
              .putIfAbsent(c, () => <String>{})
              .add(nxt);
          prev = nxt;
        }
      }
    }
  }
  if (newAlpha.isEmpty) {
    newAlpha.addAll(h.values.expand((v) => v.split('')));
  }
  if (newAlpha.isEmpty) newAlpha.addAll(dfa.alphabet);
  return _nfaToMinDfa(n, newAlpha, dfa.initial, dfa.accepting);
}

// ════════════════════════════════════════════════════════════════════════════
// AFD → Expresión Regular (Eliminación de estados)
// ────────────────────────────────────────────────────────────────────────────
// Espejo exacto de `dfa_to_regex` en lenguajes_regulares.py.
// Toma un AFD y devuelve una cadena con la expresión regular equivalente
// usando el algoritmo clásico de eliminación de estados.
// ════════════════════════════════════════════════════════════════════════════

bool _rxHasToplevelUnion(String? r) {
  if (r == null || r.length <= 1) return false;
  var depth = 0;
  for (int i = 0; i < r.length; i++) {
    final c = r[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
    } else if (c == '|' && depth == 0) {
      return true;
    }
  }
  return false;
}

bool _rxIsSingleGroup(String? r) {
  if (r == null || r.length < 2 || r[0] != '(' || r[r.length - 1] != ')') {
    return false;
  }
  var depth = 0;
  for (int i = 0; i < r.length; i++) {
    final c = r[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
      if (depth == 0 && i < r.length - 1) return false;
    }
  }
  return true;
}

String _rxStar(String? r) {
  if (r == null || r.isEmpty || r == 'ε') return 'ε';
  if (r.endsWith('*')) return r;                // (r*)* = r*
  if (r.length == 1 || _rxIsSingleGroup(r)) return '$r*';
  return '($r)*';
}

String? _rxConcat(String? a, String? b) {
  if (a == null || b == null) return null;
  if (a == 'ε') return b;
  if (b == 'ε') return a;
  final la = _rxHasToplevelUnion(a) ? '($a)' : a;
  final lb = _rxHasToplevelUnion(b) ? '($b)' : b;
  return '$la$lb';
}

String? _rxUnion(String? a, String? b) {
  if (a == null) return b;
  if (b == null) return a;
  if (a == b) return a;
  return '$a|$b';
}

/// Convierte un AFD a una expresión regular equivalente mediante
/// el algoritmo de ELIMINACIÓN DE ESTADOS.
///
/// Lenguaje vacío → '∅',  solo ε → 'ε'.
String _localDfaToRegex(_LocalDfa dfa) {
  if (dfa.states.isEmpty || dfa.accepting.isEmpty) return '∅';

  final stateNames = dfa.states.toSet();
  final initial    = dfa.initial;
  final acceptSet  = dfa.accepting.toSet();

  if (!stateNames.contains(initial)) return '∅';

  // Agrupar (src, dst) → lista de símbolos
  final transMap = <String, List<String>>{};
  for (final src in dfa.trans.keys) {
    if (!stateNames.contains(src)) continue;
    final t = dfa.trans[src]!;
    for (final entry in t.entries) {
      final tgt = entry.value;
      if (!stateNames.contains(tgt)) continue;
      transMap.putIfAbsent('$src\u0001$tgt', () => []).add(entry.key);
    }
  }

  const newStart = '__S__';
  const newEnd   = '__E__';
  final sortedStates = stateNames.toList()..sort();
  final nodes = <String>[newStart, ...sortedStates, newEnd];

  // R[i][j] = regex de transición de i a j (null si no hay)
  final R = <String, Map<String, String?>>{
    for (final i in nodes) i: {for (final j in nodes) j: null}
  };

  // Transiciones ficticias
  R[newStart]![initial] = 'ε';
  for (final acc in acceptSet) {
    R[acc]![newEnd] = 'ε';
  }

  // Transiciones reales (varios símbolos → agrupados por |)
  for (final entry in transMap.entries) {
    final parts = entry.key.split('\u0001');
    final src = parts[0], tgt = parts[1];
    final syms = entry.value.toSet().toList()..sort();
    final label = syms.length == 1 ? syms.first : syms.join('|');
    R[src]![tgt] = label;
  }

  // Eliminar estados reales uno por uno
  final remaining = List<String>.from(nodes);
  for (final q in sortedStates) {
    final loop = R[q]![q];

    for (final i in nodes) {
      if (i == q) continue;
      final riq = R[i]![q];
      if (riq == null) continue;
      for (final j in nodes) {
        if (j == q) continue;
        final rqj = R[q]![j];
        if (rqj == null) continue;
        final middle = loop == null ? riq : _rxConcat(riq, _rxStar(loop));
        final newRx = _rxConcat(middle, rqj);
        R[i]![j] = _rxUnion(R[i]![j], newRx);
      }
    }
    remaining.remove(q);
  }

  return R[newStart]![newEnd] ?? '∅';
}