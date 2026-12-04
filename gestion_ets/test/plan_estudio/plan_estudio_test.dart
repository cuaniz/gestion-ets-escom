import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/agenda/domain/respaldo_mis_ets.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/agenda_provider.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/notifications/domain/notificacion_service.dart';
import 'package:gestion_ets/features/plan_estudio/data/plan_estudio_local_datasource.dart';
import 'package:gestion_ets/features/plan_estudio/domain/plan_estudio.dart';
import 'package:gestion_ets/features/plan_estudio/domain/recordatorios_estudio.dart';
import 'package:gestion_ets/features/plan_estudio/presentation/plan_estudio_provider.dart';
import 'package:gestion_ets/features/plan_estudio/presentation/plan_estudio_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/datos_prueba.dart';

class _RespaldoFalso implements RespaldoRepository {
  RespaldoMisEts? subido;

  @override
  Future<RespaldoMisEts?> descargar() async => null;

  @override
  Future<void> subir(RespaldoMisEts respaldo) async => subido = respaldo;
}

class _ServicioFalso implements NotificacionService {
  final Map<int, (String, DateTime)> programadas = <int, (String, DateTime)>{};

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
      programadas[id] = (cuerpo, fechaHora);

  @override
  Future<void> mostrarAhora({required int id, required String titulo, required String cuerpo}) async {}

  @override
  Future<void> cancelar(int id) async => programadas.remove(id);
}

PlanEstudio _plan(int temas, {int estudiados = 0, DateTime? creadoEn, String examenId = 'e1'}) =>
    PlanEstudio(
      examenId: examenId,
      creadoEn: creadoEn ?? DateTime(2027, 1, 1),
      temas: <TemaEstudio>[
        for (int i = 0; i < temas; i++)
          TemaEstudio(id: 't$i', titulo: 'Tema $i', estudiado: i < estudiados),
      ],
    );

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  final DateTime ahora = DateTime(2027, 1, 1, 10);
  // Examen el 6 de enero: se estudia del 1 al 5 (5 días).
  final DateTime examen = DateTime(2027, 1, 6, 9);

  group('captura de temas', () {
    test('limpiarTema quita viñetas y numeración', () {
      expect(limpiarTema('  1. Procesos'), 'Procesos');
      expect(limpiarTema('2.3) Hilos'), 'Hilos');
      expect(limpiarTema('1.2 Memoria'), 'Memoria');
      expect(limpiarTema('• Planificación'), 'Planificación');
      expect(limpiarTema('- Archivos'), 'Archivos');
      expect(limpiarTema('2D y 3D'), '2D y 3D');
    });

    test('agrega sin vacíos ni repetidos, en orden', () {
      final PlanEstudio p = PlanEstudio(examenId: 'e', creadoEn: ahora)
          .conTemasNuevos(<String>['1. Procesos', '', 'Hilos', 'procesos'], ahora: ahora)
          .conTemasNuevos(<String>['HILOS', 'Memoria'], ahora: ahora.add(const Duration(seconds: 1)));
      expect(p.temas.map((TemaEstudio t) => t.titulo), <String>['Procesos', 'Hilos', 'Memoria']);
      expect(p.temas.map((TemaEstudio t) => t.id).toSet(), hasLength(3));
    });

    test('ida y vuelta por JSON', () {
      final Map<String, PlanEstudio> planes = <String, PlanEstudio>{'e1': _plan(2, estudiados: 1)};
      final Map<String, PlanEstudio> leidos =
          planesDesdeJson(jsonDecode(jsonEncode(planesAJson(planes))));
      expect(leidos['e1']!.estudiados, 1);
      expect(leidos['e1']!.examenId, 'e1');
      expect(leidos['e1']!.creadoEn, DateTime(2027, 1, 1));
    });
  });

  group('reparto', () {
    test('días de estudio: de hoy al día anterior al examen', () {
      expect(diasDeEstudio(ahora, examen), hasLength(5));
      expect(diasDeEstudio(ahora, DateTime(2027, 1, 2, 9)), <DateTime>[DateTime(2027, 1, 1)]);
      expect(diasDeEstudio(ahora, DateTime(2027, 1, 1, 18)), <DateTime>[DateTime(2027, 1, 1)]);
      expect(diasDeEstudio(ahora, DateTime(2027, 1, 1, 8)), isEmpty);
    });

    test('lo más parejo posible, los primeros días llevan uno más', () {
      final Map<DateTime, List<TemaEstudio>> r = repartirTemas(_plan(7), ahora, examen);
      expect(r.values.map((List<TemaEstudio> l) => l.length), <int>[2, 2, 1, 1, 1]);
      expect(r.values.first.first.titulo, 'Tema 0');
    });

    test('pocos temas: un tema por día desde hoy', () {
      final Map<DateTime, List<TemaEstudio>> r = repartirTemas(_plan(2), ahora, examen);
      expect(r.keys, <DateTime>[DateTime(2027, 1, 1), DateTime(2027, 1, 2)]);
    });

    test('solo reparte lo pendiente y se reacomoda si se atrasa', () {
      // Dos días después sin estudiar: 10 temas en 3 días.
      final DateTime despues = DateTime(2027, 1, 3, 10);
      final PlanEstudio plan = _plan(10);
      expect(repartirTemas(plan, despues, examen).values.map((List<TemaEstudio> l) => l.length),
          <int>[4, 3, 3]);
      expect(temasEsperados(plan, despues, examen), 4);
      expect(vaAtrasado(plan, despues, examen), isTrue);
      expect(vaAtrasado(_plan(10, estudiados: 4), despues, examen), isFalse);
      expect(repartirTemas(_plan(10, estudiados: 4), despues, examen).values.expand((List<TemaEstudio> l) => l),
          hasLength(6));
    });

    test('el primer día nunca va atrasado; después del examen tampoco', () {
      expect(vaAtrasado(_plan(10), ahora, examen), isFalse);
      expect(vaAtrasado(_plan(10), DateTime(2027, 1, 7), examen), isFalse);
    });
  });

  group('recordatorios diarios', () {
    final Examen so = examenDePrueba(id: 'so', unidadAprendizaje: 'SO', fecha: examen);
    final Examen calc = examenDePrueba(id: 'c', unidadAprendizaje: 'Cálculo', fecha: DateTime(2027, 1, 3, 9));

    test('un aviso por día con los temas de todos los planes', () {
      final List<RecordatorioEstudio> r = planificarRecordatoriosEstudio(
        planes: <String, PlanEstudio>{
          'so': _plan(5, examenId: 'so'),
          'c': _plan(2, examenId: 'c'),
          'sin-examen': _plan(3, examenId: 'sin-examen'),
        },
        examenes: <Examen>[so, calc],
        ahora: ahora,
        minutosDelDia: 19 * 60,
      );
      expect(r, hasLength(5));
      expect(r.first.fechaHora, DateTime(2027, 1, 1, 19));
      expect(r.first.cuerpo, 'SO: Tema 0\nCálculo: Tema 0');
      expect(r[1].cuerpo, 'SO: Tema 1\nCálculo: Tema 1');
      expect(r.last.cuerpo, 'SO: Tema 4');
    });

    test('si ya pasó la hora de hoy empieza mañana', () {
      final List<RecordatorioEstudio> r = planificarRecordatoriosEstudio(
        planes: <String, PlanEstudio>{'so': _plan(5, examenId: 'so')},
        examenes: <Examen>[so],
        ahora: ahora,
        minutosDelDia: 8 * 60,
      );
      expect(r.first.dia, DateTime(2027, 1, 2));
    });
  });

  group('respaldo en la nube', () {
    test('lleva los planes y no agrega el campo si no hay', () {
      final RespaldoMisEts con = RespaldoMisEts(planesEstudio: <String, PlanEstudio>{'e1': _plan(1)});
      final RespaldoMisEts leido =
          RespaldoMisEts.fromJson(jsonDecode(jsonEncode(con.toJson())) as Map<String, dynamic>);
      expect(leido.planesEstudio['e1']!.temas.single.titulo, 'Tema 0');
      expect(con.estaVacio, isFalse);
      expect(const RespaldoMisEts().toJson().containsKey('planesEstudio'), isFalse);
    });

    test('al combinar gana el plan del teléfono', () {
      final RespaldoMisEts r = combinarRespaldo(
        RespaldoMisEts(planesEstudio: <String, PlanEstudio>{'a': _plan(1, examenId: 'a')}),
        RespaldoMisEts(planesEstudio: <String, PlanEstudio>{
          'a': _plan(5, examenId: 'a'),
          'b': _plan(2, examenId: 'b'),
        }),
      );
      expect(r.planesEstudio['a']!.temas, hasLength(1));
      expect(r.planesEstudio.keys, containsAll(<String>['a', 'b']));
    });
  });

  group('providers', () {
    late SharedPreferences prefs;
    late _RespaldoFalso respaldo;
    late _ServicioFalso servicio;

    ProviderContainer contenedor({String? cuenta = 'ana', List<Examen> misEts = const <Examen>[]}) {
      final ProviderContainer c = ProviderContainer(overrides: <Override>[
        preferenciasProvider.overrideWithValue(prefs),
        respaldoRepositoryProvider.overrideWithValue(respaldo),
        notificacionServiceProvider.overrideWithValue(servicio),
        idCuentaActivaProvider.overrideWithValue(cuenta),
        agendaCuentaActivaProvider.overrideWithValue(
          FutureProvider.autoDispose<List<Examen>>((Ref ref) async => misEts),
        ),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      respaldo = _RespaldoFalso();
      servicio = _ServicioFalso();
    });

    test('agregar, palomear y quitar se guarda por cuenta y se respalda', () async {
      final ProviderContainer c = contenedor();
      final PlanesEstudioNotifier n = c.read(planesEstudioProvider.notifier);
      await n.agregarTemas('e1', <String>['Procesos', 'Hilos']);
      final String hilos = c.read(planesEstudioProvider)['e1']!.temas.last.id;
      await n.alternar('e1', hilos);

      expect(contenedor().read(planesEstudioProvider)['e1']!.porcentaje, 50);
      expect(contenedor(cuenta: 'beto').read(planesEstudioProvider), isEmpty);
      await Future<void>.delayed(Duration.zero);
      expect(respaldo.subido!.planesEstudio['e1']!.temas, hasLength(2));

      for (final TemaEstudio t in c.read(planesEstudioProvider)['e1']!.temas) {
        await n.eliminar('e1', t.id);
      }
      expect(c.read(planesEstudioProvider), isEmpty);
    });

    test('programa los recordatorios y los cancela al apagarlos', () async {
      final Examen lejano = examenDePrueba(id: 'e1', fecha: DateTime.now().add(const Duration(days: 4)));
      final ProviderContainer c = contenedor(misEts: <Examen>[lejano]);
      await c.read(planesEstudioProvider.notifier).agregarTemas('e1', <String>['A', 'B', 'C']);
      final ProviderSubscription<AsyncValue<int>> sub =
          c.listen(recordatoriosEstudioProvider, (_, __) {});
      addTearDown(sub.close);
      await c.read(c.read(agendaCuentaActivaProvider).future);

      expect(await c.read(recordatoriosEstudioProvider.future), greaterThan(0));
      expect(servicio.programadas, isNotEmpty);

      await c.read(recordatorioEstudioProvider.notifier).cambiar(activo: false);
      expect(await c.read(recordatoriosEstudioProvider.future), 0);
      expect(servicio.programadas, isEmpty);
    });
  });

  group('PlanEstudioScreen', () {
    testWidgets('capturar temas, ver el reparto y palomear', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          respaldoRepositoryProvider.overrideWithValue(_RespaldoFalso()),
          idCuentaActivaProvider.overrideWithValue('ana'),
        ],
        child: MaterialApp(
          home: PlanEstudioScreen(
            examen: examenDePrueba(id: 'e1', unidadAprendizaje: 'Sistemas Operativos', fecha: examen),
            reloj: () => ahora,
          ),
        ),
      ));
      expect(find.text('Sin temas todavía'), findsOneWidget);

      await tester.tap(find.text('Agregar temas'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey<String>('campo-temas')), '1. Procesos\n2. Hilos\n3. Memoria');
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('Mañana'), findsOneWidget);
      expect(find.text('0 de 3 temas · 0 %'), findsOneWidget);

      await tester.tap(find.text('Procesos'));
      await tester.pumpAndSettle();
      expect(find.text('1 de 3 temas · 33 %'), findsOneWidget);
      expect(find.text('Estudiados (1)'), findsOneWidget);
      expect(find.text('Recordatorio diario'), findsOneWidget);
    });

    testWidgets('avisa si va atrasado', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'planes_estudio.ana': jsonEncode(planesAJson(<String, PlanEstudio>{'e1': _plan(10)})),
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          idCuentaActivaProvider.overrideWithValue('ana'),
        ],
        child: MaterialApp(
          home: PlanEstudioScreen(
            examen: examenDePrueba(id: 'e1', fecha: examen),
            reloj: () => DateTime(2027, 1, 3, 10),
          ),
        ),
      ));
      expect(find.textContaining('Vas atrasado: deberías llevar 4 temas'), findsOneWidget);
      expect(find.textContaining('los 10 pendientes en los 3 días'), findsOneWidget);
    });
  });
}
