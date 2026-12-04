import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/dependencias_providers.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../domain/notificacion_service.dart';

/// `Notifier` que coordina el **recordatorio local** de la fecha de examen.
///
/// Traduce la entidad `Examen` (dominio del feature `exams`) al lenguaje
/// genérico que entiende [NotificacionService] (id/título/cuerpo/fecha),
/// evitando acoplar el servicio de notificaciones a otros features.
final AutoDisposeAsyncNotifierProvider<RecordatorioExamen, void>
    recordatorioExamenProvider =
    AsyncNotifierProvider.autoDispose<RecordatorioExamen, void>(
  RecordatorioExamen.new,
);

class RecordatorioExamen extends AutoDisposeAsyncNotifier<void> {
  NotificacionService get _servicio => ref.read(notificacionServiceProvider);

  @override
  FutureOr<void> build() {}

  /// Programa un recordatorio por cada anticipación de [horas] (por
  /// defecto 1 día y 2 horas antes) y cancela los de otras anticipaciones.
  Future<bool> activar(
    Examen examen,
    String cuentaId, {
    Set<int> horas = AppConstants.anticipacionesPorDefectoHoras,
  }) async {
    final link = ref.keepAlive();
    state = const AsyncValue<void>.loading();
    try {
      final AsyncValue<void> resultado = await AsyncValue.guard(() async {
        await _servicio.solicitarPermisos();
        await cancelar(examen, cuentaId);
        for (final int h in horas) {
          await _servicio.programar(
            id: idRecordatorio(examen.id, cuentaId, h),
            titulo: '${textoAnticipacion(h)}: ${examen.unidadAprendizaje}',
            cuerpo:
                'Tu ETS es el ${_formatear(examen.fecha)} en ${examen.salonNombre} (${examen.turno.etiqueta}). '
                'Llega 20 min antes con tu credencial y tu comprobante.',
            fechaHora: examen.fecha.subtract(Duration(hours: h)),
          );
        }
      });
      state = resultado;
      return !resultado.hasError;
    } finally {
      link.close();
    }
  }

  /// Cancela todos los recordatorios del examen (de cualquier anticipación).
  Future<void> cancelar(Examen examen, String cuentaId) async {
    for (final int h in AppConstants.opcionesAnticipacionHoras) {
      await _servicio.cancelar(idRecordatorio(examen.id, cuentaId, h));
    }
    // Id del recordatorio único de versiones anteriores.
    await _servicio.cancelar(
      NotificacionService.idDesde('$cuentaId:${examen.id}'),
    );
  }

  String _formatear(DateTime fecha) {
    final String dd = fecha.day.toString().padLeft(2, '0');
    final String mm = fecha.month.toString().padLeft(2, '0');
    final String hh = fecha.hour.toString().padLeft(2, '0');
    final String min = fecha.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${fecha.year} $hh:$min';
  }
}

/// Id de la notificación de un examen para una anticipación.
int idRecordatorio(String examenId, String cuentaId, int horas) =>
    NotificacionService.idDesde('$cuentaId:$examenId:$horas');

/// `Mañana`, `En 2 horas`, `En 2 días`…
String textoAnticipacion(int horas) => switch (horas) {
      24 => 'Mañana es tu ETS',
      48 => 'En 2 días es tu ETS',
      _ => 'En $horas horas es tu ETS',
    };
