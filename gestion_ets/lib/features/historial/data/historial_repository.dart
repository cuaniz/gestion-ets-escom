import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/network/firestore_seguro.dart';
import '../../exams/data/datasources/calendario_firestore_datasource.dart';
import '../../exams/data/models/entrada_oficial_mapper.dart';
import '../../exams/domain/entities/examen.dart';

/// Calendarios de **cualquier periodo** (vigente o pasado), leídos de
/// Firestore. El scraper nunca borra exámenes, así que los periodos viejos
/// siguen ahí con sus materias.
abstract interface class HistorialRepository {
  /// Exámenes del periodo [periodoId] (p. ej. `2026-2-especial`) con las
  /// correcciones del administrador, sin los ocultos ni los que se retiraron
  /// de la página. Necesita internet.
  Future<List<Examen>> examenesDe(String periodoId);
}

class HistorialFirestoreRepository implements HistorialRepository {
  HistorialFirestoreRepository({
    FirebaseFirestore Function()? firestore,
    EntradaOficialMapper? mapper,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _mapper = mapper ?? EntradaOficialMapper();

  final FirebaseFirestore Function() _firestore;
  final EntradaOficialMapper _mapper;

  @override
  Future<List<Examen>> examenesDe(String periodoId) =>
      ejecutarEnFirestore(() async {
        final QuerySnapshot<Map<String, dynamic>> docs = await _firestore()
            .collection(coleccionExamenes)
            .where('periodoId', isEqualTo: periodoId)
            .where('enPagina', isEqualTo: true)
            .get();
        return examenesDelCalendario(
          <PeriodoDescargado>[
            PeriodoDescargado(
              id: periodoId,
              // Semestre (`2026-2`), igual que lo deduce `periodoDesdeMapa`.
              datos: <String, dynamic>{
                'periodo': periodoId.split('-').take(2).join('-'),
              },
              examenes: docs.docs
                  .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                      d.data())
                  .toList(),
            ),
          ],
          _mapper,
        );
      });
}
