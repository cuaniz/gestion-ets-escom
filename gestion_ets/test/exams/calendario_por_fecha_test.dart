import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';
import 'package:gestion_ets/features/exams/presentation/providers/examen_search_provider.dart';
import 'package:gestion_ets/features/exams/presentation/screens/examen_detalle_screen.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/etiquetas_examen.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/filtros_busqueda_bar.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/lista_materias_agrupadas.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/datos_prueba.dart';

/// F1.1: calendario agrupado por fecha, filtro por fecha, etiquetas y correo
/// al coordinador.
void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  final Examen lunesTarde = examenDePrueba(
    id: 'a',
    unidadAprendizaje: 'Redes',
    fecha: DateTime(2027, 1, 11, 16),
  );
  final Examen lunesTemprano = examenDePrueba(
    id: 'b',
    unidadAprendizaje: 'Cálculo',
    fecha: DateTime(2027, 1, 11, 8),
  );
  final Examen martes = examenDePrueba(
    id: 'c',
    unidadAprendizaje: 'Álgebra',
    fecha: DateTime(2027, 1, 12, 8),
  );

  group('agruparPorFecha', () {
    test('un grupo por día, en orden, y dentro por hora', () {
      final List<DiaDeExamenes> dias = agruparPorFecha(
        agruparPorMateria(<Examen>[martes, lunesTarde, lunesTemprano]),
      );

      expect(dias.map((DiaDeExamenes d) => d.dia),
          <DateTime>[DateTime(2027, 1, 11), DateTime(2027, 1, 12)]);
      expect(
        dias.first.materias.map((MateriaOfertada m) => m.unidadAprendizaje),
        <String>['Cálculo', 'Redes'],
      );
    });
  });

  group('filtro por fecha', () {
    test('coincideFecha ignora la hora', () {
      final FiltrosExamen filtros = FiltrosExamen(fecha: DateTime(2027, 1, 11));
      expect(filtros.coincideFecha(DateTime(2027, 1, 11, 16, 30)), isTrue);
      expect(filtros.coincideFecha(DateTime(2027, 1, 12, 8)), isFalse);
      expect(const FiltrosExamen().coincideFecha(DateTime(2027)), isTrue);
    });

    test('cuenta como filtro activo y se puede quitar', () {
      final FiltrosExamen filtros = FiltrosExamen(fecha: DateTime(2027, 1, 11));
      expect(filtros.estaVacio, isFalse);
      expect(contarFiltrosActivos(filtros), 1);
      expect(filtros.copyWith(limpiarFecha: true).fecha, isNull);
      expect(filtros.copyWith(turno: Turno.vespertino).fecha, isNotNull);
    });

    test('diasConExamenes devuelve días distintos ordenados', () {
      expect(
        diasConExamenes(<Examen>[martes, lunesTarde, lunesTemprano]),
        <DateTime>[DateTime(2027, 1, 11), DateTime(2027, 1, 12)],
      );
    });

    testWidgets('el panel muestra los días y avisa al elegir uno',
        (WidgetTester tester) async {
      DateTime? elegido;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PanelFiltrosEts(
              filtros: const FiltrosExamen(),
              carreras: const [],
              onCarreraCambiada: (_) {},
              onSemestreCambiado: (_) {},
              onTurnoCambiado: (_) {},
              onTipoPeriodoCambiado: (_) {},
              onLimpiar: () {},
              dias: <DateTime>[DateTime(2027, 1, 11), DateTime(2027, 1, 12)],
              onFechaCambiada: (DateTime? d) => elegido = d,
            ),
          ),
        ),
      ));

      expect(find.text('Fecha'), findsOneWidget);
      await tester.tap(find.text('lun 11 de ene'));
      expect(elegido, DateTime(2027, 1, 11));
    });
  });

  group('etiquetas', () {
    test('avisosDe junta los avisos de todos los horarios', () {
      expect(avisosDe(<Examen>[lunesTarde]), isEmpty);
      expect(
        avisosDe(<Examen>[
          lunesTarde.copyWith(requiereProyecto: true),
          lunesTemprano.copyWith(requiereCorreo: true, salonAnterior: '4113'),
        ]),
        <AvisoExamen>[
          AvisoExamen.requiereProyecto,
          AvisoExamen.enviarCorreo,
          AvisoExamen.cambioDeSalon,
        ],
      );
      expect(
        avisosDe(<Examen>[lunesTarde.copyWith(requiereProyecto: false)]),
        isEmpty,
        reason: '"No se requiere proyecto" no lleva etiqueta',
      );
    });

    test('descripcionMateria omite el semestre desconocido', () {
      expect(
        descripcionMateria(lunesTarde.copyWith(semestre: 0, plan: '2020')),
        'Ingeniería en Sistemas Computacionales · plan 2020',
      );
      expect(descripcionMateria(lunesTarde.copyWith(semestre: 4)),
          '4.º semestre · Ingeniería en Sistemas Computacionales');
    });

    testWidgets('la lista muestra encabezados por día, etiquetas y el '
        'cambio de salón', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListaMateriasAgrupadas(
              materias: agruparPorMateria(<Examen>[
                lunesTemprano.copyWith(
                  requiereProyecto: true,
                  salonNombre: '2105',
                  salonAnterior: '4113',
                ),
                martes,
              ]),
              onAbrirDetalle: (_) {},
            ),
          ),
        ),
      ));

      expect(find.text('Lunes 11 de enero de 2027'), findsOneWidget);
      expect(find.text('Martes 12 de enero de 2027'), findsOneWidget);
      expect(find.text('Requiere proyecto'), findsOneWidget);
      expect(find.text('Cambió de salón'), findsOneWidget);
      expect(find.textContaining('Salón 2105 (antes 4113)'), findsOneWidget);
    });
  });

  group('correo al coordinador', () {
    test('el asunto lleva materia, carrera, plan y periodo', () {
      final Examen examen = lunesTarde.copyWith(
        unidadAprendizaje: 'SISTEMAS OPERATIVOS',
        carreraId: 'isc',
        plan: '2020',
        periodo: '2026-2',
      );
      expect(asuntoCorreoCoordinador(examen),
          'ETS SISTEMAS OPERATIVOS (ISC, plan 2020) - periodo 2026-2');
      expect(asuntoCorreoCoordinador(lunesTarde.copyWith(carreraId: 'iia')),
          'ETS Redes (IIA)');
    });

    test('el cuerpo saluda al coordinador y deja espacio para nombre y '
        'boleta', () {
      final String cuerpo = cuerpoCorreoCoordinador(lunesTarde);
      expect(cuerpo, startsWith('Buen día, M. en C. Ada Lovelace:'));
      expect(cuerpo, contains('Redes'));
      expect(cuerpo, contains('16:00 h'));
      expect(cuerpo, contains('Boleta:'));
    });
  });
}
