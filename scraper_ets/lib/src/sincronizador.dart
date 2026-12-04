/// Lleva el calendario oficial a Firestore.
///
/// ## Cómo quedan los datos
///
/// - `periodos/{periodoId}` (p. ej. `2026-2-especial`): título, periodo,
///   tipo, `vigente`, `primerExamen`, `ultimoExamen`, `totalMaterias`,
///   `ultimaRevision` (última descarga correcta) y `ultimoCambio`. Solo se
///   tocan estos campos: lo que agregue el administrador (fechas de
///   inscripción, etc.) se conserva.
/// - `examenes/{periodoId}__{clave}`: los campos de `EntradaEts.aJson()` más
///   `periodoId`, `periodo`, `enPagina`, `vistaPorPrimeraVez` y
///   `actualizadoEn`. Las correcciones del administrador irán en otros campos
///   (p. ej. `correcciones`) que el scraper nunca sobrescribe.
/// - `cambios` (en el mismo examen): historial de cambios de fecha, horario,
///   salón y nota, `{fecha, campo, antes, despues}`, los últimos 20 (F2.1).
/// - `bitacora_scraper/{fecha}`: un registro por cada descarga.
///
/// ## Reglas de seguridad de los datos
///
/// - Si la descarga o el parseo fallan, **no se escribe nada** del
///   calendario: solo se registra el error en la bitácora.
/// - Nunca se borran exámenes. Si una materia desaparece de la página queda
///   con `enPagina: false` (sirve para el historial).
/// - Si en el mismo periodo la página trae de repente menos de la mitad de
///   materias que antes, se considera una falla y no se aplica nada.
/// - Solo se escriben los documentos que cambiaron.
library;

import 'firestore/almacen_calendario.dart';
import 'frecuencia.dart';
import 'modelos.dart';
import 'parser_calendario.dart';

/// Colecciones de Firestore (las mismas que protege `firestore.rules`).
const String coleccionPeriodos = 'periodos';
const String coleccionExamenes = 'examenes';
const String coleccionBitacora = 'bitacora_scraper';

/// Si la página trae menos de esta fracción de las materias que había en el
/// mismo periodo, se descarta la ejecución.
const double fraccionMinimaDeMaterias = 0.5;

/// Máximo de elementos que se guardan en las listas de la bitácora.
const int maximoDetallesEnBitacora = 50;

/// Campos que se guardan en el **historial de cambios** de cada examen
/// (F2.1), con el nombre que se muestra en la app.
const Map<String, String> camposConHistorial = <String, String>{
  'fecha': 'Fecha',
  'horarioTexto': 'Horario',
  'salon': 'Salón',
  'nota': 'Nota',
};

/// Máximo de cambios que se guardan por examen (los más recientes).
const int maximoCambiosPorExamen = 20;

/// Agrega al historial de un examen los [campos] que cambiaron entre
/// [anterior] y [nuevo]. Cada cambio es `{fecha, campo, antes, despues}`.
/// Devuelve `null` si ninguno de esos campos lleva historial.
List<Map<String, Object?>>? historialConCambios({
  required Map<String, Object?> anterior,
  required Map<String, Object?> nuevo,
  required Iterable<String> campos,
  required DateTime ahora,
}) {
  final List<Map<String, Object?>> nuevos = <Map<String, Object?>>[
    for (final String campo in campos)
      if (camposConHistorial.containsKey(campo))
        <String, Object?>{
          'fecha': ahora,
          'campo': campo,
          'antes': anterior[campo]?.toString() ?? '',
          'despues': nuevo[campo]?.toString() ?? '',
        },
  ];
  if (nuevos.isEmpty) {
    return null;
  }
  final Object? previos = anterior['cambios'];
  final List<Map<String, Object?>> todos = <Map<String, Object?>>[
    if (previos is List)
      for (final Object? c in previos)
        if (c is Map) c.cast<String, Object?>(),
    ...nuevos,
  ];
  return todos.length <= maximoCambiosPorExamen
      ? todos
      : todos.sublist(todos.length - maximoCambiosPorExamen);
}

/// Campos que escribe el scraper en cada examen (además de los de
/// `EntradaEts.aJson()`).
const List<String> camposDeControl = <String>[
  'periodoId',
  'periodo',
  'enPagina',
];

enum ResultadoEjecucion {
  /// Se guardaron materias nuevas, cambios o retiros.
  conCambios,

  /// La página no cambió desde la última revisión.
  sinCambios,

  /// No se descargó porque no tocaba (ver `frecuencia.dart`). No se registra
  /// en la bitácora.
  omitida,

  /// Falló la descarga, el parseo o una validación. No se tocó el calendario.
  error,
}

/// Lo que pasó en una ejecución; es lo que se guarda en la bitácora.
class ResumenEjecucion {
  ResumenEjecucion({
    required this.fecha,
    required this.origen,
    this.resultado = ResultadoEjecucion.sinCambios,
    this.periodoId = '',
    this.titulo = '',
    this.materiasLeidas = 0,
    this.error = '',
  });

  final DateTime fecha;

  /// `programada` (cron de GitHub Actions) o `manual`.
  final String origen;

  ResultadoEjecucion resultado;
  String periodoId;
  String titulo;
  int materiasLeidas;
  String error;
  final List<String> nuevas = <String>[];
  final List<String> modificadas = <String>[];
  final List<String> retiradas = <String>[];
  final List<String> advertencias = <String>[];
  Duration duracion = Duration.zero;

  /// Id del documento en la bitácora: la fecha en UTC, así se ordenan solas.
  String get idBitacora =>
      fecha.toUtc().toIso8601String().split('.').first.replaceAll(':', '-');

  Map<String, Object?> aBitacora() => <String, Object?>{
        'fecha': fecha,
        'origen': origen,
        'resultado': resultado.name,
        'periodoId': periodoId,
        'titulo': titulo,
        'materiasLeidas': materiasLeidas,
        'nuevas': nuevas.length,
        'modificadas': modificadas.length,
        'retiradas': retiradas.length,
        'detalleNuevas': _recortar(nuevas),
        'detalleModificadas': _recortar(modificadas),
        'detalleRetiradas': _recortar(retiradas),
        'advertencias': _recortar(advertencias),
        'error': error,
        'duracionMs': duracion.inMilliseconds,
      };

  static List<String> _recortar(List<String> lista) =>
      lista.take(maximoDetallesEnBitacora).toList();

  @override
  String toString() {
    final StringBuffer texto = StringBuffer()
      ..writeln('Resultado: ${resultado.name}')
      ..writeln('Periodo: $periodoId ($titulo)')
      ..writeln('Materias leídas: $materiasLeidas')
      ..writeln('Nuevas: ${nuevas.length}, modificadas: ${modificadas.length}, '
          'retiradas: ${retiradas.length}');
    for (final String m in modificadas.take(20)) {
      texto.writeln('  cambió $m');
    }
    for (final String a in advertencias) {
      texto.writeln('  advertencia: $a');
    }
    if (error.isNotEmpty) {
      texto.writeln('Error: $error');
    }
    return texto.toString();
  }
}

/// Id del periodo en Firestore, p. ej. `2026-2-especial`.
String idPeriodo(ResultadoParseo resultado) =>
    '${resultado.periodo}-${resultado.tipoPeriodo.name}';

/// Id del examen en Firestore. Se usa `__` como separador porque la clave
/// solo tiene letras, números y guiones sencillos.
String idExamen(String periodoId, String clave) => '${periodoId}__$clave';

class Sincronizador {
  Sincronizador({
    required AlmacenCalendario almacen,
    required Future<String> Function() descargarPagina,
    DateTime Function()? reloj,
  })  : _almacen = almacen,
        _descargarPagina = descargarPagina,
        _reloj = reloj ?? DateTime.now;

  final AlmacenCalendario _almacen;
  final Future<String> Function() _descargarPagina;
  final DateTime Function() _reloj;

  /// Descarga la página y guarda los cambios.
  ///
  /// Con [forzar] se ignora la frecuencia (ejecución manual).
  Future<ResumenEjecucion> ejecutar({
    bool forzar = false,
    String origen = 'programada',
  }) async {
    final DateTime inicio = _reloj();
    final ResumenEjecucion resumen =
        ResumenEjecucion(fecha: inicio, origen: origen);

    final Map<String, Map<String, Object?>> vigentes =
        await _almacen.consultar(coleccionPeriodos, 'vigente', true);
    if (!forzar && !debeEjecutarse(inicio, vigentes.values)) {
      resumen.resultado = ResultadoEjecucion.omitida;
      return resumen;
    }

    try {
      final ResultadoParseo pagina =
          parsearCalendario(await _descargarPagina());
      resumen
        ..titulo = pagina.titulo
        ..materiasLeidas = pagina.entradas.length
        ..advertencias.addAll(pagina.advertencias);
      if (pagina.periodo.isEmpty) {
        throw FormatoNoReconocido(
          'No se encontró el semestre en el encabezado "${pagina.titulo}".',
        );
      }
      resumen.periodoId = idPeriodo(pagina);

      final List<Escritura> escrituras =
          await _prepararEscrituras(pagina, vigentes, resumen, inicio);
      await _almacen.escribir(escrituras);
      resumen.resultado = resumen.nuevas.isEmpty &&
              resumen.modificadas.isEmpty &&
              resumen.retiradas.isEmpty
          ? ResultadoEjecucion.sinCambios
          : ResultadoEjecucion.conCambios;
    } on Exception catch (error) {
      // Cualquier falla (sin internet, página caída, formato distinto o
      // error al guardar) se registra y el calendario se queda como estaba.
      resumen
        ..resultado = ResultadoEjecucion.error
        ..error = error.toString();
    }

    resumen.duracion = _reloj().difference(inicio);
    await _almacen.escribir(<Escritura>[
      Escritura(
        coleccion: coleccionBitacora,
        id: resumen.idBitacora,
        datos: resumen.aBitacora(),
      ),
    ]);
    return resumen;
  }

  Future<List<Escritura>> _prepararEscrituras(
    ResultadoParseo pagina,
    Map<String, Map<String, Object?>> vigentes,
    ResumenEjecucion resumen,
    DateTime ahora,
  ) async {
    final String periodoId = idPeriodo(pagina);
    final Map<String, Map<String, Object?>> guardados =
        await _almacen.consultar(coleccionExamenes, 'periodoId', periodoId);

    final int antes =
        guardados.values.where((d) => d['enPagina'] == true).length;
    if (pagina.entradas.length < antes * fraccionMinimaDeMaterias) {
      throw FormatoNoReconocido(
        'La página trae ${pagina.entradas.length} materias y antes había '
        '$antes en el periodo $periodoId; parece una falla, no se aplica.',
      );
    }

    final List<Escritura> escrituras = <Escritura>[];
    final Set<String> idsEnPagina = <String>{};

    for (final EntradaEts entrada in _conClavesUnicas(pagina.entradas)) {
      final String id = idExamen(periodoId, entrada.clave);
      idsEnPagina.add(id);
      final Map<String, Object?> oficial = <String, Object?>{
        ...entrada.aJson(),
        'periodoId': periodoId,
        'periodo': pagina.periodo,
        'enPagina': true,
      };
      final Map<String, Object?>? anterior = guardados[id];
      final String nombre = '${entrada.materia} (${entrada.carrera})';

      if (anterior == null) {
        resumen.nuevas.add(nombre);
        escrituras.add(Escritura(
          coleccion: coleccionExamenes,
          id: id,
          datos: <String, Object?>{
            ...oficial,
            'vistaPorPrimeraVez': ahora,
            'actualizadoEn': ahora,
          },
          soloEstosCampos: true,
        ));
        continue;
      }

      final List<String> cambios = <String>[
        for (final MapEntry<String, Object?> campo in oficial.entries)
          if (!_iguales(campo.value, anterior[campo.key])) campo.key,
      ];
      if (cambios.isNotEmpty) {
        resumen.modificadas.add('$nombre: ${cambios.join(', ')}');
        final List<Map<String, Object?>>? historial = historialConCambios(
          anterior: anterior,
          nuevo: oficial,
          campos: cambios,
          ahora: ahora,
        );
        escrituras.add(Escritura(
          coleccion: coleccionExamenes,
          id: id,
          datos: <String, Object?>{
            ...oficial,
            'actualizadoEn': ahora,
            if (historial != null) 'cambios': historial,
          },
          soloEstosCampos: true,
        ));
      }
    }

    for (final MapEntry<String, Map<String, Object?>> guardado
        in guardados.entries) {
      if (guardado.value['enPagina'] == true &&
          !idsEnPagina.contains(guardado.key)) {
        resumen.retiradas.add(
          '${guardado.value['materia']} (${guardado.value['carrera']})',
        );
        escrituras.add(Escritura(
          coleccion: coleccionExamenes,
          id: guardado.key,
          datos: <String, Object?>{'enPagina': false, 'actualizadoEn': ahora},
          soloEstosCampos: true,
        ));
      }
    }

    // Otros periodos dejan de ser vigentes cuando la página publica uno nuevo.
    for (final String otro in vigentes.keys.where((k) => k != periodoId)) {
      escrituras.add(Escritura(
        coleccion: coleccionPeriodos,
        id: otro,
        datos: const <String, Object?>{'vigente': false},
        soloEstosCampos: true,
      ));
    }

    final bool huboCambios = escrituras.isNotEmpty;
    final List<DateTime> fechas = pagina.entradas
        .map((EntradaEts e) => e.fecha)
        .whereType<DateTime>()
        .toList()
      ..sort();
    // El periodo va al final: si algo de lo anterior falla al guardarse,
    // `ultimaRevision` no avanza y la siguiente ejecución lo reintenta.
    escrituras.add(Escritura(
      coleccion: coleccionPeriodos,
      id: periodoId,
      datos: <String, Object?>{
        'titulo': pagina.titulo,
        'periodo': pagina.periodo,
        'tipoPeriodo': pagina.tipoPeriodo.name,
        'fuente': urlCalendarioOficial.toString(),
        'vigente': true,
        'totalMaterias': idsEnPagina.length,
        'primerExamen': fechas.isEmpty ? null : _dia(fechas.first),
        'ultimoExamen': fechas.isEmpty ? null : _dia(fechas.last),
        'ultimaRevision': ahora,
        if (huboCambios || !vigentes.containsKey(periodoId))
          'ultimoCambio': ahora,
      },
      soloEstosCampos: true,
    ));
    return escrituras;
  }

  /// Si dos materias tuvieran la misma clave, la segunda se guarda con
  /// `-2`, la tercera con `-3`, etc., para no perder ninguna.
  static Iterable<EntradaEts> _conClavesUnicas(List<EntradaEts> entradas) {
    final Map<String, int> vistas = <String, int>{};
    return entradas.map((EntradaEts e) {
      final int veces =
          vistas.update(e.clave, (int n) => n + 1, ifAbsent: () => 1);
      return veces == 1 ? e : _conClave(e, '${e.clave}-$veces');
    });
  }

  static EntradaEts _conClave(EntradaEts e, String clave) => EntradaEts(
        clave: clave,
        materia: e.materia,
        carrera: e.carrera,
        plan: e.plan,
        tipoPeriodo: e.tipoPeriodo,
        fecha: e.fecha,
        franjas: e.franjas,
        horarioTexto: e.horarioTexto,
        coordinador: e.coordinador,
        correo: e.correo,
        salonTexto: e.salonTexto,
        salon: e.salon,
        salonAnterior: e.salonAnterior,
        proyectoUrl: e.proyectoUrl,
        guiaUrl: e.guiaUrl,
        nota: e.nota,
        enlacesNota: e.enlacesNota,
        requiereProyecto: e.requiereProyecto,
        requiereCorreo: e.requiereCorreo,
      );

  static String _dia(DateTime f) => EntradaEts.fechaIso(f);

  /// Compara valores leídos de Firestore con los nuevos (listas y mapas
  /// elemento por elemento).
  static bool _iguales(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) {
        return false;
      }
      for (int i = 0; i < a.length; i++) {
        if (!_iguales(a[i], b[i])) {
          return false;
        }
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) {
        return false;
      }
      return a.keys
          .every((Object? k) => b.containsKey(k) && _iguales(a[k], b[k]));
    }
    return a == b;
  }
}
