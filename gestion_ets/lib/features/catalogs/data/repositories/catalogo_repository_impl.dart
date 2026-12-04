import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/carrera.dart';
import '../../domain/entities/salon.dart';
import '../../domain/repositories/catalogo_repository.dart';
import '../datasources/catalogo_local_datasource.dart';
import '../models/carrera_model.dart';
import '../models/salon_model.dart';

/// Implementación de [CatalogoRepository] guardada en el teléfono (sqflite).
///
/// Los catálogos se siembran con los datos de la ESCOM y el administrador
/// los ajusta desde el Panel → Catálogos. No hay servidor: todo se lee y se
/// guarda en la base local.
class CatalogoRepositoryImpl implements CatalogoRepository {
  const CatalogoRepositoryImpl({required CatalogoLocalDataSource local})
      : _local = local;

  final CatalogoLocalDataSource _local;

  @override
  Future<List<Carrera>> obtenerCarreras() =>
      _protegido(_local.obtenerCarreras);

  @override
  Future<Carrera> crearCarrera(Carrera carrera) => _guardarCarrera(carrera);

  @override
  Future<Carrera> actualizarCarrera(Carrera carrera) =>
      _guardarCarrera(carrera);

  @override
  Future<void> eliminarCarrera(String id) =>
      _protegido(() => _local.eliminarCarrera(id));

  Future<Carrera> _guardarCarrera(Carrera carrera) => _protegido(() async {
        final CarreraModel modelo = CarreraModel.desdeEntidad(carrera);
        await _local.guardarCarrera(modelo);
        return modelo;
      });

  @override
  Future<List<Salon>> obtenerSalones() => _protegido(_local.obtenerSalones);

  @override
  Future<Salon> crearSalon(Salon salon) => _guardarSalon(salon);

  @override
  Future<Salon> actualizarSalon(Salon salon) => _guardarSalon(salon);

  @override
  Future<void> eliminarSalon(String id) =>
      _protegido(() => _local.eliminarSalon(id));

  Future<Salon> _guardarSalon(Salon salon) => _protegido(() async {
        final SalonModel modelo = SalonModel.desdeEntidad(salon);
        await _local.guardarSalon(modelo);
        return modelo;
      });

  /// Ejecuta [operacion] y traduce los errores de la base local a `Failure`.
  Future<T> _protegido<T>(Future<T> Function() operacion) async {
    try {
      return await operacion();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }
}
