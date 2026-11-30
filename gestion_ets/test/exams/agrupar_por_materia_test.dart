import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/lista_materias_agrupadas.dart';

import '../helpers/datos_prueba.dart';

/// El buscador muestra **una tarjeta por materia** con sus horarios, en lugar
/// de una tarjeta por examen.
void main() {
  test('junta los dos turnos de la misma materia en un solo grupo', () {
    final List<MateriaOfertada> materias = agruparPorMateria(<Examen>[
      examenDePrueba(
        id: 'v',
        unidadAprendizaje: 'Cálculo',
        turno: Turno.vespertino,
        fecha: DateTime(2027, 1, 11, 16),
      ),
      examenDePrueba(id: 'm', unidadAprendizaje: 'Cálculo', fecha: DateTime(2027, 1, 11, 9)),
      examenDePrueba(id: 'bd', unidadAprendizaje: 'Bases de Datos'),
    ]);

    expect(materias, hasLength(2));
    final MateriaOfertada calculo = materias.first;
    expect(calculo.unidadAprendizaje, 'Cálculo');
    expect(calculo.opciones.map((Examen e) => e.id), <String>['m', 'v'],
        reason: 'Las opciones se ordenan por fecha y hora');
    expect(calculo.mismoDia, isTrue);
  });

  test('la misma materia en otra carrera es otro grupo', () {
    final List<MateriaOfertada> materias = agruparPorMateria(<Examen>[
      examenDePrueba(id: 'a', unidadAprendizaje: 'Cálculo', carreraId: 'ISC'),
      examenDePrueba(id: 'b', unidadAprendizaje: 'cálculo ', carreraId: 'LCD'),
    ]);
    expect(materias, hasLength(2));
  });

  test('detecta cuando los horarios caen en días distintos', () {
    final MateriaOfertada materia = agruparPorMateria(<Examen>[
      examenDePrueba(id: 'a', fecha: DateTime(2027, 1, 11, 9)),
      examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 12, 9)),
    ]).single;
    expect(materia.mismoDia, isFalse);
  });

  test('sin exámenes no hay grupos', () {
    expect(agruparPorMateria(const <Examen>[]), isEmpty);
  });
}
