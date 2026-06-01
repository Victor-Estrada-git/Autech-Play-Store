import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import './save_methots/file_saver.dart';
import '../../api_service.dart';
import '../../theme.dart';
import '../../widgets/automaton_canvas.dart';

// ─── Enums ────────────────────────────────────────────────────────────────────
enum _MenuAction { simulate, batchTest, getRegex, saveFsam, loadFsam, saveJff, loadJff, clear, help }

// ─── Main Screen ─────────────────────────────────────────────────────────────
class RegexScreen extends StatefulWidget {
  const RegexScreen({super.key});
  @override
  State<RegexScreen> createState() => _RegexScreenState();
}

class _RegexScreenState extends State<RegexScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: const Text('Expresiones Regulares'),
          bottom: TabBar(
            controller: _tab,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.edit, size: 16), text: 'Construir'),
              Tab(icon: Icon(Icons.auto_awesome, size: 16), text: 'Regex → AFD'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tab,
          children: const [_BuildAutomatonTab(), _FromRegexTab()],
        ),
      );
}

// ─── Undo/Redo snapshot ───────────────────────────────────────────────────────
class _AutomatonSnapshot {
  final List<StateNode> states;
  final List<TransitionEdge> edges;
  final Map<String, Offset> positions;

  _AutomatonSnapshot({
    required this.states,
    required this.edges,
    required this.positions,
  });

  /// Deep-copy to avoid sharing mutable lists
  factory _AutomatonSnapshot.of(
    List<StateNode> states,
    List<TransitionEdge> edges,
    Map<String, Offset> positions,
  ) =>
      _AutomatonSnapshot(
        states:    List.unmodifiable(List.of(states)),
        edges:     List.unmodifiable(List.of(edges)),
        positions: Map.unmodifiable(Map.of(positions)),
      );
}

// ─── Tab 1: Build Automaton Graphically ──────────────────────────────────────
class _BuildAutomatonTab extends StatefulWidget {
  const _BuildAutomatonTab();
  @override
  State<_BuildAutomatonTab> createState() => _BuildAutomatonTabState();
}

class _BuildAutomatonTabState extends State<_BuildAutomatonTab> {
  final _api = ApiService();

  // States persisted with their positions (canvas manages positions internally;
  // we just store the logical state list and sync on changes)
  List<StateNode> _states = [];
  List<TransitionEdge> _edges = [];

  // Saved positions map: id → Offset  (so they survive rebuilds)
  final Map<String, Offset> _positions = {};

  // Undo / Redo
  final _undoStack = <_AutomatonSnapshot>[];
  final _redoStack = <_AutomatonSnapshot>[];
  static const int _maxUndoDepth = 60;

  // Simulation
  String _testInput = '';
  List<Map<String, dynamic>> _simSteps = [];
  int _simStep = -1;
  bool _simRunning = false;
  Timer? _autoTimer;
  Timer? _apiTimer;

  // Results
  String _regex = '';
  bool _loadingRegex = false;

  // Panels visibility
  bool _showSimPanel = false;
  bool _showRegexPanel = false;

  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  @override
  void dispose() {
    _autoTimer?.cancel();
    _apiTimer?.cancel();
    super.dispose();
  }

  // ─── Undo / Redo ─────────────────────────────────────────────────────────

  /// Llama ANTES de cualquier mutación de estados/transiciones/posiciones.
  void _saveSnapshot() {
    _undoStack.add(
      _AutomatonSnapshot.of(_states, _edges, _positions),
    );
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear(); // nueva acción invalida el redo
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    // Guarda estado actual en redo antes de restaurar
    _redoStack.add(_AutomatonSnapshot.of(_states, _edges, _positions));
    final snap = _undoStack.removeLast();
    setState(() {
      _states = List.of(snap.states);
      _edges  = List.of(snap.edges);
      _positions
        ..clear()
        ..addAll(snap.positions);
      // Limpiar simulación al deshacer para evitar inconsistencias
      _simSteps = []; _simStep = -1;
      _showSimPanel = false;
    });
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _canvasKey.currentState?.fitToScreen());
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_AutomatonSnapshot.of(_states, _edges, _positions));
    final snap = _redoStack.removeLast();
    setState(() {
      _states = List.of(snap.states);
      _edges  = List.of(snap.edges);
      _positions
        ..clear()
        ..addAll(snap.positions);
      _simSteps = []; _simStep = -1;
      _showSimPanel = false;
    });
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _canvasKey.currentState?.fitToScreen());
  }

  // ─── Simulation helpers ──────────────────────────────────────────────────

  String? get _animatedState {
    if (_simStep < 0 || _simStep >= _simSteps.length) return null;
    return _simSteps[_simStep]['state'] as String?;
  }

  Set<String>? get _animatedEdges {
    if (_simStep <= 0 || _simStep >= _simSteps.length) return null;
    final prev = _simSteps[_simStep - 1]['state'] as String?;
    final cur = _simSteps[_simStep]['state'] as String?;
    if (prev != null && cur != null) return {'$prev→$cur'};
    return null;
  }

  void _runSimulation() {
    if (_states.isEmpty) {
      _snack('Primero construye el autómata');
      return;
    }
    if (_testInput.isEmpty) {
      _snack('Ingresa una cadena a probar');
      return;
    }
    final initial =
        _states.firstWhere((s) => s.isInitial, orElse: () => _states.first);
    final steps = <Map<String, dynamic>>[];
    var cur = initial.id;
    steps.add({'state': cur, 'consumed': '', 'symbol': ''});

    for (int i = 0; i < _testInput.length; i++) {
      final ch = _testInput[i];
      final edge = _edges.firstWhere(
        (e) =>
            e.from == cur &&
            e.label.split(',').map((l) => l.trim()).contains(ch),
        orElse: () => TransitionEdge(from: '', to: '', label: ''),
      );
      if (edge.from.isEmpty) {
        steps.add({
          'state': cur,
          'consumed': _testInput.substring(0, i + 1),
          'symbol': ch,
          'rejected': true,
        });
        break;
      }
      cur = edge.to;
      steps.add({
        'state': cur,
        'consumed': _testInput.substring(0, i + 1),
        'symbol': ch,
      });
    }
    setState(() {
      _simSteps = steps;
      _simStep = 0;
      _showSimPanel = true;
    });
  }

  bool get _simAccepted {
    if (_simSteps.isEmpty) return false;
    final last = _simSteps.last;
    if (last['rejected'] == true) return false;
    return _states
        .firstWhere(
          (s) => s.id == last['state'],
          orElse: () => StateNode(id: ''),
        )
        .isAccepting;
  }

  void _autoPlay() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(milliseconds: 800), (t) {
      if (_simStep < _simSteps.length - 1) {
        setState(() => _simStep++);
      } else {
        t.cancel();
        setState(() => _simRunning = false);
      }
    });
    setState(() => _simRunning = true);
  }

  void _stopSim() {
    _autoTimer?.cancel();
    setState(() => _simRunning = false);
  }

  // ─── Regex extraction ─────────────────────────────────────────────────────

  /// Shows "Connecting…" immediately; upgrades to "Waking up API…" after 5 s.
  void _startApiSnackbar(
    ScaffoldMessengerState messenger, {
    String connectingMsg = 'Conectando con la API…',
  }) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Row(children: [
        const SizedBox(
          width: 14, height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Text(connectingMsg),
      ]),
      duration: const Duration(seconds: 90),
      behavior: SnackBarBehavior.floating,
    ));
    _apiTimer?.cancel();
    _apiTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(
        content: Row(children: [
          SizedBox(
            width: 14, height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text('⏳ Despertando la API… puede tardar ~1 min en el primer uso.'),
          ),
        ]),
        duration: Duration(seconds: 120),
        behavior: SnackBarBehavior.floating,
      ));
    });
  }

  Future<void> _getRegex() async {
    if (_states.isEmpty) {
      _snack('Primero construye el autómata');
      return;
    }
    setState(() {
      _loadingRegex = true;
      _showRegexPanel = true;
      _regex = '';
    });

    final messenger = ScaffoldMessenger.of(context);
    _startApiSnackbar(messenger, connectingMsg: 'Obteniendo expresión regular con la API…');

    // Build transitions map once — used by both API and local paths
    final Map<String, Map<String, String>> trans = {};
    for (final e in _edges) {
      for (final sym in e.label.split(',').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        trans.putIfAbsent(e.from, () => {})[sym] = e.to;
      }
    }
    final initial   = _states.firstWhere((s) => s.isInitial, orElse: () => _states.first).id;
    final accepting = _states.where((s) => s.isAccepting).map((s) => s.id).toSet();
    final stateIds  = _states.map((s) => s.id).toList();

    // Local fallback — always available
    String computeLocal() =>
        _localAutomatonToRegex(stateIds, trans, initial, accepting);

    try {
      // `result` is non-nullable String from the start — no flow-analysis issues
      String result;
      bool fromApi = false;

      try {
        final data = {
          'states':     stateIds,
          'transitions': trans,
          'initial':    initial,
          'accepting':  accepting.toList(),
          'alphabet':   _edges
              .expand((e) => e.label.split(',').map((l) => l.trim()))
              .toSet()
              .toList(),
        };
        final res       = await _api.automatonToRegex(data);
        final apiResult = (res['regex'] as String? ?? '').trim();
        if (apiResult.isNotEmpty) {
          result  = apiResult;
          fromApi = true;
        } else {
          result = computeLocal();
        }
      } catch (_) {
        result = computeLocal();
      }

      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();

      setState(() => _regex = result.isEmpty ? '∅' : result);
      messenger.showSnackBar(SnackBar(
        content: Text(fromApi
            ? '✅ Expresión obtenida con la API'
            : '📱 API no disponible — calculado localmente'),
        backgroundColor: fromApi ? const Color(0xFF059669) : null,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      setState(() => _regex = 'Error: $e');
    } finally {
      setState(() => _loadingRegex = false);
    }
  }

  void _clearAll() {
    if (_states.isNotEmpty || _edges.isNotEmpty) _saveSnapshot();
    _autoTimer?.cancel();
    setState(() {
      _states = [];
      _edges = [];
      _positions.clear();
      _simSteps = [];
      _simStep = -1;
      _regex = '';
      _showSimPanel = false;
      _showRegexPanel = false;
      _simRunning = false;
    });
  }

  // ── Export / Import ───────────────────────────────────────────────────────

  String _buildFsam() {
    final statesJson = _states.map((s) => {
      'id': s.id, 'isInitial': s.isInitial, 'isAccepting': s.isAccepting,
    }).toList();
    final edgesJson = _edges.map((e) => {
      'from': e.from, 'to': e.to, 'label': e.label,
    }).toList();
    final alphabet = _edges
        .expand((e) => e.label.split(',').map((l) => l.trim()))
        .toSet().toList()..sort();
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'fsam_version': '1.0',
      'type': 'FA',
      'states': statesJson,
      'alphabet': alphabet,
      'transitions': edgesJson,
    });
  }

  String _buildJff() {
    final stateIds = { for (var i = 0; i < _states.length; i++) _states[i].id: i };
    final cols = _states.length > 4 ? 4 : (_states.isEmpty ? 1 : _states.length);
    const sp = 120.0;
    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<structure>')
      ..writeln('  <type>fa</type>')
      ..writeln('  <automaton>');
    for (var i = 0; i < _states.length; i++) {
      final s = _states[i];
      final x = sp + (i % cols) * sp * 2;
      final y = sp + (i ~/ cols) * sp * 2;
      sb.writeln('    <state id="${stateIds[s.id]}" name="${_xmlEsc(s.id)}">');
      sb.writeln('      <x>${x.toStringAsFixed(1)}</x>');
      sb.writeln('      <y>${y.toStringAsFixed(1)}</y>');
      if (s.isInitial)   sb.writeln('      <initial/>');
      if (s.isAccepting) sb.writeln('      <final/>');
      sb.writeln('    </state>');
    }
    for (final e in _edges) {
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
        _positions.clear();
        _simSteps = []; _simStep = -1; _regex = '';
        _showSimPanel = false; _showRegexPanel = false;
        _undoStack.clear(); _redoStack.clear();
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
        final id   = m.group(1)!;
        final name = m.group(2)!;
        final body = m.group(3)!;
        idToName[id] = name;
        newStates.add(StateNode(
          id:          name,
          isInitial:   body.contains('<initial'),
          isAccepting: body.contains('<final'),
        ));
      }
      if (newStates.isEmpty) { _snack('JFF inválido: no se encontraron estados'); return; }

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
        _states = newStates; _edges = newEdges; _positions.clear();
        _simSteps = []; _simStep = -1; _regex = '';
        _showSimPanel = false; _showRegexPanel = false;
        _undoStack.clear(); _redoStack.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.fitToScreen());
      _snack('✅ Autómata cargado desde JFF');
    } catch (e) { _snack('Error al parsear JFF: $e'); }
  }

  // ── Export: lets the user choose between sharing a file or copying the code ──
  Future<void> _saveToFile(String content, String fileName) async {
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
          Text('Exportar · $fileName',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('¿Cómo deseas exportar el autómata?',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.share_rounded, color: AppColors.primary),
            title: const Text('Compartir / guardar como archivo'),
            subtitle: Text('Genera el archivo $fileName y abre el selector del sistema'),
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
            title: const Text('Copiar código al portapapeles'),
            subtitle: const Text('Muestra el contenido para copiar o pegarlo donde quieras'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border)),
            onTap: () {
              Navigator.pop(context);
              _showCodeCopyDialog(fileName, content);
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
      // Web: browser download was triggered automatically.
      // Mobile/fallback: show code dialog.
      _showCodeCopyDialog(fileName, content);
    } else if (result.isNotEmpty) {
      _snack('✅ Guardado en: $result');
    }
    // empty string → user cancelled → do nothing
  }

  void _showCodeCopyDialog(String title, String content) {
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
            Text('Copia el contenido y guárdalo como $title',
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
              _snack('✅ Copiado al portapapeles');
            },
          ),
        ],
      ),
    );
  }

  // ── Import: lets the user choose between picking a file or pasting code ─────
  Future<void> _loadFromFilePicker(void Function(String) onImport) async {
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
          const Text('Importar autómata',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
              await _doPickFileAndImport(onImport);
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
              _showPasteImportDialog(onImport);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doPickFileAndImport(void Function(String) onImport) async {
    try {
      final content = await platformPickFile();
      if (content == null) return; // cancelled
      onImport(content.trim());
    } catch (e) {
      _snack('Error al abrir archivo: $e');
    }
  }

  void _showPasteImportDialog(void Function(String) onImport) {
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
              decoration: const InputDecoration(
                hintText: '{\n  "fsam_version": "1.0",\n  ...\n}',
                hintStyle: TextStyle(fontSize: 10, color: AppColors.textHint),
                border: OutlineInputBorder(), isDense: true,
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
  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
      );

  void _showSimulateDialog() {
    final ctrl = TextEditingController(text: _testInput);
    showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.play_circle_outline, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Simular cadena'),
        ]),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cadena a probar (ej: abb)',
            hintText: 'ε para cadena vacía',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(
              context,
              ctrl.text == 'ε' ? '' : ctrl.text,
            ),
            child: const Text('Simular'),
          ),
        ],
      ),
    ).then((v) {
      if (v != null) {
        setState(() => _testInput = v);
        _runSimulation();
      }
    });
  }

  void _onMenuSelected(_MenuAction action) {
    switch (action) {
      case _MenuAction.simulate:
        _showSimulateDialog();
      case _MenuAction.batchTest:
        if (_states.isEmpty) { _snack('Primero construye el autómata'); return; }
        _showBatchTestDialog();
      case _MenuAction.getRegex:
        _getRegex();
      case _MenuAction.saveFsam:
        if (_states.isEmpty) { _snack('El autómata está vacío'); return; }
        _saveToFile(_buildFsam(), 'automata.fsam');
      case _MenuAction.loadFsam:
        _loadFromFilePicker(_loadFromFsam);
      case _MenuAction.saveJff:
        if (_states.isEmpty) { _snack('El autómata está vacío'); return; }
        _saveToFile(_buildJff(), 'automata.jff');
      case _MenuAction.loadJff:
        _loadFromFilePicker(_loadFromJff);
      case _MenuAction.clear:
        _clearAll();
      case _MenuAction.help:
        _showHelp();
    }
  }

  /// Check a single string against the current DFA, returns true=accepted
  bool _checkString(String input) {
    if (_states.isEmpty) return false;
    final initial = _states.firstWhere((s) => s.isInitial, orElse: () => _states.first);
    var cur = initial.id;
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      final edge = _edges.firstWhere(
        (e) => e.from == cur && e.label.split(',').map((l) => l.trim()).contains(ch),
        orElse: () => TransitionEdge(from: '', to: '', label: ''),
      );
      if (edge.from.isEmpty) return false;
      cur = edge.to;
    }
    return _states.any((s) => s.id == cur && s.isAccepting);
  }

  void _showBatchTestDialog() {
    showDialog(
      context: context,
      builder: (_) => _BatchTestDialog(
        onCheck: _checkString,
        title: 'Probar cadenas',
      ),
    );
  }

  void _showHelp() => showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Cómo usar'),
          content: const SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HelpRow(
                  icon: Icons.touch_app,
                  text: 'Toca el canvas para crear un estado',
                ),
                _HelpRow(
                  icon: Icons.touch_app,
                  text:
                      'Toca un estado y luego otro para crear una transición',
                ),
                _HelpRow(
                  icon: Icons.pan_tool,
                  text:
                      'Mantén presionado un estado para opciones (renombrar, aceptación, etc.)',
                ),
                _HelpRow(
                  icon: Icons.zoom_in,
                  text: 'Usa los controles de zoom (abajo a la derecha)',
                ),
                _HelpRow(
                  icon: Icons.drag_handle,
                  text: 'Arrastra estados para reorganizar el autómata',
                ),
                _HelpRow(
                  icon: Icons.center_focus_strong,
                  text: 'Toca el botón de centrar para ver todos los estados',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth > 500;
        return isLandscape
            ? _buildLandscape()
            : _buildPortrait();
      },
    );
  }

  Widget _buildPortrait() {
    return Column(
      children: [
        // ── Toolbar ──────────────────────────────────────────────────────────
        _buildTopBar(),

        // ── Canvas (always visible, takes all available space) ───────────────
        Expanded(
          child: Stack(
            children: [
              _buildGraph(),
              if (_showSimPanel)
                Positioned(
                  left: 0, right: 0, bottom: 0,
                  child: _buildSimOverlay(),
                ),
              if (_showRegexPanel)
                Positioned(
                  left: 0, right: 0,
                  bottom: _showSimPanel ? _simPanelHeight : 0,
                  child: _buildRegexOverlay(),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscape() {
    return Column(
      children: [
        _buildTopBar(),
        Expanded(
          child: Row(
            children: [
              // Canvas on the left
              Expanded(
                flex: 3,
                child: Stack(
                  children: [
                    _buildGraph(),
                  ],
                ),
              ),
              // Panels on the right sidebar in landscape
              if (_showSimPanel || _showRegexPanel)
                Container(
                  width: 260,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(left: BorderSide(color: AppColors.border)),
                  ),
                  child: Column(
                    children: [
                      if (_showRegexPanel) _buildRegexOverlay(),
                      if (_showSimPanel) Expanded(child: _buildSimOverlay()),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: AppColors.surface,
      child: Row(children: [
        const Icon(Icons.schema, color: AppColors.primary, size: 16),
        const SizedBox(width: 8),
        Text(
          '${_states.length} estado(s) · ${_edges.length} transición(es)',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        // ── Undo / Redo ──────────────────────────────────────────────────────
        IconButton(
          icon: const Icon(Icons.undo, size: 20),
          tooltip: 'Deshacer (Ctrl+Z)',
          color: _undoStack.isNotEmpty ? AppColors.primary : AppColors.textHint,
          onPressed: _undoStack.isNotEmpty ? _undo : null,
        ),
        IconButton(
          icon: const Icon(Icons.redo, size: 20),
          tooltip: 'Rehacer',
          color: _redoStack.isNotEmpty ? AppColors.primary : AppColors.textHint,
          onPressed: _redoStack.isNotEmpty ? _redo : null,
        ),
        // ── Acciones principales ─────────────────────────────────────────────
        if (_states.isNotEmpty) ...[
          IconButton(
            icon: const Icon(Icons.playlist_add_check, size: 20),
            tooltip: 'Probar cadenas',
            onPressed: _showBatchTestDialog,
            color: AppColors.primary,
          ),
          IconButton(
            icon: const Icon(Icons.play_arrow, size: 20),
            tooltip: 'Simular cadena',
            onPressed: _showSimulateDialog,
            color: AppColors.primary,
          ),
          IconButton(
            icon: const Icon(Icons.functions, size: 20),
            tooltip: 'Obtener Regex',
            onPressed: _getRegex,
            color: AppColors.primary,
          ),
        ],
        PopupMenuButton<_MenuAction>(
          icon: const Icon(Icons.more_vert, size: 20),
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _MenuAction.simulate,
              child: Row(children: [
                Icon(Icons.play_arrow, size: 16),
                SizedBox(width: 8),
                Text('Simular cadena'),
              ]),
            ),
            const PopupMenuItem(
              value: _MenuAction.batchTest,
              child: Row(children: [
                Icon(Icons.playlist_add_check, size: 16),
                SizedBox(width: 8),
                Text('Probar cadenas (JFLAP)'),
              ]),
            ),
            const PopupMenuItem(
              value: _MenuAction.getRegex,
              child: Row(children: [
                Icon(Icons.functions, size: 16),
                SizedBox(width: 8),
                Text('Obtener Regex'),
              ]),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _MenuAction.saveFsam,
              child: Row(children: [
                Icon(Icons.save_alt, size: 16),
                SizedBox(width: 8),
                Text('Guardar como archivo FSAM'),
              ]),
            ),
            const PopupMenuItem(
              value: _MenuAction.loadFsam,
              child: Row(children: [
                Icon(Icons.upload_file, size: 16),
                SizedBox(width: 8),
                Text('Cargar archivo FSAM'),
              ]),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _MenuAction.saveJff,
              child: Row(children: [
                Icon(Icons.save_alt, size: 16),
                SizedBox(width: 8),
                Text('Guardar como archivo JFF'),
              ]),
            ),
            const PopupMenuItem(
              value: _MenuAction.loadJff,
              child: Row(children: [
                Icon(Icons.upload_file, size: 16),
                SizedBox(width: 8),
                Text('Cargar archivo JFF'),
              ]),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _MenuAction.clear,
              child: Row(children: [
                Icon(Icons.delete_outline, size: 16),
                SizedBox(width: 8),
                Text('Limpiar todo'),
              ]),
            ),
            const PopupMenuItem(
              value: _MenuAction.help,
              child: Row(children: [
                Icon(Icons.help_outline, size: 16),
                SizedBox(width: 8),
                Text('Ayuda'),
              ]),
            ),
          ],
          onSelected: _onMenuSelected,
        ),
      ]),
    );
  }

  // Approximate sim panel height for stacking
  double get _simPanelHeight => 120;

  Widget _buildGraph() => AutomatonCanvas(
        key: _canvasKey,
        states: _states,
        edges: _edges,
        editable: true,
        animatedState: _animatedState,
        animatedEdgeKeys: _animatedEdges,
        onStateAdded: (node, pos) {
          _saveSnapshot();
          setState(() {
            _states.add(node);
            _positions[node.id] = pos;
          });
          Future.delayed(const Duration(milliseconds: 80), () {
            _canvasKey.currentState?.fitToScreen();
          });
        },
        onStateDeleted: (id) {
          _saveSnapshot();
          setState(() {
            _states.removeWhere((s) => s.id == id);
            _edges.removeWhere((e) => e.from == id || e.to == id);
            _positions.remove(id);
          });
        },
        onStateUpdated: (node) {
          _saveSnapshot();
          setState(() {
            final i = _states.indexWhere((s) => s.id == node.id);
            if (i != -1) _states[i] = node;
          });
        },
        onEdgeAdded: (edge) {
          _saveSnapshot();
          setState(() => _edges.add(edge));
        },
        onEdgeDeleted: (from, to) {
          _saveSnapshot();
          setState(() => _edges.removeWhere((e) => e.from == from && e.to == to));
        },
        onPositionsChanged: (positions) {
          // Persist positions so states don't disappear on rebuild
          _positions.addAll(positions);
        },
      );

  Widget _buildSimOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
            child: Row(children: [
              const Icon(
                Icons.play_circle_outline,
                color: AppColors.primary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Simulando: "${_testInput.isEmpty ? "ε" : _testInput}"',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              ),
              if (_simStep == _simSteps.length - 1)
                _StatusBadge(accepted: _simAccepted),
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () => setState(() {
                  _showSimPanel = false;
                  _simSteps = [];
                  _simStep = -1;
                  _simRunning = false;
                }),
                visualDensity: VisualDensity.compact,
              ),
            ]),
          ),
          // Tape
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _SimTape(
              input: _testInput,
              step: _simStep,
              steps: _simSteps,
            ),
          ),
          const SizedBox(height: 4),
          // Controls
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, size: 20),
              onPressed: _simStep > 0 ? () => setState(() => _simStep--) : null,
            ),
            GestureDetector(
              onTap: _simRunning ? _stopSim : _autoPlay,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _simRunning ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, size: 20),
              onPressed: _simStep < _simSteps.length - 1
                  ? () => setState(() => _simStep++)
                  : null,
            ),
            Text(
              '${_simStep + 1}/${_simSteps.length}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ]),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildRegexOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 6,
            offset: const Offset(0, -1),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.functions, color: AppColors.primary, size: 16),
            const SizedBox(width: 6),
            const Text(
              'Expresión Regular',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => setState(() => _showRegexPanel = false),
              visualDensity: VisualDensity.compact,
            ),
          ]),
          const SizedBox(height: 6),
          if (_loadingRegex)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: SelectableText(
                _regex.isEmpty
                    ? 'Presiona "Obtener Regex" para generar'
                    : _regex,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  color: _regex.isEmpty
                      ? AppColors.textHint
                      : AppColors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Tab 2: Regex → DFA ───────────────────────────────────────────────────────
class _FromRegexTab extends StatefulWidget {
  const _FromRegexTab();
  @override
  State<_FromRegexTab> createState() => _FromRegexTabState();
}

class _FromRegexTabState extends State<_FromRegexTab> {
  final _api = ApiService();
  final _regexCtrl = TextEditingController();
  List<StateNode> _states = [];
  List<TransitionEdge> _edges = [];
  bool _loading = false;
  String _error = '';
  String _status = '';
  bool _showGraph = false;

  // Simulate on generated DFA
  String _testInput = '';
  List<Map<String, dynamic>> _simSteps = [];
  int _simStep = -1;
  bool _showSim = false;
  bool _simRunning = false;
  Timer? _autoTimer;
  String? _animatedState;

  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  Future<void> _generate() async {
    final regex = _regexCtrl.text.trim();
    if (regex.isEmpty) return;
    setState(() {
      _loading = true;
      _error = '';
      _status = 'Generando...';
      _showGraph = false;
      _showSim = false;
      _simSteps = [];
      _simStep = -1;
    });
    try {
      // ── Try API first ──────────────────────────────────────────────────────
      Map<String, dynamic>? res;
      String source = 'API';
      try {
        res = await _api.regexToAutomaton(regex);
      } catch (_) {
        // API unreachable → fall back to local engine
        res = null;
      }

      List<StateNode> statesList;
      List<TransitionEdge> edgesList;

      if (res != null) {
        statesList = (res['states'] as List?)
                ?.map((s) => StateNode.fromJson(s as Map<String, dynamic>))
                .toList() ??
            [];
        edgesList = (res['edges'] as List?)
                ?.map((e) => TransitionEdge.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [];
      } else {
        // ── Local engine ────────────────────────────────────────────────────
        source = 'local';
        final result = _localRegexToMinDfa(regex);
        statesList = result['states'] as List<StateNode>;
        edgesList  = result['edges']  as List<TransitionEdge>;
      }

      setState(() {
        _states = statesList;
        _edges  = edgesList;
        _status =
            '✅ AFD Mínimo generado (${_states.length} estado${_states.length != 1 ? "s" : ""}) · $source';
        _showGraph = true;
      });
    } on ApiException catch (e) {
      // API returned an error response → try local
      try {
        final result = _localRegexToMinDfa(regex);
        final statesList = result['states'] as List<StateNode>;
        final edgesList  = result['edges']  as List<TransitionEdge>;
        setState(() {
          _states = statesList;
          _edges  = edgesList;
          _status =
              '✅ AFD Mínimo generado (${_states.length} estado${_states.length != 1 ? "s" : ""}) · local';
          _showGraph = true;
          _error = '';
        });
      } catch (le) {
        setState(() {
          _error  = 'Error API: ${e.message}\nError local: $le';
          _status = '';
        });
      }
    } catch (e) {
      // Local engine error
      setState(() {
        _error  = e.toString();
        _status = '';
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  bool _checkString(String input) {
    if (_states.isEmpty) return false;
    final initial = _states.firstWhere((s) => s.isInitial, orElse: () => _states.first);
    var cur = initial.id;
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      final edge = _edges.firstWhere(
        (e) => e.from == cur && e.label.split(',').map((l) => l.trim()).contains(ch),
        orElse: () => TransitionEdge(from: '', to: '', label: ''),
      );
      if (edge.from.isEmpty) return false;
      cur = edge.to;
    }
    return _states.any((s) => s.id == cur && s.isAccepting);
  }

  void _showBatchTestDialog() {
    showDialog(
      context: context,
      builder: (_) => _BatchTestDialog(
        onCheck: _checkString,
        title: 'Probar cadenas en AFD',
      ),
    );
  }

  void _simulate() {
    if (_states.isEmpty) return;
    final initial =
        _states.firstWhere((s) => s.isInitial, orElse: () => _states.first);
    final steps = <Map<String, dynamic>>[];
    var cur = initial.id;
    steps.add({'state': cur, 'consumed': '', 'symbol': ''});

    for (int i = 0; i < _testInput.length; i++) {
      final ch = _testInput[i];
      final edge = _edges.firstWhere(
        (e) =>
            e.from == cur &&
            e.label.split(',').map((l) => l.trim()).contains(ch),
        orElse: () => TransitionEdge(from: '', to: '', label: ''),
      );
      if (edge.from.isEmpty) {
        steps.add({
          'state': cur,
          'consumed': _testInput.substring(0, i + 1),
          'symbol': ch,
          'rejected': true,
        });
        break;
      }
      cur = edge.to;
      steps.add({
        'state': cur,
        'consumed': _testInput.substring(0, i + 1),
        'symbol': ch,
      });
    }
    setState(() {
      _simSteps = steps;
      _simStep = 0;
      _showSim = true;
      _animatedState = initial.id;
    });
  }

  bool get _simAccepted {
    if (_simSteps.isEmpty) return false;
    final last = _simSteps.last;
    if (last['rejected'] == true) return false;
    return _states
        .firstWhere(
          (s) => s.id == last['state'],
          orElse: () => StateNode(id: ''),
        )
        .isAccepting;
  }

  void _autoPlay() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(milliseconds: 700), (t) {
      if (_simStep < _simSteps.length - 1) {
        setState(() {
          _simStep++;
          _animatedState = _simSteps[_simStep]['state'] as String?;
        });
      } else {
        t.cancel();
        setState(() => _simRunning = false);
      }
    });
    setState(() => _simRunning = true);
  }

  void _stopSim() {
    _autoTimer?.cancel();
    setState(() => _simRunning = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Input row ─────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _regexCtrl,
                onSubmitted: (_) => _generate(),
                decoration: const InputDecoration(
                  labelText: 'Expresión regular',
                  hintText: 'a(b|c)*  ó  (ab)+',
                  prefixIcon: Icon(Icons.functions, size: 18),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _loading ? null : _generate,
              icon: _loading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome, size: 16),
              label: const Text('Generar AFD'),
            ),
          ]),
        ),

        // ── Status + simulate button ───────────────────────────────────────
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                child: Text(
                  _status,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _status.startsWith('✅')
                        ? AppColors.success
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              if (_showGraph) ...[
                TextButton.icon(
                  icon: const Icon(Icons.playlist_add_check, size: 14),
                  label: const Text('Probar cadenas', style: TextStyle(fontSize: 12)),
                  onPressed: _showBatchTestDialog,
                ),
                TextButton.icon(
                  icon: const Icon(Icons.play_arrow, size: 14),
                  label:
                      const Text('Simular', style: TextStyle(fontSize: 12)),
                  onPressed: () => _showSimDialog(),
                ),
                _ExportDfaButton(
                  states: _states,
                  edges: _edges,
                ),
              ],
            ]),
          ),

        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: _ErrorBanner(_error),
          ),

        // ── Graph + sim panel (both always visible) ────────────────────────
        if (_showGraph)
          Expanded(
            child: Stack(
              children: [
                // Graph canvas — always full size
                Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: AutomatonCanvas(
                    key: _canvasKey,
                    states: _states,
                    edges: _edges,
                    editable: false,
                    animatedState: _animatedState,
                    onPositionsChanged: (_) {},
                  ),
                ),
                // Sim panel as bottom overlay
                if (_showSim)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: _buildSimOverlay(),
                  ),
              ],
            ),
          )
        else
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text(
                    'Ingresa una expresión regular y presiona "Generar AFD"',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 20),
                  _ExamplesChips(onSelect: (r) {
                    _regexCtrl.text = r;
                    _generate();
                  }),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSimOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            const Icon(Icons.play_circle, color: AppColors.primary, size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Simulando: "${_testInput.isEmpty ? "ε" : _testInput}"',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: AppColors.primary,
                ),
              ),
            ),
            if (_simStep == _simSteps.length - 1)
              _StatusBadge(accepted: _simAccepted),
            IconButton(
              icon: const Icon(Icons.close, size: 14),
              onPressed: () => setState(() {
                _showSim = false;
                _animatedState = null;
              }),
              visualDensity: VisualDensity.compact,
            ),
          ]),
          _SimTape(input: _testInput, step: _simStep, steps: _simSteps),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, size: 18),
              onPressed: _simStep > 0
                  ? () => setState(() {
                        _simStep--;
                        _animatedState =
                            _simSteps[_simStep]['state'] as String?;
                      })
                  : null,
              visualDensity: VisualDensity.compact,
            ),
            GestureDetector(
              onTap: _simRunning ? _stopSim : _autoPlay,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _simRunning ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, size: 18),
              onPressed: _simStep < _simSteps.length - 1
                  ? () => setState(() {
                        _simStep++;
                        _animatedState =
                            _simSteps[_simStep]['state'] as String?;
                      })
                  : null,
              visualDensity: VisualDensity.compact,
            ),
            Text(
              '${_simStep + 1}/${_simSteps.length}',
              style:
                  const TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ]),
        ],
      ),
    );
  }

  void _showSimDialog() {
    final ctrl = TextEditingController(text: _testInput);
    showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Simular cadena'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cadena a probar',
            hintText: 'ε para cadena vacía',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(context, ctrl.text == 'ε' ? '' : ctrl.text),
            child: const Text('Simular'),
          ),
        ],
      ),
    ).then((v) {
      if (v != null) {
        setState(() => _testInput = v);
        _simulate();
      }
    });
  }
}

// ─── Example Chips ────────────────────────────────────────────────────────────
class _ExamplesChips extends StatelessWidget {
  final void Function(String) onSelect;
  const _ExamplesChips({required this.onSelect});

  static const _examples = [
    'a*b',
    '(a|b)*',
    'a(b|c)*',
    '(ab)+',
    'a?b*c',
    '(a|b)*abb',
  ];

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: _examples
            .map((r) => ActionChip(
                  label: Text(
                    r,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                  onPressed: () => onSelect(r),
                ))
            .toList(),
      );
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class _SimTape extends StatelessWidget {
  final String input;
  final int step;
  final List<Map<String, dynamic>> steps;
  const _SimTape({required this.input, required this.step, required this.steps});

  @override
  Widget build(BuildContext context) {
    final consumed = step >= 0 && step < steps.length
        ? (steps[step]['consumed'] as String? ?? '')
        : '';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < input.length; i++)
            _TapeCell(
              char: input[i],
              isConsumed: i < consumed.length,
              isCurrent: i == consumed.length - 1 && consumed.isNotEmpty,
            ),
          if (input.isEmpty)
            Container(
              width: 40,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'ε',
                style: TextStyle(fontStyle: FontStyle.italic, fontSize: 18),
              ),
            ),
        ],
      ),
    );
  }
}

class _TapeCell extends StatelessWidget {
  final String char;
  final bool isConsumed, isCurrent;
  const _TapeCell(
      {required this.char, required this.isConsumed, required this.isCurrent});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 36,
        height: 36,
        margin: const EdgeInsets.only(right: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isCurrent
              ? AppColors.primary.withValues(alpha: 0.15)
              : isConsumed
                  ? AppColors.surfaceAlt
                  : AppColors.surface,
          border: Border.all(
            color: isCurrent ? AppColors.primary : AppColors.border,
            width: isCurrent ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          char,
          style: TextStyle(
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            color: isConsumed ? AppColors.textHint : AppColors.textPrimary,
            fontSize: 15,
          ),
        ),
      );
}

class _StatusBadge extends StatelessWidget {
  final bool accepted;
  const _StatusBadge({required this.accepted});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: (accepted ? AppColors.success : AppColors.error)
              .withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accepted ? AppColors.success : AppColors.error,
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(
            accepted ? Icons.check_circle : Icons.cancel,
            color: accepted ? AppColors.success : AppColors.error,
            size: 12,
          ),
          const SizedBox(width: 3),
          Text(
            accepted ? 'ACEPTADA' : 'RECHAZADA',
            style: TextStyle(
              color: accepted ? AppColors.success : AppColors.error,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
        ]),
      );
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
        ]),
      );
}

class _HelpRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HelpRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        ]),
      );
}

// ─── Export DFA Button (Tab 2) ────────────────────────────────────────────────
class _ExportDfaButton extends StatelessWidget {
  final List<StateNode> states;
  final List<TransitionEdge> edges;
  const _ExportDfaButton({required this.states, required this.edges});

  String _buildFsam() {
    final statesJson = states.map((s) => {
      'id': s.id, 'isInitial': s.isInitial, 'isAccepting': s.isAccepting,
    }).toList();
    final edgesJson = edges.map((e) => {
      'from': e.from, 'to': e.to, 'label': e.label,
    }).toList();
    final alphabet = edges
        .expand((e) => e.label.split(',').map((l) => l.trim()))
        .toSet().toList()..sort();
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'fsam_version': '1.0', 'type': 'FA',
      'states': statesJson, 'alphabet': alphabet, 'transitions': edgesJson,
    });
  }

  String _buildJff() {
    final stateIds = { for (var i = 0; i < states.length; i++) states[i].id: i };
    final cols = states.length > 4 ? 4 : (states.isEmpty ? 1 : states.length);
    const sp = 120.0;
    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<structure>')..writeln('  <type>fa</type>')..writeln('  <automaton>');
    for (var i = 0; i < states.length; i++) {
      final s = states[i];
      final x = sp + (i % cols) * sp * 2; final y = sp + (i ~/ cols) * sp * 2;
      sb..writeln('    <state id="${stateIds[s.id]}" name="${s.id}">')
        ..writeln('      <x>${x.toStringAsFixed(1)}</x>')
        ..writeln('      <y>${y.toStringAsFixed(1)}</y>');
      if (s.isInitial)   sb.writeln('      <initial/>');
      if (s.isAccepting) sb.writeln('      <final/>');
      sb.writeln('    </state>');
    }
    for (final e in edges) {
      for (final sym in e.label.split(',').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
        if (!stateIds.containsKey(e.from) || !stateIds.containsKey(e.to)) continue;
        sb..writeln('    <transition>')
          ..writeln('      <from>${stateIds[e.from]}</from>')
          ..writeln('      <to>${stateIds[e.to]}</to>')
          ..writeln('      <read>${sym == 'ε' ? '' : sym}</read>')
          ..writeln('    </transition>');
      }
    }
    sb..writeln('  </automaton>')..writeln('</structure>');
    return sb.toString();
  }

  void _showExport(BuildContext context, String title, String content, String fileName) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(children: [
          const Icon(Icons.save_alt, color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          Flexible(child: Text(title, style: const TextStyle(fontSize: 15))),
        ]),
        content: SizedBox(width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Copia el contenido y guárdalo como $fileName',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Container(height: 200,
              decoration: BoxDecoration(color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.border)),
              child: SingleChildScrollView(padding: const EdgeInsets.all(10),
                child: SelectableText(content,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11)))),
          ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
          FilledButton.icon(
            icon: const Icon(Icons.copy, size: 14), label: const Text('Copiar'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: content));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ Copiado al portapapeles'),
                    duration: Duration(seconds: 2)));
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.save_alt, size: 18, color: AppColors.primary),
      tooltip: 'Exportar AFD',
      onSelected: (v) {
        if (v == 'fsam') _showExport(context, 'Guardar como archivo FSAM', _buildFsam(), 'automata_afd.fsam');
        if (v == 'jff')  _showExport(context, 'Guardar como archivo JFF',  _buildJff(),  'automata_afd.jff');
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'fsam', child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 8), Text('Guardar como archivo FSAM')])),
        PopupMenuItem(value: 'jff',  child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 8), Text('Guardar como archivo JFF')])),
      ],
    );
  }
}
// ─── Batch Test Dialog (JFLAP-style) ─────────────────────────────────────────

class _BatchTestDialog extends StatefulWidget {
  final bool Function(String) onCheck;
  final String title;
  const _BatchTestDialog({required this.onCheck, required this.title});

  @override
  State<_BatchTestDialog> createState() => _BatchTestDialogState();
}

class _BatchTestDialogState extends State<_BatchTestDialog> {
  final _ctrl = TextEditingController();
  List<_BatchResult> _results = [];
  bool _tested = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _runTests() {
    // Split on newlines; each line is a test case.
    // A blank line means "test the empty string (ε)".
    final rawLines = _ctrl.text.split('\n');

    // Deduplicate while preserving order so ε only appears once
    final seen = <String>{};
    final toTest = <String>[];
    for (final line in rawLines) {
      final trimmed = line.trim();
      if (!seen.contains(trimmed)) {
        seen.add(trimmed);
        toTest.add(trimmed);
      }
    }

    // Remove trailing empty entry only if there are no intentional blank lines
    // (i.e. the user didn't explicitly leave a blank line to test ε).
    // Strategy: always keep blank lines as ε tests — they are already deduplicated.

    final results = toTest
        .map((s) => _BatchResult(
              input: s.isEmpty ? 'ε' : s,
              rawInput: s,
              accepted: widget.onCheck(s),
            ))
        .toList();

    setState(() {
      _results = results;
      _tested = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final accepted = _results.where((r) => r.accepted).length;
    final rejected = _results.where((r) => !r.accepted).length;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.playlist_add_check, color: AppColors.primary, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => Navigator.pop(context),
                  visualDensity: VisualDensity.compact,
                ),
              ]),
              const SizedBox(height: 12),

              // Input area
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Una cadena por línea. Deja una línea vacía para probar ε.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _ctrl,
                      maxLines: 5,
                      minLines: 3,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'ab\naab\nbba\naabb\n...',
                        hintStyle: TextStyle(color: AppColors.textHint, fontSize: 12),
                        isDense: true,
                        border: InputBorder.none,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Test button
              FilledButton.icon(
                onPressed: _ctrl.text.trim().isEmpty ? null : _runTests,
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Probar todas'),
              ),

              // Results
              if (_tested) ...[
                const SizedBox(height: 12),
                // Summary row
                if (_results.isNotEmpty)
                  Row(children: [
                    _SummaryChip(
                      icon: Icons.check_circle,
                      label: '$accepted aceptada${accepted != 1 ? "s" : ""}',
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    _SummaryChip(
                      icon: Icons.cancel,
                      label: '$rejected rechazada${rejected != 1 ? "s" : ""}',
                      color: AppColors.error,
                    ),
                  ]),
                const SizedBox(height: 8),
                // Results list
                Flexible(
                  child: _results.isEmpty
                      ? const Center(child: Text('No hay cadenas para probar.'))
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: _results.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 4),
                          itemBuilder: (_, i) {
                            final r = _results[i];
                            return _BatchResultTile(result: r);
                          },
                        ),
                ),
              ] else
                // Hint
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '💡 Ingresa las cadenas que quieres probar y presiona "Probar todas".',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatchResult {
  final String input;
  final String rawInput;
  final bool accepted;
  const _BatchResult({required this.input, required this.rawInput, required this.accepted});
}

class _BatchResultTile extends StatelessWidget {
  final _BatchResult result;
  const _BatchResultTile({required this.result});

  @override
  Widget build(BuildContext context) {
    final color = result.accepted ? AppColors.success : AppColors.error;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            result.accepted ? Icons.check : Icons.close,
            color: color, size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            result.input,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            result.accepted ? 'ACEPTADA' : 'RECHAZADA',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 10,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ]),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _SummaryChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(
              color: color, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );
}

// ══════════════════════════════════════════════════════════════════════════════
//  LOCAL REGEX ENGINE  (pure Dart — mirrors regex_logic.py)
//  Used as offline fallback when the API is unreachable.
// ══════════════════════════════════════════════════════════════════════════════

/// Token types produced by the parser.
enum _TokType { symbol, epsilon, operator }

class _Token {
  final _TokType type;
  final String value;
  const _Token(this.type, this.value);
}

/// ── 1. Parser: regex string → postfix token list ──────────────────────────

List<_Token> _parseRegex(String regex) {
  regex = regex.trim().replaceAll(' ', '');
  if (regex.isEmpty) throw const FormatException('Expresión vacía');

  // Expand a+ → aa* (both character-level and group-level)
  String r = regex;
  {
    final out = StringBuffer();
    for (int i = 0; i < r.length; i++) {
      if (r[i] == '+' && i > 0 && _isAlnumOrEps(r[i - 1])) {
        final prev = r[i - 1];
        out.write(prev);
        out.write('*');
      } else if (r[i] == '+' && i > 0 && r[i - 1] == ')') {
        // group+: find matching ( and duplicate
        int bal = 0, j = i - 1;
        while (j >= 0) {
          if (r[j] == ')') { bal++; }
          else if (r[j] == '(') { bal--; }
          if (bal == 0) break;
          j--;
        }
        final grp = r.substring(j, i); // "(…)"
        out.write(grp);
        out.write('*');
      } else {
        out.write(r[i]);
      }
    }
    r = out.toString();
  }

  // Expand a? → (a|ε)
  {
    final out = StringBuffer();
    for (int i = 0; i < r.length; i++) {
      if (r[i] == '?' && i > 0) {
        if (_isAlnumOrEps(r[i - 1])) {
          final prev = r[i - 1];
          final soFar = out.toString();
          out.clear();
          out.write(soFar.substring(0, soFar.length - 1));
          out.write('($prev|ε)');
        } else if (r[i - 1] == ')') {
          int bal = 0, j = i - 1;
          final soFar = out.toString();
          while (j >= 0) {
            if (r[j] == ')') { bal++; }
            else if (r[j] == '(') { bal--; }
            if (bal == 0) break;
            j--;
          }
          final grp = r.substring(j, i);
          out.clear();
          out.write(soFar.substring(0, soFar.length - grp.length));
          out.write('($grp|ε)');
        } else {
          out.write(r[i]);
        }
      } else {
        out.write(r[i]);
      }
    }
    r = out.toString();
  }

  // Insert explicit concatenation operator '.'
  const alnum = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ε';
  {
    final out = StringBuffer();
    for (int i = 0; i < r.length; i++) {
      out.write(r[i]);
      if (i + 1 < r.length) {
        final c1 = r[i], c2 = r[i + 1];
        final c1IsVal = alnum.contains(c1) || c1 == ')' || c1 == '*';
        final c2IsVal = alnum.contains(c2) || c2 == '(';
        if (c1IsVal && c2IsVal) out.write('.');
      }
    }
    r = out.toString();
  }

  // Shunting-yard → postfix
  int prec(String op) {
    if (op == '|') return 1;
    if (op == '.') return 2;
    if (op == '*') return 3;
    return 0;
  }

  final tokens = <_Token>[];
  final opStack = <String>[];
  for (final ch in r.split('')) {
    if (alnum.contains(ch) && ch != 'ε') {
      tokens.add(_Token(_TokType.symbol, ch));
    } else if (ch == 'ε') {
      tokens.add(_Token(_TokType.epsilon, 'ε'));
    } else if (ch == '(') {
      opStack.add(ch);
    } else if (ch == ')') {
      while (opStack.isNotEmpty && opStack.last != '(') {
        tokens.add(_Token(_TokType.operator, opStack.removeLast()));
      }
      if (opStack.isNotEmpty) opStack.removeLast();
    } else if ('|.*'.contains(ch)) {
      while (opStack.isNotEmpty &&
          opStack.last != '(' &&
          prec(opStack.last) >= prec(ch)) {
        tokens.add(_Token(_TokType.operator, opStack.removeLast()));
      }
      opStack.add(ch);
    }
  }
  while (opStack.isNotEmpty) {
    tokens.add(_Token(_TokType.operator, opStack.removeLast()));
  }
  return tokens;
}

bool _isAlnumOrEps(String ch) =>
    RegExp(r'[a-zA-Z0-9ε]').hasMatch(ch);

/// ── 2. NFA Builder (Thompson construction) ──────────────────────────────────

class _NfaFrag {
  final String start, end;
  const _NfaFrag(this.start, this.end);
}

class _Nfa {
  final Map<String, Map<String, Set<String>>> trans = {};
  int _cnt = 0;

  String newState() {
    final s = 'q${_cnt++}';
    trans.putIfAbsent(s, () => {});
    return s;
  }

  void addTrans(String from, String sym, String to) {
    trans.putIfAbsent(from, () => {})[sym] ??= {};
    trans[from]![sym]!.add(to);
  }
}

({_Nfa nfa, String start, String end}) _buildNfa(List<_Token> tokens) {
  final nfa = _Nfa();
  final stack = <_NfaFrag>[];

  for (final tok in tokens) {
    if (tok.type == _TokType.symbol || tok.type == _TokType.epsilon) {
      final s = nfa.newState(), e = nfa.newState();
      final sym = tok.type == _TokType.epsilon ? 'ε' : tok.value;
      nfa.addTrans(s, sym, e);
      stack.add(_NfaFrag(s, e));
    } else {
      switch (tok.value) {
        case '.':
          final r = stack.removeLast(), l = stack.removeLast();
          nfa.addTrans(l.end, 'ε', r.start);
          stack.add(_NfaFrag(l.start, r.end));
        case '|':
          final r = stack.removeLast(), l = stack.removeLast();
          final ns = nfa.newState(), ne = nfa.newState();
          nfa.addTrans(ns, 'ε', l.start);
          nfa.addTrans(ns, 'ε', r.start);
          nfa.addTrans(l.end, 'ε', ne);
          nfa.addTrans(r.end, 'ε', ne);
          stack.add(_NfaFrag(ns, ne));
        case '*':
          final f = stack.removeLast();
          final ns = nfa.newState(), ne = nfa.newState();
          nfa.addTrans(ns, 'ε', f.start);
          nfa.addTrans(ns, 'ε', ne);
          nfa.addTrans(f.end, 'ε', f.start);
          nfa.addTrans(f.end, 'ε', ne);
          stack.add(_NfaFrag(ns, ne));
      }
    }
  }
  if (stack.length != 1) throw const FormatException('Expresión regular inválida');
  return (nfa: nfa, start: stack.first.start, end: stack.first.end);
}

/// ── 3. NFA → DFA (subset construction) ──────────────────────────────────────

Set<String> _epsClosure(
    Map<String, Map<String, Set<String>>> trans, Iterable<String> states) {
  final closure = <String>{...states};
  final queue = List<String>.from(states);
  while (queue.isNotEmpty) {
    final s = queue.removeLast();
    for (final ns in trans[s]?['ε'] ?? <String>{}) {
      if (closure.add(ns)) queue.add(ns);
    }
  }
  return closure;
}

class _DfaResult {
  final List<String> states;
  final Map<String, Map<String, String>> trans;
  final String initial;
  final Set<String> accepting;
  final Set<String> alphabet;
  const _DfaResult(this.states, this.trans, this.initial, this.accepting, this.alphabet);
}

_DfaResult _nfaToDfa(
    Map<String, Map<String, Set<String>>> nfaTrans, String nfaStart, String nfaEnd) {
  // Collect alphabet
  final alphabet = <String>{};
  for (final syms in nfaTrans.values) {
    for (final sym in syms.keys) {
      if (sym != 'ε') alphabet.add(sym);
    }
  }

  final dfaMap = <String, String>{};
  final dfaTrans = <String, Map<String, String>>{};
  final dfaAccepting = <String>{};
  final initSet = _epsClosure(nfaTrans, {nfaStart});
  final initKey = (initSet.toList()..sort()).join(',');
  dfaMap[initKey] = 'D0';
  if (initSet.contains(nfaEnd)) dfaAccepting.add('D0');
  int counter = 1;
  final worklist = [initSet];

  while (worklist.isNotEmpty) {
    final curSet = worklist.removeLast();
    final curKey = (curSet.toList()..sort()).join(',');
    final curName = dfaMap[curKey]!;
    dfaTrans[curName] = {};

    for (final sym in alphabet) {
      final nextDirect = <String>{};
      for (final s in curSet) {
        nextDirect.addAll(nfaTrans[s]?[sym] ?? {});
      }
      if (nextDirect.isEmpty) continue;
      final nextClosure = _epsClosure(nfaTrans, nextDirect);
      final nextKey = (nextClosure.toList()..sort()).join(',');
      if (!dfaMap.containsKey(nextKey)) {
        final newName = 'D$counter';
        counter++;
        dfaMap[nextKey] = newName;
        if (nextClosure.contains(nfaEnd)) dfaAccepting.add(newName);
        worklist.add(nextClosure);
      }
      dfaTrans[curName]![sym] = dfaMap[nextKey]!;
    }
  }

  final dfaStates = dfaMap.values.toList();
  // Add trap state for missing transitions
  final trap = 'D$counter';
  bool hasTrap = false;
  for (final s in List.from(dfaStates)) {
    dfaTrans.putIfAbsent(s, () => {});
    for (final sym in alphabet) {
      if (!dfaTrans[s]!.containsKey(sym)) {
        if (!hasTrap) {
          dfaStates.add(trap);
          dfaTrans[trap] = {for (final a in alphabet) a: trap};
          hasTrap = true;
        }
        dfaTrans[s]![sym] = trap;
      }
    }
  }

  return _DfaResult(dfaStates, dfaTrans, 'D0', dfaAccepting, alphabet);
}

/// ── 4. DFA Minimizer (Hopcroft) ──────────────────────────────────────────────

_DfaResult _minimizeDfa(_DfaResult dfa) {
  final states = dfa.states.toSet();
  final accepting = dfa.accepting;
  final nonAccepting = states.difference(accepting);

  var partitions = <Set<String>>[];
  if (accepting.isNotEmpty) partitions.add(Set.from(accepting));
  if (nonAccepting.isNotEmpty) partitions.add(Set.from(nonAccepting));
  final worklist = List<Set<String>>.from(partitions);

  while (worklist.isNotEmpty) {
    final part = worklist.removeLast();
    for (final sym in dfa.alphabet) {
      final preds = states
          .where((s) => part.contains(dfa.trans[s]?[sym]))
          .toSet();
      final newParts = <Set<String>>[];
      bool changed = false;
      for (final P in partitions) {
        final inter = P.intersection(preds);
        final diff = P.difference(preds);
        if (inter.isNotEmpty && diff.isNotEmpty) {
          newParts.add(inter);
          newParts.add(diff);
          changed = true;
          final idx = worklist.indexWhere((w) => _setsEqual(w, P));
          if (idx >= 0) {
            worklist.removeAt(idx);
            worklist.add(inter);
            worklist.add(diff);
          } else {
            worklist.add(inter.length <= diff.length ? inter : diff);
          }
        } else {
          newParts.add(P);
        }
      }
      if (changed) partitions = newParts;
    }
  }

  final minStates = <String>[];
  final stateToMin = <String, String>{};
  String? minInitial;
  final minAccepting = <String>{};
  final stateReps = <String, String>{};

  for (int i = 0; i < partitions.length; i++) {
    final part = partitions[i];
    if (part.isEmpty) continue;
    final name = 'Min$i';
    minStates.add(name);
    final rep = part.first;
    stateReps[name] = rep;
    for (final s in part) {
      stateToMin[s] = name;
      if (s == dfa.initial) minInitial = name;
      if (accepting.contains(s)) minAccepting.add(name);
    }
  }
  if (minInitial == null) {
    return _DfaResult([], {}, '', {}, dfa.alphabet);
  }

  final minTrans = <String, Map<String, String>>{};
  for (final name in minStates) {
    final rep = stateReps[name]!;
    minTrans[name] = {};
    for (final sym in dfa.alphabet) {
      final dest = dfa.trans[rep]?[sym];
      if (dest != null && stateToMin.containsKey(dest)) {
        minTrans[name]![sym] = stateToMin[dest]!;
      }
    }
  }

  // Reachability prune
  final reachable = <String>{minInitial};
  final q = [minInitial];
  while (q.isNotEmpty) {
    final s = q.removeLast();
    for (final d in minTrans[s]?.values ?? <String>[]) {
      if (reachable.add(d)) q.add(d);
    }
  }

  final finalStates = minStates.where((s) => reachable.contains(s)).toList();
  final rename = {
    for (int i = 0; i < finalStates.length; i++) finalStates[i]: 'M$i'
  };

  return _DfaResult(
    finalStates.map((s) => rename[s]!).toList(),
    {
      for (final s in finalStates)
        rename[s]!: {
          for (final e in minTrans[s]!.entries)
            if (rename.containsKey(e.value)) e.key: rename[e.value]!
        }
    },
    rename[minInitial]!,
    {for (final s in minAccepting) if (rename.containsKey(s)) rename[s]!},
    dfa.alphabet,
  );
}

bool _setsEqual(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

/// ── 5. DFA → Flutter StateNode / TransitionEdge lists ────────────────────────

Map<String, dynamic> _dfaToFlutter(_DfaResult dfa) {
  final states = dfa.states.map((s) => StateNode(
        id: s,
        isInitial: s == dfa.initial,
        isAccepting: dfa.accepting.contains(s),
      )).toList();

  // Group transitions by (from, to) pair, collect labels
  final edgeMap = <String, Map<String, List<String>>>{};
  for (final e in dfa.trans.entries) {
    final from = e.key;
    for (final t in e.value.entries) {
      edgeMap.putIfAbsent(from, () => {})[t.value] ??= [];
      edgeMap[from]![t.value]!.add(t.key);
    }
  }
  final edges = <TransitionEdge>[];
  for (final from in edgeMap.keys) {
    for (final to in edgeMap[from]!.keys) {
      final syms = edgeMap[from]![to]!..sort();
      edges.add(TransitionEdge(from: from, to: to, label: syms.join(',')));
    }
  }

  return {'states': states, 'edges': edges};
}

/// ── 6. All-in-one: regex string → minimized DFA Flutter data ─────────────────

Map<String, dynamic> _localRegexToMinDfa(String regex) {
  final tokens = _parseRegex(regex);
  final (:nfa, :start, :end) = _buildNfa(tokens);
  final dfaRaw = _nfaToDfa(nfa.trans, start, end);
  final dfaMin = _minimizeDfa(dfaRaw);
  return _dfaToFlutter(dfaMin);
}

/// ── 7. Automaton → Regex (state elimination / GNFA) ─────────────────────────

String _localAutomatonToRegex(
  List<String> states,
  Map<String, Map<String, String>> trans,
  String initial,
  Set<String> accepting,
) {
  if (states.isEmpty) return '∅';
  if (accepting.isEmpty) return '∅';

  const qs = '__qs__', qa = '__qa__';

  // Working copy so we never mutate the caller's list
  final workingStates = List<String>.from(states);
  final allStates     = [qs, ...workingStates, qa];

  // gnfa[from][to] = regex string, or null meaning no path (∅)
  final gnfa = <String, Map<String, String?>>{};
  for (final s in allStates) {
    gnfa[s] = {for (final t in allStates) t: null};
  }

  // New start → original initial state
  gnfa[qs]![initial] = 'ε';

  // Every accepting state → new accept state
  for (final a in accepting) {
    if (gnfa.containsKey(a)) {
      gnfa[a]![qa] = _gnfaUnion(gnfa[a]![qa], 'ε');
    }
  }

  // Copy original transitions (union symbols with same from→to pair)
  for (final from in workingStates) {
    for (final entry in (trans[from] ?? {}).entries) {
      final sym = entry.key, to = entry.value;
      if (gnfa[from]!.containsKey(to)) {
        gnfa[from]![to] = _gnfaUnion(gnfa[from]![to], sym);
      }
    }
  }

  // Eliminate states one by one; track which states are still live
  final currentStates = List<String>.from(allStates);

  for (final rip in workingStates) {
    if (!currentStates.contains(rip)) continue;

    final loop = gnfa[rip]?[rip];
    // KEY FIX: no self-loop means loop_star = ε (identity), NOT null (∅).
    // Using null here caused gnfaConcat to return null and destroy every path
    // that went through this state.
    final loopStar = loop != null ? _gnfaStar(loop) : 'ε';

    final others = currentStates.where((s) => s != rip).toList();
    for (final i in others) {
      final ri = gnfa[i]?[rip];
      if (ri == null) continue;            // no arc i → rip, skip
      for (final j in others) {
        final rj = gnfa[rip]?[j];
        if (rj == null) continue;          // no arc rip → j, skip
        // New path: i --ri--> rip --loop*--> rip --rj--> j
        final path = _gnfaConcat(_gnfaConcat(ri, loopStar), rj);
        gnfa[i]![j] = _gnfaUnion(gnfa[i]?[j], path);
      }
    }

    // Remove rip from the GNFA entirely
    for (final s in currentStates) {
      gnfa[s]?.remove(rip);
    }
    gnfa.remove(rip);
    currentStates.remove(rip);
  }

  final result = gnfa[qs]?[qa];
  if (result == null || result.isEmpty) return '∅';
  // Post-process: simplify the raw GNFA output (mirrors Python simplify_regex)
  return _simplifyRegex(result);
}

// ══════════════════════════════════════════════════════════════════════════════
//  GNFA string helpers  (mirrors regex_logic.py helpers)
// ══════════════════════════════════════════════════════════════════════════════

/// True if [s] is wrapped by a matching pair of outer parentheses.
bool _hasOuterParens(String s) {
  if (s.length < 2 || s[0] != '(' || s[s.length - 1] != ')') return false;
  int depth = 0;
  for (int i = 0; i < s.length; i++) {
    if (s[i] == '(') { depth++; }
    else if (s[i] == ')') { depth--; }
    if (depth == 0) return i == s.length - 1;
  }
  return false;
}

/// Split [s] by [sep] only at parenthesis depth 0.
List<String> _topLevelSplit(String s, String sep) {
  final parts = <String>[];
  int depth = 0;
  final cur = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '(') { depth++; }
    else if (c == ')') { depth--; }
    if (c == sep && depth == 0) {
      parts.add(cur.toString());
      cur.clear();
    } else {
      cur.write(c);
    }
  }
  final last = cur.toString();
  if (last.isNotEmpty || parts.isNotEmpty) parts.add(last);
  return parts;
}

/// If [r] is a top-level union `(a|b|c)`, returns `['a','b','c']`; else `[r]`.
List<String> _getUnionParts(String r) {
  if (_hasOuterParens(r)) {
    final inner = r.substring(1, r.length - 1);
    final parts = _topLevelSplit(inner, '|');
    if (parts.length > 1) return parts;
  }
  return [r];
}

/// Wrap [r] in parens only when needed inside concatenation context
/// (i.e. when [r] is a top-level union). Strips redundant outer parens otherwise.
String _gnfaWrap(String r) {
  if (r.isEmpty || r == 'ε' || r.length == 1) return r;
  if (_hasOuterParens(r)) {
    final inner = r.substring(1, r.length - 1);
    if (_topLevelSplit(inner, '|').length > 1) return r; // union inside → keep
    return inner; // not a union → strip redundant parens
  }
  if (_topLevelSplit(r, '|').length > 1) return '($r)'; // bare union → wrap
  return r;
}

/// Union of two GNFA regexes, flattening nested unions and deduplicating.
/// Mirrors Python's `_union`.
String? _gnfaUnion(String? r1, String? r2) {
  if (r1 == null) return r2;
  if (r2 == null) return r1;
  if (r1 == r2) return r1;
  // Flatten nested unions (a|(b|c)) → (a|b|c)
  final parts1 = _getUnionParts(r1);
  final parts2 = _getUnionParts(r2);
  final seen = <String, bool>{};
  final combined = <String>[];
  for (final p in [...parts1, ...parts2]) {
    if (!seen.containsKey(p)) { seen[p] = true; combined.add(p); }
  }
  if (combined.length == 1) return combined.first;
  return '(${combined.join('|')})';
}

/// Concatenation of two GNFA regexes using smart wrapping.
/// Mirrors Python's `_concat`.
String? _gnfaConcat(String? r1, String? r2) {
  if (r1 == null || r2 == null) return null;
  if (r1 == 'ε') return r2;
  if (r2 == 'ε') return r1;
  return '${_gnfaWrap(r1)}${_gnfaWrap(r2)}';
}

/// Kleene star of a GNFA regex with idempotency rules.
/// Mirrors Python's `_star`.
String _gnfaStar(String r) {
  if (r == 'ε') return 'ε';
  if (r.length == 1) return '$r*';
  if (_hasOuterParens(r)) {
    final inner = r.substring(1, r.length - 1);
    // (r*)* → r*  (idempotent star)
    if (inner.endsWith('*')) return inner;
    return '$r*';
  }
  // r* idempotent
  if (r.endsWith('*')) return r;
  return '($r)*';
}

// ══════════════════════════════════════════════════════════════════════════════
//  Regex simplifier  (mirrors regex_logic.py simplify_regex)
//
//  Applied as a post-pass on the raw GNFA output to produce cleaner
//  expressions:
//    • Flatten nested unions        (a|(b|c))  → (a|b|c)
//    • Remove redundant parens      (r)        → r
//    • Idempotent star              (r*)*      → r*
//    • Absorb ε in star             (r|ε)*     → r*
//    • Deduplicate alternatives
//    • Factor common prefixes       ab|ac      → a(b|c)
// ══════════════════════════════════════════════════════════════════════════════

String _simplifyRegex(String? r) {
  if (r == null || r == '∅') return '∅';
  // Iterative fixpoint (up to 10 passes)
  String prev = '';
  String cur = r;
  for (int pass = 0; pass < 10; pass++) {
    cur = _simpPass(cur);
    if (cur == prev) break;
    prev = cur;
  }
  return cur.isEmpty ? r : cur;
}

/// One simplification pass over a regex string (structural rewriting).
String _simpPass(String r) {
  if (r.isEmpty || r == 'ε' || r == '∅') return r;

  // If r has outer parens, simplify the interior
  if (_hasOuterParens(r)) {
    final inner = r.substring(1, r.length - 1);
    final parts = _topLevelSplit(inner, '|');
    if (parts.length > 1) {
      // Top-level union — simplify parts, deduplicate, handle (r|ε)*-like
      final simpParts = parts.map(_simpPass).toList();
      final seen = <String, bool>{};
      final unique = <String>[];
      for (final p in simpParts) {
        if (!seen.containsKey(p)) { seen[p] = true; unique.add(p); }
      }
      if (unique.length == 1) return unique.first;
      return '(${unique.join('|')})';
    }
    // Single item in parens — strip outer parens and simplify
    final s = _simpPass(inner);
    // Re-wrap only if the simplified inner is a union
    if (_topLevelSplit(s, '|').length > 1) return '($s)';
    return s;
  }

  // Handle star: X*
  if (r.endsWith('*') && r.length > 1) {
    final base = r.substring(0, r.length - 1);
    // (r*)* → r*
    if (_hasOuterParens(base)) {
      final inner = base.substring(1, base.length - 1);
      if (inner.endsWith('*')) return inner;
      // (r|ε)* → r*
      final parts = _topLevelSplit(inner, '|');
      if (parts.length > 1) {
        final nonEps = parts.where((p) => p != 'ε').toList();
        if (nonEps.length < parts.length) {
          if (nonEps.isEmpty) return 'ε';
          final core = _simpPass(
              nonEps.length == 1 ? nonEps.first : '(${nonEps.join('|')})');
          return _gnfaStar(core);
        }
      }
    }
    // ε* → ε
    if (base == 'ε') return 'ε';
    final simpBase = _simpPass(base);
    return _gnfaStar(simpBase);
  }

  return r;
}