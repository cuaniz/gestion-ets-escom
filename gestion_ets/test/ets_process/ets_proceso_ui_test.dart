import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/theme/app_theme.dart';
import 'package:gestion_ets/core/widgets/marca_ipn.dart';
import 'package:gestion_ets/features/catalogs/domain/entities/carrera.dart';
import 'package:gestion_ets/features/ets_process/data/ets_proceso_local_datasource.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';
import 'package:gestion_ets/features/exams/presentation/widgets/filtros_busqueda_bar.dart';
import 'package:gestion_ets/features/favorites/data/datasources/favoritos_local_datasource.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Identidad visual ESCOM-IPN (azul y blanco)', () {
    test('AppTheme.claro usa el azul ESCOM #006699 y tarjetas blancas', () {
      final ThemeData claro = AppTheme.claro;
      expect(AppTheme.azulEscom, const Color(0xFF006699));
      expect(claro.colorScheme.primary, const Color(0xFF006699));
      expect(claro.colorScheme.onPrimary, Colors.white);
      expect(claro.appBarTheme.backgroundColor, const Color(0xFF006699));
      expect(claro.appBarTheme.foregroundColor, Colors.white);
      expect(claro.cardTheme.color, Colors.white);
    });

    testWidgets('EncabezadoMarca e InsigniaEscom renderizan marca ESCOM · IPN', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.claro,
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                InsigniaEscom(),
                EncabezadoMarca(
                  titulo: 'Gestión de ETS',
                  subtitulo: 'ESCOM Zacatenco',
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('ESCOM · IPN'), findsOneWidget);
      expect(find.text('Gestión de ETS'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(3));
    });
  });

  group('EtsProcesoLocalDataSource (SharedPreferences)', () {
    test('persiste convocatoria, checklist, seguimiento, boleta y anticipación', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final EtsProcesoLocalDataSource ds = EtsProcesoLocalDataSource(prefs);

      expect(ds.leerConvocatoria().costoPorExamen, 20.0);
      expect(ds.leerAnticipaciones(), <int>{24, 2});

      final ConvocatoriaEts nueva = ConvocatoriaEts.porDefecto().copyWith(
        periodo: 'ETS Especial 2026-2',
        costoPorExamen: 40.0,
      );
      await ds.guardarConvocatoria(nueva);
      expect(ds.leerConvocatoria().periodo, 'ETS Especial 2026-2');
      expect(ds.leerConvocatoria().costoPorExamen, 40.0);

      await ds.guardarChecklist(
          'cuenta-a', <String, bool>{'pago_compactado': true});
      expect(ds.leerChecklist('cuenta-a')['pago_compactado'], isTrue);
      expect(ds.leerChecklist('cuenta-b')['pago_compactado'] ?? false, isFalse);

      await ds.guardarSeguimientos('cuenta-a', <String, SeguimientoExamen>{
        'e1': const SeguimientoExamen(
          examenId: 'e1',
          paso: PasoTramiteEts.registradoSaes,
          comprobanteImpreso: true,
          comprobanteFotoPath: '/media/comprobantes/voucher.jpg',
          folioSaes: 'FOL-77',
          calificacion: 9.0,
        ),
      });
      final SeguimientoExamen? seg = ds.leerSeguimientos('cuenta-a')['e1'];
      expect(seg?.paso, PasoTramiteEts.registradoSaes);
      expect(seg?.comprobanteImpreso, isTrue);
      expect(seg?.comprobanteFotoPath, '/media/comprobantes/voucher.jpg');
      expect(seg?.calificacion, 9.0);
      expect(ds.leerSeguimientos('cuenta-b'), isEmpty);

      final FavoritosLocalDataSource agendaA =
          FavoritosLocalDataSource(prefs, 'cuenta-a');
      final FavoritosLocalDataSource agendaB =
          FavoritosLocalDataSource(prefs, 'cuenta-b');
      await agendaA.guardarIds(<String>{'e1'});
      expect(await agendaA.obtenerIds(), <String>{'e1'});
      expect(await agendaB.obtenerIds(), isEmpty);
      await agendaB.limpiar();
      expect(await agendaA.obtenerIds(), <String>{'e1'});

      await ds.guardarPerfilAlumno(
        const PerfilAlumnoEts(
          nombre: 'Luis García',
          boleta: '2024630199',
          avatarPath: '/media/avatars/luis.jpg',
        ),
      );
      expect(ds.leerPerfilAlumno().boleta, '2024630199');
      expect(ds.leerPerfilAlumno().avatarPath, '/media/avatars/luis.jpg');

      await ds.guardarAnticipaciones(<int>{48, 2});
      expect(ds.leerAnticipaciones(), <int>{48, 2});

      await ds.guardarModoTema(ThemeMode.dark);
      expect(ds.leerModoTema(), ThemeMode.dark);

      await ds.guardarNotificacionesActivas(false);
      expect(ds.leerNotificacionesActivas(), isFalse);
    });
  });

  group('PanelFiltrosEts · Turno y Periodo ETS', () {
    testWidgets('emite callbacks al seleccionar Matutino y Especial', (
      WidgetTester tester,
    ) async {
      Turno? turnoSeleccionado;
      TipoPeriodoEts? periodoSeleccionado;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.claro,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PanelFiltrosEts(
                filtros: const FiltrosExamen(),
                carreras: const <Carrera>[
                  Carrera(
                    id: 'isc',
                    clave: 'ISC',
                    nombre: 'Ingeniería en Sistemas Computacionales',
                  ),
                ],
                onCarreraCambiada: (_) {},
                onSemestreCambiado: (_) {},
                onTurnoCambiado: (Turno? t) => turnoSeleccionado = t,
                onTipoPeriodoCambiado: (TipoPeriodoEts? p) =>
                    periodoSeleccionado = p,
                onLimpiar: () {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Matutino'));
      await tester.pump();
      expect(turnoSeleccionado, Turno.matutino);

      await tester.tap(find.text('Especial'));
      await tester.pump();
      expect(periodoSeleccionado, TipoPeriodoEts.especial);
    });
  });
}

