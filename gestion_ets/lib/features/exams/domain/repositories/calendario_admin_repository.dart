import '../entities/materia_oficial.dart';

/// Lo que el administrador puede hacer con el **calendario oficial**:
/// consultarlo tal como está en la nube, corregir materias y ocultarlas.
/// No hay altas ni bajas: los exámenes salen de la página oficial.
///
/// Siempre trabaja en línea (Firestore). Sin conexión lanza un `Failure`.
abstract interface class CalendarioAdminRepository {
  /// Materias de los periodos vigentes que siguen en la página, ordenadas
  /// por fecha y nombre.
  Future<List<MateriaOficial>> materiasVigentes();

  /// Guarda las correcciones de una materia (reemplaza las anteriores) y si
  /// está oculta. Un mapa vacío y `oculto: false` la dejan como la oficial.
  Future<void> guardarCorreccion(
    String id, {
    required Map<String, Object?> correcciones,
    required bool oculto,
  });
}
