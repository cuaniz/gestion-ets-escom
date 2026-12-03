import '../entities/usuario.dart';

/// Contrato de la capa de dominio para autenticación, registro, perfil y
/// control de sesión con tokens JWT (RF1).
abstract interface class AuthRepository {
  /// Inicia sesión mediante correo electrónico o usuario + contraseña.
  Future<Usuario> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  });

  /// Registra una nueva cuenta de usuario con contraseña encriptada y emite JWT.
  Future<Usuario> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  });

  /// Envía el correo para restablecer la contraseña de una cuenta en la
  /// nube (requiere internet).
  Future<void> enviarCorreoRecuperacion(String correo);

  /// Consulta la pregunta de seguridad asociada a un correo registrado.
  /// Es la recuperación **sin conexión**, válida solo en este teléfono.
  Future<String> obtenerPreguntaSeguridad(String correo);

  /// Restablece la contraseña tras verificar la respuesta de seguridad.
  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  });

  /// Actualiza datos personales y avatar de la cuenta autenticada.
  Future<Usuario> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  });

  /// Cambia la contraseña validando previamente la contraseña actual.
  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  });

  /// Revoca el JWT y elimina la sesión activa de forma segura.
  Future<void> cerrarSesion();

  /// Recupera la sesión activa si el token JWT almacenado sigue vigente.
  Future<Usuario?> obtenerSesionActual();

  /// Indica si ya existe al menos una cuenta registrada localmente.
  Future<bool> existenUsuariosLocales();
}
