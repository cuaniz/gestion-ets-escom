import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/exams/data/datasources/calendario_firestore_datasource.dart';
import 'package:gestion_ets/features/exams/data/models/entrada_oficial_mapper.dart';
import 'package:gestion_ets/features/exams/data/repositories/calendario_admin_repository_impl.dart';
import 'package:gestion_ets/features/exams/domain/entities/materia_oficial.dart';
import 'package:gestion_ets/features/exams/domain/repositories/calendario_admin_repository.dart';
import 'package:gestion_ets/features/exams/presentation/providers/calendario_admin_provider.dart';
import 'package:gestion_ets/features/exams/presentation/providers/examen_search_provider.dart';
import 'package:gestion_ets/features/exams/presentation/screens/calendario_admin_screen.dart';
import 'package:gestion_ets/features/exams/presentation/screens/correccion_materia_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Datos oficiales de una materia (como los deja el scraper).
Map<String, Object?> oficial() => <String, Object?>{
      'clave': 'sistemas-operativos-isc-2020',
      'materia': 'SISTEMAS OPERATIVOS',
      'carrera': 'ISC',
      'plan': '2020',
      'periodo': '2026-2',
      'fecha': '2026-08-28',
      'franjas': <Object?>[
        <String, Object?>{'inicio': 480, 'fin': 600},
        <String, Object?>{'inicio': 840, 'fin': 960},
      ],
      'horarioTexto': '8:00 a 10:00 y 14:00 a 16:00',
      'salon': '2105/LS2',
      'salonAnterior': '4113',
      'coordinador': 'COORDINADOR 3',
      'correo': '',
      'nota': '',
      'proyectoUrl': '',
      'guiaUrl': '',
      'requiereProyecto': null,
      'requiereCorreo': false,
    };

class _RepoFalso implements CalendarioAdminRepository {
  List<MateriaOficial> materias = <MateriaOficial>[];
  String? idGuardado;
  Map<String, Object?>? correccionesGuardadas;
  bool? ocultoGuardado;
  Failure? fallar;

  @override
  Future<List<MateriaOficial>> materiasVigentes() async =>
      ordenarMaterias(materias);

  @override
  Future<void> guardarCorreccion(
    String id, {
    required Map<String, Object?> correcciones,
    required bool oculto,
  }) async {
    if (fallar != null) {
      throw fallar!;
    }
    idGuardado = id;
    correccionesGuardadas = correcciones;
    ocultoGuardado = oculto;
    // Como la nube: la siguiente lectura ya trae la corrección.
    materias = <MateriaOficial>[
      for (final MateriaOficial m in materias)
        m.id == id
            ? MateriaOficial(
                id: id,
                oficial: m.oficial,
                correcciones: correcciones,
                oculto: oculto,
              )
            : m,
    ];
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('calcularCorrecciones', () {
    test('solo guarda lo que cambió', () {
      final Map<String, Object?> editado = <String, Object?>{
        'fecha': '2026-08-28',
        'coordinador': 'COORDINADOR 3',
        'nota': 'Traer calculadora',
        'correo': '',
      };
      expect(calcularCorrecciones(oficial(), editado),
          <String, Object?>{'nota': 'Traer calculadora'});
    });

    test('un texto vacío equivale a un campo que no existe', () {
      expect(
        calcularCorrecciones(<String, Object?>{}, <String, Object?>{'nota': ''}),
        isEmpty,
      );
    });

    test('al corregir el salón, el oficial pasa a ser el anterior', () {
      expect(
        calcularCorrecciones(oficial(), <String, Object?>{'salon': '1105'}),
        <String, Object?>{'salon': '1105', 'salonAnterior': '2105/LS2'},
      );
    });

    test('al corregir el horario también cambia el texto del horario', () {
      final Map<String, Object?> c = calcularCorrecciones(
        oficial(),
        <String, Object?>{'franjas': franjasDesdeTexto('9:00 a 11:00')},
      );
      expect(c['franjas'], <Object?>[
        <String, Object?>{'inicio': 540, 'fin': 660},
      ]);
      expect(c['horarioTexto'], '9:00 a 11:00');
    });

    test('el mismo horario oficial no es corrección', () {
      expect(
        calcularCorrecciones(oficial(), <String, Object?>{
          'franjas': franjasDesdeTexto('8:00 a 10:00 y 14:00 a 16:00'),
        }),
        isEmpty,
      );
    });

    test('requiereProyecto distingue "no" de "no lo dice"', () {
      expect(
        calcularCorrecciones(oficial(), <String, Object?>{'requiereProyecto': false}),
        <String, Object?>{'requiereProyecto': false},
      );
    });
  });

  group('horarios', () {
    test('franjasDesdeTexto acepta varios formatos', () {
      expect(franjasDesdeTexto('8:00-10:00, 14:00-16:00'), hasLength(2));
      expect(franjasDesdeTexto('8:00 a 10:00'), hasLength(1));
      expect(franjasDesdeTexto('8:00'), isNull);
      expect(franjasDesdeTexto('10:00 a 8:00'), isNull);
      expect(franjasDesdeTexto(''), isNull);
    });

    test('textoDeFranjas', () {
      expect(textoDeFranjas(oficial()['franjas']),
          '8:00 a 10:00 y 14:00 a 16:00');
      expect(textoDeFranjas(null), '');
    });
  });

  group('MateriaOficial', () {
    test('el valor corregido gana al oficial', () {
      final MateriaOficial m = MateriaOficial(
        id: 'x',
        oficial: oficial(),
        correcciones: const <String, Object?>{'salon': '1105'},
      );
      expect(m.salon, '1105');
      expect(m.estaCorregido('salon'), isTrue);
      expect(m.estaCorregido('fecha'), isFalse);
      expect(m.horario, '8:00 a 10:00 y 14:00 a 16:00');
    });

    test('materiaDesdeDocumento separa lo oficial de lo del administrador', () {
      final MateriaOficial m = materiaDesdeDocumento('x', <String, dynamic>{
        ...oficial(),
        'correcciones': <Object?, Object?>{'salon': '1105'},
        'oculto': true,
        'corregidoPor': 'admin',
      });
      expect(m.oficial.containsKey('correcciones'), isFalse);
      expect(m.oficial.containsKey('corregidoPor'), isFalse);
      expect(m.correcciones, <String, Object?>{'salon': '1105'});
      expect(m.oculto, isTrue);
    });

    test('filtrarMaterias busca sin acentos y por cambios', () {
      final List<MateriaOficial> materias = <MateriaOficial>[
        MateriaOficial(
          id: 'a',
          oficial: <String, Object?>{...oficial(), 'materia': 'CÁLCULO'},
        ),
        MateriaOficial(id: 'b', oficial: oficial(), oculto: true),
      ];
      expect(filtrarMaterias(materias, texto: 'calculo'), hasLength(1));
      expect(
        filtrarMaterias(materias, soloConCambios: true).single.id,
        'b',
      );
    });
  });

  test('la app de los alumnos no muestra las materias ocultas', () {
    final List<Map<String, dynamic>> docs = <Map<String, dynamic>>[
      <String, dynamic>{...oficial(), 'enPagina': true, 'oculto': true},
    ];
    expect(
      examenesDelCalendario(<PeriodoDescargado>[
        PeriodoDescargado(
          id: '2026-2-especial',
          datos: const <String, dynamic>{'periodo': '2026-2'},
          examenes: docs,
        ),
      ], EntradaOficialMapper()),
      isEmpty,
    );
  });

  group('formulario de corrección', () {
    late _RepoFalso repo;

    Future<void> abrir(WidgetTester tester, MateriaOficial materia) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          calendarioAdminRepositoryProvider.overrideWithValue(repo),
          sincronizacionExamenesProvider.overrideWith((Ref ref) async => null),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CorreccionMateriaScreen(materia: materia),
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    setUp(() => repo = _RepoFalso());

    testWidgets('guarda solo el campo corregido y si está oculta',
        (WidgetTester tester) async {
      await abrir(tester, MateriaOficial(id: 'so', oficial: oficial()));

      expect(find.text('Oficial: 2105/LS2'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey<String>('campo-salon')), '1105');
      await tester.tap(find.text('Ocultar en la app'));
      await tester.tap(find.text('Guardar corrección'));
      await tester.pumpAndSettle();

      expect(repo.idGuardado, 'so');
      expect(repo.correccionesGuardadas,
          <String, Object?>{'salon': '1105', 'salonAnterior': '2105/LS2'});
      expect(repo.ocultoGuardado, isTrue);
      expect(find.text('abrir'), findsOneWidget, reason: 'vuelve a la lista');
    });

    testWidgets('no deja guardar un horario o una fecha inválidos',
        (WidgetTester tester) async {
      await abrir(tester, MateriaOficial(id: 'so', oficial: oficial()));

      await tester.enterText(find.byKey(const ValueKey<String>('campo-franjas')), 'en la tarde');
      await tester.enterText(find.byKey(const ValueKey<String>('campo-fecha')), '28/08/2026');
      await tester.tap(find.text('Guardar corrección'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Escribe las horas'), findsOneWidget);
      expect(find.textContaining('AAAA-MM-DD, p. ej.'), findsOneWidget);
      expect(repo.idGuardado, isNull);
    });

    testWidgets('si no se puede guardar avisa y no cierra',
        (WidgetTester tester) async {
      repo.fallar = const SinConexionFailure('Sin conexión a internet');
      await abrir(tester, MateriaOficial(id: 'so', oficial: oficial()));

      await tester.tap(find.text('Guardar corrección'));
      await tester.pumpAndSettle();

      expect(find.text('Sin conexión a internet'), findsOneWidget);
      expect(find.text('Corregir materia'), findsOneWidget);
    });
  });

  group('calendario del administrador', () {
    late _RepoFalso repo;

    Future<void> abrirCalendario(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          calendarioAdminRepositoryProvider.overrideWithValue(repo),
          sincronizacionExamenesProvider.overrideWith((Ref ref) async => null),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CalendarioAdminScreen()),
        ),
      ));
      await tester.pumpAndSettle();
    }

    setUp(() {
      repo = _RepoFalso()
        ..materias = <MateriaOficial>[
          MateriaOficial(id: 'so', oficial: oficial()),
          MateriaOficial(
            id: 'redes',
            oficial: <String, Object?>{...oficial(), 'materia': 'REDES'},
            correcciones: const <String, Object?>{'fecha': '2026-08-27'},
          ),
        ];
    });

    testWidgets('agrupa por día y marca las corregidas con texto',
        (WidgetTester tester) async {
      await abrirCalendario(tester);

      expect(find.text('Jueves 27 de agosto de 2026'), findsOneWidget);
      expect(find.text('Viernes 28 de agosto de 2026'), findsOneWidget);
      expect(find.text('1 materia'), findsNWidgets(2));
      expect(find.text('Corregida'), findsOneWidget);
      expect(find.text('1 corregidas u ocultas'), findsOneWidget);
    });

    testWidgets('al cambiar la fecha la materia pasa al otro día',
        (WidgetTester tester) async {
      await abrirCalendario(tester);

      await tester.tap(find.text('SISTEMAS OPERATIVOS'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey<String>('campo-fecha')), '2026-08-27');
      await tester.tap(find.text('Guardar corrección'));
      await tester.pumpAndSettle();

      expect(repo.correccionesGuardadas, <String, Object?>{'fecha': '2026-08-27'});
      expect(find.text('Viernes 28 de agosto de 2026'), findsNothing);
      expect(find.text('2 materias'), findsOneWidget);
      expect(find.text('Corregida'), findsNWidgets(2));

      // El resaltado se quita solo después de unos segundos.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });

  test('tituloDia: fecha larga con mayúscula, o el texto si no se lee', () {
    expect(tituloDia('2026-08-28'), 'Viernes 28 de agosto de 2026');
    expect(tituloDia(''), 'Sin fecha');
    expect(tituloDia('pronto'), 'pronto');
  });
}
