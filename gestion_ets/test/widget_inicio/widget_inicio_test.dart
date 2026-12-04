import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/agenda_provider.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/export/domain/ics_export_service.dart';
import 'package:gestion_ets/features/widget_inicio/data/widget_inicio_service.dart';
import 'package:gestion_ets/features/widget_inicio/domain/proximos_ets_widget.dart';
import 'package:gestion_ets/features/widget_inicio/presentation/widget_inicio_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/datos_prueba.dart';

class _ServicioFalso implements WidgetInicioService {
  final List<List<EtsParaWidget>> envios = <List<EtsParaWidget>>[];

  @override
  Future<void> actualizar(List<EtsParaWidget> proximos) async => envios.add(proximos);
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  final DateTime ahora = DateTime(2027, 1, 11, 10);
  final Examen pasado = examenDePrueba(id: 'p', unidadAprendizaje: 'Pasado', fecha: DateTime(2027, 1, 10, 9));
  final Examen enCurso = examenDePrueba(id: 'c', unidadAprendizaje: 'En curso', fecha: DateTime(2027, 1, 11, 9));
  final Examen manana = examenDePrueba(
    id: 'm',
    unidadAprendizaje: 'Física',
    fecha: DateTime(2027, 1, 12, 13),
    salonNombre: '2105',
  );

  group('proximosEtsParaWidget', () {
    test('quita los que ya terminaron y ordena por fecha', () {
      final List<EtsParaWidget> r =
          proximosEtsParaWidget(<Examen>[manana, pasado, enCurso], ahora);
      expect(r.map((EtsParaWidget e) => e.materia), <String>['En curso', 'Física']);
    });

    test('manda como máximo 5', () {
      final List<Examen> muchos = <Examen>[
        for (int i = 1; i <= 8; i++) examenDePrueba(id: '$i', fecha: DateTime(2027, 1, 11 + i, 9)),
      ];
      expect(proximosEtsParaWidget(muchos, ahora).length, maximoEtsWidget);
    });

    test('el JSON trae lo que lee el widget de Kotlin', () {
      final List<Object?> json = jsonDecode(
        jsonProximosEtsWidget(proximosEtsParaWidget(<Examen>[manana], ahora)),
      ) as List<Object?>;
      final Map<String, Object?> ets = json.single! as Map<String, Object?>;
      expect(ets['materia'], 'Física');
      expect(ets['salon'], '2105');
      expect(ets['inicio'], manana.fecha.millisecondsSinceEpoch);
      expect(ets['cuando'], contains('13:00–15:00'));
      expect(jsonProximosEtsWidget(const <EtsParaWidget>[]), '[]');
    });
  });

  test('el provider manda Mis ETS al widget', () async {
    final _ServicioFalso servicio = _ServicioFalso();
    final ProviderContainer c = ProviderContainer(overrides: <Override>[
      widgetInicioServiceProvider.overrideWithValue(servicio),
      agendaCuentaActivaProvider.overrideWithValue(
        FutureProvider.autoDispose<List<Examen>>(
          (Ref ref) async => <Examen>[examenDePrueba(fecha: DateTime(2099, 1, 1, 9))],
        ),
      ),
    ]);
    addTearDown(c.dispose);
    final ProviderSubscription<AsyncValue<void>> sub =
        c.listen(actualizacionWidgetInicioProvider, (_, __) {});
    addTearDown(sub.close);

    // Primero carga Mis ETS y luego se manda.
    await c.read(c.read(agendaCuentaActivaProvider).future);
    await c.read(actualizacionWidgetInicioProvider.future);
    expect(servicio.envios.last.single.materia, 'Cálculo');
  });

  group('.ics de un examen', () {
    test('nombre de archivo sin acentos ni espacios', () {
      expect(
        IcsExportService.nombreArchivoIcs(
          examenDePrueba(unidadAprendizaje: 'Cálculo Aplicado (Optativa)'),
        ),
        'ets_calculo_aplicado_optativa.ics',
      );
      expect(
        IcsExportService.nombreArchivoIcs(examenDePrueba(id: 'x9', unidadAprendizaje: '¿?')),
        'ets_x9.ics',
      );
    });

    test('lleva al coordinador y avisa del cambio de salón', () {
      final Examen e = Examen(
        id: 'so',
        unidadAprendizaje: 'Sistemas Operativos',
        carreraId: 'ISC',
        carreraNombre: 'ISC',
        semestre: 0,
        fecha: DateTime(2027, 1, 11, 9),
        turno: Turno.matutino,
        salonId: '2105',
        salonNombre: '2105',
        profesorEvaluador: 'Ada',
        salonAnterior: '4113',
      );
      final String ics = IcsExportService.construirIcs(<Examen>[e]);
      expect(ics, contains('Coordinador: Ada'));
      expect(ics, contains(r'Cambió de salón (antes: 4113)'));
      expect('BEGIN:VEVENT'.allMatches(ics).length, 1);
    });
  });
}
