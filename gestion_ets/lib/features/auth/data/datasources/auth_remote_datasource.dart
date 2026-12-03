import '../models/usuario_model.dart';

/// Respuesta de la nube al iniciar sesión o registrarse.
class AuthRemoteResponse {
  const AuthRemoteResponse({required this.usuario});

  /// Cuenta tal como está en la nube. Su `id` y `uidNube` son el UID de
  /// Firebase y su `rol` es el que dice Firestore (fuente de verdad).
  final UsuarioModel usuario;
}

/// Contrato de la autenticación en la nube (implementado con Firebase en
/// [FirebaseAuthRemoteDataSource]).
///
/// Errores esperados (los traduce el repositorio a `Failure`):
/// - `NoConnectionException` / `TimeoutException`: sin internet o Firebase
///   no disponible → el repositorio sigue con la copia local.
/// - `CredencialesInvalidasException`: correo o contraseña incorrectos.
/// - `CorreoEnUsoException`: ya existe una cuenta en la nube con ese correo.
/// - `ServerException`: cualquier otro rechazo (contraseña débil, etc.).
abstract interface class AuthRemoteDataSource {
  Future<AuthRemoteResponse> iniciarSesion({
    required String correo,
    required String contrasena,
  });

  /// Crea la cuenta en la nube, siempre con rol de estudiante: el rol de
  /// administrador solo se asigna desde la consola de Firebase.
  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
  });

  /// Envía el correo de Firebase para restablecer la contraseña.
  Future<void> enviarCorreoRecuperacion(String correo);

  /// Actualiza nombre y boleta. Si [correo] cambió, Firebase envía un correo
  /// de confirmación y devuelve `true`: el correo nuevo solo se aplica cuando
  /// el usuario lo confirma.
  Future<bool> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
  });

  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  });

  Future<void> cerrarSesion();
}
