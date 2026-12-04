import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/firestore_seguro.dart';
import '../../domain/entities/materia_oficial.dart';
import '../../domain/repositories/calendario_admin_repository.dart';
import '../datasources/calendario_firestore_datasource.dart'
    show coleccionExamenes, coleccionPeriodos;

/// Campos que escribe el administrador (el resto son del scraper).
const Set<String> camposDelAdministrador = <String>{
  'correcciones',
  'oculto',
  'corregidoEn',
  'corregidoPor',
};

/// Convierte un documento de `examenes` en [MateriaOficial].
MateriaOficial materiaDesdeDocumento(String id, Map<String, dynamic> datos) {
  Map<String, Object?> normalizar(Map<Object?, Object?> mapa) =>
      <String, Object?>{
        for (final MapEntry<Object?, Object?> e in mapa.entries)
          e.key.toString(): e.value is List
              ? <Object?>[
                  for (final Object? v in e.value! as List<Object?>)
                    v is Map ? normalizar(v) : v,
                ]
              : e.value,
      };

  final Object? correcciones = datos['correcciones'];
  return MateriaOficial(
    id: id,
    oficial: normalizar(<String, Object?>{
      for (final MapEntry<String, dynamic> e in datos.entries)
        if (!camposDelAdministrador.contains(e.key)) e.key: e.value,
    }),
    correcciones: correcciones is Map
        ? normalizar(correcciones)
        : const <String, Object?>{},
    oculto: datos['oculto'] == true,
  );
}

/// Ordena por fecha y, dentro del día, por nombre de materia.
List<MateriaOficial> ordenarMaterias(Iterable<MateriaOficial> materias) =>
    materias.toList()
      ..sort((MateriaOficial a, MateriaOficial b) {
        final int porFecha = a.fecha.compareTo(b.fecha);
        return porFecha != 0 ? porFecha : a.materia.compareTo(b.materia);
      });

/// Calendario del panel de administración, directo sobre Firestore.
class CalendarioAdminRepositoryImpl implements CalendarioAdminRepository {
  CalendarioAdminRepositoryImpl({
    FirebaseFirestore Function()? firestore,
    FirebaseAuth Function()? auth,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _auth = auth ?? (() => FirebaseAuth.instance);

  final FirebaseFirestore Function() _firestore;
  final FirebaseAuth Function() _auth;

  @override
  Future<List<MateriaOficial>> materiasVigentes() {
    return ejecutarEnFirestore(() async {
      final FirebaseFirestore db = _firestore();
      final QuerySnapshot<Map<String, dynamic>> vigentes = await db
          .collection(coleccionPeriodos)
          .where('vigente', isEqualTo: true)
          .get();
      final List<MateriaOficial> materias = <MateriaOficial>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> periodo
          in vigentes.docs) {
        final QuerySnapshot<Map<String, dynamic>> docs = await db
            .collection(coleccionExamenes)
            .where('periodoId', isEqualTo: periodo.id)
            .where('enPagina', isEqualTo: true)
            .get();
        materias.addAll(docs.docs.map(
          (QueryDocumentSnapshot<Map<String, dynamic>> d) =>
              materiaDesdeDocumento(d.id, d.data()),
        ));
      }
      return ordenarMaterias(materias);
    });
  }

  @override
  Future<void> guardarCorreccion(
    String id, {
    required Map<String, Object?> correcciones,
    required bool oculto,
  }) async {
    final String? uid = _auth().currentUser?.uid;
    if (uid == null) {
      throw const CredencialesFailure(
        'Inicia sesión con internet para guardar correcciones',
      );
    }
    await ejecutarEnFirestore(() {
      return _firestore().collection(coleccionExamenes).doc(id).update(
        <String, Object?>{
          'correcciones': correcciones,
          'oculto': oculto,
          'corregidoEn': FieldValue.serverTimestamp(),
          'corregidoPor': uid,
        },
      );
    });
  }
}
