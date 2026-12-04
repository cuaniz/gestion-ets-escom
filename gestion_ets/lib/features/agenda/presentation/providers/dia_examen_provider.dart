import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/data/ets_proceso_local_datasource.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../domain/dia_examen.dart';

/// Fotos de **Mis documentos** de la cuenta activa (tipo → ruta local).
/// Solo viven en el teléfono, así funcionan sin internet.
final NotifierProvider<MisDocumentosNotifier, Map<DocumentoPersonal, String>>
    misDocumentosProvider =
    NotifierProvider<MisDocumentosNotifier, Map<DocumentoPersonal, String>>(
  MisDocumentosNotifier.new,
);

class MisDocumentosNotifier extends Notifier<Map<DocumentoPersonal, String>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Map<DocumentoPersonal, String> build() {
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    if (cuentaId == null) {
      return const <DocumentoPersonal, String>{};
    }
    final Map<String, String> guardados = _local.leerMisDocumentos(cuentaId);
    return <DocumentoPersonal, String>{
      for (final DocumentoPersonal d in DocumentoPersonal.values)
        if (guardados[d.name] != null) d: guardados[d.name]!,
    };
  }

  /// Guarda la foto de [tipo]; si había otra, borra el archivo anterior.
  Future<void> guardar(DocumentoPersonal tipo, String ruta) async {
    final String? anterior = state[tipo];
    await _escribir(<DocumentoPersonal, String>{...state, tipo: ruta});
    if (anterior != null && anterior != ruta) {
      await ref.read(mediaPickerServiceProvider).eliminarArchivoLocal(anterior);
    }
  }

  /// Quita la foto de [tipo] y borra el archivo.
  Future<void> quitar(DocumentoPersonal tipo) async {
    final String? anterior = state[tipo];
    if (anterior == null) {
      return;
    }
    await _escribir(Map<DocumentoPersonal, String>.of(state)..remove(tipo));
    await ref.read(mediaPickerServiceProvider).eliminarArchivoLocal(anterior);
  }

  Future<void> _escribir(Map<DocumentoPersonal, String> nuevo) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) {
      return;
    }
    state = nuevo;
    await _local.guardarMisDocumentos(cuentaId, <String, String>{
      for (final MapEntry<DocumentoPersonal, String> e in nuevo.entries)
        e.key.name: e.value,
    });
  }
}

/// `true` si hay que abrir sola la pantalla del día del examen: hoy hay un
/// ETS de Mis ETS que no termina y todavía no se abrió hoy para esta cuenta.
/// Si devuelve `true` deja anotado el día, para abrirla solo una vez.
Future<bool> abrirDiaExamenHoy({
  required EtsProcesoLocalDataSource local,
  required String cuentaId,
  required List<Examen> examenes,
  required DateTime ahora,
}) async {
  if (!hayExamenPendienteHoy(examenes, ahora)) {
    return false;
  }
  final String hoy = claveDia(ahora);
  if (local.leerDiaExamenMostrado(cuentaId) == hoy) {
    return false;
  }
  await local.guardarDiaExamenMostrado(cuentaId, hoy);
  return true;
}
