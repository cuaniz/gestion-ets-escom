import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/periodos/data/periodos_repository_impl.dart';
import 'package:gestion_ets/features/periodos/domain/entities/periodo_ets.dart';
import 'package:gestion_ets/features/periodos/domain/repositories/periodos_repository.dart';
import 'package:gestion_ets/features/periodos/presentation/periodo_form_screen.dart';
import 'package:gestion_ets/features/periodos/presentation/periodos_admin_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

class _RepoFalso implements PeriodosRepository {
  List<PeriodoEts> periodos = <PeriodoEts>[];
  PeriodoEts? guardado;

  @override
  Future<List<PeriodoEts>> listar() async => periodos;

  @override
  Future<void> guardar(PeriodoEts periodo) async => guardado = periodo;

  @override
  Future<void> eliminar(PeriodoEts periodo) async {}
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('PeriodoEts', () {
    test('el id es el mismo que usa el scraper', () {
      expect(
        const PeriodoEts(periodo: '2026-2', tipoPeriodo: TipoPeriodoEts.especial).id,
        '2026-2-especial',
      );
    });

    test('esPeriodoValido', () {
      expect(esPeriodoValido('2027-1'), isTrue);
      expect(esPeriodoValido('2027-3'), isFalse);
      expect(esPeriodoValido('27-1'), isFalse);
    });

    test('validarFechasPeriodo detecta rangos al revés', () {
      final PeriodoEts p = const PeriodoEts(
        periodo: '2027-1',
        tipoPeriodo: TipoPeriodoEts.ordinario,
      ).conFechas(
        inscripcionInicio: DateTime(2027, 1, 9),
        inscripcionFin: DateTime(2027, 1, 5),
      );
      expect(validarFechasPeriodo(p), 'La inscripción termina antes de empezar');
      expect(
        validarFechasPeriodo(p.conFechas(
          inscripcionInicio: DateTime(2027, 1, 5),
          inscripcionFin: DateTime(2027, 1, 9),
        )),
        isNull,
      );
    });
  });

  group('conversión con Firestore', () {
    test('lee lo del scraper y lo del administrador', () {
      final PeriodoEts p = periodoDesdeMapa('2026-2-especial', <String, dynamic>{
        'periodo': '2026-2',
        'tipoPeriodo': 'especial',
        'titulo': 'ETS Fuera de Calendario / Sem. 2026-2',
        'vigente': true,
        'totalMaterias': 173,
        'primerExamen': '2026-08-28',
        'ultimaRevision': Timestamp.fromDate(DateTime.utc(2026, 12, 4)),
        'inscripcionInicio': '2026-08-17',
      });
      expect(p.vigente, isTrue);
      expect(p.totalMaterias, 173);
      expect(p.primerExamen, DateTime(2026, 8, 28));
      expect(p.ultimaRevision!.toUtc(), DateTime.utc(2026, 12, 4));
      expect(p.inscripcionInicio, DateTime(2026, 8, 17));
      expect(p.tipoPeriodo, TipoPeriodoEts.especial);
    });

    test('al editar solo escribe fechas; al crear agrega lo básico', () {
      final PeriodoEts p = const PeriodoEts(
        periodo: '2027-1',
        tipoPeriodo: TipoPeriodoEts.ordinario,
      ).conFechas(inscripcionInicio: DateTime(2027, 1, 5));

      final Map<String, Object?> edicion = camposDelAdministrador(p, nuevo: false);
      expect(edicion['inscripcionInicio'], '2027-01-05');
      expect(edicion['inscripcionFin'], isNull);
      expect(edicion.containsKey('vigente'), isFalse);
      expect(edicion.containsKey('totalMaterias'), isFalse);

      final Map<String, Object?> alta = camposDelAdministrador(p, nuevo: true);
      expect(alta['vigente'], isFalse);
      expect(alta['titulo'], '2027-1 · Ordinario');
    });

    test('no deja borrar un periodo con exámenes de la página', () async {
      final PeriodosRepositoryImpl repo = PeriodosRepositoryImpl(
        firestore: () => throw StateError('no debe llegar a Firestore'),
      );
      await expectLater(
        repo.eliminar(const PeriodoEts(
          periodo: '2026-2',
          tipoPeriodo: TipoPeriodoEts.especial,
          totalMaterias: 173,
        )),
        throwsA(isA<ValidacionFailure>()),
      );
    });
  });

  test('resumenFechasPeriodo', () {
    const PeriodoEts p = PeriodoEts(periodo: '2027-1', tipoPeriodo: TipoPeriodoEts.ordinario);
    expect(resumenFechasPeriodo(p), 'Sin fechas del trámite');
    expect(
      resumenFechasPeriodo(p.conFechas(
        inscripcionInicio: DateTime(2027, 1, 5),
        inscripcionFin: DateTime(2027, 1, 9),
      )),
      'Inscripción: 05/01/2027 – 09/01/2027',
    );
  });

  group('pantallas', () {
    late _RepoFalso repo;

    Widget app(Widget hijo) => ProviderScope(
          overrides: <Override>[periodosRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(home: hijo),
        );

    setUp(() => repo = _RepoFalso());

    testWidgets('la lista marca el vigente y muestra sus fechas',
        (WidgetTester tester) async {
      repo.periodos = <PeriodoEts>[
        const PeriodoEts(
          periodo: '2026-2',
          tipoPeriodo: TipoPeriodoEts.especial,
          vigente: true,
          totalMaterias: 173,
        ),
      ];
      await tester.pumpWidget(app(const PeriodosAdminScreen()));
      await tester.pumpAndSettle();

      expect(find.text('2026-2 · Especial / fuera de calendario'), findsOneWidget);
      expect(find.text('Vigente'), findsOneWidget);
      expect(find.textContaining('173 materias'), findsOneWidget);
    });

    testWidgets('un periodo nuevo pide un semestre válido',
        (WidgetTester tester) async {
      // Pantalla alta, para que el botón Guardar quepa sin desplazarse.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const PeriodoFormScreen()));
      await tester.enterText(
        find.byKey(const ValueKey<String>('campo-semestre')),
        '2027',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2027-1 o 2027-2'), findsOneWidget);
      expect(repo.guardado, isNull);

      await tester.enterText(
        find.byKey(const ValueKey<String>('campo-semestre')),
        '2027-1',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(repo.guardado?.id, '2027-1-ordinario');
    });

    testWidgets('un periodo con exámenes no se puede borrar',
        (WidgetTester tester) async {
      await tester.pumpWidget(app(const PeriodoFormScreen(
        periodo: PeriodoEts(
          periodo: '2026-2',
          tipoPeriodo: TipoPeriodoEts.especial,
          totalMaterias: 173,
        ),
      )));
      expect(find.text('Borrar periodo'), findsNothing);
      expect(find.text('Fechas del periodo'), findsOneWidget);
    });
  });
}
