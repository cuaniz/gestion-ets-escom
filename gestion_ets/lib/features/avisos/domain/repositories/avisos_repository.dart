import '../entities/aviso.dart';

/// Avisos oficiales en la nube (panel de administración, siempre en línea).
abstract interface class AvisosRepository {
  /// Todos los avisos: fijados primero y luego del más reciente al más
  /// antiguo.
  Future<List<Aviso>> listar();

  /// Crea el aviso (si no tiene id) o lo reemplaza.
  Future<void> guardar(Aviso aviso);

  Future<void> eliminar(String id);
}
