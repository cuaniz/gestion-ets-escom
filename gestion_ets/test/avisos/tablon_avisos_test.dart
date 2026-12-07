import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/avisos/data/avisos_cache.dart';
import 'package:gestion_ets/features/avisos/domain/entities/aviso.dart';
import 'package:gestion_ets/features/avisos/domain/repositories/avisos_repository.dart';
import 'package:gestion_ets/features/avisos/domain/usecases/obtener_avisos_usecase.dart';
import 'package:gestion_ets/features/avisos/presentation/avisos_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo implements AvisosRepository {
  _Repo(this.respuesta);

  Object respuesta;

  @override
  Future<List<Aviso>> listar() async {
    final Object r = respuesta;
    if (r is Failure) {
      throw r;
    }
    return r as List<Aviso>;
  }

  @override
  Future<void> guardar(Aviso aviso) async {}

  @override
  Future<void> eliminar(String id) async {}
}

final Aviso inscripcion = Aviso(
  id: 'a',
  titulo: 'Inscripción a ETS',
  texto: 'En ventanilla de Gestión Escolar.',
  fecha: DateTime(2027, 1, 2),
  enlace: 'https://www.facebook.com/escomipnmx',
  fijado: true,
  fechasClave: <FechaClave>[
    FechaClave(tipo: TipoFechaClave.inscripcion, fecha: DateTime(2027, 1, 5), descripcion: 'Inicio'),
    FechaClave(tipo: TipoFechaClave.aplicacion, fecha: DateTime(2027, 1, 11)),
  ],
);

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  late AvisosCachePreferencias cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    cache = AvisosCachePreferencias(await SharedPreferences.getInstance());
  });

  test('con internet descarga y guarda una copia', () async {
    final TablonAvisos t = await ObtenerAvisosUseCase(
      repositorio: _Repo(<Aviso>[inscripcion]),
      cache: cache,
      reloj: () => DateTime(2027, 1, 3),
    ).ejecutar();

    expect(t.sinConexion, isFalse);
    expect(t.avisos.single.titulo, 'Inscripción a ETS');
    final AvisosGuardados? guardados = await cache.leer();
    expect(guardados!.guardadoEn, DateTime(2027, 1, 3));
    expect(guardados.avisos.single.fechasClave, inscripcion.fechasClave);
    expect(guardados.avisos.single.enlace, inscripcion.enlace);
  });

  test('sin internet muestra la copia guardada', () async {
    final _Repo repo = _Repo(<Aviso>[inscripcion]);
    final ObtenerAvisosUseCase caso = ObtenerAvisosUseCase(repositorio: repo, cache: cache);
    await caso.ejecutar();

    repo.respuesta = const SinConexionFailure('Sin conexión');
    final TablonAvisos t = await caso.ejecutar();
    expect(t.sinConexion, isTrue);
    expect(t.avisos.single.id, 'a');
    expect(t.guardadoEn, isNotNull);
  });

  test('sin internet y sin copia, avisa el error', () async {
    await expectLater(
      ObtenerAvisosUseCase(
        repositorio: _Repo(const SinConexionFailure('Sin conexión')),
        cache: cache,
      ).ejecutar(),
      throwsA(isA<SinConexionFailure>()),
    );
  });

  test('proximasFechasClave ordena y omite las pasadas', () {
    final List<({FechaClave fecha, Aviso aviso})> p =
        proximasFechasClave(<Aviso>[inscripcion], DateTime(2027, 1, 6, 15));
    expect(p.map((x) => x.fecha.titulo), <String>['Aplicación']);
    expect(proximasFechasClave(<Aviso>[inscripcion], DateTime(2027, 1, 5, 20)),
        hasLength(2), reason: 'el mismo día todavía cuenta');
  });

  testWidgets('el tablón muestra fijados, fechas clave, enlace y aviso sin conexión',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        tablonAvisosProvider.overrideWith(
          (Ref ref) async => TablonAvisos(
            avisos: <Aviso>[inscripcion],
            sinConexion: true,
            guardadoEn: DateTime(2027, 1, 3),
          ),
        ),
      ],
      child: const MaterialApp(home: AvisosScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Inscripción a ETS'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);
    expect(find.text('Inicio: mar 5 de ene'), findsOneWidget);
    expect(find.text('Ver publicación original'), findsOneWidget);
  });

  testWidgets('al volver a la pestaña descarga los avisos nuevos',
      (WidgetTester tester) async {
    final _Repo repo = _Repo(<Aviso>[]);
    final ValueNotifier<int> alMostrarse = ValueNotifier<int>(0);
    addTearDown(alMostrarse.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        obtenerAvisosUseCaseProvider.overrideWithValue(
          ObtenerAvisosUseCase(repositorio: repo, cache: cache),
        ),
      ],
      child: MaterialApp(home: AvisosScreen(alMostrarse: alMostrarse)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Inscripción a ETS'), findsNothing);

    // El administrador publica un aviso mientras la app sigue abierta.
    repo.respuesta = <Aviso>[inscripcion];
    alMostrarse.value++;
    await tester.pumpAndSettle();

    expect(find.text('Inscripción a ETS'), findsOneWidget);
  });
}
