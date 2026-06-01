// lib/services/export_web.dart
//
// Descarga un archivo directamente en el navegador.
// Usa package:web + dart:js_interop (reemplaza el obsoleto dart:html).
// Solo se importa en Flutter Web (import condicional en export_service.dart).

import 'dart:js_interop';
import 'package:web/web.dart' as web;

void downloadFileWeb(List<int> bytes, String fileName) {
  // Convertir bytes a JSArray para el constructor de Blob
  final jsArray = bytes.map((b) => b.toJS).toList().toJS;
  final blob    = web.Blob(jsArray, web.BlobPropertyBag(type: 'application/octet-stream'));
  final url     = web.URL.createObjectURL(blob);

  // Crear enlace temporal, hacer clic y limpiarlo
  final a = web.document.createElement('a') as web.HTMLAnchorElement
    ..href     = url
    ..download = fileName;
  web.document.body!.append(a);
  a.click();
  a.remove();

  web.URL.revokeObjectURL(url);
}