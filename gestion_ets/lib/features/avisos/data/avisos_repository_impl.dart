import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/fechas_firestore.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/entities/aviso.dart';
import '../domain/repositories/avisos_repository.dart';

const String coleccionAvisos = 'avisos';

Aviso avisoDesdeMapa(String id, Map<String, dynamic> d) => Aviso(
      id: id,
      titulo: d['titulo'] as String? ?? '',
      texto: d['texto'] as String? ?? '',
      fecha: fechaDesdeFirestore(d['fecha']) ?? DateTime(2000),
      enlace: d['enlace'] as String? ?? '',
      fijado: d['fijado'] == true,
      fechasClave: <FechaClave>[
        for (final Object? f in (d['fechasClave'] as List<Object?>?) ?? const <Object?>[])
          if (f is Map && fechaDesdeFirestore(f['fecha']) != null)
            FechaClave(
              tipo: TipoFechaClave.desdeNombre(f['tipo'] as String?),
              fecha: fechaDesdeFirestore(f['fecha'])!,
              descripcion: f['descripcion'] as String? ?? '',
            ),
      ],
    );

/// Campos del documento (sin `actualizadoEn` ni `autor`, que se agregan al
/// guardar). Deben coincidir con `avisoValido()` de `firestore.rules`.
Map<String, Object?> avisoAMapa(Aviso a) => <String, Object?>{
      'titulo': a.titulo.trim(),
      'texto': a.texto.trim(),
      'fecha': Timestamp.fromDate(a.fecha),
      'enlace': a.enlace.trim(),
      'fijado': a.fijado,
      'fechasClave': <Map<String, Object?>>[
        for (final FechaClave f in a.fechasClave)
          <String, Object?>{
            'tipo': f.tipo.name,
            'descripcion': f.descripcion.trim(),
            'fecha': diaIso(f.fecha),
          },
      ],
    };

class AvisosRepositoryImpl implements AvisosRepository {
  AvisosRepositoryImpl({
    FirebaseFirestore Function()? firestore,
    FirebaseAuth Function()? auth,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _auth = auth ?? (() => FirebaseAuth.instance);

  final FirebaseFirestore Function() _firestore;
  final FirebaseAuth Function() _auth;

  CollectionReference<Map<String, dynamic>> get _coleccion =>
      _firestore().collection(coleccionAvisos);

  @override
  Future<List<Aviso>> listar() => ejecutarEnFirestore(() async {
        final QuerySnapshot<Map<String, dynamic>> docs = await _coleccion.get();
        return ordenarAvisos(docs.docs.map(
          (QueryDocumentSnapshot<Map<String, dynamic>> d) =>
              avisoDesdeMapa(d.id, d.data()),
        ));
      });

  @override
  Future<void> guardar(Aviso aviso) async {
    final String? error = validarAviso(aviso);
    if (error != null) {
      throw ValidacionFailure(error);
    }
    final Map<String, Object?> datos = <String, Object?>{
      ...avisoAMapa(aviso),
      'actualizadoEn': FieldValue.serverTimestamp(),
      'autor': _auth().currentUser?.uid ?? '',
    };
    await ejecutarEnFirestore(() => aviso.esNuevo
        ? _coleccion.add(datos)
        : _coleccion.doc(aviso.id).set(datos));
  }

  @override
  Future<void> eliminar(String id) =>
      ejecutarEnFirestore(() => _coleccion.doc(id).delete());
}
