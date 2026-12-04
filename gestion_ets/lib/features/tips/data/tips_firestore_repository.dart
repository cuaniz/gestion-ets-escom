import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/fechas_firestore.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/tip.dart';

const String coleccionTips = 'tips';

/// Convierte un documento de `tips/{id}` en [Tip].
Tip tipDesdeMapa(String id, Map<String, dynamic> d) => Tip(
      id: id,
      materiaClave: d['materiaClave'] as String? ?? '',
      materia: d['materia'] as String? ?? '',
      texto: d['texto'] as String? ?? '',
      autor: d['autor'] as String? ?? '',
      // Recién publicado, la hora del servidor todavía no llega.
      creadoEn: fechaDesdeFirestore(d['creadoEn']) ?? DateTime.now(),
      votantes: _textos(d['votantes']),
      reportantes: _textos(d['reportantes']),
      oculto: d['oculto'] == true,
      revisado: d['revisado'] == true,
    );

List<String> _textos(Object? valor) => <String>[
      for (final Object? v in (valor as List<Object?>?) ?? const <Object?>[])
        if (v is String) v,
    ];

/// Tips en la colección `tips` de Firestore. Las reglas de
/// `firestore.rules` revisan que cada cuenta solo agregue o quite **su**
/// voto, reporte una sola vez y que el ocultamiento por reportes sea
/// correcto.
class TipsFirestoreRepository implements TipsRepository {
  TipsFirestoreRepository({
    FirebaseFirestore Function()? firestore,
    FirebaseAuth Function()? auth,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _auth = auth ?? (() => FirebaseAuth.instance);

  final FirebaseFirestore Function() _firestore;
  final FirebaseAuth Function() _auth;

  CollectionReference<Map<String, dynamic>> get _coleccion =>
      _firestore().collection(coleccionTips);

  @override
  String? get uidActual => _auth().currentUser?.uid;

  String _uidObligatorio() {
    final String? uid = uidActual;
    if (uid == null) {
      throw const CredencialesFailure(
          'Inicia sesión con internet para participar en los tips');
    }
    return uid;
  }

  List<Tip> _convertir(QuerySnapshot<Map<String, dynamic>> docs) => <Tip>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in docs.docs)
          tipDesdeMapa(d.id, d.data()),
      ];

  @override
  Future<List<Tip>> tipsDeMateria(String materiaClave) =>
      ejecutarEnFirestore(() async {
        // El filtro `oculto == false` es obligatorio: las reglas no dejan
        // leer tips ocultos a los alumnos. Se ordena aquí para no necesitar
        // un índice compuesto.
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion
            .where('materiaClave', isEqualTo: materiaClave)
            .where('oculto', isEqualTo: false)
            .get();
        return ordenarTips(_convertir(docs));
      });

  @override
  Future<void> publicar({required String materia, required String texto}) {
    final String? error = validarTextoTip(texto);
    if (error != null) {
      throw ValidacionFailure(error);
    }
    final String uid = _uidObligatorio();
    return ejecutarEnFirestore(() => _coleccion.add(<String, Object?>{
          'materiaClave': claveMateria(materia),
          'materia': materia.trim(),
          'texto': texto.trim(),
          'autor': uid,
          'creadoEn': FieldValue.serverTimestamp(),
          'votantes': <String>[],
          'reportantes': <String>[],
          'oculto': false,
          'revisado': false,
        }));
  }

  @override
  Future<void> alternarUtil(Tip tip) {
    final String uid = _uidObligatorio();
    return ejecutarEnFirestore(() => _coleccion.doc(tip.id).update(
          <String, Object?>{
            'votantes': tip.votadoPor(uid)
                ? FieldValue.arrayRemove(<String>[uid])
                : FieldValue.arrayUnion(<String>[uid]),
          },
        ));
  }

  @override
  Future<void> reportar(Tip tip) {
    final String uid = _uidObligatorio();
    return ejecutarEnFirestore(() => _firestore().runTransaction(
          (Transaction t) async {
            // Se lee el estado actual para calcular si se oculta con los
            // reportes que ya tenga en ese momento.
            final DocumentReference<Map<String, dynamic>> ref =
                _coleccion.doc(tip.id);
            final Map<String, dynamic>? datos = (await t.get(ref)).data();
            if (datos == null) {
              throw const NotFoundFailure('Este tip ya no existe');
            }
            final Tip actual = tipDesdeMapa(tip.id, datos);
            if (actual.reportadoPor(uid)) {
              return;
            }
            t.update(ref, <String, Object?>{
              'reportantes': <String>[...actual.reportantes, uid],
              'oculto': ocultoTrasReporte(
                ocultoAntes: actual.oculto,
                revisado: actual.revisado,
                reportes: actual.reportes + 1,
              ),
            });
          },
        ));
  }

  @override
  Future<void> eliminar(String id) =>
      ejecutarEnFirestore(() => _coleccion.doc(id).delete());

  @override
  Future<List<Tip>> reportados() => ejecutarEnFirestore(() async {
        // Son pocos tips: se leen todos y se filtran aquí (el administrador
        // puede leer también los ocultos).
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion.get();
        return ordenarParaModerar(
          _convertir(docs).where((Tip t) => t.reportes > 0),
        );
      });

  @override
  Future<void> moderar(String id, {required bool oculto}) =>
      ejecutarEnFirestore(() => _coleccion.doc(id).update(<String, Object?>{
            'oculto': oculto,
            'revisado': true,
          }));
}
