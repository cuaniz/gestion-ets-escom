import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/fechas_firestore.dart';
import '../../../core/network/firestore_seguro.dart';
import '../../exams/domain/entities/examen.dart' show TipoPeriodoEts;
import '../domain/entities/periodo_ets.dart';
import '../domain/repositories/periodos_repository.dart';

const String coleccionPeriodos = 'periodos';

PeriodoEts periodoDesdeMapa(String id, Map<String, dynamic> d) {
  final String periodo = d['periodo'] as String? ?? id.split('-').take(2).join('-');
  return PeriodoEts(
    periodo: periodo,
    tipoPeriodo: TipoPeriodoEts.desdeTexto(
      d['tipoPeriodo'] as String? ?? id.split('-').last,
    ),
    titulo: d['titulo'] as String? ?? '',
    vigente: d['vigente'] == true,
    totalMaterias: (d['totalMaterias'] as num?)?.toInt() ?? 0,
    primerExamen: fechaDesdeFirestore(d['primerExamen']),
    ultimoExamen: fechaDesdeFirestore(d['ultimoExamen']),
    ultimaRevision: fechaDesdeFirestore(d['ultimaRevision']),
    inscripcionInicio: fechaDesdeFirestore(d['inscripcionInicio']),
    inscripcionFin: fechaDesdeFirestore(d['inscripcionFin']),
    aplicacionInicio: fechaDesdeFirestore(d['aplicacionInicio']),
    aplicacionFin: fechaDesdeFirestore(d['aplicacionFin']),
  );
}

/// Campos que escribe el administrador. Al crear un periodo nuevo se agregan
/// también los datos básicos (el scraper los completará cuando la página lo
/// publique).
Map<String, Object?> camposDelAdministrador(PeriodoEts p, {required bool nuevo}) =>
    <String, Object?>{
      'periodo': p.periodo,
      'tipoPeriodo': p.tipoPeriodo.name,
      'inscripcionInicio': diaIso(p.inscripcionInicio),
      'inscripcionFin': diaIso(p.inscripcionFin),
      'aplicacionInicio': diaIso(p.aplicacionInicio),
      'aplicacionFin': diaIso(p.aplicacionFin),
      if (nuevo) ...<String, Object?>{
        'titulo': p.titulo.isEmpty ? p.nombre : p.titulo,
        'vigente': false,
        'totalMaterias': 0,
      },
    };

class PeriodosRepositoryImpl implements PeriodosRepository {
  PeriodosRepositoryImpl({FirebaseFirestore Function()? firestore})
      : _firestore = firestore ?? (() => FirebaseFirestore.instance);

  final FirebaseFirestore Function() _firestore;

  CollectionReference<Map<String, dynamic>> get _coleccion =>
      _firestore().collection(coleccionPeriodos);

  @override
  Future<List<PeriodoEts>> listar() => ejecutarEnFirestore(() async {
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion.get();
        return docs.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                periodoDesdeMapa(d.id, d.data()))
            .toList()
          ..sort((PeriodoEts a, PeriodoEts b) => b.id.compareTo(a.id));
      });

  @override
  Future<void> guardar(PeriodoEts periodo) async {
    final String? error = validarFechasPeriodo(periodo);
    if (error != null) {
      throw ValidacionFailure(error);
    }
    await ejecutarEnFirestore(() async {
      final DocumentReference<Map<String, dynamic>> ref =
          _coleccion.doc(periodo.id);
      final bool existe = (await ref.get()).exists;
      await ref.set(
        camposDelAdministrador(periodo, nuevo: !existe),
        SetOptions(merge: true),
      );
    });
  }

  @override
  Future<void> eliminar(PeriodoEts periodo) async {
    if (periodo.tieneExamenes) {
      throw const ValidacionFailure(
        'Este periodo ya tiene exámenes de la página oficial; no se puede '
        'borrar (se conserva para el historial).',
      );
    }
    await ejecutarEnFirestore(() => _coleccion.doc(periodo.id).delete());
  }
}
