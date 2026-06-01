// lib/simulador/modules/save_methots/file_saver_web.dart
// Usa package:web + dart:js_interop (reemplaza el obsoleto dart:html).

import 'dart:convert';
import 'dart:js_interop';

import 'package:file_picker/file_picker.dart';
import 'package:web/web.dart' as web;

/// Dispara una descarga del archivo directamente en el navegador.
Future<String?> platformSaveFile(String content, String fileName) async {
  try {
    final bytes  = utf8.encode(content);
    final blob   = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'text/plain'),
    );
    final url    = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = fileName
      ..style.display = 'none';
    web.document.body!.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  } catch (_) {
    // Devolver null: caller mostrará diálogo de código como respaldo.
  }
  return null;
}

/// En web FilePicker devuelve bytes directamente (sin path).
Future<String?> platformPickFile() async {
  try {
    final result = await FilePicker.platform.pickFiles(
      type:          FileType.any,
      allowMultiple: false,
      withData:      true,
    );
    if (result == null || result.files.isEmpty) return null;
    final bytes = result.files.first.bytes;
    if (bytes != null) return utf8.decode(bytes);
  } catch (_) {}
  return null;
}