import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/agenda/domain/cambios_mis_ets.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/cambios_mis_ets_provider.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/exams/data/datasources/calendario_firestore_datasource.dart';
import 'package:gestion_ets/features/exams/data/models/entrada_oficial_mapper.dart';
import 'package:gestion_ets/features/exams/data/models/examen_model.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/tarjeta_historial_cambios.dart';
import 'package:gestion_ets/features/notifications/domain/notificacion_service.dart';
import 'package:gestion_ets/features/notifications/presentation/providers/notificacion_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/datos_prueba.dart';

class _ServicioFalso implements NotificacionService {
  final List<String> mostradas = <String>[];
  final Map<int, DateTime> programadas = <int, DateTime>{};

  @override
  Future<void> inicializar() async {}

  @override
  Future<bool> solicitarPermisos() async => true;

  @override
  Future<void> programar({
    required int id,
    required String titulo,
    required String cuerpo,
    required DateTime fechaHora,
  }) async =>
      programadas[id] = fechaHora;

  @override
  Future<void> mostrarAhora({required int id, required String titulo, required String cuerpo}) async =>
      mostradas.add('$titulo|$cuerpo');

  @override
  Future<void> cancelar(int id) async => programadas.remove(id);
}

/// Repositorio que cambia su contenido al sincronizar.
class _RepoFalso extends Fake implements ExamenRepository {
  _RepoFalso(this.actuales, this.trasSincronizar);

  List<Examen> actuales;
  final List<Examen> trasSincronizar;

  @override
  Future<List<Examen>> obtenerTodos() async => actuales;

  @override
  Future<void> sincronizar() async => actuales = trasSincronizar;
}

Examen _so({String salon = '4113', DateTime? fecha, String nota = '', String periodo = '2026-2'}) =>
    examenDePrueba(
      id: 'so',
      unidadAprendizaje: 'Sistemas Operativos',
      salonNombre: salon,
      fecha: fecha ?? DateTime(2027, 1, 11, 9),
    ).copyWith(notaProfesor: nota, periodo: periodo);

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('CambioExamen', () {
    test('ida y vuelta por JSON (columna de SQLite)', () {
      final List<CambioExamen> cambios = <CambioExamen>[
        CambioExamen(fecha: DateTime.utc(2026, 8, 2, 10), campo: 'salon', antes: '4113', despues: '2105'),
      ];
      final List<CambioExamen> leidos =
          CambioExamen.listaDesdeJson(CambioExamen.listaAJson(cambios));
      expect(leidos.single.etiqueta, 'Salón');
      expect(leidos.single.despues, '2105');
      expect(leidos.single.fecha.toUtc(), DateTime.utc(2026, 8, 2, 10));
      expect(CambioExamen.listaAJson(const <CambioExamen>[]), '');
      expect(CambioExamen.listaDesdeJson('no es json'), isEmpty);
    });

    test('la fila local conserva los cambios', () {
      final ExamenModel m = ExamenModel.desdeEntidad(_so().copyWith(cambios: <CambioExamen>[
        CambioExamen(fecha: DateTime(2026, 8, 2), campo: 'nota', antes: 'a', despues: 'b'),
      ]));
      expect(ExamenModel.desdeFilaLocal(m.aFilaLocal()).cambios.single.campo, 'nota');
      expect(ExamenModel.desdeFilaLocal(<String, dynamic>{...m.aFilaLocal(), 'cambios': null}).cambios,
          isEmpty);
    });

    test('el calendario de Firestore trae el historial (con Timestamp)', () {
      final List<ExamenModel> examenes = examenesDelCalendario(
        <PeriodoDescargado>[
          PeriodoDescargado(
            id: '2026-2-especial',
            datos: const <String, dynamic>{'periodo': '2026-2'},
            examenes: <Map<String, dynamic>>[
              <String, dynamic>{
                'clave': 'so-isc-2020',
                'materia': 'SISTEMAS OPERATIVOS',
                'carrera': 'ISC',
                'plan': '2020',
                'fecha': '2026-08-28',
                'franjas': <Object?>[
                  <String, dynamic>{'inicio': 480, 'fin': 600},
                ],
                'salon': '2105',
                'enPagina': true,
                'cambios': <Object?>[
                  <String, dynamic>{
                    'fecha': Timestamp.fromDate(DateTime.utc(2026, 8, 2)),
                    'campo': 'salon',
                    'antes': '4113',
                    'despues': '2105',
                  },
                  <String, dynamic>{'campo': 'sin fecha'},
                ],
              },
            ],
          ),
        ],
        EntradaOficialMapper(),
      );
      expect(examenes.single.cambios.single.antes, '4113');
    });
  });

  group('detectarCambiosMisEts', () {
    test('salón, fecha y nota en un solo aviso', () {
      final List<CambioMisEts> c = detectarCambiosMisEts(
        <String, Examen>{'so': _so()},
        <String, Examen>{
          'so': _so(salon: '2105', fecha: DateTime(2027, 1, 12, 13), nota: 'Traer proyecto'),
        },
      );
      expect(c.single.cambioFecha, isTrue);
      expect(c.single.descripcion, startsWith('Sistemas Operativos cambió del salón 4113 al 2105'));
      expect(c.single.descripcion, contains('13:00'));
      expect(c.single.descripcion, contains('nota nueva'));
    });

    test('sin cambios no avisa', () {
      expect(detectarCambiosMisEts(<String, Examen>{'so': _so()}, <String, Examen>{'so': _so()}),
          isEmpty);
    });

    test('un examen real que desaparece se avisa; uno de prueba, no', () {
      expect(
        detectarCambiosMisEts(<String, Examen>{'so': _so()}, const <String, Examen>{})
            .single
            .retirado,
        isTrue,
      );
      expect(
        detectarCambiosMisEts(<String, Examen>{'so': _so(periodo: '')}, const <String, Examen>{}),
        isEmpty,
      );
    });

    test('texto de la notificación', () {
      final List<CambioMisEts> dos = <CambioMisEts>[
        const CambioMisEts(examenId: 'a', materia: 'A', descripcion: 'A cambió'),
        const CambioMisEts(examenId: 'b', materia: 'B', descripcion: 'B cambió'),
      ];
      expect(textoNotificacionCambios(dos).titulo, 'Cambiaron 2 ETS de Mis ETS');
      expect(textoNotificacionCambios(dos).cuerpo, 'A cambió\nB cambió');
      expect(textoNotificacionCambios(dos.take(1).toList()).titulo, 'Cambió un ETS de Mis ETS');
    });
  });

  group('sincronizarYAvisarCambios', () {
    late SharedPreferences prefs;
    late _ServicioFalso servicio;

    Future<List<CambioMisEts>> sincronizar(
      _RepoFalso repo, {
      String? cuenta = 'ana',
      Set<String> misEts = const <String>{'so'},
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        if (cuenta != null) 'examenes_favoritos.$cuenta': misEts.toList(),
      });
      prefs = await SharedPreferences.getInstance();
      servicio = _ServicioFalso();
      final ProviderContainer c = ProviderContainer(overrides: <Override>[
        preferenciasProvider.overrideWithValue(prefs),
        examenRepositoryProvider.overrideWithValue(repo),
        notificacionServiceProvider.overrideWithValue(servicio),
        idCuentaActivaProvider.overrideWithValue(cuenta),
      ]);
      addTearDown(c.dispose);
      final FutureProvider<List<CambioMisEts>> p =
          FutureProvider<List<CambioMisEts>>(sincronizarYAvisarCambios);
      return c.read(p.future);
    }

    test('avisa y mueve los recordatorios si cambió la hora', () async {
      final DateTime nueva = DateTime(2027, 1, 11, 15);
      final List<CambioMisEts> c =
          await sincronizar(_RepoFalso(<Examen>[_so()], <Examen>[_so(fecha: nueva)]));
      expect(c, hasLength(1));
      expect(servicio.mostradas.single, startsWith('Cambió un ETS de Mis ETS|'));
      expect(servicio.programadas[idRecordatorio('so', 'ana', 24)],
          nueva.subtract(const Duration(hours: 24)));
    });

    test('solo mira los exámenes de Mis ETS', () async {
      final Examen otro = examenDePrueba(id: 'otro', salonNombre: '1');
      final List<CambioMisEts> c = await sincronizar(
        _RepoFalso(<Examen>[_so(), otro], <Examen>[_so(), examenDePrueba(id: 'otro', salonNombre: '2')]),
      );
      expect(c, isEmpty);
      expect(servicio.mostradas, isEmpty);
    });

    test('sin sesión solo sincroniza', () async {
      final _RepoFalso repo = _RepoFalso(<Examen>[_so()], <Examen>[_so(salon: 'X')]);
      expect(await sincronizar(repo, cuenta: null), isEmpty);
      expect(repo.actuales.single.salonNombre, 'X');
    });
  });

  testWidgets('el detalle muestra el historial, el más reciente primero', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TarjetaHistorialCambios(cambios: <CambioExamen>[
          CambioExamen(fecha: DateTime(2026, 8, 1), campo: 'salon', antes: '4113', despues: '2105'),
          CambioExamen(fecha: DateTime(2026, 8, 3), campo: 'nota', antes: '', despues: 'Traer USB'),
        ]),
      ),
    ));
    expect(find.text('Historial de cambios (2)'), findsOneWidget);
    expect(find.textContaining('Último: nota'), findsOneWidget);
    await tester.tap(find.text('Historial de cambios (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Antes: 4113'), findsOneWidget);
    expect(find.text('Ahora: Traer USB'), findsOneWidget);
    expect(find.text('Antes: (vacío)'), findsOneWidget);
  });

  testWidgets('sin cambios no se muestra nada', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: TarjetaHistorialCambios(cambios: <CambioExamen>[])),
    ));
    expect(find.byType(ExpansionTile), findsNothing);
  });
}
