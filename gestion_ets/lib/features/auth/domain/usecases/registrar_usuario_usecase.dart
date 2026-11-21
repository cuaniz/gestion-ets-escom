import '../../../../core/error/failures.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../entities/usuario.dart';
import '../repositories/auth_repository.dart';

/// Reglas compartidas de validación para correo y contraseñas seguras (RF1).
abstract final class ValidadoresAuth {
  static final RegExp _patronCorreo =
      RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');
  static final RegExp _tieneMayuscula = RegExp(r'[A-Z]');
  static final RegExp _tieneNumero = RegExp(r'[0-9]');

  static bool esCorreoValido(String valor) =>
      _patronCorreo.hasMatch(valor.trim());

  /// Exige al menos 8 caracteres, una letra mayúscula y un dígito.
  static String? validarContrasenaFuerte(String? valor) {
    final String texto = valor ?? '';
    if (texto.isEmpty) {
      return 'Captura una contraseña';
    }
    if (texto.length < 8) {
      return 'Mínimo 8 caracteres';
    }
    if (!_tieneMayuscula.hasMatch(texto)) {
      return 'Incluye al menos una mayúscula';
    }
    if (!_tieneNumero.hasMatch(texto)) {
      return 'Incluye al menos un número';
    }
    return null;
  }

  /// Devuelve un puntaje de 0 a 3 para mostrar la fortaleza en tiempo real.
  static int fortalezaContrasena(String valor) {
    if (valor.isEmpty) {
      return 0;
    }
    int puntos = 0;
    if (valor.length >= 8) {
      puntos++;
    }
    if (_tieneMayuscula.hasMatch(valor) && _tieneNumero.hasMatch(valor)) {
      puntos++;
    }
    if (valor.length >= 10 && RegExp(r'[^a-zA-Z0-9]').hasMatch(valor)) {
      puntos++;
    }
    return puntos;
  }
}

/// Caso de uso: alta de nuevos usuarios (RF1 — Registro e Ingreso).
class RegistrarUsuarioUseCase {
  const RegistrarUsuarioUseCase(this._repositorio);

  final AuthRepository _repositorio;

  Future<Usuario> ejecutar({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    final String nombre = nombreCompleto.trim();
    final String correoLimpio = correo.trim().toLowerCase();
    final String boletaLimpia = boleta.trim();
    final String pregunta = preguntaSeguridad.trim();
    final String respuesta = respuestaSeguridad.trim();

    if (nombre.length < 3) {
      throw const ValidacionFailure('Captura tu nombre completo (mínimo 3 caracteres)');
    }
    if (!ValidadoresAuth.esCorreoValido(correoLimpio)) {
      throw const ValidacionFailure('Ingresa un correo electrónico válido');
    }
    if (!CalculadoraEts.esBoletaValida(boletaLimpia)) {
      throw const ValidacionFailure('La boleta IPN debe tener exactamente 10 dígitos');
    }
    final String? errorContrasena =
        ValidadoresAuth.validarContrasenaFuerte(contrasena);
    if (errorContrasena != null) {
      throw ValidacionFailure(errorContrasena);
    }
    if (pregunta.isEmpty || respuesta.length < 2) {
      throw const ValidacionFailure(
        'Selecciona una pregunta de seguridad y captura tu respuesta',
      );
    }

    return _repositorio.registrarUsuario(
      nombreCompleto: nombre,
      correo: correoLimpio,
      contrasena: contrasena,
      boleta: boletaLimpia,
      rol: rol,
      preguntaSeguridad: pregunta,
      respuestaSeguridad: respuesta,
    );
  }
}
