import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/local/app_database.dart';
import 'package:gestion_ets/core/network/api_client.dart';
import 'package:gestion_ets/core/error/exceptions.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/exams/data/datasources/calendario_firestore_datasource.dart';
import 'package:gestion_ets/features/exams/data/datasources/examen_local_datasource.dart';
import 'package:gestion_ets/features/exams/data/datasources/examen_remote_datasource.dart';
import 'package:gestion_ets/features/exams/data/models/examen_model.dart';
import 'package:gestion_ets/features/exams/data/repositories/examen_repository_impl.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';

import '../helpers/datos_prueba.dart';

/// Caché local en memoria: reemplaza sqflite para probar el CRUD del
/// repositorio sin base de datos nativa (incluye la cola de pendientes).
class _LocalEnMemoria extends ExamenLocalDataSource {
  _LocalEnMemoria() : super(AppDatabase.instancia);

  final Map<String, ExamenModel> _store = <String, ExamenModel>{};
  final Map<String, EstadoSync> estados = <String, EstadoSync>{};

  bool _visible(String id) => estados[id] != EstadoSync.eliminado;

  @override
  Future<List<ExamenModel>> obtenerTodos() async =>
      _store.values.where((ExamenModel e) => _visible(e.id)).toList();

  @override
  Future<List<ExamenModel>> buscar(FiltrosExamen filtros) => obtenerTodos();

  @override
  Future<ExamenModel?> obtenerPorId(String id) async =>
      _visible(id) ? _store[id] : null;

  @override
  Future<void> guardarUno(
    ExamenModel examen, {
    EstadoSync estado = EstadoSync.sincronizado,
  }) async {
    _store[examen.id] = examen;
    estados[examen.id] = estado;
  }

  @override
  Future<void> eliminar(String id) async {
    _store.remove(id);
    estados.remove(id);
  }

  @override
  Future<void> marcarEliminado(String id) async {
    estados[id] = EstadoSync.eliminado;
  }

  @override
  Future<List<CambioPendiente>> obtenerPendientes() async => _store.values
      .where((ExamenModel e) => estados[e.id] != EstadoSync.sincronizado)
      .map((ExamenModel e) => CambioPendiente(e, estados[e.id]!))
      .toList();

  @override
  Future<void> confirmarSincronizado(String idLocal, ExamenModel? remoto) async {
    await eliminar(idLocal);
    if (remoto != null) {
      await guardarUno(remoto);
    }
  }

  @override
  Future<void> aplicarSincronizados(List<ExamenModel> remotos) async {
    _store.removeWhere(
      (String id, _) => estados[id] == EstadoSync.sincronizado,
    );
    estados.removeWhere((String _, EstadoSync e) => e == EstadoSync.sincronizado);
    for (final ExamenModel e in remotos) {
      if (!_store.containsKey(e.id)) {
        await guardarUno(e);
      }
    }
  }

  @override
  Future<void> reemplazarTodo(List<ExamenModel> examenes) async {
    _store.clear();
    estados.clear();
    for (final ExamenModel e in examenes) {
      await guardarUno(e);
    }
  }
}

/// Remoto "sin backend": fuerza el camino offline (persistencia local).
class _RemotoSinBackend extends ExamenRemoteDataSource {
  _RemotoSinBackend() : super(ApiClient());

  @override
  Future<List<ExamenModel>> obtenerExamenes() async =>
      throw const NoConnectionException();
  @override
  Future<ExamenModel> crear(ExamenModel examen) async =>
      throw const NoConnectionException();
  @override
  Future<ExamenModel> actualizar(ExamenModel examen) async =>
      throw const NoConnectionException();
  @override
  Future<void> eliminar(String id) async => throw const NoConnectionException();
}

/// Remoto que responde pero **rechaza** la operación (p. ej. 403).
class _RemotoQueRechaza extends _RemotoSinBackend {
  @override
  Future<ExamenModel> crear(ExamenModel examen) async =>
      throw const CredencialesInvalidasException('Sin permisos');
}

/// Remoto disponible que devuelve una oferta fija y acepta los cambios.
class _RemotoEnLinea extends ExamenRemoteDataSource {
  _RemotoEnLinea(this.oferta) : super(ApiClient());

  final List<ExamenModel> oferta;
  final List<String> subidos = <String>[];

  @override
  Future<List<ExamenModel>> obtenerExamenes() async => oferta;
  @override
  Future<ExamenModel> crear(ExamenModel examen) async {
    subidos.add(examen.id);
    oferta.add(examen);
    return examen;
  }

  @override
  Future<ExamenModel> actualizar(ExamenModel examen) async =>
      throw const NotFoundException();
  @override
  Future<void> eliminar(String id) async {}
}

/// Calendario oficial (Firestore) simulado.
class _CalendarioFalso implements CalendarioOficialDataSource {
  _CalendarioFalso(this.respuesta);

  /// Exámenes a devolver, o una excepción a lanzar.
  final Object respuesta;

  @override
  Future<List<ExamenModel>> obtenerExamenes() async {
    final Object r = respuesta;
    if (r is Exception) {
      throw r;
    }
    return r as List<ExamenModel>;
  }
}

/// Módulo Administrativo · CRUD Completo: Altas, Bajas, Cambios y Consultas de
/// la oferta de exámenes. Se prueba el flujo offline-first del repositorio.
void main() {
  late _LocalEnMemoria local;
  late ExamenRepository repo;

  setUp(() {
    local = _LocalEnMemoria();
    repo = ExamenRepositoryImpl(remoto: _RemotoSinBackend(), local: local);
  });

  test('Alta: crea y persiste localmente cuando no hay backend', () async {
    final Examen nuevo = examenDePrueba(id: 'n1', unidadAprendizaje: 'Cálculo');

    final Examen creado = await repo.crear(nuevo);

    expect(creado.id, 'n1');
    expect((await local.obtenerPorId('n1'))?.unidadAprendizaje, 'Cálculo');
  });

  test('Cambio: actualiza un examen existente', () async {
    await repo.crear(examenDePrueba(id: 'n1', unidadAprendizaje: 'Cálculo'));

    await repo.actualizar(
      examenDePrueba(id: 'n1', unidadAprendizaje: 'Cálculo Vectorial'),
    );

    expect((await local.obtenerPorId('n1'))?.unidadAprendizaje,
        'Cálculo Vectorial');
  });

  test('Baja: elimina el examen de la caché', () async {
    await repo.crear(examenDePrueba(id: 'n1'));
    await repo.eliminar('n1');
    expect(await local.obtenerPorId('n1'), isNull);
  });

  test('Consulta: obtenerTodos recurre a la caché cuando el remoto falla',
      () async {
    await repo.crear(examenDePrueba(id: 'n1'));
    await repo.crear(examenDePrueba(id: 'n2'));

    final List<Examen> todos = await repo.obtenerTodos();
    expect(todos.map((Examen e) => e.id).toSet(), <String>{'n1', 'n2'});
  });

  test('obtenerPorId de un id inexistente lanza un Failure', () async {
    expect(() => repo.obtenerPorId('no-existe'), throwsA(isA<Exception>()));
  });

  test('Un rechazo del servidor no se guarda localmente en silencio', () async {
    final ExamenRepository repoRechazo =
        ExamenRepositoryImpl(remoto: _RemotoQueRechaza(), local: local);

    await expectLater(
      () => repoRechazo.crear(examenDePrueba(id: 'n1')),
      throwsA(isA<Failure>()),
    );
    expect(await local.obtenerPorId('n1'), isNull);
  });

  test('Sincronizar sube los pendientes y no borra lo capturado offline',
      () async {
    await repo.crear(examenDePrueba(id: 'offline'));
    expect(local.estados['offline'], EstadoSync.pendiente);

    final _RemotoEnLinea remoto =
        _RemotoEnLinea(<ExamenModel>[ExamenModel.desdeEntidad(examenDePrueba(id: 'srv'))]);
    final ExamenRepository repoEnLinea =
        ExamenRepositoryImpl(remoto: remoto, local: local);

    await repoEnLinea.sincronizar();

    expect(remoto.subidos, <String>['offline']);
    expect(local.estados['offline'], EstadoSync.sincronizado);
    expect(await local.obtenerPorId('srv'), isNotNull);
    expect(await local.obtenerPorId('offline'), isNotNull);
  });

  test('Una baja offline se oculta y se aplica al sincronizar', () async {
    await local.guardarUno(ExamenModel.desdeEntidad(examenDePrueba(id: 'b1')));

    await repo.eliminar('b1');
    expect(await local.obtenerPorId('b1'), isNull);
    expect(local.estados['b1'], EstadoSync.eliminado);

    await ExamenRepositoryImpl(remoto: _RemotoEnLinea(<ExamenModel>[]), local: local)
        .sincronizar();
    expect(local.estados.containsKey('b1'), isFalse);
  });

  group('Calendario oficial (Firestore)', () {
    test('sincronizar descarga el calendario de Firestore aunque el '
        'backend de cambios no responda', () async {
      await repo.crear(examenDePrueba(id: 'pendiente'));
      final ExamenRepository conCalendario = ExamenRepositoryImpl(
        remoto: _RemotoSinBackend(),
        local: local,
        calendario: _CalendarioFalso(<ExamenModel>[
          ExamenModel.desdeEntidad(examenDePrueba(id: 'oficial')),
        ]),
      );

      await conCalendario.sincronizar();

      expect(await local.obtenerPorId('oficial'), isNotNull);
      // El cambio que no se pudo subir sigue en cola.
      expect(local.estados['pendiente'], EstadoSync.pendiente);
    });

    test('si Firestore falla no se borra lo guardado', () async {
      await local.guardarUno(ExamenModel.desdeEntidad(examenDePrueba(id: 'viejo')));
      final ExamenRepository conCalendario = ExamenRepositoryImpl(
        remoto: _RemotoSinBackend(),
        local: local,
        calendario: _CalendarioFalso(const NoConnectionException()),
      );

      await expectLater(conCalendario.sincronizar(), throwsA(isA<Failure>()));
      expect(await local.obtenerPorId('viejo'), isNotNull);
    });
  });
}
