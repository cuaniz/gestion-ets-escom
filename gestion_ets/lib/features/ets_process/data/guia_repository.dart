import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/network/firestore_seguro.dart';
import '../domain/entities/ets_proceso_models.dart';

/// Documento de Firestore con la guía (lectura pública, escritura de
/// administradores según `firestore.rules`).
const String rutaGuia = 'contenido/guia';

/// Guía del trámite en la nube.
abstract interface class GuiaRepository {
  /// La guía publicada, o `null` si el administrador todavía no publica
  /// una (se usa la de por defecto). Lanza un `Failure` sin conexión.
  Future<GuiaTramite?> descargar();

  /// Publica la guía (solo administradores).
  Future<void> publicar(GuiaTramite guia);
}

class GuiaFirestoreRepository implements GuiaRepository {
  GuiaFirestoreRepository({FirebaseFirestore Function()? firestore})
      : _firestore = firestore ?? (() => FirebaseFirestore.instance);

  final FirebaseFirestore Function() _firestore;

  @override
  Future<GuiaTramite?> descargar() => ejecutarEnFirestore(() async {
        final DocumentSnapshot<Map<String, dynamic>> doc = await _firestore()
            .doc(rutaGuia)
            .get(const GetOptions(source: Source.server));
        final Map<String, dynamic>? datos = doc.data();
        return datos == null ? null : GuiaTramite.fromJson(datos);
      });

  @override
  Future<void> publicar(GuiaTramite guia) => ejecutarEnFirestore(
        () => _firestore().doc(rutaGuia).set(<String, Object?>{
          ...guia.toJson(),
          'actualizadoEn': FieldValue.serverTimestamp(),
        }),
      );
}
