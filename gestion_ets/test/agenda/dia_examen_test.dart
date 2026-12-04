import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/media/media_picker_service.dart';
import 'package:gestion_ets/features/agenda/domain/dia_examen.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/agenda_provider.dart';
import 'package:gestion_ets/features/agenda/presentation/providers/dia_examen_provider.dart';
import 'package:gestion_ets/features/agenda/presentation/screens/dia_examen_screen.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/ets_process/data/ets_proceso_local_datasource.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/datos_prueba.dart';

class _PickerFalso implements MediaPickerService {
  String? siguiente;
  final List<String> borrados = <String>[];

  @override
  Future<String?> seleccionarImagen(OrigenImagen origen, {String subcarpeta = 'general'}) async =>
      siguiente;

  @override
  Future<void> eliminarArchivoLocal(String ruta) async => borrados.add(ruta);
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  final DateTime manana9 = DateTime(2027, 1, 11, 9);
  final Examen calculo = examenDePrueba(id: 'c', fecha: manana9);
  final Examen fisica = examenDePrueba(
    id: 'f',
    unidadAprendizaje: 'Física',
    fecha: DateTime(2027, 1, 11, 7),
  );
  final Examen otroDia = examenDePrueba(id: 'o', fecha: DateTime(2027, 1, 12, 9));

  group('lógica del día del examen', () {
    test('examenesDelDia toma solo los de hoy, ordenados por hora', () {
      expect(
        examenesDelDia(<Examen>[otroDia, calculo, fisica], DateTime(2027, 1, 11, 6))
            .map((Examen e) => e.id),
        <String>['f', 'c'],
      );
    });

    test('un examen termina 2 horas después de empezar', () {
      expect(examenTerminado(calculo, DateTime(2027, 1, 11, 10, 59)), isFalse);
      expect(examenTerminado(calculo, DateTime(2027, 1, 11, 11)), isTrue);
    });

    test('hay examen pendiente hoy solo si alguno no termina', () {
      expect(hayExamenPendienteHoy(<Examen>[calculo], DateTime(2027, 1, 11, 8)), isTrue);
      expect(hayExamenPendienteHoy(<Examen>[calculo], DateTime(2027, 1, 11, 12)), isFalse);
      expect(hayExamenPendienteHoy(<Examen>[otroDia], DateTime(2027, 1, 11, 8)), isFalse);
    });

    test('claveDia', () {
      expect(claveDia(DateTime(2027, 1, 5, 23)), '2027-01-05');
    });

    test('la pantalla se abre sola una vez al día por cuenta', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final EtsProcesoLocalDataSource local =
          EtsProcesoLocalDataSource(await SharedPreferences.getInstance());
      Future<bool> abrir(String cuenta, DateTime ahora) => abrirDiaExamenHoy(
            local: local,
            cuentaId: cuenta,
            examenes: <Examen>[calculo, otroDia],
            ahora: ahora,
          );

      expect(await abrir('ana', DateTime(2027, 1, 10, 8)), isFalse, reason: 'no hay ETS');
      expect(await abrir('ana', DateTime(2027, 1, 11, 7)), isTrue);
      expect(await abrir('ana', DateTime(2027, 1, 11, 8)), isFalse, reason: 'ya se abrió hoy');
      expect(await abrir('beto', DateTime(2027, 1, 11, 8)), isTrue, reason: 'otra cuenta');
      expect(await abrir('ana', DateTime(2027, 1, 12, 7)), isTrue, reason: 'otro día');
    });
  });

  group('Mis documentos', () {
    late SharedPreferences prefs;
    late _PickerFalso picker;

    ProviderContainer contenedor(String? cuenta) {
      final ProviderContainer c = ProviderContainer(overrides: <Override>[
        preferenciasProvider.overrideWithValue(prefs),
        mediaPickerServiceProvider.overrideWithValue(picker),
        idCuentaActivaProvider.overrideWithValue(cuenta),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      picker = _PickerFalso();
    });

    test('guarda por cuenta y sobrevive a reabrir la app', () async {
      await contenedor('ana')
          .read(misDocumentosProvider.notifier)
          .guardar(DocumentoPersonal.fichaPago, '/f/ficha.jpg');

      expect(contenedor('ana').read(misDocumentosProvider),
          <DocumentoPersonal, String>{DocumentoPersonal.fichaPago: '/f/ficha.jpg'});
      expect(contenedor('beto').read(misDocumentosProvider), isEmpty);
    });

    test('reemplazar o quitar una foto borra el archivo anterior', () async {
      final ProviderContainer c = contenedor('ana');
      final MisDocumentosNotifier n = c.read(misDocumentosProvider.notifier);
      await n.guardar(DocumentoPersonal.comprobanteSaes, '/f/a.jpg');
      await n.guardar(DocumentoPersonal.comprobanteSaes, '/f/b.jpg');
      expect(picker.borrados, <String>['/f/a.jpg']);

      await n.quitar(DocumentoPersonal.comprobanteSaes);
      expect(picker.borrados, <String>['/f/a.jpg', '/f/b.jpg']);
      expect(c.read(misDocumentosProvider), isEmpty);
    });

    test('sin cuenta no guarda nada', () async {
      await contenedor(null)
          .read(misDocumentosProvider.notifier)
          .guardar(DocumentoPersonal.fichaPago, '/f/x.jpg');
      expect(contenedor(null).read(misDocumentosProvider), isEmpty);
    });
  });

  group('DiaExamenScreen', () {
    Future<_PickerFalso> montar(WidgetTester tester, List<Examen> misEts, DateTime ahora) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _PickerFalso picker = _PickerFalso();
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          mediaPickerServiceProvider.overrideWithValue(picker),
          idCuentaActivaProvider.overrideWithValue('ana'),
          agendaCuentaActivaProvider.overrideWithValue(
            FutureProvider.autoDispose<List<Examen>>((Ref ref) async => misEts),
          ),
        ],
        child: MaterialApp(home: DiaExamenScreen(reloj: () => ahora)),
      ));
      await tester.pumpAndSettle();
      return picker;
    }

    testWidgets('muestra el examen de hoy con salón, nota y checklist', (WidgetTester tester) async {
      final Examen conNota = Examen(
        id: 'n',
        unidadAprendizaje: 'Sistemas Operativos',
        carreraId: 'ISC',
        carreraNombre: 'ISC',
        semestre: 4,
        fecha: DateTime(2027, 1, 11, 10),
        turno: Turno.matutino,
        salonId: '2105',
        salonNombre: '2105',
        profesorEvaluador: 'Coordinadora X',
        salonAnterior: '4113',
        notaProfesor: 'Traer calculadora',
      );
      await montar(tester, <Examen>[conNota, otroDia], DateTime(2027, 1, 11, 8));

      expect(find.text('Hoy es tu ETS'), findsOneWidget);
      expect(find.text('Sistemas Operativos'), findsOneWidget);
      expect(find.text('2105'), findsOneWidget);
      expect(find.textContaining('antes: 4113'), findsOneWidget);
      expect(find.text('Traer calculadora'), findsOneWidget);
      expect(find.text('Faltan 2 h'), findsOneWidget);
      expect(find.text('Antes de salir'), findsOneWidget);
      expect(find.text('Credencial vigente'), findsOneWidget);
      expect(find.text('Comprobante del SAES'), findsOneWidget);
      expect(find.text('Ficha de pago'), findsOneWidget);
    });

    testWidgets('sin ETS hoy muestra solo Mis documentos', (WidgetTester tester) async {
      await montar(tester, <Examen>[otroDia], DateTime(2027, 1, 11, 8));
      expect(find.text('Hoy no tienes ETS'), findsOneWidget);
      expect(find.text('Antes de salir'), findsNothing);
      expect(find.text('Mis documentos'), findsWidgets);
    });

    testWidgets('un examen que ya pasó sale como terminado', (WidgetTester tester) async {
      await montar(tester, <Examen>[calculo], DateTime(2027, 1, 11, 12));
      expect(find.text('Terminado'), findsOneWidget);
    });

    testWidgets('la galería guarda la foto del documento', (WidgetTester tester) async {
      final _PickerFalso picker = await montar(tester, <Examen>[], DateTime(2027, 1, 11, 8));
      picker.siguiente = '/no/existe.jpg';
      await tester.tap(find.text('Galería').first);
      await tester.pumpAndSettle();
      // La ruta quedó guardada aunque el archivo no exista: se ofrece quitarla.
      expect(find.text('Quitar'), findsOneWidget);
      await tester.tap(find.text('Quitar'));
      await tester.pumpAndSettle();
      expect(picker.borrados, <String>['/no/existe.jpg']);
    });
  });
}
