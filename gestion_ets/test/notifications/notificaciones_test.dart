import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/constants/app_constants.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/avisos/domain/entities/aviso.dart';
import 'package:gestion_ets/features/avisos/domain/usecases/obtener_avisos_usecase.dart';
import 'package:gestion_ets/features/avisos/presentation/avisos_screen.dart';
import 'package:gestion_ets/features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'package:gestion_ets/features/notifications/domain/notificacion_service.dart';
import 'package:gestion_ets/features/notifications/domain/notificaciones_avisos.dart';
import 'package:gestion_ets/features/notifications/presentation/providers/notificacion_provider.dart';
import 'package:gestion_ets/features/notifications/presentation/providers/revision_avisos_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/datos_prueba.dart';

/// Guarda lo que se pidió en lugar de usar el plugin del teléfono.
class _ServicioFalso implements NotificacionService {
  final Map<int, (String, DateTime)> programadas = <int, (String, DateTime)>{};
  final List<String> mostradas = <String>[];
  final List<int> canceladas = <int>[];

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
      programadas[id] = (titulo, fechaHora);

  @override
  Future<void> mostrarAhora({
    required int id,
    required String titulo,
    required String cuerpo,
  }) async =>
      mostradas.add('$titulo|$cuerpo');

  @override
  Future<void> cancelar(int id) async {
    canceladas.add(id);
    programadas.remove(id);
  }
}

Aviso aviso(String id, {List<FechaClave> fechas = const <FechaClave>[]}) => Aviso(
      id: id,
      titulo: 'Aviso $id',
      texto: '',
      fecha: DateTime(2027, 1, 2),
      fechasClave: fechas,
    );

void main() {
  late SharedPreferences prefs;
  late _ServicioFalso servicio;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    servicio = _ServicioFalso();
  });

  ProviderContainer contenedor([List<Override> extra = const <Override>[]]) {
    final ProviderContainer c = ProviderContainer(overrides: <Override>[
      preferenciasProvider.overrideWithValue(prefs),
      notificacionServiceProvider.overrideWithValue(servicio),
      ...extra,
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('recordatorios de exámenes', () {
    test('por defecto, 1 día y 2 horas antes', () async {
      final ProviderContainer c = contenedor();
      expect(c.read(anticipacionesRecordatorioProvider), <int>{24, 2});

      final ok = await c.read(recordatorioExamenProvider.notifier).activar(
            examenDePrueba(id: 'e1', fecha: DateTime(2099, 1, 11, 9)),
            'ana',
          );

      expect(ok, isTrue);
      expect(
        servicio.programadas.values.map(((String, DateTime) p) => p.$2).toSet(),
        <DateTime>{DateTime(2099, 1, 10, 9), DateTime(2099, 1, 11, 7)},
      );
      expect(servicio.programadas[idRecordatorio('e1', 'ana', 24)]!.$1,
          'Mañana es tu ETS: Cálculo');
    });

    test('al cambiar la anticipación se quitan los recordatorios anteriores', () async {
      final ProviderContainer c = contenedor();
      final examen = examenDePrueba(id: 'e1', fecha: DateTime(2099, 1, 11, 9));
      await c.read(recordatorioExamenProvider.notifier).activar(examen, 'ana');
      await c.read(recordatorioExamenProvider.notifier).activar(examen, 'ana', horas: <int>{48});

      expect(servicio.programadas.keys, <int>[idRecordatorio('e1', 'ana', 48)]);
    });

    test('siempre queda al menos una anticipación', () async {
      final ProviderContainer c = contenedor();
      final AnticipacionesRecordatorioNotifier n =
          c.read(anticipacionesRecordatorioProvider.notifier);
      await n.alternar(24);
      await n.alternar(2);
      expect(c.read(anticipacionesRecordatorioProvider), <int>{2});
      await n.alternar(48);
      expect(c.read(anticipacionesRecordatorioProvider), <int>{2, 48});
      expect(prefs.getStringList(AppConstants.prefAnticipacionesHoras)!.toSet(),
          <String>{'2', '48'});
    });
  });

  group('planificarAvisos', () {
    final DateTime ahora = DateTime(2027, 1, 4, 12);
    final List<Aviso> avisos = <Aviso>[
      aviso('a', fechas: <FechaClave>[
        FechaClave(tipo: TipoFechaClave.inscripcion, fecha: DateTime(2027, 1, 5)),
        FechaClave(tipo: TipoFechaClave.otra, fecha: DateTime(2027, 1, 4), descripcion: 'Hoy ya pasó'),
      ]),
      aviso('b'),
    ];

    test('la primera vez no avisa de "nuevos"', () {
      final PlanAvisos p = planificarAvisos(
        avisos: avisos,
        vistosAntes: null,
        ahora: ahora,
        avisarNuevos: true,
        avisarFechasClave: true,
      );
      expect(p.nuevos, isEmpty);
      expect(p.vistos, <String>{'a', 'b'});
    });

    test('avisa solo de los que no se habían visto', () {
      final PlanAvisos p = planificarAvisos(
        avisos: avisos,
        vistosAntes: <String>{'a'},
        ahora: ahora,
        avisarNuevos: true,
        avisarFechasClave: true,
      );
      expect(p.nuevos.single.id, 'b');
    });

    test('recordatorio a las 9:00 de las fechas clave futuras', () {
      final PlanAvisos p = planificarAvisos(
        avisos: avisos,
        vistosAntes: <String>{},
        ahora: ahora,
        avisarNuevos: true,
        avisarFechasClave: true,
      );
      expect(p.fechasClave.single.fechaHora, DateTime(2027, 1, 5, 9));
      expect(p.fechasClave.single.titulo, 'Hoy: Inscripción');
    });

    test('respeta las preferencias', () {
      final PlanAvisos p = planificarAvisos(
        avisos: avisos,
        vistosAntes: <String>{},
        ahora: ahora,
        avisarNuevos: false,
        avisarFechasClave: false,
      );
      expect(p.nuevos, isEmpty);
      expect(p.fechasClave, isEmpty);
    });
  });

  group('revisión al abrir la app', () {
    ProviderContainer conTablon(List<Aviso> avisos, {bool sinConexion = false}) =>
        contenedor(<Override>[
          tablonAvisosProvider.overrideWith(
            (Ref ref) async => TablonAvisos(avisos: avisos, sinConexion: sinConexion),
          ),
        ]);

    test('primera vez: guarda los vistos y no notifica', () async {
      expect(await conTablon(<Aviso>[aviso('a')]).read(revisionAvisosProvider.future), 0);
      expect(servicio.mostradas, isEmpty);
      expect(prefs.getStringList(AppConstants.prefAvisosVistos), <String>['a']);
    });

    test('después notifica los avisos nuevos', () async {
      await prefs.setStringList(AppConstants.prefAvisosVistos, <String>['a']);
      final int nuevos = await conTablon(<Aviso>[aviso('a'), aviso('b')])
          .read(revisionAvisosProvider.future);
      expect(nuevos, 1);
      expect(servicio.mostradas.single, 'Nuevo aviso de ESCOM|Aviso b');
    });

    test('cancela recordatorios de fechas clave que ya no existen', () async {
      await prefs.setStringList(AppConstants.prefRecordatoriosFechasClave, <String>['123']);
      await conTablon(<Aviso>[aviso('a')]).read(revisionAvisosProvider.future);
      expect(servicio.canceladas, contains(123));
    });

    test('sin conexión no hace nada', () async {
      await prefs.setStringList(AppConstants.prefAvisosVistos, <String>[]);
      expect(
        await conTablon(<Aviso>[aviso('a')], sinConexion: true)
            .read(revisionAvisosProvider.future),
        0,
      );
      expect(servicio.mostradas, isEmpty);
    });

    test('si se apagan los avisos nuevos no notifica', () async {
      await prefs.setStringList(AppConstants.prefAvisosVistos, <String>[]);
      final ProviderContainer c = conTablon(<Aviso>[aviso('a')]);
      await c
          .read(preferenciasAvisosProvider.notifier)
          .cambiar(TipoAvisoLocal.avisosNuevos, false);
      expect(await c.read(revisionAvisosProvider.future), 0);
      expect(servicio.mostradas, isEmpty);
    });
  });
}
