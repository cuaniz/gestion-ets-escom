import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/error/exceptions.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/core/security/jwt_token_service.dart';
import 'package:gestion_ets/core/security/secure_storage_service.dart';
import 'package:gestion_ets/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:gestion_ets/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:gestion_ets/features/auth/data/datasources/firebase_auth_remote_datasource.dart';
import 'package:gestion_ets/features/auth/data/models/usuario_model.dart';
import 'package:gestion_ets/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:gestion_ets/features/auth/domain/entities/usuario.dart';

/// Cuenta guardada en la "nube" falsa.
class _CuentaNube {
  _CuentaNube(this.uid, this.contrasena, this.nombre);

  final String uid;
  String contrasena;
  String nombre;
  RolUsuario rol = RolUsuario.estudiante;
}

/// Imitación en memoria de Firebase Auth + el perfil de Firestore.
class _NubeFalsa implements AuthRemoteDataSource {
  final Map<String, _CuentaNube> cuentas = <String, _CuentaNube>{};
  bool sinInternet = false;
  String? sesion;
  String? correoRecuperacion;
  String? correoPendiente;
  int cierresDeSesion = 0;

  void _red() {
    if (sinInternet) throw const NoConnectionException();
  }

  AuthRemoteResponse _respuesta(String correo) {
    final _CuentaNube c = cuentas[correo]!;
    sesion = correo;
    return AuthRemoteResponse(
      usuario: UsuarioModel(
        id: c.uid,
        uidNube: c.uid,
        correo: correo,
        nombreUsuario: correo.split('@').first,
        nombreCompleto: c.nombre,
        rol: c.rol,
        contrasenaEncriptada: '',
      ),
    );
  }

  @override
  Future<AuthRemoteResponse> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    _red();
    if (cuentas[correo]?.contrasena != contrasena) {
      throw traducirErrorFirebase('invalid-credential');
    }
    return _respuesta(correo);
  }

  @override
  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
  }) async {
    _red();
    if (cuentas.containsKey(correo)) {
      throw traducirErrorFirebase('email-already-in-use');
    }
    cuentas[correo] =
        _CuentaNube('uid-${cuentas.length + 1}', contrasena, nombreCompleto);
    return _respuesta(correo);
  }

  @override
  Future<void> enviarCorreoRecuperacion(String correo) async {
    _red();
    correoRecuperacion = correo;
  }

  @override
  Future<bool> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
  }) async {
    _red();
    cuentas[sesion]!.nombre = nombreCompleto;
    if (correo != sesion) {
      correoPendiente = correo;
      return true;
    }
    return false;
  }

  @override
  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    _red();
    final _CuentaNube c = cuentas[sesion]!;
    if (c.contrasena != contrasenaActual) {
      throw traducirErrorFirebase('invalid-credential');
    }
    c.contrasena = nuevaContrasena;
  }

  @override
  Future<void> cerrarSesion() async {
    cierresDeSesion++;
    sesion = null;
  }
}

void main() {
  late InMemoryUsuariosStore store;
  late AuthLocalDataSource local;
  late _NubeFalsa nube;
  late AuthRepositoryImpl repo;

  setUp(() {
    store = InMemoryUsuariosStore();
    final InMemorySecureStorageService secure = InMemorySecureStorageService();
    local = AuthLocalDataSource(
      store: store,
      secureStorage: secure,
      jwtService: JwtTokenService(secure),
    );
    nube = _NubeFalsa();
    repo = AuthRepositoryImpl(remoto: nube, local: local);
  });

  Future<Usuario> registrar(String correo, String contrasena) =>
      repo.registrarUsuario(
        nombreCompleto: 'Ana Torres',
        correo: correo,
        contrasena: contrasena,
        preguntaSeguridad: '¿Primera mascota?',
        respuestaSeguridad: 'Toby',
      );

  test('el registro crea la cuenta en la nube y una copia local vinculada',
      () async {
    final Usuario creado = await registrar('ana@example.test', 'Escom2026!');

    expect(nube.cuentas.keys, <String>['ana@example.test']);
    expect(creado.id, 'uid-1');
    final UsuarioModel copia = (await store.buscarPorUidNube('uid-1'))!;
    expect(copia.correo, 'ana@example.test');
    // La recuperación sin conexión sigue disponible.
    expect(await repo.obtenerPreguntaSeguridad('ana@example.test'),
        '¿Primera mascota?');
  });

  test('el rol viene de la nube (asignado en la consola)', () async {
    await registrar('ana@example.test', 'Escom2026!');
    await repo.cerrarSesion();
    nube.cuentas['ana@example.test']!.rol = RolUsuario.administrador;

    final Usuario sesion = await repo.iniciarSesion(
      nombreUsuario: 'ana@example.test',
      contrasena: 'Escom2026!',
    );
    expect(sesion.rol, RolUsuario.administrador);
    expect(nube.cierresDeSesion, 1);
  });

  test('una cuenta solo local se migra a la nube conservando su id', () async {
    nube.sinInternet = true;
    final Usuario offline = await registrar('beto@example.test', 'Escom2026!');
    await repo.cerrarSesion();
    expect(nube.cuentas, isEmpty);

    nube.sinInternet = false;
    final Usuario sesion = await repo.iniciarSesion(
      nombreUsuario: 'beto@example.test',
      contrasena: 'Escom2026!',
    );

    expect(nube.cuentas.keys, <String>['beto@example.test']);
    expect(sesion.id, offline.id,
        reason: 'Mis ETS y el seguimiento dependen del id local');
    expect((await store.buscarPorId(offline.id))!.uidNube, 'uid-1');
    expect(sesion.rol, RolUsuario.estudiante);
  });

  test(
      'si el correo ya existe en la nube con otra contraseña, la cuenta '
      'local sigue funcionando solo en el teléfono', () async {
    nube.sinInternet = true;
    final Usuario offline = await registrar('beto@example.test', 'Local2026!');
    await repo.cerrarSesion();
    nube.sinInternet = false;
    nube.cuentas['beto@example.test'] =
        _CuentaNube('uid-x', 'OtraNube2026!', 'Beto');

    final Usuario sesion = await repo.iniciarSesion(
      nombreUsuario: 'beto@example.test',
      contrasena: 'Local2026!',
    );
    expect(sesion.id, offline.id);
    expect((await store.buscarPorId(offline.id))!.uidNube, isEmpty);
  });

  test('una cuenta vinculada no entra con una contraseña que la nube rechaza',
      () async {
    await registrar('ana@example.test', 'Escom2026!');
    await repo.cerrarSesion();
    // Se restableció por correo: la contraseña local quedó vieja.
    nube.cuentas['ana@example.test']!.contrasena = 'Nueva2026!';

    await expectLater(
      repo.iniciarSesion(
        nombreUsuario: 'ana@example.test',
        contrasena: 'Escom2026!',
      ),
      throwsA(isA<CredencialesFailure>()),
    );
    final Usuario sesion = await repo.iniciarSesion(
      nombreUsuario: 'ana@example.test',
      contrasena: 'Nueva2026!',
    );
    expect(sesion.correo, 'ana@example.test');
  });

  test('sin internet entra con la copia local, también por nombre de usuario',
      () async {
    await registrar('ana@example.test', 'Escom2026!');
    await repo.cerrarSesion();
    nube.sinInternet = true;

    final Usuario sesion = await repo.iniciarSesion(
        nombreUsuario: 'ana', contrasena: 'Escom2026!');
    expect(sesion.correo, 'ana@example.test');
  });

  test('con internet, el nombre de usuario se resuelve a su correo', () async {
    await registrar('ana@example.test', 'Escom2026!');
    await repo.cerrarSesion();
    nube.cuentas['ana@example.test']!.rol = RolUsuario.capturista;

    final Usuario sesion = await repo.iniciarSesion(
        nombreUsuario: 'ana', contrasena: 'Escom2026!');
    expect(sesion.rol, RolUsuario.capturista);
  });

  test('cambiar el correo de una cuenta en la nube espera la confirmación',
      () async {
    await registrar('ana@example.test', 'Escom2026!');

    final Usuario editado = await repo.actualizarPerfil(
      nombreCompleto: 'Ana T.',
      correo: 'ana.nueva@example.test',
    );
    expect(nube.correoPendiente, 'ana.nueva@example.test');
    expect(editado.correo, 'ana@example.test');
    expect(editado.nombreCompleto, 'Ana T.');
    expect(nube.cuentas['ana@example.test']!.nombre, 'Ana T.');
  });

  test('cambiar la contraseña de una cuenta en la nube requiere internet',
      () async {
    await registrar('ana@example.test', 'Escom2026!');

    nube.sinInternet = true;
    await expectLater(
      repo.cambiarContrasena(
        contrasenaActual: 'Escom2026!',
        nuevaContrasena: 'Nueva2026!',
      ),
      throwsA(isA<SinConexionFailure>()),
    );

    nube.sinInternet = false;
    await repo.cambiarContrasena(
      contrasenaActual: 'Escom2026!',
      nuevaContrasena: 'Nueva2026!',
    );
    expect(nube.cuentas['ana@example.test']!.contrasena, 'Nueva2026!');
    expect(
      await local.validarCredencialesLocales('ana@example.test', 'Nueva2026!'),
      isNotNull,
    );
  });

  test('el correo de recuperación lo envía la nube', () async {
    await repo.enviarCorreoRecuperacion('ana@example.test');
    expect(nube.correoRecuperacion, 'ana@example.test');
  });

  group('traducirErrorFirebase', () {
    test('sin red se trata como falta de conexión', () {
      expect(traducirErrorFirebase('network-request-failed'),
          isA<NoConnectionException>());
      expect(
          traducirErrorFirebase('unavailable'), isA<NoConnectionException>());
      expect(traducirErrorFirebase('no-app'), isA<NoConnectionException>());
    });

    test('credenciales y correo en uso', () {
      for (final String codigo in <String>[
        'invalid-credential',
        'wrong-password',
        'user-not-found',
      ]) {
        expect(traducirErrorFirebase(codigo),
            isA<CredencialesInvalidasException>());
      }
      expect(traducirErrorFirebase('email-already-in-use'),
          isA<CorreoEnUsoException>());
    });

    test('otros errores dan un mensaje en español', () {
      final Exception error = traducirErrorFirebase('too-many-requests');
      expect(error, isA<ServerException>());
      expect(
          (error as ServerException).message, contains('Demasiados intentos'));
      expect(traducirErrorFirebase('algo-nuevo'), isA<ServerException>());
    });
  });
}
