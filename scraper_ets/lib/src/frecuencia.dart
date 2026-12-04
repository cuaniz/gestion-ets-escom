/// Cada cuánto se descarga la página oficial.
///
/// GitHub Actions despierta al scraper cada 2 horas. Este archivo decide si
/// en esa ocasión vale la pena descargar la página:
/// - **En temporada de ETS** se descarga cada vez (cada ~2 horas), porque es
///   cuando se publican el calendario y los cambios de salón u horario.
/// - **Fuera de temporada** basta una vez al día.
library;

/// Separación entre descargas en temporada de ETS.
const Duration intervaloEnTemporada = Duration(hours: 2);

/// Separación entre descargas fuera de temporada.
const Duration intervaloFueraDeTemporada = Duration(hours: 24);

/// Margen porque GitHub Actions a veces arranca tarde los trabajos
/// programados: sin él, una ejecución retrasada haría saltar la siguiente.
const Duration toleranciaDeArranque = Duration(minutes: 45);

/// Días antes del primer examen que ya cuentan como temporada (se publican
/// cambios y avisos de inscripción).
const int diasAntesDelPrimerExamen = 30;

/// Días después del último examen que siguen contando como temporada.
const int diasDespuesDelUltimoExamen = 2;

/// Meses en que se publica o se aplica el calendario ordinario (enero y
/// julio, más el mes anterior). Sirve para detectar pronto un calendario
/// nuevo aunque el guardado sea de otro periodo.
const Set<int> mesesDeTemporada = <int>{
  DateTime.december,
  DateTime.january,
  DateTime.june,
  DateTime.july
};

/// `true` si [ahora] está cerca de los exámenes de algún periodo vigente o
/// en un mes de calendario ordinario.
///
/// Cada periodo de [periodosVigentes] trae `primerExamen` y `ultimoExamen`
/// como texto `AAAA-MM-DD` (así los guarda el sincronizador).
bool enTemporadaDeEts(
  DateTime ahora,
  Iterable<Map<String, Object?>> periodosVigentes,
) {
  if (mesesDeTemporada.contains(ahora.month)) {
    return true;
  }
  final DateTime hoy = DateTime.utc(ahora.year, ahora.month, ahora.day);
  for (final Map<String, Object?> periodo in periodosVigentes) {
    final DateTime? primero =
        DateTime.tryParse(periodo['primerExamen'] as String? ?? '');
    final DateTime? ultimo =
        DateTime.tryParse(periodo['ultimoExamen'] as String? ?? '');
    if (primero == null || ultimo == null) {
      continue;
    }
    final DateTime desde = DateTime.utc(
        primero.year, primero.month, primero.day - diasAntesDelPrimerExamen);
    final DateTime hasta = DateTime.utc(
        ultimo.year, ultimo.month, ultimo.day + diasDespuesDelUltimoExamen);
    if (!hoy.isBefore(desde) && !hoy.isAfter(hasta)) {
      return true;
    }
  }
  return false;
}

/// Decide si se descarga la página en esta ocasión, según la última
/// revisión exitosa (`ultimaRevision` de los periodos vigentes).
bool debeEjecutarse(
  DateTime ahora,
  Iterable<Map<String, Object?>> periodosVigentes,
) {
  DateTime? ultimaRevision;
  for (final Map<String, Object?> periodo in periodosVigentes) {
    final Object? valor = periodo['ultimaRevision'];
    if (valor is DateTime &&
        (ultimaRevision == null || valor.isAfter(ultimaRevision))) {
      ultimaRevision = valor;
    }
  }
  if (ultimaRevision == null) {
    return true; // Nunca se ha guardado nada: hay que descargar ya.
  }
  final Duration intervalo = enTemporadaDeEts(ahora, periodosVigentes)
      ? intervaloEnTemporada
      : intervaloFueraDeTemporada;
  return ahora.difference(ultimaRevision) >= intervalo - toleranciaDeArranque;
}
