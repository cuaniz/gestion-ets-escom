import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/auth/domain/entities/usuario.dart';
import 'package:gestion_ets/features/auth/domain/repositories/auth_repository.dart';
import 'package:gestion_ets/features/auth/domain/usecases/actualizar_perfil_usecase.dart';
import 'package:gestion_ets/features/auth/domain/usecases/login_usecase.dart';
import 'package:gestion_ets/features/auth/domain/usecases/recuperar_contrasena_usecase.dart';
import 'package:gestion_ets/features/auth/domain/usecases/registrar_usuario_usecase.dart';

/// Repositorio falso que registra llamadas para verificar validaciones de
/// dominio en los casos de uso de autenticación (RF1).
class _AuthRepoFake implements AuthRepository {
  String? usuarioRecibido;
  String? contrasenaRecibida;
  String? correoRegistrado;

  @override
  Future<Usuario> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    usuarioRecibido = nombreUsuario;
    contrasenaRecibida = contrasena;
    return const Usuario(
      id: '1',
      nombreUsuario: 'admin',
      nombreCompleto: 'Administrador ESCOM',
      correo: 'admin@escom.ipn.mx',
      rol: RolUsuario.administrador,
    );
  }

  @override
  Future<Usuario> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    correoRegistrado = correo;
    return Usuario(
      id: '2',
      nombreUsuario: correo.split('@').first,
      nombreCompleto: nombreCompleto,
      correo: correo,
      boleta: boleta,
      rol: rol,
      preguntaSeguridad: preguntaSeguridad,
    );
  }

  @override
  Future<void> enviarCorreoRecuperacion(String correo) async {}

  @override
  Future<String> obtenerPreguntaSeguridad(String correo) async =>
      '¿Cuál es tu primera mascota?';

  @override
  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {}

  @override
  Future<Usuario> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  }) async {
    return Usuario(
      id: '1',
      nombreUsuario: correo.split('@').first,
      nombreCompleto: nombreCompleto,
      correo: correo,
      boleta: boleta,
      avatarPath: avatarPath ?? '',
      rol: RolUsuario.estudiante,
    );
  }

  @override
  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {}

  @override
  Future<void> cerrarSesion() async {}

  @override
  Future<Usuario?> obtenerSesionActual() async => null;

  @override
  Future<bool> existenUsuariosLocales() async => true;
}

void main() {
  late _AuthRepoFake repo;

  setUp(() {
    repo = _AuthRepoFake();
  });

  group('LoginUseCase (validación de entrada)', () {
    test('rechaza usuario vacío', () {
      final LoginUseCase usecase = LoginUseCase(repo);
      expect(
        () => usecase.ejecutar(nombreUsuario: '   ', contrasena: 'Escom2026'),
        throwsA(isA<ValidacionFailure>()),
      );
    });

    test('rechaza contraseña de menos de 6 caracteres', () {
      final LoginUseCase usecase = LoginUseCase(repo);
      expect(
        () => usecase.ejecutar(nombreUsuario: 'user@ipn.mx', contrasena: '123'),
        throwsA(isA<ValidacionFailure>()),
      );
    });

    test('credenciales válidas: recorta el usuario y delega al repositorio',
        () async {
      final LoginUseCase usecase = LoginUseCase(repo);
      final Usuario usuario = await usecase.ejecutar(
        nombreUsuario: '  admin@escom.ipn.mx  ',
        contrasena: 'Escom2026',
      );

      expect(usuario.rol, RolUsuario.administrador);
      expect(repo.usuarioRecibido, 'admin@escom.ipn.mx');
      expect(repo.contrasenaRecibida, 'Escom2026');
    });
  });

  group('RegistrarUsuarioUseCase y RecuperarContrasenaUseCase', () {
    test('rechaza correo inválido y contraseñas débiles', () {
      final RegistrarUsuarioUseCase registrar = RegistrarUsuarioUseCase(repo);

      expect(
        () => registrar.ejecutar(
          nombreCompleto: 'Juan Pérez',
          correo: 'no-es-correo',
          contrasena: 'Escom2026',
          preguntaSeguridad: 'Pregunta',
          respuestaSeguridad: 'Resp',
        ),
        throwsA(isA<ValidacionFailure>()),
      );

      expect(
        () => registrar.ejecutar(
          nombreCompleto: 'Juan Pérez',
          correo: 'juan@alumno.ipn.mx',
          contrasena: 'debil',
          preguntaSeguridad: 'Pregunta',
          respuestaSeguridad: 'Resp',
        ),
        throwsA(isA<ValidacionFailure>()),
      );
    });

    test('normaliza correo y registra cuando los datos son válidos', () async {
      final RegistrarUsuarioUseCase registrar = RegistrarUsuarioUseCase(repo);
      final Usuario u = await registrar.ejecutar(
        nombreCompleto: '  Juan Pérez  ',
        correo: '  JUAN@ALUMNO.IPN.MX ',
        contrasena: 'Escom2026',
        boleta: '2023630123',
        preguntaSeguridad: '¿Ciudad?',
        respuestaSeguridad: 'CDMX',
      );

      expect(repo.correoRegistrado, 'juan@alumno.ipn.mx');
      expect(u.nombreCompleto, 'Juan Pérez');
    });

    test('RecuperarContrasenaUseCase y ActualizarPerfilUseCase validan entrada',
        () async {
      final RecuperarContrasenaUseCase recuperar =
          RecuperarContrasenaUseCase(repo);
      final ActualizarPerfilUseCase actualizar = ActualizarPerfilUseCase(repo);

      await expectLater(
        recuperar.consultarPregunta('invalido'),
        throwsA(isA<ValidacionFailure>()),
      );
      await expectLater(
        actualizar.ejecutar(
          nombreCompleto: 'Ana López',
          correo: 'ana@alumno.ipn.mx',
          boleta: '123',
        ),
        throwsA(isA<ValidacionFailure>()),
      );
    });
  });
}
