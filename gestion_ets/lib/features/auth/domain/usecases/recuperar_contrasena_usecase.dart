import '../../../../core/error/failures.dart';
import '../repositories/auth_repository.dart';
import 'registrar_usuario_usecase.dart';

/// Caso de uso: recuperación de contraseña olvidada mediante verificación de
/// respuesta de seguridad encriptada (RF1 — Control de Sesión).
class RecuperarContrasenaUseCase {
  const RecuperarContrasenaUseCase(this._repositorio);

  final AuthRepository _repositorio;

  /// Recuperación **con internet**: Firebase envía un enlace al correo.
  Future<void> enviarCorreo(String correo) async {
    final String limpio = correo.trim().toLowerCase();
    if (!ValidadoresAuth.esCorreoValido(limpio)) {
      throw const ValidacionFailure('Ingresa un correo electrónico válido');
    }
    return _repositorio.enviarCorreoRecuperacion(limpio);
  }

  Future<String> consultarPregunta(String correo) async {
    final String limpio = correo.trim().toLowerCase();
    if (!ValidadoresAuth.esCorreoValido(limpio)) {
      throw const ValidacionFailure('Ingresa un correo electrónico válido');
    }
    return _repositorio.obtenerPreguntaSeguridad(limpio);
  }

  Future<void> ejecutar({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    final String limpio = correo.trim().toLowerCase();
    if (!ValidadoresAuth.esCorreoValido(limpio)) {
      throw const ValidacionFailure('Ingresa un correo electrónico válido');
    }
    if (respuestaSeguridad.trim().isEmpty) {
      throw const ValidacionFailure('Captura tu respuesta de seguridad');
    }
    final String? errorPass =
        ValidadoresAuth.validarContrasenaFuerte(nuevaContrasena);
    if (errorPass != null) {
      throw ValidacionFailure(errorPass);
    }
    return _repositorio.recuperarContrasena(
      correo: limpio,
      respuestaSeguridad: respuestaSeguridad.trim(),
      nuevaContrasena: nuevaContrasena,
    );
  }
}
