/// Descarga las guías oficiales de los ETS, extrae su texto y lo guarda en
/// Firestore (`guias/{id}`) para el tutor con IA. Lo ejecuta GitHub Actions
/// después de `sincronizar.dart`.
///
/// ```
/// dart run bin/guias.dart            # revisa las guías que tocan
/// dart run bin/guias.dart --forzar   # vuelve a procesar todas
/// ```
///
/// Necesita las herramientas `unar` y `pdftotext` (en Ubuntu:
/// `sudo apt-get install -y unar poppler-utils`) y las mismas variables que
/// `sincronizar.dart` (`FIREBASE_SERVICE_ACCOUNT` o `FIRESTORE_EMULATOR_HOST`).
///
/// Una guía que falla no detiene a las demás ni marca en rojo la ejecución;
/// solo un error con Firestore lo hace (código de salida 1).
library;

import 'dart:io';

import 'package:scraper_ets/scraper_ets.dart';

Future<void> main(List<String> argumentos) async {
  final bool forzar = argumentos.contains('--forzar');

  final ConexionFirestore conexion;
  try {
    conexion = await ConexionFirestore.desdeEntorno(Platform.environment);
  } on Object catch (error) {
    stderr.writeln('No se pudo conectar con Firestore: $error');
    exitCode = 1;
    return;
  }

  try {
    final ResumenGuias resumen = await ActualizadorGuias(
      almacen: conexion.almacen,
      descargar: descargarArchivoGuia,
    ).ejecutar(forzar: forzar);
    stdout.writeln(resumen);
  } on Object catch (error) {
    stderr.writeln('Error: $error');
    exitCode = 1;
  } finally {
    conexion.cerrar();
  }
}
