import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Guarda [content] como archivo de texto.
///
/// Retorna:
/// - Un [String] con la ruta si se guardó en disco (desktop).
/// - `''`  (cadena vacía) si el usuario canceló el diálogo.
/// - `null` si se abrió el share-sheet de móvil (o si falló todo
///   y el caller debe mostrar el diálogo de código como último recurso).
Future<String?> platformSaveFile(String content, String fileName) async {
  final ext = fileName.contains('.') ? [fileName.split('.').last] : <String>[];

  // ① Desktop — diálogo nativo "Guardar como"
  try {
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: 'Guardar autómata',
      fileName: fileName,
      type: ext.isEmpty ? FileType.any : FileType.custom,
      allowedExtensions: ext.isEmpty ? null : ext,
    );
    if (savePath == null) return ''; // usuario canceló
    await File(savePath).writeAsString(content, encoding: utf8);
    return savePath;
  } catch (_) {
    // saveFile no disponible en esta plataforma (Android/iOS) → share sheet
  }

  // ② Móvil — share sheet del sistema
  try {
    final dir  = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content, encoding: utf8);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      text:  'Autómata: $fileName',
    ));
    return null; // share abrió correctamente
  } catch (_) {
    return null; // share falló → caller muestra diálogo de código
  }
}

/// Abre el selector de archivos y devuelve el contenido como texto.
/// Retorna `null` si el usuario canceló o hubo error.
Future<String?> platformPickFile() async {
  try {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final pf = result.files.first;
    if (pf.bytes != null) return utf8.decode(pf.bytes!);
    if (pf.path  != null) return await File(pf.path!).readAsString(encoding: utf8);
  } catch (_) {}
  return null;
}