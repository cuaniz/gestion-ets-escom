import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/agenda/domain/respaldo_mis_ets.dart';
import 'package:gestion_ets/features/agenda/domain/resumen_mis_ets.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/respaldo_provider.dart';
import 'package:gestion_ets/features/ets_process/data/ets_proceso_local_datasource.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/favorites/data/datasources/favoritos_local_datasource.dart';
import 'package:gestion_ets/features/home/presentation/widgets/resumen_inicio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/datos_prueba.dart';

class _RepoFalso implements RespaldoRepository {
  _RepoFalso([this.enNube, this.fallar]);

  RespaldoMisEts? enNube;
  final Failure? fallar;
  RespaldoMisEts? subido;

  @override
  Future<RespaldoMisEts?> descargar() async {
    if (fallar != null) {
      throw fallar!;
    }
    return enNube;
  }

  @override
  Future<void> subir(RespaldoMisEts respaldo) async {
    if (fallar != null) {
      throw fallar!;
    }
    subido = respaldo;
  }
}

void main() {
  group('traslape: mismo día y turno', () {
    final Examen manana8 = examenDePrueba(id: 'a', fecha: DateTime(2027, 1, 11, 8));
    test('mismo día y turno se traslapan aunque no choquen las horas', () {
      expect(seTraslapan(manana8, examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 11, 12))),
          isTrue);
    });
    test('otro turno u otro día no', () {
      expect(
        seTraslapan(
          manana8,
          examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 11, 16), turno: Turno.vespertino),
        ),
        isFalse,
      );
      expect(seTraslapan(manana8, examenDePrueba(id: 'b', fecha: DateTime(2027, 1, 12, 8))),
          isFalse);
      expect(seTraslapan(manana8, manana8), isFalse, reason: 'el mismo examen');
    });
  });

  test('textoCuentaRegresiva', () {
    expect(textoCuentaRegresiva(const Duration(days: 5, hours: 4, minutes: 10)), 'Faltan 5 d 4 h');
    expect(textoCuentaRegresiva(const Duration(days: 2)), 'Faltan 2 d');
    expect(textoCuentaRegresiva(const Duration(hours: 3, minutes: 20)), 'Faltan 3 h 20 min');
    expect(textoCuentaRegresiva(const Duration(minutes: 25)), 'Faltan 25 min');
    expect(textoCuentaRegresiva(const Duration(seconds: 20)), 'Faltan 1 min');
    expect(textoCuentaRegresiva(Duration.zero), 'En curso');
  });

  testWidgets('CuentaRegresivaEts muestra lo que falta', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: CuentaRegresivaEts(
        fecha: DateTime(2027, 1, 11, 8),
        reloj: () => DateTime(2027, 1, 10, 6, 30),
      ),
    ));
    expect(find.text('Faltan 1 d 1 h'), findsOneWidget);
  });

  group('estados del trámite', () {
    test('nombres del trámite presencial y Con resultado', () {
      expect(PasoTramiteEts.values.map((PasoTramiteEts p) => p.etiqueta), <String>[
        'Por preparar',
        'Pagado',
        'Inscrito',
        'Verificado en SAES',
        'Presentado',
        'Con resultado',
      ]);
      expect(PasoTramiteEts.desdeNombre('registradoSaes'), PasoTramiteEts.registradoSaes,
          reason: 'lo guardado antes se sigue leyendo');
      expect(PasoTramiteEts.pagado.estaInscrito, isFalse);
      expect(PasoTramiteEts.registradoSaes.estaInscrito, isTrue);
    });

    test('capturar la calificación pasa a Con resultado solo la primera vez', () {
      const SeguimientoExamen antes =
          SeguimientoExamen(examenId: 'a', paso: PasoTramiteEts.presentado);
      final SeguimientoExamen conCalif = conResultado(antes, antes.copyWith(calificacion: 8));
      expect(conCalif.paso, PasoTramiteEts.resultado);

      final SeguimientoExamen cambioManual =
          conResultado(conCalif, conCalif.copyWith(paso: PasoTramiteEts.presentado));
      expect(cambioManual.paso, PasoTramiteEts.presentado);
    });
  });

  group('respaldo en la nube', () {
    test('JSON sin la foto del comprobante', () {
      const RespaldoMisEts r = RespaldoMisEts(
        favoritos: <String>{'b', 'a'},
        seguimientos: <String, SeguimientoExamen>{
          'a': SeguimientoExamen(
            examenId: 'a',
            paso: PasoTramiteEts.pagado,
            comprobanteFotoPath: '/data/foto.jpg',
          ),
        },
      );
      final Map<String, dynamic> json = r.toJson();
      expect(json['favoritos'], <String>['a', 'b']);
      final RespaldoMisEts leido = RespaldoMisEts.fromJson(json);
      expect(leido.seguimientos['a']!.paso, PasoTramiteEts.pagado);
      expect(leido.seguimientos['a']!.comprobanteFotoPath, '');
    });

    test('combinar suma y no borra; gana el seguimiento del teléfono', () {
      final RespaldoMisEts c = combinarRespaldo(
        const RespaldoMisEts(
          favoritos: <String>{'a'},
          seguimientos: <String, SeguimientoExamen>{
            'a': SeguimientoExamen(examenId: 'a', paso: PasoTramiteEts.validado),
          },
        ),
        const RespaldoMisEts(
          favoritos: <String>{'a', 'b'},
          seguimientos: <String, SeguimientoExamen>{
            'a': SeguimientoExamen(examenId: 'a', paso: PasoTramiteEts.pagado),
            'b': SeguimientoExamen(examenId: 'b', paso: PasoTramiteEts.pagado),
          },
        ),
      );
      expect(c.favoritos, <String>{'a', 'b'});
      expect(c.seguimientos['a']!.paso, PasoTramiteEts.validado);
      expect(c.seguimientos['b']!.paso, PasoTramiteEts.pagado);
    });

    group('restaurar', () {
      late SharedPreferences prefs;

      ProviderContainer contenedor(RespaldoRepository repo) {
        final ProviderContainer c = ProviderContainer(overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          respaldoRepositoryProvider.overrideWithValue(repo),
        ]);
        addTearDown(c.dispose);
        return c;
      }

      setUp(() async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        prefs = await SharedPreferences.getInstance();
      });

      test('en un teléfono nuevo recupera Mis ETS de la nube', () async {
        final _RepoFalso repo = _RepoFalso(const RespaldoMisEts(
          favoritos: <String>{'e1'},
          seguimientos: <String, SeguimientoExamen>{
            'e1': SeguimientoExamen(examenId: 'e1', paso: PasoTramiteEts.pagado),
          },
        ));
        final bool ok = await contenedor(repo).read(respaldoMisEtsProvider).restaurar('ana');

        expect(ok, isTrue);
        expect(await FavoritosLocalDataSource(prefs, 'ana').obtenerIds(), <String>{'e1'});
        expect(EtsProcesoLocalDataSource(prefs).leerSeguimientos('ana')['e1']!.paso,
            PasoTramiteEts.pagado);
        expect(repo.subido!.favoritos, <String>{'e1'});
      });

      test('junta lo del teléfono con lo de la nube y lo sube', () async {
        await FavoritosLocalDataSource(prefs, 'ana').guardarIds(<String>{'local'});
        final _RepoFalso repo = _RepoFalso(const RespaldoMisEts(favoritos: <String>{'nube'}));
        await contenedor(repo).read(respaldoMisEtsProvider).restaurar('ana');

        expect(await FavoritosLocalDataSource(prefs, 'ana').obtenerIds(),
            <String>{'local', 'nube'});
        expect(repo.subido!.favoritos, <String>{'local', 'nube'});
      });

      test('sin sesión en la nube o internet no toca nada', () async {
        await FavoritosLocalDataSource(prefs, 'ana').guardarIds(<String>{'local'});
        final bool ok = await contenedor(
          _RepoFalso(null, const CredencialesFailure('Sin sesión en la nube')),
        ).read(respaldoMisEtsProvider).restaurar('ana');

        expect(ok, isFalse);
        expect(await FavoritosLocalDataSource(prefs, 'ana').obtenerIds(), <String>{'local'});
      });
    });
  });
}
