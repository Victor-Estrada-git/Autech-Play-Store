// lib/services/export_native_stub.dart
//
// Stub vacío para plataformas nativas (Android/iOS/Desktop).
// En nativo el export usa Share.shareXFiles, no dart:html.
// Este archivo existe solo para que el import condicional compile.

void downloadFileWeb(List<int> bytes, String fileName) {
  // No-op en nativo — nunca se llama (kIsWeb es false)
}
