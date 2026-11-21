import '../../../../core/error/failures.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../entities/usuario.dart';
import '../repositories/auth_repository.dart';
import 'registrar_usuario_usecase.dart';

/// Caso de uso: edición de datos personales y avatar de perfil (RF1).
class ActualizarPerfilUseCase {
  const ActualizarPerfilUseCase(this._repositorio);

  final AuthRepository _repositorio;

  Future<Usuario> ejecutar({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  }) async {
    final String nombre = nombreCompleto.trim();
    final String correoLimpio = correo.trim().toLowerCase();
    final String boletaLimpia = boleta.trim();

    if (nombre.length < 3) {
      throw const ValidacionFailure('El nombre debe tener al menos 3 caracteres');
    }
    if (!ValidadoresAuth.esCorreoValido(correoLimpio)) {
      throw const ValidacionFailure('Ingresa un correo electrónico válido');
    }
    if (!CalculadoraEts.esBoletaValida(boletaLimpia)) {
      throw const ValidacionFailure('La boleta IPN debe tener exactamente 10 dígitos');
    }

    return _repositorio.actualizarPerfil(
      nombreCompleto: nombre,
      correo: correoLimpio,
      boleta: boletaLimpia,
      avatarPath: avatarPath,
    );
  }
}
