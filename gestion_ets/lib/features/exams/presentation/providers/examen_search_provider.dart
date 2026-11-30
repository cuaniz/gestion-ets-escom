import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import '../../domain/usecases/buscar_examenes_usecase.dart';

part 'examen_search_provider.g.dart';

/// Estado de los filtros del **Buscador Inteligente** (Carrera, Semestre y
/// Unidad de Aprendizaje). Mantenerlo en su propio `Notifier` permite que la
/// pantalla de búsqueda y la tabla de resultados reaccionen de forma
/// independiente y reactiva, sin usar `setState`.
@riverpod
class FiltrosBusqueda extends _$FiltrosBusqueda {
  @override
  FiltrosExamen build() => const FiltrosExamen();

  void seleccionarCarrera(String? carreraId) {
    state = state.copyWith(carreraId: carreraId, limpiarCarrera: carreraId == null);
  }

  void seleccionarSemestre(int? semestre) {
    state = state.copyWith(semestre: semestre, limpiarSemestre: semestre == null);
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

  void limpiar() => state = const FiltrosExamen();
}

/// Sincronización con el backend (sube pendientes y descarga la oferta).
/// Se ejecuta una sola vez mientras la app está abierta y se repite solo al
/// invalidarla (jalar para refrescar). Devuelve la hora de la última
/// sincronización exitosa o `null` si no hubo conexión.
final FutureProvider<DateTime?> sincronizacionExamenesProvider =
    FutureProvider<DateTime?>((Ref ref) async {
  try {
    await sl<ExamenRepository>().sincronizar();
    return DateTime.now();
  } on Failure {
    return null;
  }
});

/// Resultados de la búsqueda: se recalculan cada vez que cambian los filtros
/// consultando **solo la caché local** (rápido y sin red). Cuando termina la
/// sincronización en segundo plano se vuelven a calcular con los datos nuevos.
@riverpod
class ResultadosBusqueda extends _$ResultadosBusqueda {
  BuscarExamenesUseCase get _buscar => sl<BuscarExamenesUseCase>();

  @override
  FutureOr<List<Examen>> build() {
    // Al terminar la sincronización este provider se reconstruye solo.
    ref.watch(sincronizacionExamenesProvider);
    final FiltrosExamen filtros = ref.watch(filtrosBusquedaProvider);
    return _buscar.ejecutar(filtros);
  }

  /// Jalar para refrescar: fuerza una nueva sincronización con el backend.
  Future<void> actualizar() async {
    ref.invalidate(sincronizacionExamenesProvider);
    await ref.read(sincronizacionExamenesProvider.future);
  }
}

/// Detalle de un examen específico — usado por la pantalla de detalle /
/// exportación individual y por el flujo de recordatorios.
@riverpod
Future<Examen> examenPorId(Ref ref, String id) {
  return sl<ExamenRepository>().obtenerPorId(id);
}
