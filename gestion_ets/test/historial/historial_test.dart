import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/dashboard/domain/estadisticas_dashboard.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/historial/data/historial_repository.dart';
import 'package:gestion_ets/features/historial/domain/estadisticas_periodo.dart';
import 'package:gestion_ets/features/historial/presentation/historial_provider.dart';
import 'package:gestion_ets/features/historial/presentation/historial_screen.dart';
import 'package:gestion_ets/features/periodos/domain/entities/periodo_ets.dart';
import 'package:gestion_ets/features/periodos/domain/repositories/periodos_repository.dart';
import 'package:intl/date_symbol_data_local.dart';

Examen _examen(
  String materia, {
  String id = '',
  String carrera = 'ISC',
  String coordinador = '',
  int dia = 11,
  int hora = 9,
  bool? requiereProyecto,
  String proyectoUrl = '',
  bool requiereCorreo = false,
}) =>
    Examen(
      id: id.isEmpty ? '$materia-$carrera-$hora' : id,
      unidadAprendizaje: materia,
      carreraId: carrera,
      carreraNombre: carrera,
      semestre: 0,
      fecha: DateTime(2027, 1, dia, hora),
      turno: hora < 14 ? Turno.matutino : Turno.vespertino,
      salonId: '1',
      salonNombre: '1105',
      profesorEvaluador: coordinador,
      plan: '2020',
      requiereProyecto: requiereProyecto,
      proyectoUrl: proyectoUrl,
      requiereCorreo: requiereCorreo,
    );

class _PeriodosFalsos implements PeriodosRepository {
  _PeriodosFalsos(this.periodos);
  final List<PeriodoEts> periodos;

  @override
  Future<List<PeriodoEts>> listar() async => periodos;

  @override
  Future<void> guardar(PeriodoEts periodo) async {}

  @override
  Future<void> eliminar(PeriodoEts periodo) async {}
}

class _HistorialFalso implements HistorialRepository {
  _HistorialFalso(this.porPeriodo);
  final Map<String, Object> porPeriodo;
  final List<String> pedidos = <String>[];

  @override
  Future<List<Examen>> examenesDe(String periodoId) async {
    pedidos.add(periodoId);
    final Object r = porPeriodo[periodoId] ?? <Examen>[];
    if (r is Failure) {
      throw r;
    }
    return r as List<Examen>;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('EstadisticasPeriodo', () {
    final EstadisticasPeriodo est = EstadisticasPeriodo.calcular(<Examen>[
      _examen('Cálculo', coordinador: 'José Pérez', hora: 9, requiereProyecto: true),
      _examen('Cálculo', coordinador: 'José Pérez', hora: 15),
      _examen('Física', coordinador: 'JOSE PEREZ', proyectoUrl: 'https://x'),
      _examen('Química', coordinador: 'Ana', requiereProyecto: false, proyectoUrl: 'https://y'),
      _examen('Cálculo', carrera: 'LCD', coordinador: 'Ana', requiereCorreo: true),
      _examen('Ética'),
    ]);

    test('los horarios de una materia cuentan como una sola', () {
      expect(est.totalHorarios, 6);
      expect(est.materias.length, 5);
      expect(est.materias.map((MateriaDelPeriodo m) => m.materia),
          <String>['Cálculo', 'Cálculo', 'Ética', 'Física', 'Química']);
    });

    test('materias por carrera', () {
      expect(
        est.materiasPorCarrera.map((ConteoPorEtiqueta c) => '${c.etiqueta}:${c.total}'),
        <String>['ISC:4', 'LCD:1'],
      );
    });

    test('coordinadores frecuentes: se juntan sin acentos ni mayúsculas', () {
      expect(
        est.coordinadoresFrecuentes.map((ConteoPorEtiqueta c) => '${c.etiqueta}:${c.total}'),
        <String>['Ana:2', 'José Pérez:2'],
      );
    });

    test('piden proyecto: lo dice la nota, o hay enlace y la nota no lo niega', () {
      expect(est.conProyecto.map((MateriaDelPeriodo m) => m.materia), <String>['Cálculo', 'Física']);
      expect(est.totalPidenCorreo, 1);
    });

    test('máximo 10 coordinadores', () {
      final EstadisticasPeriodo muchos = EstadisticasPeriodo.calcular(<Examen>[
        for (int i = 0; i < 15; i++) _examen('M$i', coordinador: 'C$i'),
      ]);
      expect(muchos.coordinadoresFrecuentes.length, EstadisticasPeriodo.maximoCoordinadores);
    });

    test('periodo vacío', () {
      final EstadisticasPeriodo vacio = EstadisticasPeriodo.calcular(const <Examen>[]);
      expect(vacio.materias, isEmpty);
      expect(vacio.coordinadoresFrecuentes, isEmpty);
    });
  });

  test('filtrarPorMateria ignora acentos y mayúsculas', () {
    final List<Examen> lista = <Examen>[_examen('Cálculo Aplicado'), _examen('Física')];
    expect(filtrarPorMateria(lista, 'CALCULO').single.unidadAprendizaje, 'Cálculo Aplicado');
    expect(filtrarPorMateria(lista, '  ').length, 2);
  });

  group('HistorialScreen', () {
    const PeriodoEts vigente = PeriodoEts(
      periodo: '2026-2',
      tipoPeriodo: TipoPeriodoEts.especial,
      vigente: true,
      totalMaterias: 173,
    );
    const PeriodoEts pasado = PeriodoEts(
      periodo: '2026-1',
      tipoPeriodo: TipoPeriodoEts.ordinario,
      totalMaterias: 150,
    );
    const PeriodoEts sinPagina = PeriodoEts(
      periodo: '2027-1',
      tipoPeriodo: TipoPeriodoEts.ordinario,
    );

    Future<_HistorialFalso> montar(
      WidgetTester tester, {
      List<PeriodoEts> periodos = const <PeriodoEts>[sinPagina, vigente, pasado],
      Map<String, Object>? examenes,
    }) async {
      final _HistorialFalso historial = _HistorialFalso(examenes ??
          <String, Object>{
            vigente.id: <Examen>[
              _examen('Sistemas Operativos', coordinador: 'Ada', requiereProyecto: true),
              _examen('Cálculo', coordinador: 'Ada', dia: 12),
            ],
            pasado.id: <Examen>[_examen('Física Vieja')],
          });
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          periodosRepositoryProvider.overrideWithValue(_PeriodosFalsos(periodos)),
          historialRepositoryProvider.overrideWithValue(historial),
        ],
        child: const MaterialApp(home: HistorialScreen()),
      ));
      await tester.pumpAndSettle();
      return historial;
    }

    testWidgets('abre el vigente con estadísticas y calendario', (WidgetTester tester) async {
      final _HistorialFalso h = await montar(tester);
      expect(h.pedidos, <String>[vigente.id]);
      // Pestaña Calendario: una tarjeta por materia.
      expect(find.text('Sistemas Operativos'), findsOneWidget);
      expect(find.text('Pidió proyecto'), findsOneWidget);

      await tester.tap(find.text('Estadísticas'));
      await tester.pumpAndSettle();
      expect(find.text('materias'), findsOneWidget);
      expect(find.text('piden proyecto'), findsOneWidget);
      expect(find.text('Materias por periodo'), findsOneWidget);
      expect(find.text('Coordinadores frecuentes'), findsOneWidget);
      // El periodo sin exámenes (creado a mano) no se ofrece.
      expect(find.textContaining('2027-1'), findsNothing);
    });

    testWidgets('cambiar de periodo y buscar materia', (WidgetTester tester) async {
      final _HistorialFalso h = await montar(tester);
      await tester.tap(find.byKey(const ValueKey<String>('selector-periodo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pasado.nombre).last);
      await tester.pumpAndSettle();
      expect(h.pedidos, <String>[vigente.id, pasado.id]);
      expect(find.text('Física Vieja'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'quimica');
      await tester.pump();
      expect(find.text('Ninguna materia coincide.'), findsOneWidget);
    });

    testWidgets('tocar un examen muestra su detalle', (WidgetTester tester) async {
      await montar(tester);
      await tester.tap(find.text('Sistemas Operativos'));
      await tester.pumpAndSettle();
      expect(find.text('Coordinador: Ada'), findsOneWidget);
    });

    testWidgets('sin internet muestra el error con reintentar', (WidgetTester tester) async {
      await montar(tester, examenes: <String, Object>{
        vigente.id: const SinConexionFailure('Sin conexión a internet'),
      });
      expect(find.text('Sin conexión a internet'), findsOneWidget);
      // Las barras por periodo no necesitan los exámenes.
      await tester.tap(find.text('Estadísticas'));
      await tester.pumpAndSettle();
      expect(find.text('Materias por periodo'), findsOneWidget);
    });

    testWidgets('los dos horarios de una materia van en una sola tarjeta',
        (WidgetTester tester) async {
      await montar(tester, examenes: <String, Object>{
        vigente.id: <Examen>[
          _examen('Redes', hora: 8),
          _examen('Redes', hora: 14),
          _examen('Bases de Datos', hora: 8),
        ],
      });
      expect(find.text('Redes'), findsOneWidget);
      expect(find.text('08:00–10:00 y 14:00–16:00'), findsOneWidget);
      expect(find.text('ISC'), findsNWidgets(2), reason: 'carrera en mayúsculas');
      // Dentro del día van en orden alfabético.
      expect(
        tester.getTopLeft(find.text('Bases de Datos')).dy,
        lessThan(tester.getTopLeft(find.text('Redes')).dy),
      );
    });

    testWidgets('muestra 15 materias y "Ver más" agrega las demás',
        (WidgetTester tester) async {
      await montar(tester, examenes: <String, Object>{
        vigente.id: <Examen>[
          for (int i = 0; i < 20; i++)
            _examen('Materia ${i.toString().padLeft(2, '0')}'),
        ],
      });
      expect(find.text('Materia 14'), findsOneWidget);
      expect(find.text('Materia 15'), findsNothing);
      expect(find.text('Mostrando 15 de 20 materias'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('ver-mas')));
      await tester.pumpAndSettle();
      expect(find.text('Materia 19'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ver-mas')), findsNothing);
    });

    testWidgets('sin periodos con datos', (WidgetTester tester) async {
      await montar(tester, periodos: const <PeriodoEts>[sinPagina]);
      expect(find.text('Todavía no hay calendarios guardados.'), findsOneWidget);
    });
  });
}
