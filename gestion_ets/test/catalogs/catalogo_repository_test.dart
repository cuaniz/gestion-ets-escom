import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/error/exceptions.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/core/local/app_database.dart';
import 'package:gestion_ets/features/catalogs/data/datasources/catalogo_local_datasource.dart';
import 'package:gestion_ets/features/catalogs/data/models/carrera_model.dart';
import 'package:gestion_ets/features/catalogs/data/repositories/catalogo_repository_impl.dart';
import 'package:gestion_ets/features/catalogs/domain/entities/carrera.dart';

/// Catálogo local en memoria (solo carreras; los salones siguen el mismo
/// camino en el repositorio).
class _CatalogoEnMemoria extends CatalogoLocalDataSource {
  _CatalogoEnMemoria() : super(AppDatabase.instancia);

  final Map<String, CarreraModel> carreras = <String, CarreraModel>{};
  bool fallar = false;

  @override
  Future<List<CarreraModel>> obtenerCarreras() async {
    if (fallar) {
      throw const CacheException('sin base');
    }
    return carreras.values.toList();
  }

  @override
  Future<void> guardarCarrera(CarreraModel carrera) async =>
      carreras[carrera.id] = carrera;

  @override
  Future<void> eliminarCarrera(String id) async => carreras.remove(id);
}

/// Panel → Catálogos: las carreras se guardan en el teléfono, sin servidor.
void main() {
  late _CatalogoEnMemoria local;
  late CatalogoRepositoryImpl repo;

  setUp(() {
    local = _CatalogoEnMemoria();
    repo = CatalogoRepositoryImpl(local: local);
  });

  const Carrera isc = Carrera(id: 'isc', clave: 'ISC', nombre: 'Sistemas');

  test('alta, cambio y baja se guardan localmente', () async {
    await repo.crearCarrera(isc);
    expect(local.carreras['isc']?.nombre, 'Sistemas');

    await repo.actualizarCarrera(
      const Carrera(id: 'isc', clave: 'ISC', nombre: 'Ing. en Sistemas'),
    );
    expect((await repo.obtenerCarreras()).single.nombre, 'Ing. en Sistemas');

    await repo.eliminarCarrera('isc');
    expect(await repo.obtenerCarreras(), isEmpty);
  });

  test('un error de la base local llega como Failure', () async {
    local.fallar = true;
    await expectLater(repo.obtenerCarreras(), throwsA(isA<Failure>()));
  });
}
