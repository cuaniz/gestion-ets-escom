import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/dependencias_providers.dart';
import '../../../avisos/domain/entities/aviso.dart';
import '../../../avisos/domain/usecases/obtener_avisos_usecase.dart';
import '../../../avisos/presentation/avisos_screen.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../domain/notificacion_service.dart';
import '../../domain/notificaciones_avisos.dart';

/// Id de la notificación de "avisos nuevos" (se reemplaza cada vez).
final int idNotificacionAvisosNuevos =
    NotificacionService.idDesde('avisos-nuevos');

/// Al abrir la app (con internet): avisa de los avisos nuevos y programa los
/// recordatorios de sus fechas clave, según las preferencias. Devuelve
/// cuántos avisos nuevos hubo.
final FutureProvider<int> revisionAvisosProvider =
    FutureProvider<int>((Ref ref) async {
  final TablonAvisos tablon = await ref.watch(tablonAvisosProvider.future);
  if (tablon.sinConexion) {
    return 0;
  }
  final Set<TipoAvisoLocal> preferencias = ref.read(preferenciasAvisosProvider);
  final NotificacionService servicio = ref.read(notificacionServiceProvider);
  final prefs = ref.read(preferenciasProvider);

  final List<String>? vistos = prefs.getStringList(AppConstants.prefAvisosVistos);
  final PlanAvisos plan = planificarAvisos(
    avisos: tablon.avisos,
    vistosAntes: vistos?.toSet(),
    ahora: DateTime.now(),
    avisarNuevos: preferencias.contains(TipoAvisoLocal.avisosNuevos),
    avisarFechasClave: preferencias.contains(TipoAvisoLocal.fechasClave),
  );

  if (plan.nuevos.isNotEmpty) {
    final Aviso primero = plan.nuevos.first;
    await servicio.mostrarAhora(
      id: idNotificacionAvisosNuevos,
      titulo: plan.nuevos.length == 1
          ? 'Nuevo aviso de ESCOM'
          : '${plan.nuevos.length} avisos nuevos de ESCOM',
      cuerpo: primero.titulo,
    );
  }

  // Se cancelan los recordatorios de fechas que ya no existen y se
  // (re)programan los actuales.
  final Set<int> nuevosIds = <int>{
    for (final NotificacionProgramada n in plan.fechasClave) n.id,
  };
  for (final String id
      in prefs.getStringList(AppConstants.prefRecordatoriosFechasClave) ?? const <String>[]) {
    final int? n = int.tryParse(id);
    if (n != null && !nuevosIds.contains(n)) {
      await servicio.cancelar(n);
    }
  }
  for (final NotificacionProgramada n in plan.fechasClave) {
    await servicio.programar(
      id: n.id,
      titulo: n.titulo,
      cuerpo: n.cuerpo,
      fechaHora: n.fechaHora,
    );
  }
  await prefs.setStringList(
    AppConstants.prefRecordatoriosFechasClave,
    <String>[for (final int id in nuevosIds) '$id'],
  );
  await prefs.setStringList(AppConstants.prefAvisosVistos, plan.vistos.toList());
  return plan.nuevos.length;
});
