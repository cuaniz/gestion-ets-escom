import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/fechas_firestore.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/grupo_estudio.dart';

const String coleccionGrupos = 'grupos';

/// Ruta del documento con el enlace de un grupo. Está aparte porque
/// Firestore no permite esconder un solo campo: los invitados pueden leer el
/// grupo, pero este documento solo las cuentas con sesión.
String rutaEnlaceGrupo(String grupoId) => '$coleccionGrupos/$grupoId/privado/enlace';

/// Convierte un documento de `grupos/{id}` en [GrupoEstudio].
GrupoEstudio grupoDesdeMapa(String id, Map<String, dynamic> d) => GrupoEstudio(
      id: id,
      materiaClave: d['materiaClave'] as String? ?? '',
      materia: d['materia'] as String? ?? '',
      periodo: d['periodo'] as String? ?? '',
      nombre: d['nombre'] as String? ?? '',
      descripcion: d['descripcion'] as String? ?? '',
      plataforma: PlataformaGrupo.desdeNombre(d['plataforma'] as String?),
      autor: d['autor'] as String? ?? '',
      // Recién creado, la hora del servidor todavía no llega.
      creadoEn: fechaDesdeFirestore(d['creadoEn']) ?? DateTime.now(),
      miembros: _textos(d['miembros']),
      reportantes: _textos(d['reportantes']),
      oculto: d['oculto'] == true,
      revisado: d['revisado'] == true,
    );

List<String> _textos(Object? valor) => <String>[
      for (final Object? v in (valor as List<Object?>?) ?? const <Object?>[])
        if (v is String) v,
    ];

/// Grupos de estudio en Firestore. Las reglas de `firestore.rules` revisan
/// que cada cuenta solo se agregue o se quite a sí misma, reporte una vez y
/// que el enlace sea de WhatsApp, Telegram o Discord.
class GruposFirestoreRepository implements GruposRepository {
  GruposFirestoreRepository({
    FirebaseFirestore Function()? firestore,
    FirebaseAuth Function()? auth,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _auth = auth ?? (() => FirebaseAuth.instance);

  final FirebaseFirestore Function() _firestore;
  final FirebaseAuth Function() _auth;

  CollectionReference<Map<String, dynamic>> get _coleccion =>
      _firestore().collection(coleccionGrupos);

  @override
  String? get uidActual => _auth().currentUser?.uid;

  String _uidObligatorio() {
    final String? uid = uidActual;
    if (uid == null) {
      throw const CredencialesFailure(
          'Inicia sesión con internet para usar los grupos de estudio');
    }
    return uid;
  }

  List<GrupoEstudio> _convertir(QuerySnapshot<Map<String, dynamic>> docs) =>
      <GrupoEstudio>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in docs.docs)
          grupoDesdeMapa(d.id, d.data()),
      ];

  @override
  Future<List<GrupoEstudio>> gruposDe({
    required String materiaClave,
    required String periodo,
  }) =>
      ejecutarEnFirestore(() async {
        // `oculto == false` es obligatorio para las reglas. Solo filtros de
        // igualdad: no hace falta un índice compuesto.
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion
            .where('materiaClave', isEqualTo: materiaClave)
            .where('periodo', isEqualTo: periodo)
            .where('oculto', isEqualTo: false)
            .get();
        return ordenarGrupos(_convertir(docs));
      });

  @override
  Future<void> crear({
    required String materia,
    required String periodo,
    required String nombre,
    required String descripcion,
    required String enlace,
  }) {
    final String? error =
        validarGrupo(nombre: nombre, descripcion: descripcion, enlace: enlace);
    if (error != null) {
      throw ValidacionFailure(error);
    }
    final String uid = _uidObligatorio();
    final String limpio = enlace.trim();
    return ejecutarEnFirestore(() async {
      // El grupo y su enlace se guardan juntos: o se guardan los dos o
      // ninguno.
      final DocumentReference<Map<String, dynamic>> grupo = _coleccion.doc();
      final WriteBatch lote = _firestore().batch()
        ..set(grupo, <String, Object?>{
          'materiaClave': claveMateria(materia),
          'materia': materia.trim(),
          'periodo': periodo,
          'nombre': nombre.trim(),
          'descripcion': descripcion.trim(),
          'plataforma': PlataformaGrupo.deEnlace(limpio)!.name,
          'autor': uid,
          'creadoEn': FieldValue.serverTimestamp(),
          'miembros': <String>[uid],
          'reportantes': <String>[],
          'oculto': false,
          'revisado': false,
        })
        ..set(_firestore().doc(rutaEnlaceGrupo(grupo.id)),
            <String, Object?>{'enlace': limpio});
      await lote.commit();
    });
  }

  @override
  Future<String> enlace(String grupoId) {
    _uidObligatorio();
    return ejecutarEnFirestore(() async {
      final Map<String, dynamic>? datos =
          (await _firestore().doc(rutaEnlaceGrupo(grupoId)).get()).data();
      final String? enlace = datos?['enlace'] as String?;
      if (enlace == null || enlace.isEmpty) {
        throw const NotFoundFailure('Este grupo ya no tiene enlace');
      }
      return enlace;
    });
  }

  @override
  Future<void> alternarMiembro(GrupoEstudio grupo) {
    final String uid = _uidObligatorio();
    return ejecutarEnFirestore(() => _coleccion.doc(grupo.id).update(
          <String, Object?>{
            'miembros': grupo.tieneMiembro(uid)
                ? FieldValue.arrayRemove(<String>[uid])
                : FieldValue.arrayUnion(<String>[uid]),
          },
        ));
  }

  @override
  Future<void> reportar(GrupoEstudio grupo) {
    final String uid = _uidObligatorio();
    return ejecutarEnFirestore(() => _firestore().runTransaction(
          (Transaction t) async {
            final DocumentReference<Map<String, dynamic>> ref =
                _coleccion.doc(grupo.id);
            final Map<String, dynamic>? datos = (await t.get(ref)).data();
            if (datos == null) {
              throw const NotFoundFailure('Este grupo ya no existe');
            }
            final GrupoEstudio actual = grupoDesdeMapa(grupo.id, datos);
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
  Future<void> eliminar(String id) => ejecutarEnFirestore(() async {
        final WriteBatch lote = _firestore().batch()
          ..delete(_firestore().doc(rutaEnlaceGrupo(id)))
          ..delete(_coleccion.doc(id));
        await lote.commit();
      });

  @override
  Future<List<GrupoEstudio>> reportados() => ejecutarEnFirestore(() async {
        // Son pocos: se leen todos y se filtran aquí (el administrador puede
        // leer también los ocultos).
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion.get();
        return ordenarGruposParaModerar(
          _convertir(docs).where((GrupoEstudio g) => g.reportes > 0),
        );
      });

  @override
  Future<void> moderar(String id, {required bool oculto}) =>
      ejecutarEnFirestore(() => _coleccion.doc(id).update(<String, Object?>{
            'oculto': oculto,
            'revisado': true,
          }));
}
