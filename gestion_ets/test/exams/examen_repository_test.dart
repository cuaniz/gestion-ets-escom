import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/error/exceptions.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/core/local/app_database.dart';
import 'package:gestion_ets/features/exams/data/datasources/calendario_firestore_datasource.dart';
import 'package:gestion_ets/features/exams/data/datasources/examen_local_datasource.dart';
import 'package:gestion_ets/features/exams/data/models/examen_model.dart';
import 'package:gestion_ets/features/exams/data/repositories/examen_repository_impl.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';

import '../helpers/datos_prueba.dart';

/// Caché local en memoria: reemplaza sqflite para probar el repositorio sin
/// base de datos nativa.
class _LocalEnMemoria extends ExamenLocalDataSource {
  _LocalEnMemoria() : super(AppDatabase.instancia);

  final Map<String, ExamenModel> guardados = <String, ExamenModel>{};

  @override
  Future<List<ExamenModel>> obtenerTodos() async => guardados.values.toList();

  @override
  Future<List<ExamenModel>> buscar(FiltrosExamen filtros) async =>
      guardados.values
          .where((ExamenModel e) => filtros.coincideFecha(e.fecha))
          .toList();

  @override
  Future<ExamenModel?> obtenerPorId(String id) async => guardados[id];

  @override
  Future<void> reemplazarTodo(List<ExamenModel> examenes) async {
    guardados
      ..clear()
      ..addEntries(
        examenes.map((ExamenModel e) => MapEntry<String, ExamenModel>(e.id, e)),
      );
  }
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

ExamenModel _modelo(String id) => ExamenModel.desdeEntidad(examenDePrueba(id: id));

/// Repositorio de exámenes: lee del teléfono y se actualiza con el
/// calendario oficial de Firestore.
void main() {
  late _LocalEnMemoria local;

  setUp(() => local = _LocalEnMemoria());

  ExamenRepository repo(Object respuestaCalendario) => ExamenRepositoryImpl(
        local: local,
        calendario: _CalendarioFalso(respuestaCalendario),
      );

  test('sincronizar reemplaza la copia local por el calendario oficial',
      () async {
    await local.reemplazarTodo(<ExamenModel>[_modelo('viejo')]);

    await repo(<ExamenModel>[_modelo('oficial1'), _modelo('oficial2')])
        .sincronizar();

    final List<Examen> todos = await repo(<ExamenModel>[]).obtenerTodos();
    expect(todos.map((Examen e) => e.id), unorderedEquals(<String>['oficial1', 'oficial2']));
  });

  test('si Firestore falla no se borra lo guardado', () async {
    await local.reemplazarTodo(<ExamenModel>[_modelo('viejo')]);

    await expectLater(
      repo(const NoConnectionException()).sincronizar(),
      throwsA(isA<Failure>()),
    );
    expect(await local.obtenerPorId('viejo'), isNotNull);
  });

  test('las consultas leen la copia local', () async {
    await local.reemplazarTodo(<ExamenModel>[_modelo('a'), _modelo('b')]);
    final ExamenRepository r = repo(const NoConnectionException());

    expect((await r.obtenerPorId('a')).id, 'a');
    expect(await r.buscarExamenes(const FiltrosExamen()), hasLength(2));
  });

  test('obtenerPorId de un examen que no existe lanza Failure', () async {
    await expectLater(
      repo(<ExamenModel>[]).obtenerPorId('no-existe'),
      throwsA(isA<Failure>()),
    );
  });
}
