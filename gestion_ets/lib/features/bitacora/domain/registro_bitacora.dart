/// Resultado de una ejecución del scraper (lo escribe `scraper_ets`).
enum ResultadoScraper {
  conCambios('Con cambios'),
  sinCambios('Sin cambios'),
  error('Error');

  const ResultadoScraper(this.etiqueta);

  final String etiqueta;

  static ResultadoScraper desdeNombre(String? nombre) =>
      ResultadoScraper.values.firstWhere(
        (ResultadoScraper r) => r.name == nombre,
        orElse: () => ResultadoScraper.error,
      );
}

/// Una ejecución del scraper: fecha, materias leídas y errores.
class RegistroBitacora {
  const RegistroBitacora({
    required this.id,
    required this.fecha,
    required this.resultado,
    this.origen = '',
    this.periodoId = '',
    this.materiasLeidas = 0,
    this.nuevas = 0,
    this.modificadas = 0,
    this.retiradas = 0,
    this.detalleModificadas = const <String>[],
    this.advertencias = const <String>[],
    this.error = '',
    this.duracion = Duration.zero,
  });

  final String id;
  final DateTime fecha;
  final ResultadoScraper resultado;

  /// `programada` (GitHub Actions) o `manual`.
  final String origen;
  final String periodoId;
  final int materiasLeidas;
  final int nuevas;
  final int modificadas;
  final int retiradas;
  final List<String> detalleModificadas;
  final List<String> advertencias;
  final String error;
  final Duration duracion;

  bool get fallo => resultado == ResultadoScraper.error;

  /// Una línea, p. ej. `173 materias · 2 nuevas · 1 modificada`.
  String get resumen {
    if (fallo) {
      return error.isEmpty ? 'Falló sin detalle' : error;
    }
    final List<String> partes = <String>[
      '$materiasLeidas materias',
      if (nuevas > 0) '$nuevas ${nuevas == 1 ? 'nueva' : 'nuevas'}',
      if (modificadas > 0)
        '$modificadas ${modificadas == 1 ? 'modificada' : 'modificadas'}',
      if (retiradas > 0) '$retiradas ${retiradas == 1 ? 'retirada' : 'retiradas'}',
    ];
    return partes.join(' · ');
  }
}

/// Últimas ejecuciones del scraper (solo las pueden leer administradores).
abstract interface class BitacoraRepository {
  /// Las [limite] ejecuciones más recientes, de la más nueva a la más vieja.
  Future<List<RegistroBitacora>> recientes({int limite = 30});
}
