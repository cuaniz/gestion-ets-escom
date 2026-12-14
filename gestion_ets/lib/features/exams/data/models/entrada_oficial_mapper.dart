import '../../../../core/local/seed/datos_semilla_escom.dart';
import '../../../../core/network/fechas_firestore.dart';
import '../../../../core/utils/corregir_mayusculas.dart';
import '../../domain/entities/examen.dart';
import 'examen_model.dart';

/// Convierte una entrada del **calendario oficial** (el JSON que guarda el
/// scraper `scraper_ets` en Firestore, ver `EntradaEts.aJson()`) en los
/// exámenes que maneja la app.
///
/// La página publica normalmente dos horarios por materia (matutino y
/// vespertino); la app representa cada uno como un [Examen] distinto, igual
/// que hacía con la oferta capturada a mano.
class EntradaOficialMapper {
  EntradaOficialMapper({
    Map<String, Map<int, List<String>>>? planes,
    Map<String, String>? nombresCarrera,
  })  : _indicePorCarrera = _indexar(planes ?? DatosSemillaEscom.planesEstudio),
        _nombresCarrera = nombresCarrera ??
            <String, String>{
              for (final c in DatosSemillaEscom.carreras) c.id: c.nombre,
            };

  /// carreraId → nombre normalizado de la materia → semestre.
  final Map<String, Map<String, int>> _indicePorCarrera;
  final Map<String, String> _nombresCarrera;

  /// Semestre de la materia según el plan de estudios de su carrera, o 0 si
  /// no aparece (p. ej. optativas, cuyo nombre lleva la variante tras `|`).
  int semestreDe(String materia, String carreraId) {
    final Map<String, int>? indice = _indicePorCarrera[carreraId];
    if (indice == null) {
      return 0;
    }
    for (final String candidato in <String>[materia, ...materia.split('|')]) {
      final int? semestre = indice[_normalizar(candidato)];
      if (semestre != null) {
        return semestre;
      }
    }
    return 0;
  }

  /// Exámenes de una entrada. Devuelve una lista vacía si la entrada no trae
  /// fecha (no se puede ubicar en el calendario).
  List<ExamenModel> examenesDe(
    Map<String, dynamic> entrada, {
    required String periodo,
  }) {
    final DateTime? dia = DateTime.tryParse(entrada['fecha'] as String? ?? '');
    if (dia == null) {
      return const <ExamenModel>[];
    }
    final String clave = entrada['clave'] as String? ?? '';
    final String materia =
        corregirMayusculas(entrada['materia'] as String? ?? '');
    final String carreraId = (entrada['carrera'] as String? ?? '').toLowerCase();
    final String salon = entrada['salon'] as String? ?? '';
    final String nota = _notaConEnlaces(
      entrada['nota'] as String? ?? '',
      (entrada['enlacesNota'] as List<dynamic>? ?? const <dynamic>[])
          .cast<String>(),
    );
    final List<Map<String, dynamic>> franjas =
        (entrada['franjas'] as List<dynamic>? ?? const <dynamic>[])
            .cast<Map<String, dynamic>>();
    final String horarioTexto = entrada['horarioTexto'] as String? ?? '';
    // Historial que guarda el scraper (F2.1); en Firestore la fecha es un
    // Timestamp.
    final List<CambioExamen> cambios = CambioExamen.listaDesde(
      entrada['cambios'],
      leerFecha: fechaDesdeFirestore,
    );

    ExamenModel crear(String id, int inicioMinutos, String indicaciones) {
      final DateTime fecha = DateTime(
        dia.year,
        dia.month,
        dia.day,
        inicioMinutos ~/ 60,
        inicioMinutos % 60,
      );
      return ExamenModel(
        id: id,
        unidadAprendizaje: materia,
        carreraId: carreraId,
        carreraNombre: _nombresCarrera[carreraId] ?? carreraId.toUpperCase(),
        semestre: semestreDe(materia, carreraId),
        fecha: fecha,
        turno: inicioMinutos < 14 * 60 ? Turno.matutino : Turno.vespertino,
        salonId: 'salon-${_slug(salon)}',
        salonNombre: salon,
        profesorEvaluador:
            corregirMayusculas(entrada['coordinador'] as String? ?? ''),
        tipoPeriodo: TipoPeriodoEts.desdeTexto(
          entrada['tipoPeriodo'] as String? ?? '',
        ),
        indicaciones: indicaciones,
        proyectoUrl: entrada['proyectoUrl'] as String? ?? '',
        guiaUrl: entrada['guiaUrl'] as String? ?? '',
        notaProfesor: nota,
        plan: entrada['plan'] as String? ?? '',
        periodo: periodo,
        coordinadorCorreo: entrada['correo'] as String? ?? '',
        salonAnterior: entrada['salonAnterior'] as String? ?? '',
        requiereProyecto: entrada['requiereProyecto'] as bool?,
        requiereCorreo: entrada['requiereCorreo'] as bool? ?? false,
        cambios: cambios,
      );
    }

    if (franjas.isEmpty) {
      // Horario no reconocido: se conserva el día y se muestra el texto
      // original para que el alumno no pierda la información.
      return <ExamenModel>[
        crear('$periodo-$clave-0', 0, 'Horario publicado: $horarioTexto'),
      ];
    }
    return <ExamenModel>[
      for (int i = 0; i < franjas.length; i++)
        crear(
          '$periodo-$clave-$i',
          (franjas[i]['inicio'] as num).toInt(),
          '',
        ),
    ];
  }

  /// Los enlaces de la nota no siempre aparecen como texto; se agregan al
  /// final para que el alumno pueda abrirlos.
  static String _notaConEnlaces(String nota, List<String> enlaces) {
    final List<String> faltantes = enlaces
        .where((String url) => !url.startsWith('mailto:') && !nota.contains(url))
        .toList();
    if (faltantes.isEmpty) {
      return nota;
    }
    return <String>[if (nota.isNotEmpty) nota, ...faltantes].join('\n');
  }

  static Map<String, Map<String, int>> _indexar(
    Map<String, Map<int, List<String>>> planes,
  ) {
    return <String, Map<String, int>>{
      for (final MapEntry<String, Map<int, List<String>>> carrera
          in planes.entries)
        carrera.key: <String, int>{
          for (final MapEntry<int, List<String>> semestre
              in carrera.value.entries)
            for (final String materia in semestre.value)
              _normalizar(materia): semestre.key,
        },
    };
  }

  /// Minúsculas, sin acentos ni signos y con espacios simples.
  static String _normalizar(String texto) {
    const String conAcento = 'áàäâéèëêíìïîóòöôúùüûñ';
    const String sinAcento = 'aaaaeeeeiiiioooouuuun';
    final StringBuffer salida = StringBuffer();
    for (final int codigo in texto.toLowerCase().runes) {
      final String letra = String.fromCharCode(codigo);
      final int i = conAcento.indexOf(letra);
      salida.write(i >= 0 ? sinAcento[i] : letra);
    }
    return salida
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _slug(String texto) => _normalizar(texto)
      .replaceAll(' ', '-')
      .replaceAll(RegExp(r'-+'), '-');
}
