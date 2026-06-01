import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Import condicional para descarga en web
import 'export_web.dart'    if (dart.library.io) 'export_native_stub.dart';

// ── Definición de temas por unidad ───────────────────────────────────────────
// Espejo del kUnitTopics de unit_theory_content.dart (solo nombres).
// Si añades temas en la app, actualiza también aquí.

const _kUnitNames = [
  'Cadenas y Lenguajes',
  'Autómatas Finitos',
  'AFN y Simplificación',
  'Expresiones Regulares',
  'Gramáticas CFL',
  'Autómatas con Pila',
  'Máquinas de Turing',
  'Computabilidad',
];

// índice de unidad → lista de nombres de tema
const _kTopicNames = <int, List<String>>{
  -1: ['Fundamentos de Autómatas'],                             // Unit 0
   0: ['Alfabetos y Longitudes', 'Concatenación', 'Clausura de Kleene', 'Lenguajes y Operaciones'],
   1: ['Definición Formal del AFD', 'Función de Transición y Tablas', 'Procesamiento de Cadenas', 'Propiedades de Cerradura'],
   2: ['Diferencias entre AFN y AFD', 'Transiciones Vacías (λ)', 'Construcción de Subconjuntos', 'Minimización de Estados'],
   3: ['Operadores Básicos de ER', 'Identificación de Cadenas en ER', 'Gramáticas Regulares', 'Lema de Bombeo'],
   4: ['GIC y Derivaciones', 'Árboles de Derivación y Ambigüedad', 'Formas Normales', 'Construcción de Gramáticas'],
   5: ['Componentes del APD', 'Modos de Aceptación', 'Diseño de APDs', 'Equivalencia APD ↔ GIC'],
   6: ['Modelo de la MT', 'Función de Transición Parcial', 'Diseño de MTs', 'Variantes de MT'],
   7: ['Decidibles vs Turing-Reconocibles', 'El Problema de la Parada', 'Lenguajes co-Turing-Reconocibles', 'Complejidad P y NP'],
};

// ─────────────────────────────────────────────────────────────────────────────

class ExportService {
  ExportService._();
  static final ExportService instance = ExportService._();

  SupabaseClient get _client => Supabase.instance.client;

  // ── API pública ───────────────────────────────────────────────────────────

  Future<String> exportAndShare({
    required String groupId,
    required String groupName,
    String periodo = '',
  }) async {
    final results = await Future.wait([
      _fetchSummaryData(groupId),
      _fetchThemeData(groupId),
    ]);

    return _buildAndDeliver(
      summaryRows: results[0],
      themeRows:   results[1],
      groupName:   groupName,
      periodo:     periodo,
    );
  }

  // ── Fetch de datos ────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _fetchSummaryData(String groupId) async {
    try {
      final result = await _client.rpc(
        'get_group_export_data',
        params: {'p_group_id': groupId},
      );
      return (result as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } on PostgrestException catch (e) {
      throw Exception('Error al obtener datos de resumen: ${e.message}');
    }
  }

  Future<List<Map<String, dynamic>>> _fetchThemeData(String groupId) async {
    try {
      final result = await _client.rpc(
        'get_group_theme_export_data',
        params: {'p_group_id': groupId},
      );
      return (result as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } on PostgrestException catch (e) {
      throw Exception('Error al obtener datos de temas: ${e.message}');
    }
  }

  // ── Constructor y entregador del Excel (por plataforma) ─────────────────

  Future<String> _buildAndDeliver({
    required List<Map<String, dynamic>> summaryRows,
    required List<Map<String, dynamic>> themeRows,
    required String groupName,
    required String periodo,
  }) async {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Resumen');
    _buildSummarySheet(excel, summaryRows, groupName, periodo);
    _buildThemeSheet(excel, themeRows, groupName, periodo);

    final fileBytes = excel.encode();
    if (fileBytes == null) throw Exception('No se pudo generar el archivo Excel.');

    final safeName = groupName.replaceAll(RegExp(r'[^\w\s-]'), '').trim();
    final fileName = 'autech_${safeName}_${DateTime.now().millisecondsSinceEpoch}.xlsx';

    if (kIsWeb) {
      // Web: descargar directamente en el navegador (sin sistema de archivos)
      downloadFileWeb(fileBytes, fileName);
      return fileName;
    }

    // Móvil y Desktop: guardar en directorio temporal y compartir
    final dir      = await getTemporaryDirectory();
    final filePath = '${dir.path}/$fileName';
    await File(filePath).writeAsBytes(fileBytes);
    debugPrint('[ExportService] Excel guardado en: $filePath');

    await SharePlus.instance.share(ShareParams(
      files:   [XFile(filePath)],
      subject: 'Reporte: $groupName',
      text:    'Métricas del grupo $groupName',
    ));
    return filePath;
  }

  // ── Hoja 1: Resumen ───────────────────────────────────────────────────────

  void _buildSummarySheet(
    Excel excel,
    List<Map<String, dynamic>> rows,
    String groupName,
    String periodo,
  ) {
    final sheet = excel['Resumen'];

    const headerHex = 'FF3730A3';
    const altRowHex = 'FFF3F4FF';

    // ── Estilos semafórico para calificaciones de unidad ─────────────────
    // Rojo:     < 70%   (riesgo)
    // Amarillo: 70–85%  (regular)
    // Verde:    > 85%   (excelente)
    final gradeRed = CellStyle(
      backgroundColorHex: ExcelColor.fromHexString('FFFEE2E2'),
      fontColorHex:       ExcelColor.fromHexString('FF991B1B'),
      bold: true, horizontalAlign: HorizontalAlign.Center,
    );
    final gradeYellow = CellStyle(
      backgroundColorHex: ExcelColor.fromHexString('FFFEF9C3'),
      fontColorHex:       ExcelColor.fromHexString('FF854D0E'),
      bold: true, horizontalAlign: HorizontalAlign.Center,
    );
    final gradeGreen = CellStyle(
      backgroundColorHex: ExcelColor.fromHexString('FFF0FDF4'),
      fontColorHex:       ExcelColor.fromHexString('FF166534'),
      bold: true, horizontalAlign: HorizontalAlign.Center,
    );

    // gradeStyle evaluated inline below
    final headerStyle = CellStyle(
      fontColorHex:       ExcelColor.fromHexString('FFFFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString(headerHex),
      bold: true,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign:   VerticalAlign.Center,
    );
    final altStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString(altRowHex));

    // Título
    final titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue(
      'Resumen de métricas · $groupName'
      '${periodo.isNotEmpty ? " · $periodo" : ""}',
    );
    titleCell.cellStyle = CellStyle(
      bold: true, fontSize: 13,
      fontColorHex: ExcelColor.fromHexString('FF1E1B4B'),
    );
    final expCell = sheet.cell(CellIndex.indexByString('L1'));
    expCell.value = TextCellValue('Exportado: ${_fmtDate(DateTime.now())}');
    expCell.cellStyle = CellStyle(
      italic: true, fontColorHex: ExcelColor.fromHexString('FF6B7280'));

    // Encabezados
    final headers = [
      '#', 'Nombre', 'Boleta', 'Carrera', 'Progreso %',
      'U1','U2','U3','U4','U5','U6','U7','U8',
      'Ejercicios', 'Correctas', 'Preguntas', 'Aciertos %',
      'Puntuación', 'Racha (días)', 'Última actividad',
      'Ingreso al grupo', 'Offline',
    ];
    for (int c = 0; c < headers.length; c++) {
      final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1));
      cell.value     = TextCellValue(headers[c]);
      cell.cellStyle = headerStyle;
    }

    // Datos
    for (int i = 0; i < rows.length; i++) {
      final row    = rows[i];
      final rowIdx = i + 2;
      final style  = i.isOdd ? altStyle : CellStyle();
      final up     = _parseDoubleList(row['unit_progress'], 8);
      final prog   = ((row['progreso'] as num?)?.toDouble() ?? 0.0) * 100;
      final acier  = ((row['tasa_aciertos'] as num?)?.toDouble() ?? 0.0) * 100;

      // ── Columnas no relacionadas con calificación ─────────────────────────
      final mainCols = [
        IntCellValue(i + 1),
        TextCellValue(row['nombre']?.toString()  ?? ''),
        TextCellValue(row['boleta']?.toString()  ?? ''),
        TextCellValue(row['carrera']?.toString() ?? ''),
        DoubleCellValue(_round(prog)),
      ];

      // ── Columnas de calificación por unidad (0-7) — con color semafórico ─
      final unitColStart = mainCols.length; // columna donde empiezan las unidades

      final tailCols = [
        IntCellValue(row['ejercicios_completados'] as int? ?? 0),
        IntCellValue(row['total_correct']          as int? ?? 0),
        IntCellValue(row['total_questions']        as int? ?? 0),
        DoubleCellValue(_round(acier)),
        IntCellValue(row['total_score']            as int? ?? 0),
        IntCellValue(row['racha_dias']             as int? ?? 0),
        TextCellValue(_fmtTs(row['ultima_actividad'])),
        TextCellValue(_fmtTs(row['joined_at'])),
        TextCellValue((row['tiene_datos_offline'] as bool? ?? false) ? '⚡ Sí' : ''),
      ];

      // Escribir columnas principales
      for (int c = 0; c < mainCols.length; c++) {
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
        cell.value     = mainCols[c];
        cell.cellStyle = style;
      }

      // Escribir columnas de unidad con color semafórico
      for (int u = 0; u < up.length; u++) {
        final pct  = _round(up[u] * 100);
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(
                columnIndex: unitColStart + u, rowIndex: rowIdx));
        cell.value     = DoubleCellValue(pct);
        // Solo aplicar color si el alumno tiene algo registrado en esa unidad
        cell.cellStyle = up[u] > 0
            ? (pct < 70 ? gradeRed : pct <= 85 ? gradeYellow : gradeGreen)
            : style;
      }

      // Escribir columnas finales
      for (int c = 0; c < tailCols.length; c++) {
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(
                columnIndex: unitColStart + up.length + c, rowIndex: rowIdx));
        cell.value     = tailCols[c];
        cell.cellStyle = style;
      }
    }

    // Anchos
    final widths = [4, 28, 12, 10, 10, 5, 5, 5, 5, 5, 5, 5, 5, 10, 10, 10, 10, 10, 12, 18, 18, 8];
    for (int i = 0; i < widths.length; i++) {
      sheet.setColumnWidth(i, widths[i].toDouble());
    }

    // ── Leyenda de colores (al pie de la tabla) ───────────────────────────
    final legendRow = rows.length + 3;
    void setLegend(int col, int row, String text, CellStyle s) {
      final lc = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
      lc.value = TextCellValue(text);
      lc.cellStyle = s;
    }
    setLegend(0, legendRow, 'Leyenda calificaciones:', CellStyle(bold: true));
    setLegend(1, legendRow, '🔴 < 70% — En riesgo',   gradeRed);
    setLegend(3, legendRow, '🟡 70–85% — Regular',    gradeYellow);
    setLegend(5, legendRow, '🟢 > 85% — Excelente',   gradeGreen);
  }

  // ── Hoja 2: Temas ─────────────────────────────────────────────────────────

  void _buildThemeSheet(
    Excel excel,
    List<Map<String, dynamic>> rows,
    String groupName,
    String periodo,
  ) {
    final sheet = excel['Temas'];

    const headerHex  = 'FF0EA5E9'; // azul cielo
    const subHdrHex  = 'FF38BDF8'; // azul más claro para sub-encabezados
    const altRowHex  = 'FFF0F9FF';
    const doneHex    = 'FFF0FDF4'; // verde muy claro para celdas completas

    final headerStyle = CellStyle(
      fontColorHex: ExcelColor.fromHexString('FFFFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString(headerHex),
      bold: true, horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    final subHdrStyle = CellStyle(
      fontColorHex: ExcelColor.fromHexString('FFFFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString(subHdrHex),
      bold: true, horizontalAlign: HorizontalAlign.Center,
      italic: true,
    );
    final altStyle = CellStyle(
        backgroundColorHex: ExcelColor.fromHexString(altRowHex));
    final doneStyle = CellStyle(
      backgroundColorHex: ExcelColor.fromHexString(doneHex),
      fontColorHex: ExcelColor.fromHexString('FF166534'),
      bold: true,
    );

    // ── Construir lista ordenada de columnas de temas ─────────────────────
    // Orden: Unit 0, luego Unit 1-8 con sus 4 temas cada una
    final themeCols = <({String key, String header, String unitLabel})>[];

    // Unit 0 (intro)
    themeCols.add((
      key:       'u_intro_t0',
      header:    _kTopicNames[-1]![0],
      unitLabel: 'Unidad 0',
    ));

    // Units 1-8 (índices Dart 0-7)
    for (int u = 0; u < 8; u++) {
      final topics = _kTopicNames[u] ?? [];
      for (int t = 0; t < topics.length; t++) {
        themeCols.add((
          key:       'u${u}_t$t',
          header:    topics[t],
          unitLabel: 'Unidad ${u + 1}: ${_kUnitNames[u]}',
        ));
      }
    }

    // ── Fila 1: título ────────────────────────────────────────────────────
    final titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue(
      'Completación de temas · $groupName'
      '${periodo.isNotEmpty ? " · $periodo" : ""}',
    );
    titleCell.cellStyle = CellStyle(
      bold: true, fontSize: 13,
      fontColorHex: ExcelColor.fromHexString('FF0C4A6E'),
    );

    // ── Fila 2: nombre de unidad (agrupador) ──────────────────────────────
    // Columnas base: #, Nombre, Boleta, Carrera → 4 columnas fijas
    const baseCount = 4;

    for (int c = 0; c < baseCount; c++) {
      final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1));
      cell.value = TextCellValue(['#', 'Nombre', 'Boleta', 'Carrera'][c]);
      cell.cellStyle = headerStyle;
    }

    for (int c = 0; c < themeCols.length; c++) {
      final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: baseCount + c, rowIndex: 1));
      cell.value     = TextCellValue(themeCols[c].unitLabel);
      cell.cellStyle = subHdrStyle;
    }

    // ── Fila 3: nombre del tema ───────────────────────────────────────────
    for (int c = 0; c < baseCount; c++) {
      // dejar en blanco en fila 3 para las columnas base
      final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2));
      cell.cellStyle = headerStyle;
    }
    for (int c = 0; c < themeCols.length; c++) {
      final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: baseCount + c, rowIndex: 2));
      cell.value     = TextCellValue(themeCols[c].header);
      cell.cellStyle = subHdrStyle;
    }

    // ── Filas de datos ────────────────────────────────────────────────────
    for (int i = 0; i < rows.length; i++) {
      final row      = rows[i];
      final rowIdx   = i + 3; // +3 por título + 2 filas de encabezado
      final baseStyle = i.isOdd ? altStyle : CellStyle();
      final themeMap  = (row['theme_completed_at'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''))
          ?? <String, String>{};

      // Columnas base
      final baseCols = [
        IntCellValue(i + 1),
        TextCellValue(row['nombre']?.toString()  ?? ''),
        TextCellValue(row['boleta']?.toString()  ?? ''),
        TextCellValue(row['carrera']?.toString() ?? ''),
      ];
      for (int c = 0; c < baseCols.length; c++) {
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
        cell.value     = baseCols[c];
        cell.cellStyle = baseStyle;
      }

      // Columnas de temas
      for (int c = 0; c < themeCols.length; c++) {
        final key  = themeCols[c].key;
        final ts   = themeMap[key];
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(
                columnIndex: baseCount + c, rowIndex: rowIdx));

        if (ts != null && ts.isNotEmpty) {
          cell.value     = TextCellValue('✓ ${_fmtTs(ts)}');
          cell.cellStyle = doneStyle;
        } else {
          cell.value     = TextCellValue('—');
          cell.cellStyle = baseStyle;
        }
      }
    }

    // ── Anchos de columna ─────────────────────────────────────────────────
    sheet.setColumnWidth(0, 4);   // #
    sheet.setColumnWidth(1, 26);  // Nombre
    sheet.setColumnWidth(2, 12);  // Boleta
    sheet.setColumnWidth(3, 10);  // Carrera
    // Columnas de temas: ancho fijo 22
    for (int c = 0; c < themeCols.length; c++) {
      sheet.setColumnWidth(baseCount + c, 22);
    }
  }

  // ── Utilidades ────────────────────────────────────────────────────────────

  List<double> _parseDoubleList(dynamic raw, int length) {
    if (raw is! List) return List.filled(length, 0.0);
    return raw
        .map((v) => (v as num?)?.toDouble() ?? 0.0)
        .toList()
        .followedBy(List.filled(length, 0.0))
        .take(length)
        .toList();
  }

  double _round(double v) => double.parse(v.toStringAsFixed(1));

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _fmtTs(dynamic raw) {
    if (raw == null) return '—';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return '${_fmtDate(dt)} '
          '${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw.toString();
    }
  }
}