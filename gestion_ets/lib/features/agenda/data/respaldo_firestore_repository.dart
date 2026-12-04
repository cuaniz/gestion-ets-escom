import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/respaldo_mis_ets.dart';

/// Respaldo de Mis ETS en `usuarios/{uid}/respaldo/mis_ets`. Solo la propia
/// cuenta lo puede leer o escribir (ver `firestore.rules`).
class RespaldoFirestoreRepository implements RespaldoRepository {
  RespaldoFirestoreRepository({
    FirebaseFirestore Function()? firestore,
    FirebaseAuth Function()? auth,
  })  : _firestore = firestore ?? (() => FirebaseFirestore.instance),
        _auth = auth ?? (() => FirebaseAuth.instance);

  final FirebaseFirestore Function() _firestore;
  final FirebaseAuth Function() _auth;

  DocumentReference<Map<String, dynamic>> _documento() {
    final String? uid = _auth().currentUser?.uid;
    if (uid == null) {
      throw const CredencialesFailure('Sin sesión en la nube');
    }
    return _firestore().doc('usuarios/$uid/respaldo/mis_ets');
  }

  @override
  Future<RespaldoMisEts?> descargar() => ejecutarEnFirestore(() async {
        final Map<String, dynamic>? datos =
            (await _documento().get(const GetOptions(source: Source.server))).data();
        return datos == null ? null : RespaldoMisEts.fromJson(datos);
      });

  @override
  Future<void> subir(RespaldoMisEts respaldo) => ejecutarEnFirestore(
        () => _documento().set(<String, Object?>{
          ...respaldo.toJson(),
          'actualizadoEn': FieldValue.serverTimestamp(),
        }),
      );
}
