import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/injection_container.dart';
import 'package:gestion_ets/features/auth/domain/entities/usuario.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/auth/presentation/widgets/login_form.dart';
import 'package:gestion_ets/features/catalogs/domain/entities/carrera.dart';
import 'package:gestion_ets/features/catalogs/domain/entities/salon.dart';
import 'package:gestion_ets/features/catalogs/domain/repositories/catalogo_repository.dart';
import 'package:gestion_ets/features/ets_process/data/ets_proceso_local_datasource.dart';
import 'package:gestion_ets/features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/domain/repositories/examen_repository.dart';
import 'package:gestion_ets/features/exams/domain/usecases/buscar_examenes_usecase.dart';
import 'package:gestion_ets/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SesionSinCuenta extends SesionAuth {
  _SesionSinCuenta([this.rol = RolUsuario.estudiante]);

  final RolUsuario rol;

  @override
  Usuario? build() => null;

  @override
  Future<void> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    state = AsyncData(
      Usuario(
        id: rol.name,
        nombreUsuario: nombreUsuario,
        nombreCompleto: 'Usuario de prueba',
        rol: rol,
      ),
    );
  }
}

class _OfertaVacia extends Fake implements ExamenRepository {
  @override
  Future<List<Examen>> buscarExamenes(FiltrosExamen filtros) async => [];

  @override
  Future<List<Examen>> obtenerTodos() async => [];

  @override
  Future<void> sincronizar() async {}
}

class _CatalogosVacios extends Fake implements CatalogoRepository {
  @override
  Future<List<Carrera>> obtenerCarreras() async => [];

  @override
  Future<List<Salon>> obtenerSalones() async => [];
}

class _TemaClaro extends TemaModoNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}

void main() {
  testWidgets('la entrada ofrece el login común, registro y modo invitado', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sesionAuthProvider.overrideWith(_SesionSinCuenta.new),
          temaModoProvider.overrideWith(_TemaClaro.new),
        ],
        child: const GestionEtsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Crear cuenta'), findsOneWidget);
    expect(find.text('Continuar como invitado'), findsOneWidget);
    expect(find.text('Preparar administrador de demo'), findsNothing);

    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginForm), findsOneWidget);
    expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);

    final Finder crearCuenta = find.text('Crear cuenta nueva');
    await tester.ensureVisible(crearCuenta);
    await tester.tap(crearCuenta);
    await tester.pumpAndSettle();
    expect(find.text('Cuenta de estudiante'), findsOneWidget);
    expect(find.text('Tipo de cuenta'), findsNothing);
  });

  for (final RolUsuario rol in [
    RolUsuario.estudiante,
    RolUsuario.administrador
  ]) {
    testWidgets('el login abre el destino de ${rol.etiqueta}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final ExamenRepository examenes = _OfertaVacia();
      sl.registerSingleton<SharedPreferences>(prefs);
      sl.registerSingleton<EtsProcesoLocalDataSource>(
          EtsProcesoLocalDataSource(prefs));
      sl.registerSingleton<ExamenRepository>(examenes);
      sl.registerSingleton<BuscarExamenesUseCase>(
          BuscarExamenesUseCase(examenes));
      sl.registerSingleton<CatalogoRepository>(_CatalogosVacios());
      addTearDown(sl.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesionAuthProvider.overrideWith(() => _SesionSinCuenta(rol)),
            temaModoProvider.overrideWith(_TemaClaro.new),
          ],
          child: const GestionEtsApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextFormField).first, 'usuario@example.test');
      await tester.enterText(find.byType(TextFormField).last, 'Prueba123');
      final Finder boton = find.widgetWithText(FilledButton, 'Iniciar sesión');
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(find.byType(LoginForm), findsNothing);
      expect(find.text(rol.esAdministrativo ? 'Catálogos' : 'Buscar'),
          findsOneWidget);
    });
  }
}
