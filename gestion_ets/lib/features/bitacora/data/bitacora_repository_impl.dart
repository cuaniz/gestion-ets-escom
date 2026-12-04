import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/network/fechas_firestore.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/registro_bitacora.dart';

const String coleccionBitacora = 'bitacora_scraper';

List<String> _textos(Object? lista) =>
    <String>[for (final Object? t in (lista as List<Object?>?) ?? const <Object?>[]) '$t'];

RegistroBitacora registroDesdeMapa(String id, Map<String, dynamic> d) =>
    RegistroBitacora(
      id: id,
      fecha: fechaDesdeFirestore(d['fecha']) ?? DateTime(2000),
      resultado: ResultadoScraper.desdeNombre(d['resultado'] as String?),
      origen: d['origen'] as String? ?? '',
      periodoId: d['periodoId'] as String? ?? '',
      materiasLeidas: (d['materiasLeidas'] as num?)?.toInt() ?? 0,
      nuevas: (d['nuevas'] as num?)?.toInt() ?? 0,
      modificadas: (d['modificadas'] as num?)?.toInt() ?? 0,
      retiradas: (d['retiradas'] as num?)?.toInt() ?? 0,
      detalleModificadas: _textos(d['detalleModificadas']),
      advertencias: _textos(d['advertencias']),
      error: d['error'] as String? ?? '',
      duracion: Duration(milliseconds: (d['duracionMs'] as num?)?.toInt() ?? 0),
    );

class BitacoraRepositoryImpl implements BitacoraRepository {
  BitacoraRepositoryImpl({FirebaseFirestore Function()? firestore})
      : _firestore = firestore ?? (() => FirebaseFirestore.instance);

  final FirebaseFirestore Function() _firestore;

  @override
  Future<List<RegistroBitacora>> recientes({int limite = 30}) =>
      ejecutarEnFirestore(() async {
        final QuerySnapshot<Map<String, dynamic>> docs = await _firestore()
            .collection(coleccionBitacora)
            .orderBy('fecha', descending: true)
            .limit(limite)
            .get();
        return docs.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                registroDesdeMapa(d.id, d.data()))
            .toList();
      });
}
