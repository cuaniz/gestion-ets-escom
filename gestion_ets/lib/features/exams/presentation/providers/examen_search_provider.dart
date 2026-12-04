import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../agenda/presentation/providers/cambios_mis_ets_provider.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';

/// Estado de los filtros del **Buscador Inteligente** (Carrera, Semestre y
/// Unidad de Aprendizaje). Mantenerlo en su propio `Notifier` permite que la
/// pantalla de búsqueda y la tabla de resultados reaccionen de forma
/// independiente y reactiva, sin usar `setState`.
final AutoDisposeNotifierProvider<FiltrosBusqueda, FiltrosExamen>
    filtrosBusquedaProvider =
    NotifierProvider.autoDispose<FiltrosBusqueda, FiltrosExamen>(
  FiltrosBusqueda.new,
);

class FiltrosBusqueda extends AutoDisposeNotifier<FiltrosExamen> {
  @override
  FiltrosExamen build() => const FiltrosExamen();

  void seleccionarCarrera(String? carreraId) {
    state =
        state.copyWith(carreraId: carreraId, limpiarCarrera: carreraId == null);
  }

  void seleccionarSemestre(int? semestre) {
    state =
        state.copyWith(semestre: semestre, limpiarSemestre: semestre == null);
  }

  void escribirUnidadAprendizaje(String texto) {
    state = state.copyWith(unidadAprendizaje: texto);
  }

  void seleccionarTurno(Turno? turno) {
    state = state.copyWith(turno: turno, limpiarTurno: turno == null);
  }

  void seleccionarTipoPeriodo(TipoPeriodoEts? tipoPeriodo) {
    state = state.copyWith(
      tipoPeriodo: tipoPeriodo,
      limpiarTipoPeriodo: tipoPeriodo == null,
    );
  }

  void seleccionarFecha(DateTime? fecha) {
    state = state.copyWith(fecha: fecha, limpiarFecha: fecha == null);
  }

  void limpiar() => state = const FiltrosExamen();
}

/// Sincronización con el backend (sube pendientes y descarga la oferta).
/// Se ejecuta una sola vez mientras la app está abierta y se repite solo al
/// invalidarla (jalar para refrescar). Devuelve la hora de la última
/// sincronización exitosa o `null` si no hubo conexión.
final FutureProvider<DateTime?> sincronizacionExamenesProvider =
    FutureProvider<DateTime?>((Ref ref) async {
  try {
    // Además avisa con una notificación si cambió algo de Mis ETS (F2.1).
    await sincronizarYAvisarCambios(ref);
    return DateTime.now();
  } on Failure {
    return null;
  }
});

/// Resultados de la búsqueda: se recalculan cada vez que cambian los filtros
/// consultando **solo la caché local** (rápido y sin red). Cuando termina la
/// sincronización en segundo plano se vuelven a calcular con los datos nuevos.
final AutoDisposeAsyncNotifierProvider<ResultadosBusqueda, List<Examen>>
    resultadosBusquedaProvider =
    AsyncNotifierProvider.autoDispose<ResultadosBusqueda, List<Examen>>(
  ResultadosBusqueda.new,
);

class ResultadosBusqueda extends AutoDisposeAsyncNotifier<List<Examen>> {
  @override
  FutureOr<List<Examen>> build() {
    // Al terminar la sincronización este provider se reconstruye solo.
    ref.watch(sincronizacionExamenesProvider);
    final FiltrosExamen filtros = ref.watch(filtrosBusquedaProvider);
    return ref.watch(buscarExamenesUseCaseProvider).ejecutar(filtros);
  }

  /// Jalar para refrescar: fuerza una nueva sincronización con el backend.
  Future<void> actualizar() async {
    ref.invalidate(sincronizacionExamenesProvider);
    await ref.read(sincronizacionExamenesProvider.future);
  }
}

/// Días que tienen al menos un examen (para el filtro por fecha), en orden.
final AutoDisposeFutureProvider<List<DateTime>> diasConExamenesProvider =
    FutureProvider.autoDispose<List<DateTime>>((Ref ref) async {
  ref.watch(sincronizacionExamenesProvider);
  final List<Examen> todos =
      await ref.watch(examenRepositoryProvider).obtenerTodos();
  return diasConExamenes(todos);
});

/// Días distintos (sin hora) en que hay exámenes, ordenados.
List<DateTime> diasConExamenes(Iterable<Examen> examenes) {
  final Set<DateTime> dias = <DateTime>{
    for (final Examen e in examenes)
      DateTime(e.fecha.year, e.fecha.month, e.fecha.day),
  };
  return dias.toList()..sort();
}

/// Detalle de un examen específico — usado por la pantalla de detalle /
/// exportación individual y por el flujo de recordatorios.
final AutoDisposeFutureProviderFamily<Examen, String> examenPorIdProvider =
    FutureProvider.autoDispose.family<Examen, String>(
  (Ref ref, String id) => ref.watch(examenRepositoryProvider).obtenerPorId(id),
);
