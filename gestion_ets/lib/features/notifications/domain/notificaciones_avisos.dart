import '../../avisos/domain/entities/aviso.dart';
import 'notificacion_service.dart';

/// Hora del recordatorio de una fecha clave (el mismo día).
const int horaRecordatorioFechaClave = 9;

/// Una notificación por programar.
class NotificacionProgramada {
  const NotificacionProgramada({
    required this.id,
    required this.titulo,
    required this.cuerpo,
    required this.fechaHora,
  });

  final int id;
  final String titulo;
  final String cuerpo;
  final DateTime fechaHora;
}

/// Qué hacer con los avisos descargados.
class PlanAvisos {
  const PlanAvisos({
    required this.nuevos,
    required this.fechasClave,
    required this.vistos,
  });

  /// Avisos que no se habían visto (para avisar ahora).
  final List<Aviso> nuevos;

  /// Recordatorios de fechas clave futuras.
  final List<NotificacionProgramada> fechasClave;

  /// Ids de todos los avisos, para guardar como "vistos".
  final Set<String> vistos;
}

/// Decide qué notificar con los avisos recién descargados.
///
/// - [vistosAntes] es `null` la primera vez: entonces no se avisa de nada
///   como "nuevo" (sería avisar de todos los avisos viejos de golpe).
/// - Los recordatorios de fechas clave son a las 9:00 de ese día y solo si
///   todavía no pasa esa hora.
PlanAvisos planificarAvisos({
  required List<Aviso> avisos,
  required Set<String>? vistosAntes,
  required DateTime ahora,
  required bool avisarNuevos,
  required bool avisarFechasClave,
}) {
  return PlanAvisos(
    nuevos: !avisarNuevos || vistosAntes == null
        ? const <Aviso>[]
        : avisos.where((Aviso a) => !vistosAntes.contains(a.id)).toList(),
    fechasClave: !avisarFechasClave
        ? const <NotificacionProgramada>[]
        : <NotificacionProgramada>[
            for (final Aviso a in avisos)
              for (final FechaClave f in a.fechasClave)
                if (DateTime(f.fecha.year, f.fecha.month, f.fecha.day,
                        horaRecordatorioFechaClave)
                    .isAfter(ahora))
                  NotificacionProgramada(
                    id: NotificacionService.idDesde(
                      'fecha:${a.id}:${f.tipo.name}:${f.fecha.toIso8601String()}',
                    ),
                    titulo: 'Hoy: ${f.titulo}',
                    cuerpo: a.titulo,
                    fechaHora: DateTime(f.fecha.year, f.fecha.month,
                        f.fecha.day, horaRecordatorioFechaClave),
                  ),
          ],
    vistos: <String>{for (final Aviso a in avisos) a.id},
  );
}
