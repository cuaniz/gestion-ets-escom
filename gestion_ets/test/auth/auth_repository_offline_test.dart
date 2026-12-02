import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/error/exceptions.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/core/network/api_client.dart';
import 'package:gestion_ets/core/security/jwt_token_service.dart';
import 'package:gestion_ets/core/security/secure_storage_service.dart';
import 'package:gestion_ets/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:gestion_ets/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:gestion_ets/features/auth/data/models/usuario_model.dart';
import 'package:gestion_ets/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:gestion_ets/features/auth/domain/entities/usuario.dart';

/// Remoto que simula "sin backend": lanza siempre `NoConnectionException`,
/// ejercitando el flujo offline-first completo (SQLite + SHA-256 + JWT local).
class _RemotoSinConexion extends AuthRemoteDataSource {
  _RemotoSinConexion() : super(ApiClient());

  @override
  Future<AuthRemoteResponse> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    throw const NoConnectionException();
  }

  @override
  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    throw const NoConnectionException();
  }

  @override
  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    throw const NoConnectionException();
  }

  @override
  Future<UsuarioModel> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
  }) async {
    throw const NoConnectionException();
  }
}

void main() {
  late InMemoryUsuariosStore store;
  late InMemorySecureStorageService secureStorage;
  late JwtTokenService jwtService;
  late AuthLocalDataSource local;
  late AuthRepositoryImpl repo;

  setUp(() {
    store = InMemoryUsuariosStore();
    secureStorage = InMemorySecureStorageService();
    jwtService = JwtTokenService(secureStorage);
    local = AuthLocalDataSource(
      store: store,
      secureStorage: secureStorage,
      jwtService: jwtService,
    );
    repo = AuthRepositoryImpl(remoto: _RemotoSinConexion(), local: local);
  });

  test('puede prepararse un administrador después de registrar un estudiante',
      () async {
    final Usuario estudiante = await repo.registrarUsuario(
      nombreCompleto: 'Ana Estudiante',
      correo: 'ana@example.test',
      contrasena: 'Estudiante1!',
      preguntaSeguridad: '¿Primera mascota?',
      respuestaSeguridad: 'Toby',
    );
    await repo.cerrarSesion();
    expect(estudiante.rol, RolUsuario.estudiante);
    expect(await store.tieneCuentaAdministrativa(), isFalse);

    final Usuario administrador = await local.registrarUsuarioLocal(
      nombreCompleto: 'Administrador de prueba',
      correo: 'gestion@example.test',
      contrasenaPlana: 'PruebaAdmin1!',
      preguntaSeguridad: '¿Primera mascota?',
      respuestaSeguridad: 'Coco',
      prepararDemo: true,
    );
    expect(await repo.obtenerSesionActual(), isNull);
    expect(await store.tieneCuentaAdministrativa(), isTrue);

    final Usuario sesion = await repo.iniciarSesion(
      nombreUsuario: administrador.correo,
      contrasena: 'PruebaAdmin1!',
    );
    expect(sesion.rol, RolUsuario.administrador);
    expect((await repo.obtenerSesionActual())?.id, administrador.id);
    await expectLater(
      local.registrarUsuarioLocal(
        nombreCompleto: 'Segundo administrador',
        correo: 'segundo@example.test',
        contrasenaPlana: 'PruebaAdmin2!',
        preguntaSeguridad: '¿Primera mascota?',
        respuestaSeguridad: 'Coco',
        prepararDemo: true,
      ),
      throwsA(isA<CacheException>()),
    );
  });

  test('registro offline crea cuenta con hash, emite JWT y mantiene sesión',
      () async {
    expect(await repo.existenUsuariosLocales(), isFalse);

    final Usuario creado = await repo.registrarUsuario(
      nombreCompleto: 'Ana Torres',
      correo: 'ana.torres@alumno.ipn.mx',
      contrasena: 'Escom2026!',
      boleta: '2023630123',
      rol: RolUsuario.administrador,
      preguntaSeguridad: '¿Cuál es el nombre de tu primera mascota?',
      respuestaSeguridad: 'Toby',
    );

    expect(creado.correo, 'ana.torres@alumno.ipn.mx');
    expect(creado.rol, RolUsuario.administrador);
    expect(await repo.existenUsuariosLocales(), isTrue);

    final TokenInfo? token = await jwtService.inspeccionarTokenActual();
    expect(token, isNotNull);
    expect(token!.estaExpirado, isFalse);
    expect(token.correo, 'ana.torres@alumno.ipn.mx');

    final Usuario? sesion = await repo.obtenerSesionActual();
    expect(sesion, isNotNull);
    expect(sesion!.id, creado.id);
  });

  test('login offline valida contraseña y rechaza credenciales erróneas', () async {
    await repo.registrarUsuario(
      nombreCompleto: 'Carlos Pérez',
      correo: 'carlos@alumno.ipn.mx',
      contrasena: 'Password1',
      preguntaSeguridad: '¿En qué ciudad naciste?',
      respuestaSeguridad: 'CDMX',
    );
    await repo.cerrarSesion();
    expect(await repo.obtenerSesionActual(), isNull);
    expect(await jwtService.obtenerTokenValido(), isNull);

    expect(
      () => repo.iniciarSesion(
        nombreUsuario: 'carlos@alumno.ipn.mx',
        contrasena: 'Incorrecta1',
      ),
      throwsA(isA<CredencialesFailure>()),
    );

    final Usuario autenticado = await repo.iniciarSesion(
      nombreUsuario: 'carlos@alumno.ipn.mx',
      contrasena: 'Password1',
    );
    expect(autenticado.nombreCompleto, 'Carlos Pérez');
    expect(await jwtService.obtenerTokenValido(), isNotNull);
  });

  test('recuperación de contraseña verifica respuesta de seguridad y actualiza hash', () async {
    await repo.registrarUsuario(
      nombreCompleto: 'Lucía Gómez',
      correo: 'lucia@alumno.ipn.mx',
      contrasena: 'Inicial2026',
      preguntaSeguridad: '¿Cuál fue tu primera materia aprobada en ESCOM?',
      respuestaSeguridad: 'Calculo',
    );
    await repo.cerrarSesion();

    final String pregunta =
        await repo.obtenerPreguntaSeguridad('lucia@alumno.ipn.mx');
    expect(pregunta, contains('primera materia'));

    await expectLater(
      repo.recuperarContrasena(
        correo: 'lucia@alumno.ipn.mx',
        respuestaSeguridad: 'Incorrecta',
        nuevaContrasena: 'NuevaPass2026',
      ),
      throwsA(isA<CredencialesFailure>()),
    );

    await repo.recuperarContrasena(
      correo: 'lucia@alumno.ipn.mx',
      respuestaSeguridad: '  calculo ',
      nuevaContrasena: 'NuevaPass2026',
    );

    await expectLater(
      repo.iniciarSesion(
        nombreUsuario: 'lucia@alumno.ipn.mx',
        contrasena: 'Inicial2026',
      ),
      throwsA(isA<CredencialesFailure>()),
    );

    final Usuario loginNuevo = await repo.iniciarSesion(
      nombreUsuario: 'lucia@alumno.ipn.mx',
      contrasena: 'NuevaPass2026',
    );
    expect(loginNuevo.correo, 'lucia@alumno.ipn.mx');
  });

  test('actualización de perfil y avatar persisten en cuenta y sesión', () async {
    await repo.registrarUsuario(
      nombreCompleto: 'Sofía Ruiz',
      correo: 'sofia@alumno.ipn.mx',
      contrasena: 'Escom2026',
      preguntaSeguridad: '¿Cuál es tu libro favorito?',
      respuestaSeguridad: 'Dune',
    );

    final Usuario editado = await repo.actualizarPerfil(
      nombreCompleto: 'Sofía Ruiz Mendoza',
      correo: 'sofia.ruiz@alumno.ipn.mx',
      boleta: '2024630888',
      avatarPath: '/data/user/0/app/files/media/avatars/foto.jpg',
    );

    expect(editado.nombreCompleto, 'Sofía Ruiz Mendoza');
    expect(editado.correo, 'sofia.ruiz@alumno.ipn.mx');
    expect(editado.boleta, '2024630888');
    expect(editado.avatarPath, contains('foto.jpg'));

    final Usuario? restaurado = await repo.obtenerSesionActual();
    expect(restaurado?.avatarPath, editado.avatarPath);
  });

  test('si el JWT fue revocado o expiró, obtenerSesionActual devuelve null', () async {
    await repo.registrarUsuario(
      nombreCompleto: 'Diego Lara',
      correo: 'diego@alumno.ipn.mx',
      contrasena: 'Escom2026',
      preguntaSeguridad: '¿En qué ciudad naciste?',
      respuestaSeguridad: 'Puebla',
    );

    await jwtService.revocarToken();
    expect(await repo.obtenerSesionActual(), isNull);
  });

  test('solo la primera cuenta del dispositivo puede ser administrativa',
      () async {
    await repo.registrarUsuario(
      nombreCompleto: 'Ana Torres',
      correo: 'ana.torres@alumno.ipn.mx',
      contrasena: 'Escom2026!',
      rol: RolUsuario.administrador,
      preguntaSeguridad: '¿Cuál es el nombre de tu primera mascota?',
      respuestaSeguridad: 'Toby',
    );

    await expectLater(
      () => repo.registrarUsuario(
        nombreCompleto: 'Intruso',
        correo: 'intruso@alumno.ipn.mx',
        contrasena: 'Escom2026!',
        rol: RolUsuario.administrador,
        preguntaSeguridad: '¿Cuál es el nombre de tu primera mascota?',
        respuestaSeguridad: 'Rex',
      ),
      throwsA(isA<Failure>()),
    );
    expect(await store.contar(), 1);
  });

  test('si el backend rechaza el registro no se crea la cuenta local',
      () async {
    final AuthRepositoryImpl repoRechazo =
        AuthRepositoryImpl(remoto: _RemotoQueRechaza(), local: local);

    await expectLater(
      () => repoRechazo.registrarUsuario(
        nombreCompleto: 'Ana Torres',
        correo: 'ana.torres@alumno.ipn.mx',
        contrasena: 'Escom2026!',
        preguntaSeguridad: '¿Cuál es el nombre de tu primera mascota?',
        respuestaSeguridad: 'Toby',
      ),
      throwsA(isA<Failure>()),
    );
    expect(await repo.existenUsuariosLocales(), isFalse);
  });
}

/// Remoto que responde, pero rechaza el registro (p. ej. 409 correo en uso).
class _RemotoQueRechaza extends _RemotoSinConexion {
  @override
  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    throw const ServerException('Ya existe una cuenta con ese correo');
  }
}
