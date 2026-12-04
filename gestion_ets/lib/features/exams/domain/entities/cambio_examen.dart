import 'dart:convert';

/// Un cambio del calendario oficial en un examen (F2.1): lo registra el
/// scraper cuando la página cambia la fecha, el horario, el salón o la nota.
class CambioExamen {
  const CambioExamen({
    required this.fecha,
    required this.campo,
    required this.antes,
    required this.despues,
  });

  /// Lee un cambio guardado (en Firestore la fecha es un `Timestamp`; en la
  /// copia local, texto ISO). [leerFecha] convierte la fecha.
  static CambioExamen? desdeMapa(
    Map<Object?, Object?> mapa, {
    DateTime? Function(Object? valor)? leerFecha,
  }) {
    final Object? crudo = mapa['fecha'];
    final DateTime? fecha = leerFecha != null
        ? leerFecha(crudo)
        : (crudo is String ? DateTime.tryParse(crudo) : null);
    final String campo = mapa['campo']?.toString() ?? '';
    if (fecha == null || campo.isEmpty) {
      return null;
    }
    return CambioExamen(
      fecha: fecha.toLocal(),
      campo: campo,
      antes: mapa['antes']?.toString() ?? '',
      despues: mapa['despues']?.toString() ?? '',
    );
  }

  /// Cuándo lo detectó el scraper.
  final DateTime fecha;

  /// `fecha`, `horarioTexto`, `salon` o `nota`.
  final String campo;
  final String antes;
  final String despues;

  /// Nombre del campo para mostrarlo.
  String get etiqueta => switch (campo) {
        'fecha' => 'Fecha',
        'horarioTexto' => 'Horario',
        'salon' => 'Salón',
        'nota' => 'Nota',
        _ => campo,
      };

  Map<String, String> toJson() => <String, String>{
        'fecha': fecha.toUtc().toIso8601String(),
        'campo': campo,
        'antes': antes,
        'despues': despues,
      };

  /// Lista de cambios en texto JSON (columna `cambios` de SQLite).
  static String listaAJson(List<CambioExamen> cambios) => cambios.isEmpty
      ? ''
      : jsonEncode(cambios.map((CambioExamen c) => c.toJson()).toList());

  static List<CambioExamen> listaDesdeJson(String? texto) {
    if (texto == null || texto.isEmpty) {
      return const <CambioExamen>[];
    }
    try {
      final Object? datos = jsonDecode(texto);
      return listaDesde(datos);
    } on FormatException {
      return const <CambioExamen>[];
    }
  }

  /// Convierte una lista cruda (de Firestore o de JSON) en cambios válidos.
  static List<CambioExamen> listaDesde(
    Object? datos, {
    DateTime? Function(Object? valor)? leerFecha,
  }) =>
      datos is! List
          ? const <CambioExamen>[]
          : datos
              .whereType<Map<Object?, Object?>>()
              .map((Map<Object?, Object?> c) =>
                  desdeMapa(c, leerFecha: leerFecha))
              .whereType<CambioExamen>()
              .toList();
}
