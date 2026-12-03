import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/usuario.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/usuario_model.dart';

/// Implementación *offline-first* de [AuthRepository]:
/// - **En la nube** (Firebase Authentication + Firestore) viven la cuenta y
///   su **rol**; la nube manda cuando hay conexión.
/// - **En el teléfono** (SQLite con hash `PBKDF2 + sal` y un JWT local en el
///   Keystore) queda una copia para entrar y usar la app sin internet.
/// - Las cuentas que solo existían en el teléfono se **migran** a la nube la
///   primera vez que inician sesión con internet, sin cambiar su `id` local
///   (del que dependen Mis ETS y el seguimiento).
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
    final String identificador = nombreUsuario.trim();
    // Firebase solo acepta correos: un nombre de usuario se resuelve con la
    // cuenta local; si no existe, solo queda intentar en el teléfono.
    final String? correo = identificador.contains('@')
        ? identificador.toLowerCase()
        : await _local.correoDeIdentificador(identificador);
    if (correo == null) {
      return _iniciarSesionLocal(identificador, contrasena);
    }

    try {
      final AuthRemoteResponse respuesta = await _remoto.iniciarSesion(
        correo: correo,
        contrasena: contrasena,
      );
      return await _abrirSesionDeNube(respuesta.usuario, contrasena);
    } on Exception catch (error) {
      if (esFallaDeConexion(error)) {
        return _iniciarSesionLocal(identificador, contrasena);
      }
      if (error is! CredencialesInvalidasException) {
        throw mapearAFailure(error);
      }
      return _migrarCuentaLocal(identificador, contrasena);
    }
  }

  /// La nube no reconoce las credenciales. Si coinciden con una cuenta que
  /// solo existe en este teléfono, se crea en la nube con los mismos datos.
  Future<Usuario> _migrarCuentaLocal(
    String identificador,
    String contrasena,
  ) async {
    final UsuarioModel? cuentaLocal;
    try {
      cuentaLocal =
          await _local.validarCredencialesLocales(identificador, contrasena);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
    // Una cuenta ya vinculada a la nube no se acepta con una contraseña que
    // la nube rechaza (p. ej. se restableció por correo).
    if (cuentaLocal == null || cuentaLocal.uidNube.isNotEmpty) {
      throw const CredencialesFailure(
        'Correo/usuario o contraseña incorrectos',
      );
    }

    try {
      final AuthRemoteResponse respuesta = await _remoto.registrarUsuario(
        nombreCompleto: cuentaLocal.nombreCompleto,
        correo: cuentaLocal.correo,
        contrasena: contrasena,
        boleta: cuentaLocal.boleta,
      );
      return await _abrirSesionDeNube(respuesta.usuario, contrasena);
    } on Exception catch (error) {
      // Sin internet, o el correo ya tiene otra cuenta en la nube: la cuenta
      // sigue funcionando solo en este teléfono.
      if (esFallaDeConexion(error) || error is CorreoEnUsoException) {
        return _abrirSesionLocal(cuentaLocal);
      }
      throw mapearAFailure(error);
    }
  }

  Future<Usuario> _iniciarSesionLocal(
    String identificador,
    String contrasena,
  ) async {
    final UsuarioModel? usuario;
    try {
      usuario = await _local.validarCredencialesLocales(identificador, contrasena);
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
    if (usuario == null) {
      throw const CredencialesFailure(
        'Correo/usuario o contraseña incorrectos',
      );
    }
    return _abrirSesionLocal(usuario);
  }

  Future<Usuario> _abrirSesionLocal(UsuarioModel usuario) async {
    try {
      await _local.guardarSesionYToken(usuario);
      return usuario.aEntidad();
    } on Exception catch (error) {
      throw mapearAFailure(error);
    }
  }

  /// Guarda la copia local de una cuenta validada en la nube y abre la
  /// sesión con el `id` local (que se conserva si la cuenta ya existía).
  Future<Usuario> _abrirSesionDeNube(
    UsuarioModel usuarioNube,
    String contrasena, {
    String? respuestaSeguridad,
  }) async {
    try {
      final UsuarioModel guardado = await _local.respaldarUsuarioRemoto(
        usuarioNube,
        contrasena,
        respuestaSeguridad: respuestaSeguridad,
      );
      await _local.guardarSesionYToken(guardado);
      return guardado.aEntidad();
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
      );
      return await _abrirSesionDeNube(
        respuesta.usuario.copyWith(preguntaSeguridad: preguntaSeguridad),
        contrasena,
        respuestaSeguridad: respuestaSeguridad,
      );
    } on Exception catch (error) {
      // Si la nube respondió (p. ej. "correo ya registrado") no se crea la
      // cuenta en el teléfono: solo se registra offline sin conexión, y se
      // sube a la nube en el siguiente inicio de sesión con internet.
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
        return await _abrirSesionLocal(creado);
      } on Exception catch (error) {
        throw mapearAFailure(error);
      }
    }
  }

  @override
  Future<void> enviarCorreoRecuperacion(String correo) async {
    try {
      await _remoto.enviarCorreoRecuperacion(correo);
    } on Exception catch (error) {
      if (esFallaDeConexion(error)) {
        throw const SinConexionFailure(
          'Necesitas internet para recibir el correo. Sin conexión puedes '
          'usar tu pregunta de seguridad.',
        );
      }
      throw mapearAFailure(error);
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

  /// Recuperación **sin conexión** con la pregunta de seguridad: cambia la
  /// contraseña solo en este teléfono.
  @override
  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    try {
      await _local.recuperarContrasenaLocal(
        correo: correo,
        respuestaSeguridad: respuestaSeguridad,
        nuevaContrasena: nuevaContrasena,
      );
    } on Exception catch (error) {
      throw mapearAFailure(error);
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
    final bool vinculada = actual.uidNube.isNotEmpty;

    if (vinculada) {
      try {
        await _remoto.actualizarPerfil(
          nombreCompleto: nombreCompleto,
          correo: correo,
          boleta: boleta,
        );
      } on Exception catch (error) {
        // Sin conexión se guarda en el teléfono; un rechazo se informa.
        if (!esFallaDeConexion(error)) {
          throw mapearAFailure(error);
        }
      }
    }

    try {
      final UsuarioModel actualizado = await _local.actualizarPerfilLocal(
        userId: actual.id,
        nombreCompleto: nombreCompleto,
        // En una cuenta de la nube el correo cambia hasta que se confirma el
        // enlace que envía Firebase; el siguiente inicio de sesión lo copia.
        correo: vinculada ? actual.correo : correo,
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
    if (actual.uidNube.isNotEmpty) {
      // En una cuenta de la nube, cambiarla solo en el teléfono haría que
      // la contraseña nueva no sirviera al entrar con internet.
      try {
        await _remoto.cambiarContrasena(
          contrasenaActual: contrasenaActual,
          nuevaContrasena: nuevaContrasena,
        );
      } on Exception catch (error) {
        if (esFallaDeConexion(error)) {
          throw const SinConexionFailure(
            'Necesitas internet para cambiar la contraseña de tu cuenta',
          );
        }
        throw mapearAFailure(error);
      }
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
    try {
      await _remoto.cerrarSesion();
    } on Exception {
      // La sesión local ya se cerró; la de la nube se cierra al volver a entrar.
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
