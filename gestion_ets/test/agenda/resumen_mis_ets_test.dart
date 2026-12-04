import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/agenda/domain/resumen_mis_ets.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';

import '../helpers/datos_prueba.dart';

/// Resumen que muestra la pantalla de Inicio: próximo ETS, pago, avance del
/// trámite, traslapes y agenda por día.
void main() {
  final DateTime ahora = DateTime(2027, 1, 8, 10);

  ResumenMisEts calcular(
    List<Examen> examenes, {
    Map<String, SeguimientoExamen> seguimientos =
        const <String, SeguimientoExamen>{},
    DateTime? momento,
  }) {
    return ResumenMisEts.calcular(
      examenes: examenes,
      seguimientos: seguimientos,
      costoPorExamen: 100,
      ahora: momento ?? ahora,
    );
  }

  test('sin ETS el resumen está vacío', () {
    final ResumenMisEts r = calcular(const <Examen>[]);
    expect(r.estaVacio, isTrue);
    expect(r.proximo, isNull);
    expect(r.todosPresentados, isFalse);
    expect(r.totalPago, 0);
  });

  test('el próximo ETS es el más cercano y cuenta los días naturales', () {
    final ResumenMisEts r = calcular(<Examen>[
      examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 13, 9)),
      examenDePrueba(id: 'a', fecha: DateTime(2027, 1, 11, 16)),
    ]);
    expect(r.proximo?.id, 'a');
    expect(r.diasParaProximo, 3);
    expect(r.textoCuentaRegresiva, 'En 3 días');
    expect(r.totalPago, 200);
  });

  test('un ETS en curso sigue siendo el próximo; "Hoy" y "Mañana"', () {
    final ResumenMisEts enCurso = calcular(
      <Examen>[examenDePrueba(fecha: DateTime(2027, 1, 11, 9))],
      momento: DateTime(2027, 1, 11, 10),
    );
    expect(enCurso.textoCuentaRegresiva, 'Hoy');

    final ResumenMisEts manana = calcular(
      <Examen>[examenDePrueba(fecha: DateTime(2027, 1, 12, 7))],
      momento: DateTime(2027, 1, 11, 23),
    );
    expect(manana.textoCuentaRegresiva, 'Mañana');
  });

  test('si todos ya pasaron, no hay próximo', () {
    final ResumenMisEts r = calcular(
      <Examen>[examenDePrueba(fecha: DateTime(2027, 1, 11, 9))],
      momento: DateTime(2027, 1, 20),
    );
    expect(r.proximo, isNull);
    expect(r.todosPresentados, isTrue);
  });

  test('cuenta los ETS registrados en SAES y los pendientes', () {
    final ResumenMisEts r = calcular(
      <Examen>[
        examenDePrueba(id: 'a', fecha: DateTime(2027, 1, 11, 9)),
        examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 12, 9)),
        examenDePrueba(id: 'c', fecha: DateTime(2027, 1, 13, 9)),
      ],
      seguimientos: const <String, SeguimientoExamen>{
        'a': SeguimientoExamen(examenId: 'a', paso: PasoTramiteEts.validado),
        'b': SeguimientoExamen(examenId: 'b', paso: PasoTramiteEts.pagado),
      },
    );
    expect(r.registradosEnSaes, 1);
    expect(r.sinRegistrar.map((Examen e) => e.id), <String>['b', 'c']);
  });

  test('detecta traslapes (mismo día y turno) y agrupa por día', () {
    final ResumenMisEts r = calcular(<Examen>[
      examenDePrueba(id: 'a', fecha: DateTime(2027, 1, 11, 8)),
      examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 11, 11)),
      examenDePrueba(
        id: 'c',
        fecha: DateTime(2027, 1, 11, 16),
        turno: Turno.vespertino,
      ),
      examenDePrueba(id: 'd', fecha: DateTime(2027, 1, 12, 8)),
    ]);
    expect(r.traslapes, hasLength(1),
        reason: 'a y b: mismo día y matutino; c es vespertino; d es otro día');
    expect(r.traslapes.single.a.id, 'a');
    expect(r.traslapes.single.b.id, 'b');
    expect(r.porDia, hasLength(2));
    expect(r.porDia.first.examenes, hasLength(3));
    expect(r.porDia.last.dia, DateTime(2027, 1, 12));
  });
}
