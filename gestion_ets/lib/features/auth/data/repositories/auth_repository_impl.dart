import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/usuario.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/usuario_model.dart';

/// Implementación *offline-first* de [AuthRepository]:
/// - Intenta operar con el backend HTTPS (con JWT) cuando está disponible.
/// - Si no hay conexión o backend activo, opera de forma íntegra y segura
///   contra SQLite (hash `PBKDF2-HMAC-SHA256 + sal`) y emite/verifica un JWT local en Android
///   Keystore (`SecureStorageService` + `JwtTokenService`).
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoto,
    required AuthLocalDataSource local,
  })  : _remoto = remoto,
        _local = local;

  final AuthRemoteDataSource _remoto;
  final AuthLocalDataSource _local;

  @override
  Future<Usuario> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    try {
      final AuthRemoteResponse respuesta = await _remoto.iniciarSesion(
        nombreUsuario: nombreUsuario,
        contrasena: contrasena,
      );
      await _local.respaldarUsuarioRemoto(respuesta.usuario, contrasena);
      await _local.guardarSesionYToken(
        respuesta.usuario,
        tokenExterno: respuesta.token,
      );
      return respuesta.usuario.aEntidad();
    } on Exception catch (error) {
      // Solo sin backend disponible se valida contra la cuenta local; un
      // rechazo del servidor (401, 400, 422…) se muestra tal cual.
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      return _iniciarSesionLocal(nombreUsuario, contrasena);
    }
  }

  Future<Usuario> _iniciarSesionLocal(
    String nombreUsuario,
    String contrasena,
  ) async {
    try {
      final UsuarioModel? usuario = await _local.validarCredencialesLocales(
        nombreUsuario,
        contrasena,
      );
      if (usuario == null) {
        throw const CredencialesFailure(
          'Correo/usuario o contraseña incorrectos',
        );
      }
      await _local.guardarSesionYToken(usuario);
      return usuario.aEntidad();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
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
    try {
      final AuthRemoteResponse respuesta = await _remoto.registrarUsuario(
        nombreCompleto: nombreCompleto,
        correo: correo,
        contrasena: contrasena,
        boleta: boleta,
        rol: rol,
        preguntaSeguridad: preguntaSeguridad,
        respuestaSeguridad: respuestaSeguridad,
      );
      await _local.respaldarUsuarioRemoto(respuesta.usuario, contrasena);
      await _local.guardarSesionYToken(
        respuesta.usuario,
        tokenExterno: respuesta.token,
      );
      return respuesta.usuario.aEntidad();
    } on Exception catch (error) {
      // Si el backend respondió (p. ej. 409 "correo ya registrado") no se
      // crea la cuenta localmente: solo se registra offline sin conexión.
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      try {
        final UsuarioModel creado = await _local.registrarUsuarioLocal(
          nombreCompleto: nombreCompleto,
          correo: correo,
          contrasenaPlana: contrasena,
          boleta: boleta,
          rol: rol,
          preguntaSeguridad: preguntaSeguridad,
          respuestaSeguridad: respuestaSeguridad,
        );
        await _local.guardarSesionYToken(creado);
        return creado.aEntidad();
      } on Exception catch (error) {
        throw mapearAFailure(error);
      }
    }
  }

  @override
  Future<String> obtenerPreguntaSeguridad(String correo) async {
    try {
      return await _local.obtenerPreguntaSeguridadLocal(correo);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    bool aplicadoEnServidor = false;
    try {
      await _remoto.recuperarContrasena(
        correo: correo,
        respuestaSeguridad: respuestaSeguridad,
        nuevaContrasena: nuevaContrasena,
      );
      aplicadoEnServidor = true;
    } on Exception catch (error) {
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
      // Sin backend disponible: aplica la recuperación local verificando el hash.
    }

    try {
      await _local.recuperarContrasenaLocal(
        correo: correo,
        respuestaSeguridad: respuestaSeguridad,
        nuevaContrasena: nuevaContrasena,
      );
    } on Exception catch (error) {
      // Si el servidor ya aplicó el cambio, que la copia local no exista o no
      // coincida no es un error para el usuario: el próximo login en línea
      // vuelve a respaldar la cuenta con la contraseña nueva.
      if (!aplicadoEnServidor) {
        throw mapearAFailure(error);
      }
    }
  }

  @override
  Future<Usuario> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  }) async {
    final UsuarioModel? actual = await _local.obtenerSesion();
    if (actual == null) {
      throw const CredencialesFailure('Inicia sesión para actualizar tu perfil');
    }

    try {
      await _remoto.actualizarPerfil(
        nombreCompleto: nombreCompleto,
        correo: correo,
        boleta: boleta,
      );
    } on Exception catch (error) {
      // Offline-first: sin backend se persiste localmente; si el servidor
      // rechazó el cambio (p. ej. correo en uso) se informa al usuario.
      if (!esFallaDeConexion(error)) {
        throw mapearAFailure(error);
      }
    }

    try {
      final UsuarioModel actualizado = await _local.actualizarPerfilLocal(
        userId: actual.id,
        nombreCompleto: nombreCompleto,
        correo: correo,
        boleta: boleta,
        avatarPath: avatarPath,
      );
      return actualizado.aEntidad();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    final UsuarioModel? actual = await _local.obtenerSesion();
    if (actual == null) {
      throw const CredencialesFailure('No hay sesión activa');
    }
    try {
      await _local.cambiarContrasenaLocal(
        userId: actual.id,
        contrasenaActual: contrasenaActual,
        nuevaContrasena: nuevaContrasena,
      );
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<void> cerrarSesion() async {
    try {
      await _local.cerrarSesion();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<Usuario?> obtenerSesionActual() async {
    try {
      final UsuarioModel? sesion = await _local.obtenerSesion();
      return sesion?.aEntidad();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  @override
  Future<bool> existenUsuariosLocales() async {
    try {
      return (await _local.contarUsuarios()) > 0;
    } on Exception {
      return false;
    }
  }
}
