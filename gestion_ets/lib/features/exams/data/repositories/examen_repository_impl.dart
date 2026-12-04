import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import '../datasources/calendario_firestore_datasource.dart';
import '../datasources/examen_local_datasource.dart';
import '../models/examen_model.dart';

/// Implementación *offline-first* de [ExamenRepository].
///
/// - Las consultas (`buscarExamenes`, `obtenerTodos`, `obtenerPorId`) leen
///   siempre de sqflite, sin tocar la red.
/// - [sincronizar] descarga el calendario oficial (de
///   [CalendarioOficialDataSource], es decir, Firestore) y reemplaza la
///   copia del teléfono.
///
/// Los exámenes no se crean ni se borran en la app: salen de la página
/// oficial. El administrador solo los corrige u oculta desde el Panel
/// (`CalendarioAdminRepository`).
class ExamenRepositoryImpl implements ExamenRepository {
  const ExamenRepositoryImpl({
    required ExamenLocalDataSource local,
    required CalendarioOficialDataSource calendario,
  })  : _local = local,
        _calendario = calendario;

  final ExamenLocalDataSource _local;
  final CalendarioOficialDataSource _calendario;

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
  Future<void> sincronizar() async {
    try {
      final List<ExamenModel> oficiales = await _calendario.obtenerExamenes();
      await _local.reemplazarTodo(oficiales);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }
}
