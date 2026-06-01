import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import './save_methots/file_saver.dart';
import '../../api_service.dart';
import '../../theme.dart';
import '../../widgets/automaton_canvas.dart';

// ─── File action enum ─────────────────────────────────────────────────────────
enum _TmFileAction { saveFsam, loadFsam, saveJff, loadJff }

// ─── Turing Screen ───────────────────────────────────────────────────────────
class TuringScreen extends StatefulWidget {
  const TuringScreen({super.key});
  @override
  State<TuringScreen> createState() => _TuringScreenState();
}

class _TuringScreenState extends State<TuringScreen> with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late final TabController _tab;

  // Form
  final _statesCtrl = TextEditingController(text: 'q0,q1,q2,q3,qf');
  final _initCtrl   = TextEditingController(text: 'q0');
  final _acceptCtrl = TextEditingController(text: 'qf');
  final _transCtrl  = TextEditingController(
    text: 'q0,a->q1,X,R\nq0,Y->q3,Y,R\nq0,_->qf,_,S\n'
        'q1,a->q1,a,R\nq1,Y->q1,Y,R\nq1,b->q2,Y,L\n'
        'q2,a->q2,a,L\nq2,Y->q2,Y,L\nq2,X->q0,X,R\n'
        'q3,Y->q3,Y,R\nq3,_->qf,_,S',
  );
  final _tapeCtrl = TextEditingController(text: 'aabb');

  // Simulation
  List<Map<String, dynamic>> _steps = [];
  int _step = -1;
  bool _running = false;
  bool _loading = false;
  String _error = '';
  Timer? _autoTimer;

  // Graph
  List<StateNode> _gStates = [];
  List<TransitionEdge> _gEdges = [];
  String? _highlightState;

  // Layout
  // FIX: _formExpanded was unused (unused_field) and could not be final while mutable.
  // Now it drives the collapsible "Parámetros básicos" section in _buildDefineTab.
  bool _formExpanded = true;
  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  // Transition table editor
  bool _tableMode = false;
  List<_TmTransition> _transitionRows = [];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _syncTextToTable();
    _buildGraph();
  }

  @override
  void dispose() {
    _tab.dispose();
    _autoTimer?.cancel();
    _api.dispose();
    super.dispose();
  }

  // ── Table ↔ Text sync ──────────────────────────────────────────────────────

  /// Converts the transition table rows back into the multiline text format
  /// used by [_transCtrl] and the Python API.
  void _syncTableToText() {
    _transCtrl.text = _transitionRows
        .where((t) => t.fromState.isNotEmpty && t.toState.isNotEmpty)
        .map((t) => '${t.fromState},${t.readSym} -> ${t.toState},${t.writeSym},${t.direction}')
        .join('\n');
  }

  /// Parses [_transCtrl] and rebuilds [_transitionRows] — same split logic as
  /// the Python `parse_transitions` function.
  void _syncTextToTable() {
    _transitionRows = [];
    for (final raw in _transCtrl.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || !line.contains('->')) continue;
      final arrowIdx = line.indexOf('->');
      final left  = line.substring(0, arrowIdx).trim().split(',');
      final right = line.substring(arrowIdx + 2).trim().split(',');
      if (left.length < 2 || right.length < 3) continue;
      _transitionRows.add(_TmTransition(
        fromState: left[0].trim(),
        readSym:   left[1].trim().isEmpty ? '_' : left[1].trim(),
        toState:   right[0].trim(),
        writeSym:  right[1].trim().isEmpty ? '_' : right[1].trim(),
        direction: right[2].trim().toUpperCase(),
      ));
    }
  }

  // ── Graph ──────────────────────────────────────────────────────────────────

  Future<void> _buildGraph() async {
    try {
      final res = await _api.turingGraph(_definition);
      _parseGraph(res);
    } catch (_) {
      _buildGraphLocally();
    }
  }

  void _parseGraph(Map<String, dynamic> data) {
    final states = (data['states'] as List?)?.map((s) => StateNode.fromJson(s as Map<String, dynamic>)).toList() ?? [];
    final edges = (data['edges'] as List?)?.map((e) => TransitionEdge.fromJson(e as Map<String, dynamic>)).toList() ?? [];
    setState(() { _gStates = states; _gEdges = edges; });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _canvasKey.currentState?.fitToScreen();
    });
  }

  void _buildGraphLocally() {
    final states = _statesCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final init = _initCtrl.text.trim();
    final accepts = _acceptCtrl.text.split(',').map((s) => s.trim()).toSet();
    final stateNodes = states.map((s) => StateNode(id: s, isInitial: s == init, isAccepting: accepts.contains(s))).toList();

    // Parse transitions for edges — same algorithm as Python build_graph_json
    final grouped = <String, List<String>>{};
    for (final raw in _transCtrl.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || !line.contains('->')) continue;
      final parts = line.split('->');
      final left = parts[0].trim().split(',');
      final right = parts[1].trim().split(',');
      if (left.length < 2 || right.length < 3) continue;
      final from = left[0].trim(), read = left[1].trim();
      final to = right[0].trim(), write = right[1].trim(), dir = right[2].trim();
      final key = '$from→$to';
      grouped.putIfAbsent(key, () => []).add('$read→$write,$dir');
    }

    final edges = grouped.entries.map((e) {
      final parts = e.key.split('→');
      return TransitionEdge(from: parts[0], to: parts[1], label: e.value.join('\n'));
    }).toList();

    setState(() { _gStates = stateNodes; _gEdges = edges; });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _canvasKey.currentState?.fitToScreen();
    });
  }

  // ── Simulation ─────────────────────────────────────────────────────────────

  Map<String, dynamic> get _definition => {
    'states': _statesCtrl.text,
    'initial': _initCtrl.text,
    'acceptStates': _acceptCtrl.text,
    'transitions': _transCtrl.text,
  };

  Future<void> _startSim() async {
    setState(() { _loading = true; _error = ''; });
    try {
      final res = await _api.turingSimulate(
        _definition,
        _tapeCtrl.text,
        headPos: 0,
        maxSteps: 500,
      );
      final steps = (res['steps'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      setState(() {
        _steps = steps;
        _step = 0;
        _running = false;
        _highlightState = steps.isNotEmpty ? steps[0]['state'] as String? : null;
      });
    } on ApiException catch (_) {
      _startLocalSim();
    } finally {
      setState(() => _loading = false);
    }
  }

  void _startLocalSim() {
    // Use local Turing simulator with O(1) map-based lookup (same as Python simulate_turing)
    final rules = _LocalTuringSimulator.parseRules(_transCtrl.text);
    final simulator = _LocalTuringSimulator(
      rules: rules,
      initialState: _initCtrl.text.trim(),
      acceptStates: _acceptCtrl.text.split(',').map((s) => s.trim()).toSet(),
      allStates: _statesCtrl.text.split(',').map((s) => s.trim()).toSet(),
    );
    final steps = simulator.simulate(_tapeCtrl.text);
    setState(() {
      _steps = steps.map((s) => {
        'step': s.step,
        'state': s.state,
        'tape': s.tape,
        'headPos': s.headPos,
        'message': s.message,
        'isAccepted': s.isAccepted,
        'isRejected': s.isRejected,
      }).toList();
      _step = 0;
      _highlightState = _steps.isNotEmpty ? _steps[0]['state'] as String? : null;
    });
  }

  void _goToStep(int idx) {
    if (idx < 0 || idx >= _steps.length) return;
    setState(() {
      _step = idx;
      _highlightState = _steps[idx]['state'] as String?;
    });
  }

  void _autoPlay() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(milliseconds: 600), (t) {
      if (_step < _steps.length - 1) {
        _goToStep(_step + 1);
      } else {
        t.cancel();
        setState(() => _running = false);
      }
    });
    setState(() => _running = true);
  }

  void _stopAuto() { _autoTimer?.cancel(); setState(() => _running = false); }

  // ── Export / Import ────────────────────────────────────────────────────────

  String _buildFsam() {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'fsam_version': '1.0',
      'type': 'TM',
      'states':       _statesCtrl.text.trim(),
      'initial':      _initCtrl.text.trim(),
      'acceptStates': _acceptCtrl.text.trim(),
      'transitions':  _transCtrl.text.trim(),
    });
  }

  String _buildJff() {
    final stateList = _statesCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final acceptSet = _acceptCtrl.text.split(',').map((s) => s.trim()).toSet();
    final initState = _initCtrl.text.trim();
    final stateIds  = { for (var i = 0; i < stateList.length; i++) stateList[i]: i };
    final cols      = stateList.length > 4 ? 4 : (stateList.isEmpty ? 1 : stateList.length);
    const sp        = 130.0;
    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<structure>')
      ..writeln('  <type>turing</type>')
      ..writeln('  <automaton>');
    for (var i = 0; i < stateList.length; i++) {
      final s = stateList[i];
      final x = sp + (i % cols) * sp * 2;
      final y = sp + (i ~/ cols) * sp * 2;
      sb.writeln('    <state id="${stateIds[s]}" name="${_xmlEsc(s)}">');
      sb.writeln('      <x>${x.toStringAsFixed(1)}</x>');
      sb.writeln('      <y>${y.toStringAsFixed(1)}</y>');
      if (s == initState)        sb.writeln('      <initial/>');
      if (acceptSet.contains(s)) sb.writeln('      <final/>');
      sb.writeln('    </state>');
    }
    for (final raw in _transCtrl.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || !line.contains('->')) continue;
      final parts = line.split('->');
      final left  = parts[0].trim().split(',');
      final right = parts[1].trim().split(',');
      if (left.length < 2 || right.length < 3) continue;
      final from  = left[0].trim();
      final read  = left[1].trim();
      final to    = right[0].trim();
      final write = right[1].trim();
      final move  = right[2].trim().toUpperCase();
      if (!stateIds.containsKey(from) || !stateIds.containsKey(to)) continue;
      sb
        ..writeln('    <transition>')
        ..writeln('      <from>${stateIds[from]}</from>')
        ..writeln('      <to>${stateIds[to]}</to>')
        ..writeln('      <read>${read == '_' ? '' : _xmlEsc(read)}</read>')
        ..writeln('      <write>${write == '_' ? '' : _xmlEsc(write)}</write>')
        ..writeln('      <move>$move</move>')
        ..writeln('    </transition>');
    }
    sb..writeln('  </automaton>')..writeln('</structure>');
    return sb.toString();
  }

  Map<String, dynamic>? _parseJffTm(String xml) {
    try {
      final stateRx = RegExp(
          r'<state\s+id="(\d+)"\s+name="([^"]+)">(.*?)</state>', dotAll: true);
      final idToName = <String, String>{};
      final names    = <String>[];
      String? initial;
      final acceptList = <String>[];
      for (final m in stateRx.allMatches(xml)) {
        final id = m.group(1)!; final name = m.group(2)!; final body = m.group(3)!;
        idToName[id] = name; names.add(name);
        if (body.contains('<initial')) initial = name;
        if (body.contains('<final'))   acceptList.add(name);
      }
      if (names.isEmpty) return null;
      initial ??= names.first;
      final transRx = RegExp(r'<transition>(.*?)</transition>', dotAll: true);
      final lines = <String>[];
      for (final m in transRx.allMatches(xml)) {
        final body = m.group(1)!;
        String tag(String t) =>
            RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(body)?.group(1)?.trim() ?? '';
        final from  = idToName[tag('from')] ?? '';
        final to    = idToName[tag('to')]   ?? '';
        final read  = tag('read').isEmpty   ? '_' : tag('read');
        final write = tag('write').isEmpty  ? '_' : tag('write');
        final move  = tag('move').toUpperCase().isEmpty ? 'R' : tag('move').toUpperCase();
        if (from.isNotEmpty && to.isNotEmpty) lines.add('$from,$read -> $to,$write,$move');
      }
      return {
        'states':       names.join(','),
        'initial':      initial,
        'acceptStates': acceptList.join(','),
        'transitions':  lines.join('\n'),
      };
    } catch (_) { return null; }
  }

  void _applyImportedTm(Map<String, dynamic> data) {
    setState(() {
      if (data.containsKey('states'))       _statesCtrl.text = data['states'] as String;
      if (data.containsKey('initial'))      _initCtrl.text   = data['initial'] as String;
      if (data.containsKey('acceptStates')) _acceptCtrl.text = data['acceptStates'] as String;
      if (data.containsKey('transitions'))  _transCtrl.text  = data['transitions'] as String;
      _steps = []; _step = -1; _error = '';
      _syncTextToTable();
    });
    _buildGraph();
  }

  Future<void> _showFileExportDialog(
      String title, String content, String fileName) async {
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
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('¿Cómo deseas exportar?',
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
              await _doTmShareFile(title, content, fileName);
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
              _showTmCodeDialog(title, content, fileName);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doTmShareFile(String title, String content, String fileName) async {
    final result = await platformSaveFile(content, fileName);
    if (result == null) {
      if (mounted) _showTmCodeDialog(title, content, fileName);
    } else if (result.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('✅ Guardado en: $result'),
          duration: const Duration(seconds: 3)));
    }
  }

  void _showTmCodeDialog(String title, String content, String fileName) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(children: [
          const Icon(Icons.save_alt, color: AppColors.primary, size: 18),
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
              height: 220,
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
                  content: Text('✅ Contenido copiado al portapapeles'),
                  duration: Duration(seconds: 2)));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showFileImportDialog({
    required String title,
    required String hint,
    required void Function(String) onImport,
  }) async {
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
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('¿Cómo deseas cargar?',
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
              await _doTmPickFile(onImport);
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
              _showTmPasteDialog(hint, onImport);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doTmPickFile(void Function(String) onImport) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final content = await platformPickFile();
      if (content == null) return; // cancelled
      onImport(content.trim());
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('No se pudo abrir el selector: $e'),
          duration: const Duration(seconds: 3)));
    }
  }

  void _showTmPasteDialog(String hint, void Function(String) onImport) {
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

  Future<void> _onFileAction(_TmFileAction action) async {
    switch (action) {
      case _TmFileAction.saveFsam:
        await _showFileExportDialog('Guardar como archivo FSAM', _buildFsam(), 'automata_tm.fsam');
      case _TmFileAction.loadFsam:
        await _showFileImportDialog(
          title: 'Cargar archivo FSAM',
          hint: '{\n  "fsam_version": "1.0",\n  "type": "TM",\n  ...\n}',
          onImport: (text) {
            try {
              final data = jsonDecode(text) as Map<String, dynamic>;
              if (data['fsam_version'] != '1.0' || data['type'] != 'TM') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Archivo FSAM no válido para MT')));
                return;
              }
              _applyImportedTm(data);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ MT cargada desde FSAM'),
                    duration: Duration(seconds: 2)));
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error al parsear FSAM: $e')));
            }
          },
        );
      case _TmFileAction.saveJff:
        await _showFileExportDialog('Guardar como archivo JFF', _buildJff(), 'automata_tm.jff');
      case _TmFileAction.loadJff:
        await _showFileImportDialog(
          title: 'Cargar archivo JFF',
          hint: '<?xml version="1.0"?>\n<structure>\n  <type>turing</type>\n  ...\n</structure>',
          onImport: (text) {
            final data = _parseJffTm(text);
            if (data == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Archivo JFF inválido o no reconocido')));
              return;
            }
            _applyImportedTm(data);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('✅ MT cargada desde JFF'),
                  duration: Duration(seconds: 2)));
          },
        );
    }
  }

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  void _loadExample(String states, String init, String accepts, String trans, String tape) {
    setState(() {
      _statesCtrl.text = states;
      _initCtrl.text = init;
      _acceptCtrl.text = accepts;
      _transCtrl.text = trans;
      _tapeCtrl.text = tape;
      _steps = [];
      _step = -1;
      _syncTextToTable();
    });
    _buildGraph();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Máquina de Turing'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.list_alt),
            tooltip: 'Cargar ejemplo',
            onSelected: _onExampleSelected,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'anbn', child: Text('aⁿbⁿ (aabb)')),
              PopupMenuItem(value: 'suma', child: Text('Suma Unaria (11_111)')),
              PopupMenuItem(value: 'busy', child: Text('Busy Beaver 3-state')),
            ],
          ),
          PopupMenuButton<_TmFileAction>(
            icon: const Icon(Icons.folder_open_outlined),
            tooltip: 'Archivo',
            onSelected: _onFileAction,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _TmFileAction.saveFsam,
                child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 10), Text('Guardar como archivo FSAM')]),
              ),
              PopupMenuItem(
                value: _TmFileAction.loadFsam,
                child: Row(children: [Icon(Icons.upload_file, size: 16), SizedBox(width: 10), Text('Cargar archivo FSAM')]),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: _TmFileAction.saveJff,
                child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 10), Text('Guardar como archivo JFF')]),
              ),
              PopupMenuItem(
                value: _TmFileAction.loadJff,
                child: Row(children: [Icon(Icons.upload_file, size: 16), SizedBox(width: 10), Text('Cargar archivo JFF')]),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(icon: Icon(Icons.edit, size: 16), text: 'Definición'),
            Tab(icon: Icon(Icons.play_arrow, size: 16), text: 'Simulación'),
            Tab(icon: Icon(Icons.schema, size: 16), text: 'Grafo'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _buildDefineTab(),
          _buildSimTab(),
          _buildGraphTab(),
        ],
      ),
    );
  }

  // ── Tab 1: Define ─────────────────────────────────────────────────────────

  Widget _buildDefineTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Collapsible basic params section ───────────────────────────────
          // _formExpanded controls this section (fixes unused_field warning).
          _InfoCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => setState(() => _formExpanded = !_formExpanded),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    const Text('Parámetros básicos',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    const Spacer(),
                    Icon(
                      _formExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      size: 18, color: AppColors.textSecondary,
                    ),
                  ]),
                ),
              ),
              if (_formExpanded) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: _field(_statesCtrl, 'Estados (Q)', 'q0,q1,qf')),
                  const SizedBox(width: 8),
                  Expanded(child: _field(_initCtrl, 'Estado inicial', 'q0')),
                  const SizedBox(width: 8),
                  Expanded(child: _field(_acceptCtrl, 'Estados aceptación', 'qf')),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 10),

          // ── Transitions section with text / table toggle ───────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text('Transiciones',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Row(children: [
                Text(
                  _tableMode ? 'Modo tabla' : 'Modo texto',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
                const SizedBox(width: 4),
                Switch.adaptive(
                  value: _tableMode,
                  onChanged: (v) => setState(() {
                    if (v) {
                      _syncTextToTable();
                    } else {
                      _syncTableToText();
                    }
                    _tableMode = v;
                  }),
                  activeThumbColor: AppColors.primary,
                  activeTrackColor: AppColors.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ]),
            ],
          ),
          const SizedBox(height: 6),

          if (_tableMode)
            _buildTransitionTableEditor()
          else ...[
            _InfoCard(
              child: const Text(
                'Formato: estado,leer -> nuevo_estado,escribir,dirección\n'
                'Dirección: L (izquierda)  R (derecha)  S (quedarse)\n'
                'Usa "_" para el símbolo blanco.',
                style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    height: 1.6,
                    color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _transCtrl,
              minLines: 6,
              maxLines: 12,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                labelText: 'Transiciones',
                hintText: 'q0,a -> q1,X,R\nq1,b -> q2,Y,L\n...',
                isDense: true,
              ),
            ),
          ],

          const SizedBox(height: 10),
          _field(_tapeCtrl, 'Cinta inicial', 'aabb'),
          if (_error.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: _ErrorCard(_error)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : () async { await _buildGraph(); await _startSim(); _tab.animateTo(1); },
            icon: _loading
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.play_circle, size: 16),
            label: const Text('Iniciar Simulación'),
          ),
        ],
      ),
    );
  }

  /// Visual table editor for transitions.
  /// Each row maps to one δ(state, read) = (newState, write, direction) rule.
  Widget _buildTransitionTableEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Table header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
          ),
          child: Row(children: const [
            Expanded(flex: 5, child: Text('De', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
            SizedBox(width: 4),
            Expanded(flex: 3, child: Text('Lee', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
            SizedBox(width: 20), // arrow spacer
            Expanded(flex: 5, child: Text('A', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
            SizedBox(width: 4),
            Expanded(flex: 3, child: Text('Escribe', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
            SizedBox(width: 90), // dir + delete spacer
          ]),
        ),

        // Row list
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
          ),
          child: Column(
            children: [
              for (int i = 0; i < _transitionRows.length; i++)
                _TransitionRowWidget(
                  key: ValueKey(_transitionRows[i].id),
                  transition: _transitionRows[i],
                  onDelete: () => setState(() {
                    _transitionRows.removeAt(i);
                    _syncTableToText();
                  }),
                  onChanged: (updated) => setState(() {
                    _transitionRows[i] = updated;
                    _syncTableToText();
                  }),
                ),
              if (_transitionRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Sin transiciones. Usa el botón "+" para agregar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: AppColors.textHint),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _transitionRows.add(_TmTransition());
            _syncTableToText();
          }),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Agregar transición', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  // ── Tab 2: Simulation ─────────────────────────────────────────────────────

  Widget _buildSimTab() {
    if (_steps.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.play_circle_outline, size: 48, color: Colors.grey.shade300),
        const SizedBox(height: 12),
        const Text('Configura la MT y presiona "Iniciar Simulación"', style: TextStyle(color: AppColors.textHint)),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => _tab.animateTo(0), child: const Text('Ir a Definición')),
      ]));
    }

    return LayoutBuilder(builder: (context, constraints) {
      final isLandscape = constraints.maxWidth > constraints.maxHeight && constraints.maxWidth > 500;
      final content = _buildSimContent();
      if (isLandscape) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: content),
        ]);
      }
      return content;
    });
  }

  Widget _buildSimContent() {
    final cur = _steps[_step];
    final tape = (cur['tape'] as List?)?.cast<String>() ?? [];
    final headPos = cur['headPos'] as int? ?? 0;
    final state = cur['state'] as String? ?? '';
    final msg = cur['message'] as String? ?? '';
    final isAcc = cur['isAccepted'] == true;
    final isRej = cur['isRejected'] == true;

    // Parse transition info from message
    String? readSym, writeSym, direction, prevState, nextState;
    final transMatch = RegExp(r'δ?\((\w+),(.*?)\)[→=]\((\w+),(.*?),(L|R|S)\)').firstMatch(msg);
    if (transMatch != null) {
      prevState  = transMatch.group(1);
      readSym    = transMatch.group(2);
      nextState  = transMatch.group(3);
      writeSym   = transMatch.group(4);
      direction  = transMatch.group(5);
    }

    return Column(
      children: [
        // ── Status bar ──────────────────────────────────────────────────────
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          color: isAcc
              ? AppColors.success.withValues(alpha: 0.12)
              : isRej
                  ? AppColors.error.withValues(alpha: 0.12)
                  : AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: isAcc
                    ? AppColors.success
                    : isRej
                        ? AppColors.error
                        : AppColors.primary,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (isAcc ? AppColors.success : isRej ? AppColors.error : AppColors.primary)
                        .withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                state,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isAcc
                    ? '✅ ¡Cadena aceptada!'
                    : isRej
                        ? '❌ Cadena rechazada'
                        : 'Paso ${_step + 1} de ${_steps.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isAcc
                      ? AppColors.success
                      : isRej
                          ? AppColors.error
                          : AppColors.textPrimary,
                ),
              ),
            ),
          ]),
        ),

        // ── Transition card ─────────────────────────────────────────────────
        if (transMatch != null)
          _TransitionDetailCard(
            prevState: prevState ?? '',
            nextState: nextState ?? '',
            readSym:   readSym   ?? '',
            writeSym:  writeSym  ?? '',
            direction: direction ?? 'S',
            stepNum:   _step,
          )
        else if (!isAcc && !isRej && _step == 0)
          Container(
            margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.15)),
            ),
            child: Row(children: [
              Icon(Icons.play_circle_outline, color: AppColors.primary.withValues(alpha: 0.6), size: 18),
              const SizedBox(width: 10),
              const Text('Avanza un paso para ver la primera transición',
                  style: TextStyle(fontSize: 12, color: AppColors.textHint)),
            ]),
          ),

        // ── Tape ────────────────────────────────────────────────────────────
        Container(
          color: AppColors.surfaceAlt,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              // Head indicator row (above tape)
              SizedBox(
                height: 22,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < tape.length; i++)
                      SizedBox(
                        width: 52,
                        child: i == headPos
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: const [
                                  Icon(Icons.arrow_drop_down,
                                      color: AppColors.primary, size: 22),
                                ],
                              )
                            : const SizedBox(),
                      ),
                  ],
                ),
              ),
              // Tape cells
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int i = 0; i < tape.length; i++)
                      _TapeCell(
                        char: tape[i],
                        isHead: i == headPos,
                        isPast: i < headPos,
                        index: i,
                      ),
                  ],
                ),
              ),
              // Cell index numbers
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int i = 0; i < tape.length; i++)
                      SizedBox(
                        width: 52,
                        child: Text(
                          '$i',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9,
                            color: i == headPos
                                ? AppColors.primary
                                : AppColors.textHint,
                            fontWeight: i == headPos
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ── Navigation controls ──────────────────────────────────────────────
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(icon: const Icon(Icons.first_page, size: 20), onPressed: _step > 0 ? () => _goToStep(0) : null),
            IconButton(icon: const Icon(Icons.chevron_left, size: 20), onPressed: _step > 0 ? () => _goToStep(_step - 1) : null),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: _running ? _stopAuto : _autoPlay,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: Icon(_running ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 22),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(icon: const Icon(Icons.chevron_right, size: 20), onPressed: _step < _steps.length - 1 ? () => _goToStep(_step + 1) : null),
            IconButton(icon: const Icon(Icons.last_page, size: 20), onPressed: _step < _steps.length - 1 ? () => _goToStep(_steps.length - 1) : null),
            const SizedBox(width: 8),
            Text('${_step + 1}/${_steps.length}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ]),
        ),

        // ── Trace list ───────────────────────────────────────────────────────
        Expanded(
          child: ListView.builder(
            itemCount: _steps.length,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemBuilder: (_, i) {
              final s = _steps[i];
              final isCur = i == _step;
              return InkWell(
                onTap: () => _goToStep(i),
                child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isCur ? AppColors.primary.withValues(alpha: 0.08) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: isCur ? AppColors.primary.withValues(alpha: 0.4) : Colors.transparent),
                ),
                child: Row(children: [
                  Text('${i + 1}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: isCur ? AppColors.primary : AppColors.textHint)),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: isCur ? AppColors.primary : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(s['state'] as String? ?? '', style: TextStyle(
                      fontSize: 9, fontWeight: FontWeight.w800,
                      color: isCur ? Colors.white : AppColors.textSecondary,
                    )),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s['message'] as String? ?? '',
                      style: TextStyle(
                        fontFamily: 'monospace', fontSize: 10,
                        color: s['isAccepted'] == true
                            ? AppColors.success
                            : s['isRejected'] == true
                                ? AppColors.error
                                : AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── Tab 3: Graph ──────────────────────────────────────────────────────────

  Widget _buildGraphTab() {
    return LayoutBuilder(builder: (context, constraints) {
      final legend = Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _LegendDot(color: Colors.blue.shade100, label: 'Inicial'),
            const SizedBox(width: 12),
            _LegendDot(color: Colors.orange.shade100, label: 'Aceptación'),
            const SizedBox(width: 12),
            _LegendDot(color: Colors.yellow.shade100, label: 'Actual'),
            const SizedBox(width: 12),
            _LegendDot(color: Colors.blueGrey.shade50, label: 'Normal'),
            const SizedBox(width: 12),
            const Text('Arrastra estados para moverlos',
              style: TextStyle(fontSize: 11, color: AppColors.textHint, fontStyle: FontStyle.italic)),
          ]),
        ),
      );
      final canvas = Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: _gStates.isEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.schema_outlined, size: 40, color: Colors.grey.shade300),
                const SizedBox(height: 8),
                const Text('El grafo aparece al iniciar la simulación',
                    style: TextStyle(color: AppColors.textHint)),
              ]))
            : AutomatonCanvas(
                key: _canvasKey,
                states: _gStates,
                edges: _gEdges,
                editable: false,
                draggable: true,
                animatedState: _highlightState,
                onPositionsChanged: (_) {},
              ),
      );
      return Column(children: [legend, Expanded(child: canvas)]);
    });
  }

  void _onExampleSelected(String key) {
    switch (key) {
      case 'anbn':
        _loadExample(
          'q0,q1,q2,q3,qf', 'q0', 'qf',
          'q0,a->q1,X,R\nq0,Y->q3,Y,R\nq0,_->qf,_,S\n'
          'q1,a->q1,a,R\nq1,Y->q1,Y,R\nq1,b->q2,Y,L\n'
          'q2,a->q2,a,L\nq2,Y->q2,Y,L\nq2,X->q0,X,R\n'
          'q3,Y->q3,Y,R\nq3,_->qf,_,S',
          'aabb',
        );
      case 'suma':
        _loadExample(
          'q0,q1,qf', 'q0', 'qf',
          'q0,1->q0,1,R\nq0,_->q1,1,R\nq1,1->q1,1,R\nq1,_->qf,_,L',
          '11_111',
        );
      case 'busy':
        _loadExample(
          'A,B,C,H', 'A', 'H',
          'A,_->B,1,R\nA,1->C,1,L\nB,_->C,1,R\nB,1->B,1,R\nC,_->H,1,S\nC,1->A,1,L',
          '_',
        );
    }
  }

  Widget _field(TextEditingController ctrl, String label, String hint) => TextField(
    controller: ctrl, style: const TextStyle(fontSize: 12),
    decoration: InputDecoration(labelText: label, hintText: hint, isDense: true),
  );
}

// ─── Transition Detail Card ───────────────────────────────────────────────────

class _TransitionDetailCard extends StatelessWidget {
  final String prevState, nextState, readSym, writeSym, direction;
  final int stepNum;

  const _TransitionDetailCard({
    required this.prevState, required this.nextState,
    required this.readSym,   required this.writeSym,
    required this.direction, required this.stepNum,
  });

  Color get _dirColor => direction == 'R'
      ? const Color(0xFF2563EB)
      : direction == 'L'
          ? const Color(0xFFDC2626)
          : const Color(0xFF6B7280);

  IconData get _dirIcon => direction == 'R'
      ? Icons.keyboard_arrow_right_rounded
      : direction == 'L'
          ? Icons.keyboard_arrow_left_rounded
          : Icons.remove_rounded;

  String get _dirLabel => direction == 'R'
      ? 'Derecha'
      : direction == 'L' ? 'Izquierda' : 'Stop';

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
                  begin: const Offset(0, -0.12), end: Offset.zero)
              .animate(anim),
          child: child,
        ),
      ),
      child: Container(
        key: ValueKey(
            '$prevState-$readSym-$nextState-$writeSym-$direction-$stepNum'),
        margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Título ────────────────────────────────────────────────────
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(6)),
                child: Text('Paso ${stepNum + 1}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              const Text('Transición',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: 10),
            // ── 5 cuadros ─────────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _TBox(value: prevState, label: 'Estado\nemisor',
                    color: const Color(0xFF0284C7),
                    icon: Icons.radio_button_checked_rounded),
                _TArrow(),
                _TBox(value: readSym == '_' ? '□' : readSym,
                    label: 'Lee', color: const Color(0xFF7C3AED),
                    icon: Icons.visibility_rounded),
                _TArrow(solid: true),
                _TBox(value: nextState, label: 'Estado\ndestino',
                    color: const Color(0xFF16A34A),
                    icon: Icons.check_circle_outline_rounded),
                _TArrow(),
                _TBox(value: writeSym == '_' ? '□' : writeSym,
                    label: 'Escribe', color: const Color(0xFFD97706),
                    icon: Icons.edit_rounded),
                _TArrow(),
                _TBox(
                  value: direction == 'R' ? '→'
                      : direction == 'L' ? '←' : '·',
                  label: _dirLabel,
                  color: _dirColor,
                  icon: _dirIcon,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Flecha separadora entre recuadros
class _TArrow extends StatelessWidget {
  final bool solid;
  const _TArrow({this.solid = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 33, left: 3, right: 3),
        child: solid
            ? Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25))),
                child: const Icon(Icons.arrow_forward_rounded,
                    size: 13, color: AppColors.primary))
            : const Icon(Icons.arrow_forward_rounded,
                size: 12, color: AppColors.textHint),
      );
}

// Recuadro individual
class _TBox extends StatelessWidget {
  final String value, label;
  final Color color;
  final IconData icon;
  const _TBox({
    required this.value, required this.label,
    required this.color, required this.icon,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Cuadrado — mismo estilo que las celdas de la cinta
      Container(
        width:  52,
        height: 52,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.50), width: 2),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.15),
                blurRadius: 6, offset: const Offset(0, 3)),
          ],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 10, color: color.withValues(alpha: 0.55)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center),
        ]),
      ),
      const SizedBox(height: 5),
      // Etiqueta fuera del cuadro
      SizedBox(
        width: 52,
        child: Text(label,
            style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: color.withValues(alpha: 0.9),
                height: 1.2),
            textAlign: TextAlign.center,
            maxLines: 2),
      ),
    ],
  );
}

// ─── Trace Step Row ──────────────────────────────────────────────────────────
// ─── Transition table row data model ─────────────────────────────────────────

class _TmTransition {
  static int _nextId = 0;
  final int id;
  String fromState;
  String readSym;
  String toState;
  String writeSym;
  String direction;

  _TmTransition({
    this.fromState = '',
    this.readSym   = '_',
    this.toState   = '',
    this.writeSym  = '_',
    this.direction = 'R',
  }) : id = _nextId++;

  /// Copy constructor that preserves [id] (used when a field changes in a row).
  _TmTransition.from({
    required this.id,
    required this.fromState,
    required this.readSym,
    required this.toState,
    required this.writeSym,
    required this.direction,
  });
}

// ─── Transition table row widget ─────────────────────────────────────────────

/// One editable row in the transition table editor.
/// Uses its own [TextEditingController]s so parent rebuilds don't reset cursors.
class _TransitionRowWidget extends StatefulWidget {
  final _TmTransition transition;
  final VoidCallback onDelete;
  final ValueChanged<_TmTransition> onChanged;

  const _TransitionRowWidget({
    required super.key,
    required this.transition,
    required this.onDelete,
    required this.onChanged,
  });

  @override
  State<_TransitionRowWidget> createState() => _TransitionRowWidgetState();
}

class _TransitionRowWidgetState extends State<_TransitionRowWidget> {
  late final TextEditingController _fromCtrl;
  late final TextEditingController _readCtrl;
  late final TextEditingController _toCtrl;
  late final TextEditingController _writeCtrl;

  @override
  void initState() {
    super.initState();
    final t = widget.transition;
    _fromCtrl  = TextEditingController(text: t.fromState);
    _readCtrl  = TextEditingController(text: t.readSym  == '_' ? '' : t.readSym);
    _toCtrl    = TextEditingController(text: t.toState);
    _writeCtrl = TextEditingController(text: t.writeSym == '_' ? '' : t.writeSym);
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _readCtrl.dispose();
    _toCtrl.dispose();
    _writeCtrl.dispose();
    super.dispose();
  }

  void _notify({String? newDir}) => widget.onChanged(
    _TmTransition.from(
      id:        widget.transition.id,
      fromState: _fromCtrl.text.trim(),
      readSym:   _readCtrl.text.trim().isEmpty  ? '_' : _readCtrl.text.trim(),
      toState:   _toCtrl.text.trim(),
      writeSym:  _writeCtrl.text.trim().isEmpty ? '_' : _writeCtrl.text.trim(),
      direction: newDir ?? widget.transition.direction,
    ),
  );

  static InputDecoration _dec(String hint) => InputDecoration(
    hintText: hint,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    border: const OutlineInputBorder(),
    hintStyle: const TextStyle(fontSize: 10, color: AppColors.textHint),
  );

  @override
  Widget build(BuildContext context) {
    final dir = widget.transition.direction;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(children: [
        // "De" — source state
        Expanded(flex: 5, child: TextField(
          controller: _fromCtrl,
          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          decoration: _dec('q0'),
          onChanged: (_) => _notify(),
        )),
        const SizedBox(width: 4),
        // "Lee" — symbol read (single char; blank allowed)
        Expanded(flex: 3, child: TextField(
          controller: _readCtrl,
          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          decoration: _dec('_'),
          maxLength: 1,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          onChanged: (_) => _notify(),
        )),
        // Arrow
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Icon(Icons.arrow_forward, size: 14, color: AppColors.textHint),
        ),
        // "A" — destination state
        Expanded(flex: 5, child: TextField(
          controller: _toCtrl,
          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          decoration: _dec('q1'),
          onChanged: (_) => _notify(),
        )),
        const SizedBox(width: 4),
        // "Escribe" — symbol written (single char)
        Expanded(flex: 3, child: TextField(
          controller: _writeCtrl,
          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          decoration: _dec('_'),
          maxLength: 1,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          onChanged: (_) => _notify(),
        )),
        const SizedBox(width: 4),
        // Direction buttons: L / R / S
        Row(
          mainAxisSize: MainAxisSize.min,
          children: ['L', 'R', 'S'].map((d) {
            final selected = dir == d;
            return GestureDetector(
              onTap: () => _notify(newDir: d),
              child: Container(
                width: 26, height: 28,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(d, style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textSecondary,
                )),
              ),
            );
          }).toList(),
        ),
        // Delete button
        IconButton(
          icon: const Icon(Icons.delete_outline, size: 18),
          color: AppColors.error,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: widget.onDelete,
        ),
      ]),
    );
  }
}

// ─── Tape Cell Widget ─────────────────────────────────────────────────────────

class _TapeCell extends StatelessWidget {
  final String char;
  final bool isHead;
  final bool isPast;
  final int index;
  const _TapeCell({required this.char, required this.isHead, required this.isPast, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final isBlank = char == '_';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 52,
      height: 56,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isHead
            ? AppColors.primary.withValues(alpha: 0.18)
            : isPast
                ? const Color(0xFFF3F4F6)
                : Colors.white,
        border: Border.all(
          color: isHead ? AppColors.primary : const Color(0xFFD1D5DB),
          width: isHead ? 2.5 : 1,
        ),
        borderRadius: BorderRadius.circular(8),
        boxShadow: isHead
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 8,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Text(
        isBlank ? '□' : char,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: isHead ? 20 : 17,
          fontWeight: isHead ? FontWeight.w900 : FontWeight.w500,
          color: isHead
              ? AppColors.primary
              : isBlank
                  ? const Color(0xFFD1D5DB)
                  : isPast
                      ? const Color(0xFF9CA3AF)
                      : const Color(0xFF1F2937),
        ),
      ),
    );
  }
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle,
        border: Border.all(color: Colors.blueGrey.shade300))),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
  ]);
}

class _InfoCard extends StatelessWidget {
  final Widget child;
  const _InfoCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.primary.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
    ),
    child: child,
  );
}

class _ErrorCard extends StatelessWidget {
  final String message;
  const _ErrorCard(this.message);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.error_outline, color: AppColors.error, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message, style: const TextStyle(color: AppColors.error, fontSize: 12, height: 1.4))),
    ]),
  );
}

// ─── Local Turing Simulator (fallback) ───────────────────────────────────────

class _TuringStep {
  final int step;
  final List<String> tape;
  final int headPos;
  final String state;
  final String message;
  final bool isAccepted, isRejected;
  const _TuringStep({required this.step, required this.tape, required this.headPos, required this.state, required this.message, this.isAccepted = false, this.isRejected = false});
}

class _LocalTuringSimulator {
  // FIX (algorithm): rules is now a nested Map identical in structure to Python's
  // parse_transitions output: {fromState: {readSymbol: {to, write, dir}}}.
  // This gives O(1) lookup per step instead of the previous O(n) linear scan.
  final Map<String, Map<String, Map<String, String>>> rules;
  final String initialState;
  final Set<String> acceptStates;
  final Set<String> allStates;
  static const String blank = '_';
  static const int maxSteps = 300;

  const _LocalTuringSimulator({
    required this.rules,
    required this.initialState,
    required this.acceptStates,
    required this.allStates,
  });

  /// Parses transition text into a nested map — same algorithm as Python's
  /// `parse_transitions`: split on `->`, left side is `state,read`,
  /// right side is `newState,write,direction`.
  static Map<String, Map<String, Map<String, String>>> parseRules(String text) {
    final map = <String, Map<String, Map<String, String>>>{};
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final arrowIdx = line.indexOf('->');
      if (arrowIdx < 0) continue;
      final left  = line.substring(0, arrowIdx).trim().split(',');
      final right = line.substring(arrowIdx + 2).trim().split(',');
      if (left.length < 2 || right.length < 3) continue;
      final from = left[0].trim();
      final read = left[1].trim();
      map.putIfAbsent(from, () => {})[read] = {
        'to':    right[0].trim(),
        'write': right[1].trim(),
        'dir':   right[2].trim().toUpperCase(),
      };
    }
    return map;
  }

  List<_TuringStep> simulate(String input) {
    final tape = input.isEmpty ? [blank] : input.split('').toList();
    int headPos = 0;
    String state = initialState;
    final steps = <_TuringStep>[];
    steps.add(_TuringStep(
        step: 0, tape: List.from(tape), headPos: headPos,
        state: state, message: 'Inicio: estado=$state'));

    for (int i = 0; i < maxSteps; i++) {
      if (acceptStates.contains(state)) {
        steps.add(_TuringStep(
            step: i + 1, tape: List.from(tape), headPos: headPos,
            state: state, message: '✅ Cadena ACEPTADA en estado $state',
            isAccepted: true));
        return steps;
      }

      // Extend tape if head goes out of bounds
      while (headPos < 0) { tape.insert(0, blank); headPos = 0; }
      // FIX (curly_braces_in_flow_control_structures): while body wrapped in block
      while (headPos >= tape.length) { tape.add(blank); }

      final read = tape[headPos];

      // O(1) map lookup — mirrors Python: transitions[state][read]
      final ruleData = rules[state]?[read];

      if (ruleData == null) {
        steps.add(_TuringStep(
            step: i + 1, tape: List.from(tape), headPos: headPos,
            state: state,
            message: '❌ Sin transición para ($state, $read) — RECHAZADA',
            isRejected: true));
        return steps;
      }

      final prevState    = state;
      final writeSymbol  = ruleData['write']!;
      final dir          = ruleData['dir']!;
      tape[headPos]      = writeSymbol;
      state              = ruleData['to']!;
      final prevHead     = headPos;

      // FIX (curly_braces_in_flow_control_structures): if/else-if bodies wrapped in blocks
      if (dir == 'R') { headPos++; }
      else if (dir == 'L') { headPos--; }

      // FIX (curly_braces_in_flow_control_structures): while body wrapped in block
      while (headPos >= tape.length) { tape.add(blank); }
      if (headPos < 0) { tape.insert(0, blank); headPos = 0; }

      steps.add(_TuringStep(
          step: i + 1, tape: List.from(tape), headPos: headPos, state: state,
          message: '($prevState,$read)→($state,$writeSymbol,$dir)  cabeza: $prevHead→$headPos'));

      if (acceptStates.contains(state)) {
        steps.add(_TuringStep(
            step: i + 2, tape: List.from(tape), headPos: headPos,
            state: state, message: '✅ Cadena ACEPTADA en estado $state',
            isAccepted: true));
        return steps;
      }
    }

    steps.add(_TuringStep(
        step: maxSteps + 1, tape: List.from(tape), headPos: headPos,
        state: state, message: '⚠️ Límite de $maxSteps pasos alcanzado',
        isRejected: true));
    return steps;
  }
}