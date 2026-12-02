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

  Future<bool> activar(
    Examen examen,
    String cuentaId, {
    Duration anticipacion = AppConstants.anticipacionRecordatorio,
  }) async {
    final link = ref.keepAlive();
    state = const AsyncValue<void>.loading();
    try {
      final AsyncValue<void> resultado = await AsyncValue.guard(() async {
        await _servicio.solicitarPermisos();
        await _servicio.programar(
          id: _idRecordatorio(examen, cuentaId),
          titulo: 'Recordatorio de ETS — ${examen.unidadAprendizaje}',
          cuerpo:
              'Tu examen es el ${_formatear(examen.fecha)} en ${examen.salonNombre} (${examen.turno.etiqueta}). '
              'Lleva credencial IPN y comprobante SAES 20 min antes.',
          fechaHora: examen.fecha.subtract(anticipacion),
        );
      });
      state = resultado;
      return !resultado.hasError;
    } finally {
      link.close();
    }
  }

  Future<void> cancelar(Examen examen, String cuentaId) async {
    await _servicio.cancelar(_idRecordatorio(examen, cuentaId));
  }

  int _idRecordatorio(Examen examen, String cuentaId) =>
      NotificacionService.idDesde('$cuentaId:${examen.id}');

  String _formatear(DateTime fecha) {
    final String dd = fecha.day.toString().padLeft(2, '0');
    final String mm = fecha.month.toString().padLeft(2, '0');
    final String hh = fecha.hour.toString().padLeft(2, '0');
    final String min = fecha.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${fecha.year} $hh:$min';
  }
}
