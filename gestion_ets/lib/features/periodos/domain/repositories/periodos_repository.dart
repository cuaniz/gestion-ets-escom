import '../entities/periodo_ets.dart';

/// Periodos de ETS en la nube (panel de administración, siempre en línea).
abstract interface class PeriodosRepository {
  /// Todos los periodos, del más reciente al más antiguo.
  Future<List<PeriodoEts>> listar();

  /// Crea el periodo si no existe, o actualiza **solo sus fechas** si ya
  /// existe (los datos del scraper no se tocan).
  Future<void> guardar(PeriodoEts periodo);

  /// Borra un periodo creado a mano. Lanza un `Failure` si el scraper ya
  /// cargó exámenes en él.
  Future<void> eliminar(PeriodoEts periodo);
}
