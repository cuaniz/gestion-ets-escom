/// Descarga el calendario oficial y lo guarda en Firestore. Es lo que ejecuta
/// GitHub Actions (`.github/workflows/scraper_ets.yml`).
///
/// ```
/// dart run bin/sincronizar.dart              # respeta la frecuencia
/// dart run bin/sincronizar.dart --forzar     # descarga aunque no toque
/// dart run bin/sincronizar.dart --forzar pagina.html   # usa un archivo
/// ```
///
/// Necesita `FIREBASE_SERVICE_ACCOUNT` (llave JSON de la cuenta de servicio)
/// o `FIRESTORE_EMULATOR_HOST` para usar el emulador local.
///
/// Código de salida: 0 si terminó bien (o no tocaba descargar), 1 si hubo un
/// error. Así GitHub marca en rojo la ejecución y avisa por correo.
library;

import 'dart:io';

import 'package:scraper_ets/scraper_ets.dart';

Future<void> main(List<String> argumentos) async {
  final bool forzar = argumentos.contains('--forzar');
  final List<String> archivos =
      argumentos.where((String a) => !a.startsWith('--')).toList();
  final String origen = Platform.environment['GITHUB_EVENT_NAME'] == 'schedule'
      ? 'programada'
      : 'manual';

  final ConexionFirestore conexion;
  try {
    conexion = await ConexionFirestore.desdeEntorno(Platform.environment);
  } on Object catch (error) {
    stderr.writeln('No se pudo conectar con Firestore: $error');
    exitCode = 1;
    return;
  }
  stdout.writeln('Conectado a ${conexion.descripcion}.');

  try {
    final Sincronizador sincronizador = Sincronizador(
      almacen: conexion.almacen,
      descargarPagina: archivos.isEmpty
          ? descargarCalendarioOficial
          : () => File(archivos.first).readAsString(),
    );
    final ResumenEjecucion resumen =
        await sincronizador.ejecutar(forzar: forzar, origen: origen);

    if (resumen.resultado == ResultadoEjecucion.omitida) {
      stdout.writeln('No toca descargar todavía (fuera de temporada o '
          'revisado hace poco). Usa --forzar para descargar de todos modos.');
      return;
    }
    stdout.write(resumen);
    if (resumen.resultado == ResultadoEjecucion.error) {
      exitCode = 1;
    }
  } on Object catch (error) {
    // Falló Firestore antes de poder registrar en la bitácora.
    stderr.writeln('Error: $error');
    exitCode = 1;
  } finally {
    conexion.cerrar();
  }
}
