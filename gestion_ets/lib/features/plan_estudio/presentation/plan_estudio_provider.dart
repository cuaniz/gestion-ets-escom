import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../agenda/domain/dia_examen.dart' show claveDia;
import '../../agenda/presentation/providers/agenda_provider.dart';
import '../../agenda/presentation/providers/respaldo_provider.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../exams/domain/entities/examen.dart';
import '../../notifications/domain/notificacion_service.dart';
import '../data/plan_estudio_local_datasource.dart';
import '../domain/plan_estudio.dart';
import '../domain/recordatorios_estudio.dart';

final Provider<PlanEstudioLocalDataSource> planEstudioLocalProvider =
    Provider<PlanEstudioLocalDataSource>(
  (Ref ref) => PlanEstudioLocalDataSource(ref.watch(preferenciasProvider)),
);

/// Planes de estudio de la cuenta activa (id del examen → plan).
final NotifierProvider<PlanesEstudioNotifier, Map<String, PlanEstudio>>
    planesEstudioProvider =
    NotifierProvider<PlanesEstudioNotifier, Map<String, PlanEstudio>>(
  PlanesEstudioNotifier.new,
);

class PlanesEstudioNotifier extends Notifier<Map<String, PlanEstudio>> {
  PlanEstudioLocalDataSource get _local => ref.read(planEstudioLocalProvider);

  /// Reloj (se cambia en las pruebas).
  DateTime Function() reloj = DateTime.now;

  @override
  Map<String, PlanEstudio> build() {
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    return cuentaId == null
        ? const <String, PlanEstudio>{}
        : _local.leerPlanes(cuentaId);
  }

  PlanEstudio planDe(String examenId) =>
      state[examenId] ?? PlanEstudio(examenId: examenId, creadoEn: reloj());

  /// Agrega temas (uno por renglón al capturarlos).
  Future<void> agregarTemas(String examenId, List<String> titulos) =>
      _guardar(planDe(examenId).conTemasNuevos(titulos, ahora: reloj()));

  Future<void> alternar(String examenId, String temaId) =>
      _cambiarTema(examenId, temaId,
          (TemaEstudio t) => t.copyWith(estudiado: !t.estudiado));

  Future<void> renombrar(String examenId, String temaId, String titulo) {
    final String limpio = limpiarTema(titulo);
    if (limpio.isEmpty) {
      return Future<void>.value();
    }
    return _cambiarTema(
        examenId, temaId, (TemaEstudio t) => t.copyWith(titulo: limpio));
  }

  Future<void> eliminar(String examenId, String temaId) {
    final PlanEstudio plan = planDe(examenId);
    return _guardar(plan.copyWith(
      temas: plan.temas.where((TemaEstudio t) => t.id != temaId).toList(),
    ));
  }

  Future<void> _cambiarTema(
    String examenId,
    String temaId,
    TemaEstudio Function(TemaEstudio) cambio,
  ) {
    final PlanEstudio plan = planDe(examenId);
    return _guardar(plan.copyWith(temas: <TemaEstudio>[
      for (final TemaEstudio t in plan.temas) t.id == temaId ? cambio(t) : t,
    ]));
  }

  Future<void> _guardar(PlanEstudio plan) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) {
      return;
    }
    final Map<String, PlanEstudio> nuevo = <String, PlanEstudio>{...state};
    if (plan.temas.isEmpty) {
      nuevo.remove(plan.examenId);
    } else {
      nuevo[plan.examenId] = plan;
    }
    state = nuevo;
    await _local.guardarPlanes(cuentaId, nuevo);
    ref.read(respaldoMisEtsProvider).subirCambios();
  }
}

/// Recordatorio diario de estudio: si está activo y a qué hora (minutos
/// desde medianoche). Por defecto activo a las 19:00.
final NotifierProvider<RecordatorioEstudioNotifier,
        ({bool activo, int minutos})> recordatorioEstudioProvider =
    NotifierProvider<RecordatorioEstudioNotifier, ({bool activo, int minutos})>(
  RecordatorioEstudioNotifier.new,
);

class RecordatorioEstudioNotifier
    extends Notifier<({bool activo, int minutos})> {
  PlanEstudioLocalDataSource get _local => ref.read(planEstudioLocalProvider);

  @override
  ({bool activo, int minutos}) build() => (
        activo: _local.leerRecordatorioActivo(),
        minutos: _local.leerMinutosRecordatorio(),
      );

  Future<void> cambiar({bool? activo, int? minutos}) async {
    state = (activo: activo ?? state.activo, minutos: minutos ?? state.minutos);
    await _local.guardarRecordatorio(activo: state.activo, minutos: state.minutos);
  }
}

/// Mantiene programados los recordatorios diarios de estudio de la cuenta
/// activa. Se vuelve a calcular solo cuando cambian los planes, Mis ETS o
/// la preferencia (lo vigila `InicioShell`). Devuelve cuántos programó.
final FutureProvider<int> recordatoriosEstudioProvider =
    FutureProvider<int>((Ref ref) async {
  final String? cuentaId = ref.watch(idCuentaActivaProvider);
  final Map<String, PlanEstudio> planes = ref.watch(planesEstudioProvider);
  final ({bool activo, int minutos}) preferencia =
      ref.watch(recordatorioEstudioProvider);
  final bool notificaciones = ref.watch(notificacionesActivasProvider);
  final List<Examen> misEts =
      ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull ??
          const <Examen>[];
  if (cuentaId == null) {
    return 0;
  }
  final PlanEstudioLocalDataSource local = ref.read(planEstudioLocalProvider);
  final NotificacionService servicio = ref.read(notificacionServiceProvider);

  for (final int id in local.leerIdsProgramados(cuentaId)) {
    await servicio.cancelar(id);
  }
  final List<RecordatorioEstudio> recordatorios =
      preferencia.activo && notificaciones
          ? planificarRecordatoriosEstudio(
              planes: planes,
              examenes: misEts,
              ahora: DateTime.now(),
              minutosDelDia: preferencia.minutos,
            )
          : const <RecordatorioEstudio>[];
  final List<int> ids = <int>[];
  for (final RecordatorioEstudio r in recordatorios) {
    final int id =
        NotificacionService.idDesde('estudio:$cuentaId:${claveDia(r.dia)}');
    await servicio.programar(
      id: id,
      titulo: r.titulo,
      cuerpo: r.cuerpo,
      fechaHora: r.fechaHora,
    );
    ids.add(id);
  }
  await local.guardarIdsProgramados(cuentaId, ids);
  return ids.length;
});
