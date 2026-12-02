import '../entities/examen.dart';

/// Filtros del buscador inteligente del módulo público.
/// Todos los campos son opcionales: un valor `null` significa "sin filtrar
/// por este criterio".
class FiltrosExamen {
  const FiltrosExamen({
    this.carreraId,
    this.semestre,
    this.unidadAprendizaje,
    this.turno,
    this.tipoPeriodo,
  });

  final String? carreraId;
  final int? semestre;
  final String? unidadAprendizaje;
  final Turno? turno;
  final TipoPeriodoEts? tipoPeriodo;

  bool get estaVacio =>
      carreraId == null &&
      semestre == null &&
      turno == null &&
      tipoPeriodo == null &&
      (unidadAprendizaje == null || unidadAprendizaje!.trim().isEmpty);

  FiltrosExamen copyWith({
    String? carreraId,
    int? semestre,
    String? unidadAprendizaje,
    Turno? turno,
    TipoPeriodoEts? tipoPeriodo,
    bool limpiarCarrera = false,
    bool limpiarSemestre = false,
    bool limpiarTurno = false,
    bool limpiarTipoPeriodo = false,
  }) {
    return FiltrosExamen(
      carreraId: limpiarCarrera ? null : (carreraId ?? this.carreraId),
      semestre: limpiarSemestre ? null : (semestre ?? this.semestre),
      unidadAprendizaje: unidadAprendizaje ?? this.unidadAprendizaje,
      turno: limpiarTurno ? null : (turno ?? this.turno),
      tipoPeriodo: limpiarTipoPeriodo ? null : (tipoPeriodo ?? this.tipoPeriodo),
    );
  }
}

/// Contrato de la capa de dominio para acceder a la oferta de exámenes.
///
/// La implementación concreta (capa de datos) decide cómo combinar el
/// backend remoto con la caché local de sqflite para ofrecer una
/// experiencia *offline-first*: las consultas leen siempre la caché local y
/// [sincronizar] la actualiza desde el servidor cuando hay conexión.
abstract interface class ExamenRepository {
  /// Lista la oferta de exámenes aplicando [filtros] (búsqueda inteligente).
  /// Consulta solo la caché local; la red se usa en [sincronizar].
  Future<List<Examen>> buscarExamenes(FiltrosExamen filtros);

  /// Lista completa de exámenes (panel administrativo, agenda). Consulta solo
  /// la caché local; la red se usa en [sincronizar].
  Future<List<Examen>> obtenerTodos();

  Future<Examen> obtenerPorId(String id);

  /// Alta de un nuevo examen en la oferta (CRUD administrativo).
  Future<Examen> crear(Examen examen);

  /// Modificación de un examen existente (CRUD administrativo).
  Future<Examen> actualizar(Examen examen);

  /// Baja de un examen de la oferta (CRUD administrativo).
  Future<void> eliminar(String id);

  /// Fuerza la sincronización del backend hacia la caché local.
  Future<void> sincronizar();
}
