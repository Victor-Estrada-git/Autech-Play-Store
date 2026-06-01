import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import './save_methots/file_saver.dart';
import '../../api_service.dart';
import '../../theme.dart';
import '../../widgets/automaton_canvas.dart';

// ─── File action enum ─────────────────────────────────────────────────────────
enum _PdaFileAction { saveFsam, loadFsam, saveJff, loadJff }

// ─── PDA Screen ──────────────────────────────────────────────────────────────

class PdaScreen extends StatefulWidget {
  const PdaScreen({super.key});

  @override
  State<PdaScreen> createState() => _PdaScreenState();
}

class _PdaScreenState extends State<PdaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _api = ApiService();

  // Form controllers
  final _statesCtrl = TextEditingController(text: 'q0,q1,q2');
  final _inputCtrl = TextEditingController(text: 'a,b');
  final _stackCtrl = TextEditingController(text: 'A,Z');
  final _initCtrl = TextEditingController(text: 'q0');
  final _initSymCtrl = TextEditingController(text: 'Z');
  final _acceptCtrl = TextEditingController(text: 'q2');
  final _transCtrl = TextEditingController(
    text:
        'q0,a,Z -> q0,AZ\nq0,a,A -> q0,AA\nq0,b,A -> q1,ε\nq1,b,A -> q1,ε\nq1,ε,Z -> q2,Z',
  );
  final _simInputCtrl = TextEditingController();

  // State
  bool _loading = false;
  String _error = '';
  String _validMsg = '';
  String _cfgText = '';
  List<Map<String, dynamic>> _simSteps = [];
  bool _accepted = false;
  int _simStep = -1;
  bool _simRunning = false;
  Timer? _autoTimer;
  Timer? _apiTimer; // tracks the "waking up" snackbar timer

  // Graph
  List<StateNode> _states = [];
  List<TransitionEdge> _edges = [];

  // Layout
  bool _formExpanded = true;
  bool _pdaValidated = false;
  final _canvasKey = GlobalKey<AutomatonCanvasState>();

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    _autoTimer?.cancel();
    _apiTimer?.cancel();
    for (final c in [
      _statesCtrl, _inputCtrl, _stackCtrl, _initCtrl,
      _initSymCtrl, _acceptCtrl, _transCtrl, _simInputCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Map<String, dynamic> get _definition => {
        'states': _statesCtrl.text,
        'inputAlphabet': _inputCtrl.text,
        'stackAlphabet': _stackCtrl.text,
        'startState': _initCtrl.text,
        'startSymbol': _initSymCtrl.text,
        'acceptStates': _acceptCtrl.text,
        'transitions': _transCtrl.text,
      };

  void _parseGraphJson(Map<String, dynamic> graph) {
    final statesList = (graph['states'] as List?)
            ?.map((s) => StateNode.fromJson(s as Map<String, dynamic>))
            .toList() ??
        [];
    final edgesList = (graph['edges'] as List?)
            ?.map((e) => TransitionEdge.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    setState(() {
      _states = statesList;
      _edges = edgesList;
    });
    // fitToScreen is called via _fitGraphDelayed() from the caller
  }

  /// Fit the graph canvas after the form-collapse animation settles (~300 ms).
  void _fitGraphDelayed() {
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _canvasKey.currentState?.fitToScreen();
    });
  }

  // ── API status helpers ─────────────────────────────────────────────────────

  /// Show the "connecting" snackbar immediately, upgrade to "waking up" after
  /// [wakeDelay] seconds if the API still hasn't responded.
  void _startApiSnackbar(
    ScaffoldMessengerState messenger, {
    String connectingMsg = 'Conectando con la API…',
    Duration wakeDelay = const Duration(seconds: 5),
  }) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Row(children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Text(connectingMsg),
      ]),
      duration: const Duration(seconds: 90),
      behavior: SnackBarBehavior.floating,
    ));
    _apiTimer?.cancel();
    _apiTimer = Timer(wakeDelay, () {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(
        content: Row(children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Colors.white),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '⏳ Despertando la API… puede tardar ~1 min en el primer uso.',
            ),
          ),
        ]),
        duration: Duration(seconds: 120),
        behavior: SnackBarBehavior.floating,
      ));
    });
  }

  /// Validate PDA — always tries API first, falls back to local only on failure.
  /// Shows the user what is happening at every stage.
  Future<void> _validate() async {
    setState(() {
      _loading = true;
      _error = '';
      _validMsg = '';
    });

    final messenger = ScaffoldMessenger.of(context);
    _startApiSnackbar(messenger, connectingMsg: 'Validando PDA con la API…');

    try {
      final res = await _api.validatePda(_definition);
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();

      _parseGraphJson(res['graph'] as Map<String, dynamic>);
      setState(() {
        _validMsg = '✅ PDA válido · API';
        _formExpanded = false;
        _pdaValidated = true;
      });
      messenger.showSnackBar(const SnackBar(
        content: Text('✅ PDA validado con la API'),
        backgroundColor: Color(0xFF059669),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
      _fitGraphDelayed();

    } on ApiException catch (_) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();

      _buildGraphLocally();
      setState(() {
        _validMsg = '✅ PDA válido · local';
        _formExpanded = false;
        _pdaValidated = true;
      });
      messenger.showSnackBar(const SnackBar(
        content: Text('📱 API no disponible — resultado calculado localmente'),
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
      _fitGraphDelayed();

    } catch (e) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Build the graph locally from the text fields (no server required).
  void _buildGraphLocally() {
    final stateIds = _statesCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final init = _initCtrl.text.trim();
    final accepts =
        _acceptCtrl.text.split(',').map((s) => s.trim()).toSet();

    final stateNodes = stateIds
        .map((s) => StateNode(
              id: s,
              isInitial: s == init,
              isAccepting: accepts.contains(s),
            ))
        .toList();

    // Parse transitions for edges
    final grouped = <String, List<String>>{};
    for (final raw in _transCtrl.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final arrowIdx = line.indexOf('->');
      if (arrowIdx < 0) continue;
      final left = line.substring(0, arrowIdx).trim().split(',');
      final right = line.substring(arrowIdx + 2).trim().split(',');
      if (left.length < 3 || right.isEmpty) continue;
      final from = left[0].trim();
      final inputSym = left[1].trim();
      final stackPop = left[2].trim();
      final to = right[0].trim();
      final push = right.length > 1 ? right.sublist(1).join(',').trim() : 'ε';
      final label = '$inputSym,$stackPop/$push';
      final key = '$from→$to';
      grouped.putIfAbsent(key, () => []).add(label);
    }

    final edges = grouped.entries.map((e) {
      final parts = e.key.split('→');
      return TransitionEdge(
        from: parts[0],
        to: parts[1],
        label: e.value.join('\n'),
      );
    }).toList();

    setState(() {
      _states = stateNodes;
      _edges = edges;
    });
    // fitToScreen is called via _fitGraphDelayed() from the caller
  }

  /// Simulate — always tries API first, falls back to local on failure.
  Future<void> _simulate() async {
    final input = _simInputCtrl.text;
    setState(() {
      _loading = true;
      _error = '';
    });

    final messenger = ScaffoldMessenger.of(context);
    _startApiSnackbar(messenger, connectingMsg: 'Simulando con la API…');

    try {
      final res = await _api.simulatePda(_definition, input);
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();

      // Always run local sim for stack visualization, then override result
      _runLocalSim(input);
      setState(() => _accepted = res['accepted'] == true);
      messenger.showSnackBar(const SnackBar(
        content: Text('✅ Simulado con la API'),
        backgroundColor: Color(0xFF059669),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
    } on ApiException catch (_) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      _runLocalSim(input);
      messenger.showSnackBar(const SnackBar(
        content: Text('📱 API no disponible — simulado localmente'),
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (_) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      _runLocalSim(input);
      messenger.showSnackBar(const SnackBar(
        content: Text('📱 Error de conexión — simulado localmente'),
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Local PDA simulation.
  void _runLocalSim(String input) {
    final rules = _parseLocalRules(_transCtrl.text);
    final simulator = _LocalPdaSimulator(
      rules: rules,
      initialState: _initCtrl.text.trim(),
      initialStackSym: _initSymCtrl.text.trim(),
      acceptStates:
          _acceptCtrl.text.split(',').map((s) => s.trim()).toSet(),
    );
    final steps = simulator.simulate(input);
    final last = steps.isNotEmpty ? steps.last : null;
    setState(() {
      _simSteps = steps
          .asMap()
          .entries
          .map((e) => {
                'step': e.key,
                'text': e.value['action'],
                'stack': e.value['stack'] ?? <String>[],
                'state': e.value['state'] ?? '',
              })
          .toList();
      _accepted = last != null &&
          last['action'].toString().startsWith('✅');
      _simStep = 0;
    });
  }

  List<Map<String, String>> _parseLocalRules(String text) {
    final rules = <Map<String, String>>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final arrowIdx = line.indexOf('->');
      if (arrowIdx < 0) continue;
      final left = line.substring(0, arrowIdx).trim().split(',');
      final right = line.substring(arrowIdx + 2).trim().split(',');
      if (left.length < 3 || right.isEmpty) continue;
      rules.add({
        'from': left[0].trim(),
        'inputSym': left[1].trim().replaceAll('ε', ''),
        'stackTop': left[2].trim(),
        'to': right[0].trim(),
        'push': right.length > 1
            ? right.sublist(1).join(',').trim().replaceAll('ε', '')
            : '',
      });
    }
    return rules;
  }

  /// Convert PDA → CFG. Tries API first, falls back to local conversion.
  /// Convert PDA → CFG — always tries API first, falls back to local on failure.
  Future<void> _toCfg() async {
    setState(() {
      _loading = true;
      _cfgText = '';
    });

    final messenger = ScaffoldMessenger.of(context);
    _startApiSnackbar(messenger, connectingMsg: 'Convirtiendo a CFG con la API…');

    try {
      final res = await _api.pdaToCfg(_definition);
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();

      setState(() => _cfgText = res['cfg'] as String? ?? '');
      messenger.showSnackBar(const SnackBar(
        content: Text('✅ CFG generada con la API'),
        backgroundColor: Color(0xFF059669),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
    } on ApiException catch (_) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      _convertCfgLocally();
      messenger.showSnackBar(const SnackBar(
        content: Text('📱 API no disponible — CFG calculada localmente'),
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (_) {
      _apiTimer?.cancel();
      messenger.hideCurrentSnackBar();
      _convertCfgLocally();
      messenger.showSnackBar(const SnackBar(
        content: Text('📱 Error de conexión — CFG calculada localmente'),
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Local CFG conversion using pda_logic rules.
  void _convertCfgLocally() {
    try {
      // Validate definition locally first
      final states = _statesCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
      final stackAlpha = _stackCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
      final init = _initCtrl.text.trim();
      final initSym = _initSymCtrl.text.trim();
      final accepts = _acceptCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();

      if (states.isEmpty || init.isEmpty || initSym.isEmpty) {
        setState(() => _cfgText = 'Error: definición del PDA incompleta.');
        return;
      }

      // Build productions using standard PDA→CFG construction
      final nonTerminals = <String>{};
      for (final q in states) {
        for (final A in stackAlpha) {
          for (final p in states) {
            nonTerminals.add('[$q,$A,$p]');
          }
        }
      }

      // Parse transitions
      final transitions = <Map<String, dynamic>>[];
      for (final raw in _transCtrl.text.split('\n')) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final arrowIdx = line.indexOf('->');
        if (arrowIdx < 0) continue;
        final left = line.substring(0, arrowIdx).trim().split(',');
        final right = line.substring(arrowIdx + 2).trim().split(',');
        if (left.length < 3 || right.isEmpty) continue;
        final qRead = left[0].trim();
        final inputSym = left[1].trim();
        final stackPop = left[2].trim();
        final qWrite = right[0].trim();
        final pushStr = right.length > 1
            ? right.sublist(1).join(',').trim().replaceAll('ε', '')
            : '';
        // Parse push symbols
        final pushSyms = <String>[];
        if (pushStr.isNotEmpty) {
          final sortedAlpha =
              stackAlpha.toList()..sort((a, b) => b.length - a.length);
          var temp = pushStr;
          while (temp.isNotEmpty) {
            bool found = false;
            for (final sym in sortedAlpha) {
              if (temp.startsWith(sym)) {
                pushSyms.add(sym);
                temp = temp.substring(sym.length);
                found = true;
                break;
              }
            }
            if (!found) {
              pushSyms.add(temp[0]);
              temp = temp.substring(1);
            }
          }
        }
        transitions.add({
          'q': qRead,
          'a': inputSym,
          'Z': stackPop,
          'r': qWrite,
          'gamma': pushSyms,
        });
      }

      final productions = <String>{};
      final acceptsToUse = accepts.isEmpty ? states : accepts;

      // S → [q0, Z0, qf] for each final state qf
      for (final qf in acceptsToUse.toList()..sort()) {
        productions.add('S → [$init,$initSym,$qf]');
      }

      // Build productions from transitions
      for (final t in transitions) {
        final q = t['q'] as String;
        final a = t['a'] as String;
        final Z = t['Z'] as String;
        final r = t['r'] as String;
        final gamma = t['gamma'] as List<String>;
        final aSym = a == 'ε' ? 'ε' : a;

        if (gamma.isEmpty) {
          // [q,Z,r] → a
          productions.add('[$q,$Z,$r] → $aSym');
        } else {
          // [q,Z,pk] → a [r,γ0,p0] [p0,γ1,p1] ... [pk-1,γk-1,pk]
          // for all combinations of intermediate states
          final k = gamma.length;
          void buildProductions(List<String> stateSeq) {
            if (stateSeq.length == k + 1) {
              final pk = stateSeq.last;
              final rhs = StringBuffer(aSym);
              for (int i = 0; i < k; i++) {
                rhs.write('[${stateSeq[i]},${gamma[i]},${stateSeq[i + 1]}]');
              }
              productions.add('[$q,$Z,$pk] → $rhs');
              return;
            }
            for (final s in states) {
              stateSeq.add(s);
              buildProductions(stateSeq);
              stateSeq.removeLast();
            }
          }

          buildProductions([r]);
        }
      }

      final sortedProds = productions.toList()..sort();
      final sb = StringBuffer();
      sb.writeln('Gramática Libre de Contexto equivalente al PDA:');
      sb.writeln('=' * 50);
      sb.writeln();
      sb.writeln('Símbolos no terminales (V):');
      sb.writeln('{S, ${nonTerminals.toList()..sort()..join(', ')}}');
      sb.writeln();
      sb.writeln('Símbolo inicial: S');
      sb.writeln();
      sb.writeln('Producciones (P):');
      for (final p in sortedProds) {
        sb.writeln('  $p');
      }
      sb.writeln();
      sb.writeln(
          'Nota: [q,A,p] representa cadenas que llevan al PDA del estado q al p consumiendo A de la pila.');

      setState(() => _cfgText = sb.toString());
    } catch (e) {
      setState(() => _cfgText = 'Error al convertir: $e');
    }
  }

  // ── Export / Import ────────────────────────────────────────────────────────

  String _buildFsam() {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'fsam_version': '1.0',
      'type': 'PDA',
      'states':        _statesCtrl.text.trim(),
      'inputAlphabet': _inputCtrl.text.trim(),
      'stackAlphabet': _stackCtrl.text.trim(),
      'startState':    _initCtrl.text.trim(),
      'startSymbol':   _initSymCtrl.text.trim(),
      'acceptStates':  _acceptCtrl.text.trim(),
      'transitions':   _transCtrl.text.trim(),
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
      ..writeln('  <type>pda</type>')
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
      if (line.isEmpty || line.startsWith('#')) continue;
      final arrowIdx = line.indexOf('->');
      if (arrowIdx < 0) continue;
      final left  = line.substring(0, arrowIdx).trim().split(',');
      final right = line.substring(arrowIdx + 2).trim().split(',');
      if (left.length < 3 || right.isEmpty) continue;
      final from  = left[0].trim();
      final to    = right[0].trim();
      if (!stateIds.containsKey(from) || !stateIds.containsKey(to)) continue;
      final read  = left[1].trim() == 'ε' ? '' : _xmlEsc(left[1].trim());
      final pop   = left[2].trim() == 'ε' ? '' : _xmlEsc(left[2].trim());
      final push  = right.length > 1 ? right.sublist(1).join('').trim().replaceAll('ε', '') : '';
      sb
        ..writeln('    <transition>')
        ..writeln('      <from>${stateIds[from]}</from>')
        ..writeln('      <to>${stateIds[to]}</to>')
        ..writeln('      <read>$read</read>')
        ..writeln('      <pop>$pop</pop>')
        ..writeln('      <push>${_xmlEsc(push)}</push>')
        ..writeln('    </transition>');
    }
    sb..writeln('  </automaton>')..writeln('</structure>');
    return sb.toString();
  }

  Map<String, dynamic>? _parseJffPda(String xml) {
    try {
      final stateRx = RegExp(r'<state\s+id="(\d+)"\s+name="([^"]+)">(.*?)</state>', dotAll: true);
      final idToName = <String, String>{};
      final names    = <String>[];
      String? initial;
      final acceptList = <String>[];
      final inputSet   = <String>{};
      final stackSet   = <String>{};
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
        String tag(String t) => RegExp('<$t>(.*?)</$t>', dotAll: true).firstMatch(body)?.group(1)?.trim() ?? '';
        final from = idToName[tag('from')] ?? ''; final to = idToName[tag('to')] ?? '';
        if (from.isEmpty || to.isEmpty) continue;
        final read = tag('read').isEmpty ? 'ε' : tag('read');
        final pop  = tag('pop').isEmpty  ? 'ε' : tag('pop');
        final push = tag('push').isEmpty ? 'ε' : tag('push');
        if (read != 'ε') inputSet.add(read);
        if (pop  != 'ε') stackSet.add(pop);
        for (final ch in (push != 'ε' ? push.split('') : <String>[])) {
          if (ch.isNotEmpty) stackSet.add(ch);
        }
        lines.add('$from,$read,$pop -> $to,$push');
      }
      if (stackSet.isEmpty) stackSet.add('Z');
      return {
        'states':        names.join(','),
        'inputAlphabet': inputSet.join(','),
        'stackAlphabet': stackSet.join(','),
        'startState':    initial,
        'startSymbol':   stackSet.first,
        'acceptStates':  acceptList.join(','),
        'transitions':   lines.join('\n'),
      };
    } catch (_) { return null; }
  }

  void _applyImportedPda(Map<String, dynamic> data) {
    setState(() {
      if (data.containsKey('states'))        _statesCtrl.text  = data['states'] as String;
      if (data.containsKey('inputAlphabet')) _inputCtrl.text   = data['inputAlphabet'] as String;
      if (data.containsKey('stackAlphabet')) _stackCtrl.text   = data['stackAlphabet'] as String;
      if (data.containsKey('startState'))    _initCtrl.text    = data['startState'] as String;
      if (data.containsKey('startSymbol'))   _initSymCtrl.text = data['startSymbol'] as String;
      if (data.containsKey('acceptStates'))  _acceptCtrl.text  = data['acceptStates'] as String;
      if (data.containsKey('transitions'))   _transCtrl.text   = data['transitions'] as String;
      _simSteps = []; _simStep = -1; _cfgText = ''; _error = '';
    });
    _validate();
  }

  Future<void> _showFileExportDialog(
      String title, String content, String fileName) async {
    // Let the user choose: share as file, or copy as code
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
              await _doShareFileExport(title, content, fileName);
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
              _showCodeOnlyDialog(title, content, fileName);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doShareFileExport(String title, String content, String fileName) async {
    final result = await platformSaveFile(content, fileName);
    if (result == null) {
      // Web download triggered, or mobile share failed → show code dialog.
      if (mounted) _showCodeOnlyDialog(title, content, fileName);
    } else if (result.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('✅ Guardado en: $result'),
          duration: const Duration(seconds: 3)));
    }
  }

  void _showCodeOnlyDialog(String title, String content, String fileName) {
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
    // Let user choose: pick a file, or paste code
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
              await _doPickFileImport(onImport);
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
              _showPasteCodeDialog(hint, onImport);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _doPickFileImport(void Function(String) onImport) async {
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

  void _showPasteCodeDialog(String hint, void Function(String) onImport) {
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

  Future<void> _onFileAction(_PdaFileAction action) async {
    switch (action) {
      case _PdaFileAction.saveFsam:
        await _showFileExportDialog('Guardar como archivo FSAM', _buildFsam(), 'automata_pda.fsam');
      case _PdaFileAction.loadFsam:
        await _showFileImportDialog(
          title: 'Cargar archivo FSAM',
          hint: '{\n  "fsam_version": "1.0",\n  "type": "PDA",\n  ...\n}',
          onImport: (text) {
            try {
              final data = jsonDecode(text) as Map<String, dynamic>;
              if (data['fsam_version'] != '1.0' || data['type'] != 'PDA') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Archivo FSAM no válido para PDA')));
                return;
              }
              _applyImportedPda(data);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ PDA cargado desde FSAM'), duration: Duration(seconds: 2)));
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error al parsear FSAM: $e')));
            }
          },
        );
      case _PdaFileAction.saveJff:
        await _showFileExportDialog('Guardar como archivo JFF', _buildJff(), 'automata_pda.jff');
      case _PdaFileAction.loadJff:
        await _showFileImportDialog(
          title: 'Cargar archivo JFF',
          hint: '<?xml version="1.0"?>\n<structure>\n  <type>pda</type>\n  ...\n</structure>',
          onImport: (text) {
            final data = _parseJffPda(text);
            if (data == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Archivo JFF inválido o no reconocido')));
              return;
            }
            _applyImportedPda(data);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('✅ PDA cargado desde JFF'), duration: Duration(seconds: 2)));
          },
        );
    }
  }

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  void _loadExample() {
    _statesCtrl.text = 'q0,q1,q2';
    _inputCtrl.text = 'a,b';
    _stackCtrl.text = 'A,Z';
    _initCtrl.text = 'q0';
    _initSymCtrl.text = 'Z';
    _acceptCtrl.text = 'q2';
    _transCtrl.text =
        'q0,a,Z -> q0,AZ\nq0,a,A -> q0,AA\nq0,b,A -> q1,ε\nq1,b,A -> q1,ε\nq1,ε,Z -> q2,Z';
    _validate();
  }

  void _autoPlay() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(milliseconds: 700), (t) {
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

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Autómata de Pila (PDA)'),
        actions: [
          TextButton.icon(
            onPressed: _loadExample,
            icon: const Icon(Icons.science_outlined, size: 16),
            label: const Text('Ejemplo'),
          ),
          PopupMenuButton<_PdaFileAction>(
            icon: const Icon(Icons.folder_open_outlined),
            tooltip: 'Archivo',
            onSelected: _onFileAction,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _PdaFileAction.saveFsam,
                child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 10), Text('Guardar como archivo FSAM')]),
              ),
              PopupMenuItem(
                value: _PdaFileAction.loadFsam,
                child: Row(children: [Icon(Icons.upload_file, size: 16), SizedBox(width: 10), Text('Cargar archivo FSAM')]),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: _PdaFileAction.saveJff,
                child: Row(children: [Icon(Icons.save_alt, size: 16), SizedBox(width: 10), Text('Guardar como archivo JFF')]),
              ),
              PopupMenuItem(
                value: _PdaFileAction.loadJff,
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
            Tab(icon: Icon(Icons.edit, size: 16), text: 'Definir'),
            Tab(icon: Icon(Icons.play_arrow, size: 16), text: 'Simular'),
            Tab(icon: Icon(Icons.transform, size: 16), text: 'CFG'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _buildDefineTab(),
          _buildSimTab(),
          _buildCfgTab(),
        ],
      ),
    );
  }

  // ── Tab 1: Define + Graph ─────────────────────────────────────────────────

  Widget _buildDefineTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth > 500;
        if (isLandscape && _states.isNotEmpty) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Form on the left in landscape (collapsible)
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                child: _formExpanded
                    ? SizedBox(width: 280, child: SingleChildScrollView(child: _buildForm()))
                    : SizedBox(width: 48, child: _buildFormCollapsed()),
              ),
              // Graph fills remaining space
              Expanded(child: _buildGraphArea()),
            ],
          );
        }
        return Column(
          children: [
            // Cap the form height in portrait so the graph is always reachable
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.62,
              ),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                child: _formExpanded ? _buildForm() : _buildFormCollapsed(),
              ),
            ),
            Expanded(child: _buildGraphArea()),
          ],
        );
      },
    );
  }

  Widget _buildFormCollapsed() {
    return GestureDetector(
      onTap: () => setState(() => _formExpanded = true),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: AppColors.surface,
        child: Row(children: [
          const Icon(Icons.edit, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _validMsg.isEmpty
                  ? 'Definición del PDA (toca para editar)'
                  : _validMsg,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: _validMsg.isNotEmpty
                    ? AppColors.success
                    : AppColors.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
          const Icon(Icons.expand_more, size: 18, color: AppColors.textHint),
        ]),
      ),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: _field(_statesCtrl, 'Estados (Q)', 'q0,q1,q2')),
            const SizedBox(width: 8),
            Expanded(child: _field(_inputCtrl, 'Alfabeto Σ', 'a,b')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _field(_stackCtrl, 'Alfabeto pila Γ', 'A,Z')),
            const SizedBox(width: 8),
            Expanded(child: _field(_initCtrl, 'Estado inicial', 'q0')),
            const SizedBox(width: 8),
            Expanded(child: _field(_initSymCtrl, 'Símbolo pila Z₀', 'Z')),
          ]),
          const SizedBox(height: 8),
          _field(_acceptCtrl, 'Estados aceptación F', 'q2'),
          const SizedBox(height: 8),
          _TransitionEditorWidget(
            transCtrl: _transCtrl,
            statesCtrl: _statesCtrl,
            inputAlphaCtrl: _inputCtrl,
            stackAlphaCtrl: _stackCtrl,
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _ErrorBanner(_error),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _loading ? null : _validate,
                  icon: _loading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Validar y Visualizar'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                icon: const Icon(Icons.expand_less, size: 18),
                onPressed: _states.isNotEmpty
                    ? () => setState(() => _formExpanded = false)
                    : null,
                tooltip: 'Minimizar formulario',
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildGraphArea() {
    if (_states.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schema_outlined,
                size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'Valida el PDA para ver el autómata',
              style: TextStyle(color: Colors.grey.shade500),
            ),
          ],
        ),
      );
    }
    return Container(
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
        draggable: true,
        onPositionsChanged: (_) {},
      ),
    );
  }

  // ── Tab 2: Simulate ───────────────────────────────────────────────────────

  Widget _buildSimTab() {
    return Column(
      children: [
        // Tip if PDA not validated yet
        if (!_pdaValidated)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline,
                  color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Ve a la pestaña "Definir" y valida el PDA primero, o ingresa la cadena directamente.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
            ]),
          ),

        // Input row
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _simInputCtrl,
                decoration: const InputDecoration(
                  labelText: 'Cadena a simular',
                  hintText: 'aabb',
                  prefixIcon: Icon(Icons.input, size: 18),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _loading ? null : _simulate,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.play_arrow, size: 18),
              label: const Text('Simular'),
            ),
          ]),
        ),

        if (_simSteps.isNotEmpty) ...[
          // Result badge
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: _ResultBadge(accepted: _accepted),
          ),

          // ── Visual Stack + Current Step ─────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Visual stack panel
                Expanded(
                  flex: 2,
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 240, minHeight: 120),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _StackVisualizer(
                      stack: (_simSteps[_simStep]['stack'] as List?)
                              ?.cast<String>() ??
                          [],
                      accepted: _accepted && _simStep == _simSteps.length - 1,
                      rejected: !_accepted && _simStep == _simSteps.length - 1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Current step info
                Expanded(
                  flex: 3,
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 240, minHeight: 120),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(children: [
                          const Icon(Icons.info_outline, size: 13, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            'Paso ${_simStep + 1} de ${_simSteps.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        // State badge
                        if ((_simSteps[_simStep]['state'] as String?)?.isNotEmpty == true)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              'Estado: ${_simSteps[_simStep]['state']}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Text(
                              _simSteps[_simStep]['text'] as String? ?? '',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                height: 1.4,
                                color: (_simSteps[_simStep]['text'] as String? ?? '').startsWith('✅')
                                    ? AppColors.success
                                    : (_simSteps[_simStep]['text'] as String? ?? '').startsWith('❌')
                                        ? AppColors.error
                                        : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Navigation controls
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.first_page),
                onPressed: _simStep > 0
                    ? () => setState(() => _simStep = 0)
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: _simStep > 0
                    ? () => setState(() => _simStep--)
                    : null,
              ),
              GestureDetector(
                onTap: _simRunning ? _stopSim : _autoPlay,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _simRunning ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _simStep < _simSteps.length - 1
                    ? () => setState(() => _simStep++)
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.last_page),
                onPressed: _simStep < _simSteps.length - 1
                    ? () =>
                        setState(() => _simStep = _simSteps.length - 1)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                '${_simStep + 1}/${_simSteps.length}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ]),
          ),
          // Compact trace list
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: _simSteps.length,
              itemBuilder: (_, i) {
                final isCur = i == _simStep;
                final text = _simSteps[i]['text'] as String? ?? '';
                final stack = (_simSteps[i]['stack'] as List?)?.cast<String>() ?? [];
                return InkWell(
                  onTap: () => setState(() => _simStep = i),
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.only(bottom: 3),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isCur
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isCur
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(children: [
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              isCur ? AppColors.primary : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: isCur
                                ? Colors.white
                                : AppColors.textHint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: text.startsWith('✅')
                                ? AppColors.success
                                : text.startsWith('❌')
                                    ? AppColors.error
                                    : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      // Mini stack preview
                      if (stack.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _MiniStackPreview(stack: stack),
                        ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ] else
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_circle_outline,
                      size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  const Text(
                    'Ingresa una cadena y presiona Simular',
                    style: TextStyle(color: AppColors.textHint),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Tab 3: CFG ────────────────────────────────────────────────────────────

  Widget _buildCfgTab() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: _loading ? null : _toCfg,
            icon: _loading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.transform, size: 16),
            label: const Text('Convertir a CFG'),
          ),
          const SizedBox(height: 12),
          // Legend
          if (_cfgText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                children: const [
                  _CfgLegendChip(color: Color(0xFF7C3AED), label: 'Símbolo inicial S'),
                  _CfgLegendChip(color: Color(0xFF1D4ED8), label: 'No-terminales'),
                  _CfgLegendChip(color: Color(0xFF059669), label: 'Terminales'),
                  _CfgLegendChip(color: Color(0xFF6B7280), label: 'ε (vacío)'),
                ],
              ),
            ),
          Expanded(
            child: _cfgText.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.functions,
                            size: 40, color: Colors.grey.shade300),
                        const SizedBox(height: 10),
                        const Text(
                          'Presiona "Convertir a CFG"',
                          style:
                              TextStyle(color: AppColors.textHint),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Funciona sin conexión al servidor',
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  )
                : _CfgViewer(cfgText: _cfgText),
          ),
        ],
      ),
    );
  }

  Widget _field(
          TextEditingController ctrl, String label, String hint) =>
      TextField(
        controller: ctrl,
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
        ),
      );
}

// ─── Local PDA Simulator (fallback) ──────────────────────────────────────────

class _LocalPdaSimulator {
  final List<Map<String, String>> rules;
  final String initialState;
  final String initialStackSym;
  final Set<String> acceptStates;

  _LocalPdaSimulator({
    required this.rules,
    required this.initialState,
    required this.initialStackSym,
    required this.acceptStates,
  });

  List<Map<String, dynamic>> simulate(String input) {
    const maxSteps = 400;
    final initial = _cfg(initialState, 0, [initialStackSym], [
      {
        'state': initialState,
        'stack': [initialStackSym],
        'action':
            'Inicio: estado=$initialState, entrada=${input.isEmpty ? 'ε' : input}, pila=[$initialStackSym]',
      }
    ]);
    final queue = <Map<String, dynamic>>[initial];
    final visited = <String>{};

    while (queue.isNotEmpty && queue.length < maxSteps) {
      final cfg = queue.removeLast();
      final state = cfg['state'] as String;
      final pos = cfg['pos'] as int;
      final stack = List<String>.from(cfg['stack'] as List);
      final steps = List<Map<String, dynamic>>.from(cfg['steps'] as List);

      final key = '$state|$pos|${stack.join(",")}';
      if (visited.contains(key)) continue;
      visited.add(key);

      if (acceptStates.contains(state) && pos >= input.length) {
        return [
          ...steps,
          {
            'state': state,
            'stack': List<String>.from(stack),
            'action': '✅ Cadena ACEPTADA en estado $state',
          },
        ];
      }

      final top = stack.isEmpty ? null : stack.last;
      if (top == null) continue;

      for (final rule in rules) {
        if (rule['from'] != state) continue;
        if (rule['stackTop'] != top) continue;

        final inputSym = rule['inputSym']!;
        final isEps = inputSym.isEmpty;
        if (!isEps &&
            (pos >= input.length || input[pos] != inputSym)) { continue; }

        final newStack = List<String>.from(stack)..removeLast();
        final push = rule['push']!;
        if (push.isNotEmpty) {
          for (int k = push.length - 1; k >= 0; k--) {
            newStack.add(push[k]);
          }
        }

        final newPos = isEps ? pos : pos + 1;
        final to = rule['to']!;
        final label = isEps
            ? 'ε-trans: ($state,ε,$top) → ($to,${push.isEmpty ? "ε" : push})'
            : 'Trans: ($state,${input[pos]},$top) → ($to,${push.isEmpty ? "ε" : push})';

        final step = {
          'state': to,
          'stack': List<String>.from(newStack),
          'action': label,
        };
        queue.add(_cfg(to, newPos, newStack, [...steps, step]));
      }
    }

    return [
      {
        'state': initialState,
        'stack': <String>[],
        'action': '❌ Cadena RECHAZADA',
      },
    ];
  }

  Map<String, dynamic> _cfg(
          String state, int pos, List<String> stack, List steps) =>
      {'state': state, 'pos': pos, 'stack': stack, 'steps': steps};
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class _ResultBadge extends StatelessWidget {
  final bool accepted;
  const _ResultBadge({required this.accepted});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: (accepted ? AppColors.success : AppColors.error)
              .withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: accepted ? AppColors.success : AppColors.error,
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(
            accepted ? Icons.check_circle : Icons.cancel,
            color: accepted ? AppColors.success : AppColors.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            accepted ? 'CADENA ACEPTADA' : 'CADENA RECHAZADA',
            style: TextStyle(
              color: accepted ? AppColors.success : AppColors.error,
              fontWeight: FontWeight.w700,
              fontSize: 13,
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
}

// ─── Visual Stack Widget ──────────────────────────────────────────────────────

class _StackVisualizer extends StatelessWidget {
  final List<String> stack;
  final bool accepted;
  final bool rejected;

  const _StackVisualizer({
    required this.stack,
    this.accepted = false,
    this.rejected = false,
  });

  static const _palette = [
    Color(0xFF5C6BC0), // indigo
    Color(0xFF00897B), // teal
    Color(0xFFE53935), // red
    Color(0xFFF9A825), // amber
    Color(0xFF1E88E5), // blue
    Color(0xFF43A047), // green
    Color(0xFF8E24AA), // purple
    Color(0xFFFF7043), // deep orange
  ];

  Color _colorFor(String sym) {
    if (sym.isEmpty) return Colors.grey;
    return _palette[sym.codeUnits.fold(0, (a, b) => a + b) % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final Color borderColor = accepted
        ? AppColors.success
        : rejected
            ? AppColors.error
            : AppColors.border;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: accepted || rejected ? 1.5 : 1),
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.layers, size: 13,
                color: accepted
                    ? AppColors.success
                    : rejected
                        ? AppColors.error
                        : AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(
              'Pila',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accepted
                    ? AppColors.success
                    : rejected
                        ? AppColors.error
                        : AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              '${stack.length}',
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textHint,
                fontFamily: 'monospace',
              ),
            ),
          ]),
          const SizedBox(height: 4),
          // Top label
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              stack.isEmpty ? '' : '▲ tope',
              style: const TextStyle(fontSize: 9, color: AppColors.textHint),
            ),
          ),
          Expanded(
            child: stack.isEmpty
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.inbox_outlined,
                          size: 22, color: Colors.grey.shade300),
                      const SizedBox(height: 4),
                      const Text(
                        'Pila vacía',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textHint,
                        ),
                      ),
                    ]),
                  )
                : ListView(
                    reverse: false,
                    shrinkWrap: true,
                    children: stack.reversed.map((sym) {
                      final c = _colorFor(sym);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(bottom: 3),
                        height: 32,
                        decoration: BoxDecoration(
                          color: c.withValues(alpha: 0.12),
                          border: Border.all(color: c.withValues(alpha: 0.6)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          sym,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          // Bottom label
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              stack.isEmpty ? '' : '▼ fondo',
              style: const TextStyle(fontSize: 9, color: AppColors.textHint),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Mini Stack Preview (inline in trace list) ────────────────────────────────

class _MiniStackPreview extends StatelessWidget {
  final List<String> stack;
  const _MiniStackPreview({required this.stack});

  static const _palette = [
    Color(0xFF5C6BC0), Color(0xFF00897B), Color(0xFFE53935),
    Color(0xFFF9A825), Color(0xFF1E88E5), Color(0xFF43A047),
    Color(0xFF8E24AA), Color(0xFFFF7043),
  ];

  Color _colorFor(String sym) {
    if (sym.isEmpty) return Colors.grey;
    return _palette[sym.codeUnits.fold(0, (a, b) => a + b) % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    const maxShow = 4;
    final shown = stack.reversed.take(maxShow).toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...shown.map((sym) {
          final c = _colorFor(sym);
          return Container(
            margin: const EdgeInsets.only(right: 2),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.15),
              border: Border.all(color: c.withValues(alpha: 0.6)),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.center,
            child: Text(
              sym.length > 1 ? sym[0] : sym,
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
          );
        }),
        if (stack.length > maxShow)
          Text(
            '+${stack.length - maxShow}',
            style: const TextStyle(fontSize: 9, color: AppColors.textHint),
          ),
      ],
    );
  }
}

// ─── Colored CFG Viewer ───────────────────────────────────────────────────────

class _CfgLegendChip extends StatelessWidget {
  final Color color;
  final String label;
  const _CfgLegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(3),
              border: Border.all(color: color.withValues(alpha: 0.6))),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
      ]);
}

class _CfgViewer extends StatelessWidget {
  final String cfgText;
  const _CfgViewer({required this.cfgText});

  static const _ntColor = Color(0xFF1D4ED8);   // blue for non-terminals [q,A,p]
  static const _sColor  = Color(0xFF7C3AED);   // purple for S
  static const _tColor  = Color(0xFF059669);   // green for terminals
  static const _epsColor = Color(0xFF6B7280);  // gray for ε

  // Parse one production line "LHS → RHS" into spans
  List<InlineSpan> _parseProduction(String line) {
    final spans = <InlineSpan>[];
    final arrowIdx = line.indexOf('→');
    if (arrowIdx < 0) {
      spans.add(TextSpan(text: line));
      return spans;
    }

    final lhs = line.substring(0, arrowIdx).trim();
    final rhs = line.substring(arrowIdx + 1).trim();

    // LHS
    spans.add(_makeSpan(lhs));
    spans.add(const TextSpan(
      text: '  →  ',
      style: TextStyle(color: Color(0xFF9CA3AF), fontWeight: FontWeight.w500),
    ));

    // RHS: parse tokens
    final rhsTokens = _tokenizeRhs(rhs);
    for (final tok in rhsTokens) {
      spans.add(_makeSpan(tok));
      spans.add(const TextSpan(text: ' '));
    }

    return spans;
  }

  InlineSpan _makeSpan(String token) {
    if (token == 'S') {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: _sColor.withValues(alpha: 0.12),
            border: Border.all(color: _sColor.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(token,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _sColor)),
        ),
      );
    }
    if (token.startsWith('[') && token.endsWith(']')) {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: _ntColor.withValues(alpha: 0.1),
            border: Border.all(color: _ntColor.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(token,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _ntColor)),
        ),
      );
    }
    if (token == 'ε') {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: _epsColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(token,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: _epsColor)),
        ),
      );
    }
    // Terminal symbol
    if (token.length <= 2 && !token.contains(',')) {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: _tColor.withValues(alpha: 0.1),
            border: Border.all(color: _tColor.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(token,
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _tColor)),
        ),
      );
    }
    return TextSpan(
      text: token,
      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Color(0xFF374151)),
    );
  }

  List<String> _tokenizeRhs(String rhs) {
    final tokens = <String>[];
    int i = 0;
    while (i < rhs.length) {
      if (rhs[i] == '[') {
        final end = rhs.indexOf(']', i);
        if (end >= 0) {
          tokens.add(rhs.substring(i, end + 1));
          i = end + 1;
          // skip space
          if (i < rhs.length && rhs[i] == ' ') i++;
          continue;
        }
      }
      if (rhs[i] == ' ') {
        i++;
        continue;
      }
      tokens.add(rhs[i]);
      i++;
    }
    return tokens;
  }

  @override
  Widget build(BuildContext context) {
    // Parse CFG text into sections
    final lines = cfgText.split('\n');
    final productions = <String>[];
    String? header;

    for (final line in lines) {
      final l = line.trim();
      if (l.isEmpty || l.startsWith('=') || l.startsWith('Nota:')) continue;
      if (l.contains('→')) {
        productions.add(l);
      } else if (header == null && l.isNotEmpty && !l.startsWith('{')) {
        header = l;
      }
    }

    // Group by LHS
    final grouped = <String, List<String>>{};
    for (final p in productions) {
      final lhs = p.split('→').first.trim();
      grouped.putIfAbsent(lhs, () => []).add(p);
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Explanation card
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.help_outline, size: 13, color: Color(0xFF7C3AED)),
                  SizedBox(width: 4),
                  Text('¿Qué significa esto?',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF7C3AED))),
                ]),
                const SizedBox(height: 4),
                const Text(
                  'Una CFG (Gramática Libre de Contexto) describe el mismo lenguaje que el PDA. '
                  'Cada regla indica cómo "generar" cadenas válidas. [q,A,p] significa: '
                  '"ir del estado q al estado p consumiendo el símbolo A de la pila".',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Productions grouped by LHS
          ...grouped.entries.map((entry) {
            final lhs = entry.key;
            final prods = entry.value;
            final isStart = lhs == 'S';
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: isStart
                    ? const Color(0xFF7C3AED).withValues(alpha: 0.04)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isStart
                      ? const Color(0xFF7C3AED).withValues(alpha: 0.3)
                      : AppColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LHS header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isStart
                          ? const Color(0xFF7C3AED).withValues(alpha: 0.08)
                          : AppColors.surfaceAlt,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                    ),
                    child: RichText(
                      text: TextSpan(
                        children: [_makeSpan(lhs),
                          TextSpan(
                            text: '  (${prods.length} producción${prods.length != 1 ? "es" : ""})',
                            style: const TextStyle(fontSize: 10, color: AppColors.textHint),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Productions
                  ...prods.map((p) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 11, height: 1.6),
                        children: _parseProduction(p),
                      ),
                    ),
                  )),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              '💡 Truco: busca las producciones de S para saber qué cadenas acepta el lenguaje.',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
// ─── Transition data model ────────────────────────────────────────────────────

class _TransRow {
  final String from, input, pop, to, push;
  const _TransRow({
    required this.from,
    required this.input,
    required this.pop,
    required this.to,
    required this.push,
  });

  /// Serialise to the text line format consumed by the rest of the code.
  String toText() {
    final pushOut = push.isEmpty ? 'ε' : push;
    return '$from,$input,$pop -> $to,$pushOut';
  }

  /// Parse one text line into a _TransRow, returns null on bad format.
  static _TransRow? fromText(String line) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#')) return null;
    final arrowIdx = t.indexOf('->');
    if (arrowIdx < 0) return null;
    final left  = t.substring(0, arrowIdx).trim().split(',');
    final right = t.substring(arrowIdx + 2).trim().split(',');
    if (left.length < 3 || right.isEmpty) return null;
    final push  = right.length > 1
        ? right.sublist(1).join(',').trim()
        : 'ε';
    return _TransRow(
      from:  left[0].trim(),
      input: left[1].trim(),
      pop:   left[2].trim(),
      to:    right[0].trim(),
      push:  push.isEmpty ? 'ε' : push,
    );
  }
}

// ─── Visual Transition Editor ─────────────────────────────────────────────────

class _TransitionEditorWidget extends StatefulWidget {
  final TextEditingController transCtrl;
  final TextEditingController statesCtrl;
  final TextEditingController inputAlphaCtrl;
  final TextEditingController stackAlphaCtrl;

  const _TransitionEditorWidget({
    required this.transCtrl,
    required this.statesCtrl,
    required this.inputAlphaCtrl,
    required this.stackAlphaCtrl,
  });

  @override
  State<_TransitionEditorWidget> createState() =>
      _TransitionEditorWidgetState();
}

class _TransitionEditorWidgetState extends State<_TransitionEditorWidget> {
  bool _textModeOpen = false; // controls the raw text editor panel

  // ── helpers ──────────────────────────────────────────────────────────────

  List<_TransRow> _parseRows() => widget.transCtrl.text
      .split('\n')
      .map(_TransRow.fromText)
      .whereType<_TransRow>()
      .toList();

  void _writeRows(List<_TransRow> rows) {
    widget.transCtrl.text = rows.map((r) => r.toText()).join('\n');
  }

  List<String> get _states => widget.statesCtrl.text
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  /// Input alphabet including ε at the front.
  List<String> get _inputSymbols {
    final syms = widget.inputAlphaCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return ['ε', ...syms];
  }

  List<String> get _stackSymbols => widget.stackAlphaCtrl.text
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  // ── mutations ─────────────────────────────────────────────────────────────

  void _deleteRow(int index) {
    final rows = _parseRows();
    rows.removeAt(index);
    setState(() => _writeRows(rows));
  }

  Future<void> _showAddDialog() async {
    final states = _states;
    final inputs = _inputSymbols;
    final stack  = _stackSymbols;

    if (states.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Define los estados primero'),
            duration: Duration(seconds: 2)),
      );
      return;
    }

    // Dialog-local mutable selections
    String selFrom  = states.first;
    String selInput = inputs.isNotEmpty ? inputs.first : 'ε';
    String selPop   = stack.isNotEmpty  ? stack.first  : '';
    String selTo    = states.first;
    final pushCtrl  = TextEditingController();

    final result = await showDialog<_TransRow>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Row(children: [
            Icon(Icons.add_circle_outline,
                color: AppColors.primary, size: 18),
            SizedBox(width: 8),
            Text('Agregar transición',
                style: TextStyle(fontSize: 15)),
          ]),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Formula hint ─────────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: const Text(
                    'δ(estado, entrada, pop)  →  (estado\', push)',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 14),

                // ── Part 1: left side of δ ────────────────────────
                const _SectionLabel('Condición (left side)'),
                const SizedBox(height: 6),
                Row(children: [
                  // Estado origen
                  Expanded(
                    child: _LabeledDropdown(
                      label: 'Estado origen',
                      value: selFrom,
                      items: states,
                      onChanged: (v) => setS(() => selFrom = v!),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Símbolo entrada
                  Expanded(
                    child: _LabeledDropdown(
                      label: 'Lee (Σ ∪ {ε})',
                      value: selInput,
                      items: inputs,
                      onChanged: (v) => setS(() => selInput = v!),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Pop pila
                  Expanded(
                    child: _LabeledDropdown(
                      label: 'Pop (Γ)',
                      value: selPop.isEmpty
                          ? (stack.isNotEmpty ? stack.first : '')
                          : selPop,
                      items: stack,
                      onChanged: (v) => setS(() => selPop = v!),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),

                // ── Arrow ────────────────────────────────────────────
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_downward,
                          size: 14,
                          color: AppColors.textHint),
                      const SizedBox(width: 4),
                      const Text('produce',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textHint)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ── Part 2: right side ────────────────────────────
                const _SectionLabel('Acción (right side)'),
                const SizedBox(height: 6),
                Row(children: [
                  // Estado destino
                  Expanded(
                    child: _LabeledDropdown(
                      label: 'Estado destino',
                      value: selTo,
                      items: states,
                      onChanged: (v) => setS(() => selTo = v!),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Push
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Push (Γ*)',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary)),
                        const SizedBox(height: 4),
                        TextField(
                          controller: pushCtrl,
                          style: const TextStyle(
                              fontFamily: 'monospace', fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'ej: AZ  ó  ε',
                            isDense: true,
                            border: const OutlineInputBorder(),
                            // Insert-symbol button
                            suffixIcon: stack.isNotEmpty
                                ? PopupMenuButton<String>(
                                    icon: const Icon(Icons.add,
                                        size: 16),
                                    tooltip: 'Insertar símbolo',
                                    itemBuilder: (_) => [
                                      ...stack.map((s) =>
                                          PopupMenuItem(
                                            value: s,
                                            child: Row(children: [
                                              Container(
                                                width: 22,
                                                height: 22,
                                                alignment:
                                                    Alignment.center,
                                                decoration: BoxDecoration(
                                                  color: AppColors
                                                      .primary
                                                      .withValues(
                                                          alpha: 0.1),
                                                  borderRadius:
                                                      BorderRadius
                                                          .circular(4),
                                                ),
                                                child: Text(s,
                                                    style: const TextStyle(
                                                        fontFamily:
                                                            'monospace',
                                                        fontWeight:
                                                            FontWeight
                                                                .w700)),
                                              ),
                                              const SizedBox(width: 8),
                                              Text('Insertar $s'),
                                            ]),
                                          )),
                                      const PopupMenuDivider(),
                                      const PopupMenuItem(
                                        value: 'ε',
                                        child: Row(children: [
                                          Text('ε',
                                              style: TextStyle(
                                                  fontStyle:
                                                      FontStyle.italic,
                                                  fontSize: 15)),
                                          SizedBox(width: 8),
                                          Text('No empujar (vaciar)'),
                                        ]),
                                      ),
                                    ],
                                    onSelected: (s) {
                                      if (s == 'ε') {
                                        pushCtrl.text = 'ε';
                                      } else {
                                        final cur = pushCtrl.text == 'ε'
                                            ? ''
                                            : pushCtrl.text;
                                        pushCtrl.text = '$cur$s';
                                      }
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Vacío = ε · Múltiple: AB empuja A luego B',
                          style: TextStyle(
                              fontSize: 9,
                              color: AppColors.textHint),
                        ),
                      ],
                    ),
                  ),
                ]),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.add, size: 14),
              label: const Text('Agregar'),
              onPressed: () {
                if (selFrom.isEmpty || selPop.isEmpty || selTo.isEmpty) {
                  return;
                }
                final pushVal = pushCtrl.text.trim().isEmpty
                    ? 'ε'
                    : pushCtrl.text.trim();
                Navigator.pop(
                  ctx,
                  _TransRow(
                    from: selFrom,
                    input: selInput,
                    pop: selPop,
                    to: selTo,
                    push: pushVal,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      final rows = _parseRows();
      rows.add(result);
      setState(() => _writeRows(rows));
    }
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final rows = _parseRows();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Header row ─────────────────────────────────────────────────────
        Row(children: [
          const Icon(Icons.swap_horiz,
              size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          const Text(
            'Transiciones δ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${rows.length}',
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: _showAddDialog,
            icon: const Icon(Icons.add_circle_outline, size: 14),
            label: const Text('Agregar',
                style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact),
          ),
        ]),
        const SizedBox(height: 2),
        const Text(
          'δ(estado, entrada, pop) → (estado\', push)',
          style: TextStyle(fontSize: 10, color: AppColors.textHint),
        ),
        const SizedBox(height: 6),

        // ── Transition table ────────────────────────────────────────────────
        if (rows.isEmpty)
          GestureDetector(
            onTap: _showAddDialog,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_circle_outline,
                      color: AppColors.textHint, size: 22),
                  SizedBox(height: 4),
                  Text(
                    'Sin transiciones. Toca para agregar.',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textHint),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                // Table header
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(7)),
                  ),
                  child: const Row(children: [
                    Expanded(
                        flex: 5,
                        child: Text('Desde',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary))),
                    Expanded(
                        flex: 3,
                        child: Text('Lee',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary),
                            textAlign: TextAlign.center)),
                    Expanded(
                        flex: 3,
                        child: Text('Pop',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary),
                            textAlign: TextAlign.center)),
                    SizedBox(width: 18),
                    Expanded(
                        flex: 5,
                        child: Text('Hacia',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary))),
                    Expanded(
                        flex: 4,
                        child: Text('Push',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary))),
                    SizedBox(width: 28),
                  ]),
                ),
                // Data rows — scrollable, capped at ~200 px
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: SingleChildScrollView(
                    child: Column(
                      children: rows.asMap().entries.map((entry) {
                        final i   = entry.key;
                        final row = entry.value;
                        final isLast = i == rows.length - 1;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 5),
                          decoration: isLast
                              ? null
                              : const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                        color: AppColors.border, width: 0.5),
                                  ),
                                ),
                          child: Row(
                            children: [
                              // From state
                              Expanded(
                                  flex: 5,
                                  child: _TrStateChip(row.from)),
                              // Input symbol
                              Expanded(
                                  flex: 3,
                                  child: Center(child: _TrSymChip(row.input))),
                              // Pop symbol
                              Expanded(
                                  flex: 3,
                                  child: Center(child: _TrSymChip(row.pop))),
                              // Arrow
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_forward,
                                  size: 11, color: AppColors.textHint),
                              const SizedBox(width: 2),
                              // To state
                              Expanded(
                                  flex: 5,
                                  child: _TrStateChip(row.to,
                                      faded: true)),
                              // Push string
                              Expanded(
                                  flex: 4,
                                  child: _TrSymChip(row.push,
                                      multi: row.push.length > 1 &&
                                          row.push != 'ε')),
                              // Delete button
                              SizedBox(
                                width: 28,
                                child: IconButton(
                                  icon: const Icon(Icons.close,
                                      size: 13, color: AppColors.error),
                                  onPressed: () => _deleteRow(i),
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Eliminar transición',
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // ── Raw text mode (collapsible) ────────────────────────────────────
        const SizedBox(height: 4),
        InkWell(
          onTap: () => setState(() => _textModeOpen = !_textModeOpen),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Icon(
                Icons.edit_note,
                size: 14,
                color: _textModeOpen
                    ? AppColors.primary
                    : AppColors.textHint,
              ),
              const SizedBox(width: 5),
              Text(
                'Editar en modo texto',
                style: TextStyle(
                  fontSize: 11,
                  color: _textModeOpen
                      ? AppColors.primary
                      : AppColors.textHint,
                ),
              ),
              const Spacer(),
              Icon(
                _textModeOpen
                    ? Icons.expand_less
                    : Icons.expand_more,
                size: 14,
                color: AppColors.textHint,
              ),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: _textModeOpen
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: TextField(
                    controller: widget.transCtrl,
                    minLines: 3,
                    maxLines: 8,
                    style: const TextStyle(
                        fontSize: 11, fontFamily: 'monospace'),
                    decoration: const InputDecoration(
                      hintText: 'q0,a,Z -> q0,AZ\nq0,b,A -> q1,ε',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

// ─── Small helper widgets for the transition table ────────────────────────────

/// Section label inside the add-transition dialog.
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary)),
      ]);
}

/// Labeled dropdown used inside the add-transition dialog.
class _LabeledDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final void Function(String?) onChanged;

  const _LabeledDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveValue =
        items.contains(value) ? value : (items.isNotEmpty ? items.first : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          initialValue: effectiveValue,
          isDense: true,
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          items: items
              .map((s) => DropdownMenuItem(
                    value: s,
                    child: Text(s,
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 12)),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// State chip shown in the transition table rows.
class _TrStateChip extends StatelessWidget {
  final String label;
  final bool faded;
  const _TrStateChip(this.label, {this.faded = false});

  @override
  Widget build(BuildContext context) {
    final color = faded
        ? AppColors.primary.withValues(alpha: 0.65)
        : AppColors.primary;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Symbol chip shown in the transition table (input, pop, push).
class _TrSymChip extends StatelessWidget {
  final String label;
  final bool multi; // true when push has multiple symbols

  const _TrSymChip(this.label, {this.multi = false});

  @override
  Widget build(BuildContext context) {
    final isEps = label == 'ε' || label.isEmpty;
    final color = isEps
        ? const Color(0xFF6B7280)
        : multi
            ? const Color(0xFF7C3AED)
            : const Color(0xFF059669);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 1),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        isEps && label.isEmpty ? 'ε' : label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontStyle: isEps ? FontStyle.italic : FontStyle.normal,
          fontWeight: multi ? FontWeight.w700 : FontWeight.w500,
          color: color,
        ),
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
    );
  }
}