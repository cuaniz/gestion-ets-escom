import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import '../datasources/calendario_firestore_datasource.dart';
import '../datasources/examen_local_datasource.dart';
import '../datasources/examen_remote_datasource.dart';
import '../models/examen_model.dart';

/// Implementación *offline-first* de [ExamenRepository].
///
/// - Las consultas (`buscarExamenes`, `obtenerTodos`, `obtenerPorId`) leen
///   siempre de sqflite, sin tocar la red.
/// - Altas, cambios y bajas van primero al backend; solo si el backend **no
///   está disponible** (ver [esFallaDeConexion]) se guardan localmente como
///   pendientes. Un rechazo del servidor se propaga como [Failure].
/// - [sincronizar] intenta subir los pendientes y después descarga el
///   calendario oficial (de [CalendarioOficialDataSource], es decir,
///   Firestore), sin borrar los cambios que siguen en cola.
class ExamenRepositoryImpl implements ExamenRepository {
  const ExamenRepositoryImpl({
    required ExamenRemoteDataSource remoto,
    required ExamenLocalDataSource local,
    CalendarioOficialDataSource? calendario,
  })  : _remoto = remoto,
        _local = local,
        _calendario = calendario;

  final ExamenRemoteDataSource _remoto;
  final ExamenLocalDataSource _local;

  /// Fuente del calendario oficial. Si es `null` se descarga de [_remoto]
  /// (comportamiento anterior, usado en pruebas).
  final CalendarioOficialDataSource? _calendario;

  @override
  Future<List<Examen>> buscarExamenes(FiltrosExamen filtros) async {
    try {
      return await _local.buscar(filtros);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<List<Examen>> obtenerTodos() async {
    // Solo caché local: la red se usa únicamente en [sincronizar], que la
    // capa de presentación ejecuta una vez al abrir la app y al refrescar.
    // Así ninguna pantalla espera el timeout del backend para mostrarse.
    try {
      return await _local.obtenerTodos();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<Examen> obtenerPorId(String id) async {
    try {
      final ExamenModel? local = await _local.obtenerPorId(id);
      if (local != null) {
        return local;
      }
      throw const NotFoundException('No se encontró el examen solicitado');
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<Examen> crear(Examen examen) async {
    final ExamenModel modelo = ExamenModel.desdeEntidad(examen);
    try {
      final ExamenModel creado = await _remoto.crear(modelo);
      await _local.guardarUno(creado);
      return creado;
    } on Exception catch (error) {
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      return _guardarPendiente(modelo);
    }
  }

  @override
  Future<Examen> actualizar(Examen examen) async {
    final ExamenModel modelo = ExamenModel.desdeEntidad(examen);
    try {
      final ExamenModel actualizado = await _remoto.actualizar(modelo);
      await _local.guardarUno(actualizado);
      return actualizado;
    } on Exception catch (error) {
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      return _guardarPendiente(modelo);
    }
  }

  @override
  Future<void> eliminar(String id) async {
    try {
      try {
        await _remoto.eliminar(id);
      } on NotFoundException {
        // Ya no existe en el backend (p. ej. alta local nunca subida).
      }
      await _local.eliminar(id);
    } on Exception catch (error) {
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      try {
        await _local.marcarEliminado(id);
      } on Exception catch (errorLocal) {
        throw mapearAFailure(errorLocal);
      }
    }
  }

  Future<Examen> _guardarPendiente(ExamenModel modelo) async {
    try {
      await _local.guardarUno(modelo, estado: EstadoSync.pendiente);
      return modelo;
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<void> sincronizar() async {
    try {
      try {
        await _subirPendientes();
      } on Exception catch (error) {
        // Si los cambios del administrador no se pueden subir por falta de
        // conexión, se quedan en cola y de todos modos se descarga el
        // calendario (viene de otro servidor).
        if (_calendario == null || !esFallaDeConexion(error)) {
          rethrow;
        }
      }
      final List<ExamenModel> remotos = _calendario == null
          ? await _remoto.obtenerExamenes()
          : await _calendario.obtenerExamenes();
      await _local.aplicarSincronizados(remotos);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  /// Sube la cola de cambios hechos sin conexión. Si el backend vuelve a
  /// fallar por conexión se detiene (lanza); si rechaza un cambio concreto,
  /// ese cambio se conserva en la cola y se continúa con los demás.
  Future<void> _subirPendientes() async {
    final List<CambioPendiente> pendientes = await _local.obtenerPendientes();
    for (final CambioPendiente cambio in pendientes) {
      final ExamenModel examen = cambio.examen;
      try {
        if (cambio.estado == EstadoSync.eliminado) {
          try {
            await _remoto.eliminar(examen.id);
          } on NotFoundException {
            // Nunca llegó al backend: basta con quitarlo localmente.
          }
          await _local.confirmarSincronizado(examen.id, null);
        } else {
          ExamenModel servidor;
          try {
            servidor = await _remoto.actualizar(examen);
          } on NotFoundException {
            servidor = await _remoto.crear(examen);
          }
          await _local.confirmarSincronizado(examen.id, servidor);
        }
      } on Exception catch (error) {
        if (esFallaDeConexion(error) || error is CacheException) {
          rethrow;
        }
        // Rechazado por el servidor: se queda pendiente para revisión.
      }
    }
  }
}
