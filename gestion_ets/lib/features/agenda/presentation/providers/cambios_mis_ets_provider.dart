import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../exams/domain/repositories/examen_repository.dart';
import '../../../favorites/data/datasources/favoritos_local_datasource.dart';
import '../../../favorites/data/repositories/favoritos_repository_impl.dart';
import '../../../notifications/domain/notificacion_service.dart';
import '../../../notifications/presentation/providers/notificacion_provider.dart';
import '../../domain/cambios_mis_ets.dart';

/// Id de la notificación "cambió un ETS" (se reemplaza cada vez).
final int idNotificacionCambiosMisEts =
    NotificacionService.idDesde('cambios-mis-ets');

/// Descarga el calendario y, si cambió el salón, la fecha u hora o la nota
/// de algún ETS de Mis ETS de la cuenta activa, lo avisa con una
/// **notificación local** y reprograma sus recordatorios (F2.1). Lanza el
/// `Failure` de la sincronización igual que `ExamenRepository.sincronizar`.
///
/// Devuelve los cambios encontrados (vacío si no hubo).
Future<List<CambioMisEts>> sincronizarYAvisarCambios(Ref ref) async {
  final ExamenRepository repositorio = ref.read(examenRepositoryProvider);
  final String? cuentaId = ref.read(idCuentaActivaProvider);
  final Set<String> ids = cuentaId == null
      ? const <String>{}
      : await FavoritosRepositoryImpl(
          FavoritosLocalDataSource(ref.read(preferenciasProvider), cuentaId),
        ).obtenerIds();

  Future<Map<String, Examen>> misEts() async => <String, Examen>{
        for (final Examen e in await repositorio.obtenerTodos())
          if (ids.contains(e.id)) e.id: e,
      };

  final Map<String, Examen> antes =
      ids.isEmpty ? const <String, Examen>{} : await misEts();
  await repositorio.sincronizar();
  if (antes.isEmpty || cuentaId == null) {
    return const <CambioMisEts>[];
  }
  final Map<String, Examen> despues = await misEts();
  final List<CambioMisEts> cambios = detectarCambiosMisEts(antes, despues);
  if (cambios.isEmpty || !ref.read(notificacionesActivasProvider)) {
    return cambios;
  }

  final ({String titulo, String cuerpo}) texto =
      textoNotificacionCambios(cambios);
  await ref.read(notificacionServiceProvider).mostrarAhora(
        id: idNotificacionCambiosMisEts,
        titulo: texto.titulo,
        cuerpo: texto.cuerpo,
      );

  // Los recordatorios de un examen que cambió de fecha u hora se mueven.
  final Set<int> horas = ref.read(anticipacionesRecordatorioProvider);
  final RecordatorioExamen recordatorios =
      ref.read(recordatorioExamenProvider.notifier);
  for (final CambioMisEts c in cambios) {
    final Examen? nuevo = despues[c.examenId];
    if (c.cambioFecha && nuevo != null) {
      await recordatorios.activar(nuevo, cuentaId, horas: horas);
    }
  }
  return cambios;
}
