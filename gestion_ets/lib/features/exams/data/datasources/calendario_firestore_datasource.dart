import 'dart:async' as async;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/data/datasources/firebase_auth_remote_datasource.dart'
    show traducirErrorFirebase;
import '../models/entrada_oficial_mapper.dart';
import '../models/examen_model.dart';

/// Colecciones que llena el scraper (`scraper_ets/lib/src/sincronizador.dart`).
const String coleccionPeriodos = 'periodos';
const String coleccionExamenes = 'examenes';

/// De dónde se descarga el **calendario oficial** de ETS.
abstract interface class CalendarioOficialDataSource {
  /// Exámenes de los periodos vigentes. Lanza una excepción (y no devuelve
  /// una lista vacía) si no se pudo leer: así la caché local no se borra.
  Future<List<ExamenModel>> obtenerExamenes();
}

/// Un periodo vigente con los documentos de sus exámenes, tal como vienen de
/// Firestore.
class PeriodoDescargado {
  const PeriodoDescargado({
    required this.id,
    required this.datos,
    required this.examenes,
  });

  /// Id del documento, p. ej. `2026-2-especial`.
  final String id;
  final Map<String, dynamic> datos;
  final List<Map<String, dynamic>> examenes;
}

/// Convierte lo descargado en exámenes de la app.
///
/// - Ignora las materias que ya no están en la página (`enPagina: false`) y
///   las que ocultó el administrador (`oculto: true`).
/// - Aplica las **correcciones del administrador** (campo `correcciones`,
///   que el scraper nunca sobrescribe) encima de los datos oficiales.
List<ExamenModel> examenesDelCalendario(
  List<PeriodoDescargado> periodos,
  EntradaOficialMapper mapper,
) {
  final List<ExamenModel> examenes = <ExamenModel>[];
  for (final PeriodoDescargado periodo in periodos) {
    final String semestre = periodo.datos['periodo'] as String? ?? periodo.id;
    for (final Map<String, dynamic> documento in periodo.examenes) {
      if (documento['enPagina'] == false || documento['oculto'] == true) {
        continue;
      }
      final Object? correcciones = documento['correcciones'];
      final Map<String, dynamic> entrada = <String, dynamic>{
        ...documento,
        if (correcciones is Map) ...Map<String, dynamic>.from(correcciones),
      };
      // Los mapas anidados pueden llegar como Map<Object?, Object?>.
      final Object? franjas = entrada['franjas'];
      if (franjas is List) {
        entrada['franjas'] = <Map<String, dynamic>>[
          for (final Object? f in franjas)
            if (f is Map) Map<String, dynamic>.from(f),
        ];
      }
      examenes.addAll(mapper.examenesDe(entrada, periodo: semestre));
    }
  }
  examenes.sort((ExamenModel a, ExamenModel b) => a.fecha.compareTo(b.fecha));
  return examenes;
}

/// Lee el calendario oficial desde **Cloud Firestore** (lectura pública,
/// según `firestore.rules`).
class CalendarioFirestoreDataSource implements CalendarioOficialDataSource {
  CalendarioFirestoreDataSource({
    FirebaseFirestore Function()? firestore,
    EntradaOficialMapper? mapper,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _mapper = mapper ?? EntradaOficialMapper();

  final FirebaseFirestore Function() _firestore;
  final EntradaOficialMapper _mapper;

  static const Duration _limite = Duration(seconds: 20);

  /// Siempre del servidor: si se leyera de la caché de Firestore sin
  /// conexión podría venir vacía y borrar el calendario guardado en SQLite.
  static const GetOptions _delServidor = GetOptions(source: Source.server);

  @override
  Future<List<ExamenModel>> obtenerExamenes() async {
    try {
      final FirebaseFirestore db = _firestore();
      final QuerySnapshot<Map<String, dynamic>> vigentes = await db
          .collection(coleccionPeriodos)
          .where('vigente', isEqualTo: true)
          .get(_delServidor)
          .timeout(_limite);
      if (vigentes.docs.isEmpty) {
        throw const NotFoundException(
          'Todavía no hay un calendario de ETS publicado',
        );
      }

      final List<PeriodoDescargado> periodos = <PeriodoDescargado>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> periodo
          in vigentes.docs) {
        final QuerySnapshot<Map<String, dynamic>> examenes = await db
            .collection(coleccionExamenes)
            .where('periodoId', isEqualTo: periodo.id)
            .where('enPagina', isEqualTo: true)
            .get(_delServidor)
            .timeout(_limite);
        periodos.add(PeriodoDescargado(
          id: periodo.id,
          datos: periodo.data(),
          examenes: examenes.docs
              .map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.data())
              .toList(),
        ));
      }

      final List<ExamenModel> resultado =
          examenesDelCalendario(periodos, _mapper);
      if (resultado.isEmpty) {
        throw const NotFoundException(
          'El calendario de ETS publicado no tiene exámenes',
        );
      }
      return resultado;
    } on FirebaseException catch (error) {
      throw traducirErrorFirebase(error.code);
    } on async.TimeoutException {
      throw const TimeoutException();
    }
  }
}
