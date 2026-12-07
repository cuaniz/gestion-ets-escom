import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/dashboard/domain/estadisticas_dashboard.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';

import '../helpers/datos_prueba.dart';

/// Módulo Administrativo · Panel de Control (Dashboard): estadísticas rápidas,
/// p. ej. cuántos exámenes hay por carrera.
void main() {
  group('EstadisticasDashboard.calcular', () {
    test('cuenta el total y agrupa por carrera y por turno', () {
      final List<Examen> examenes = <Examen>[
        examenDePrueba(id: '1', carreraNombre: 'ISC', turno: Turno.matutino),
        examenDePrueba(id: '2', carreraNombre: 'ISC', turno: Turno.vespertino),
        examenDePrueba(id: '3', carreraNombre: 'LCD', turno: Turno.matutino),
      ];

      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(examenes);

      expect(stats.totalExamenes, 3);

      final Map<String, int> porCarrera = <String, int>{
        for (final ConteoPorEtiqueta c in stats.examenesPorCarrera)
          c.etiqueta: c.total,
      };
      expect(porCarrera['ISC'], 2);
      expect(porCarrera['LCD'], 1);

      final Map<String, int> porTurno = <String, int>{
        for (final ConteoPorEtiqueta c in stats.examenesPorTurno)
          c.etiqueta: c.total,
      };
      expect(porTurno['Matutino'], 2);
      expect(porTurno['Vespertino'], 1);
    });

    test('cuenta una sola vez la materia que tiene dos horarios', () {
      final List<Examen> examenes = <Examen>[
        examenDePrueba(id: 'so-0', unidadAprendizaje: 'SO', turno: Turno.matutino),
        examenDePrueba(id: 'so-1', unidadAprendizaje: 'SO', turno: Turno.vespertino),
        examenDePrueba(id: 'redes-0', unidadAprendizaje: 'Redes'),
      ];

      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(examenes);

      expect(stats.totalExamenes, 3);
      expect(stats.totalMaterias, 2);
    });

    test('ordena las carreras de mayor a menor cantidad', () {
      final List<Examen> examenes = <Examen>[
        examenDePrueba(id: '1', carreraNombre: 'LCD'),
        examenDePrueba(id: '2', carreraNombre: 'ISC'),
        examenDePrueba(id: '3', carreraNombre: 'ISC'),
        examenDePrueba(id: '4', carreraNombre: 'ISC'),
      ];

      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(examenes);

      expect(stats.examenesPorCarrera.first.etiqueta, 'ISC');
      expect(stats.examenesPorCarrera.first.total, 3);
    });

    test('próximos exámenes: solo futuros, ordenados y máximo 5', () {
      final DateTime ahora = DateTime.now();
      final List<Examen> examenes = <Examen>[
        examenDePrueba(id: 'pasado', fecha: ahora.subtract(const Duration(days: 2))),
        for (int i = 0; i < 7; i++)
          examenDePrueba(id: 'f$i', fecha: ahora.add(Duration(days: i + 1))),
      ];

      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(examenes);

      expect(stats.proximosExamenes.length, 5,
          reason: 'Se limita a los 5 más próximos');
      expect(
        stats.proximosExamenes.any((Examen e) => e.id == 'pasado'),
        isFalse,
        reason: 'No debe incluir exámenes ya pasados',
      );
      // Verifica orden cronológico ascendente.
      for (int i = 0; i < stats.proximosExamenes.length - 1; i++) {
        expect(
          stats.proximosExamenes[i].fecha
              .isBefore(stats.proximosExamenes[i + 1].fecha),
          isTrue,
        );
      }
    });

    test('lista vacía no truena y da estadísticas en cero', () {
      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(<Examen>[]);
      expect(stats.totalExamenes, 0);
      expect(stats.examenesPorCarrera, isEmpty);
      expect(stats.examenesPorTipo, isEmpty);
      expect(stats.examenesPorDia, isEmpty);
      expect(stats.proximosExamenes, isEmpty);
    });

    test('agrupa exámenes por tipo de periodo ETS y por día', () {
      final List<Examen> examenes = <Examen>[
        examenDePrueba(
          id: '1',
          fecha: DateTime(2026, 7, 6, 9),
          tipoPeriodo: TipoPeriodoEts.ordinario,
        ),
        examenDePrueba(
          id: '2',
          fecha: DateTime(2026, 7, 6, 16),
          tipoPeriodo: TipoPeriodoEts.especial,
        ),
        examenDePrueba(
          id: '3',
          fecha: DateTime(2026, 7, 8, 9),
          tipoPeriodo: TipoPeriodoEts.ordinario,
        ),
      ];

      final EstadisticasDashboard stats =
          EstadisticasDashboard.calcular(examenes);

      final Map<String, int> porTipo = <String, int>{
        for (final ConteoPorEtiqueta c in stats.examenesPorTipo)
          c.etiqueta: c.total,
      };
      expect(porTipo['Ordinario'], 2);
      expect(porTipo['Especial'], 1);

      expect(stats.examenesPorDia.length, 2);
      expect(stats.examenesPorDia.first.etiqueta, '06/07/2026');
      expect(stats.examenesPorDia.first.total, 2);
      expect(stats.examenesPorDia.last.etiqueta, '08/07/2026');
      expect(stats.examenesPorDia.last.total, 1);
    });
  });
}
