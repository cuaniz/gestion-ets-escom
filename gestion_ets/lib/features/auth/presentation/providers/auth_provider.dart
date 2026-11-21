import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/security/jwt_token_service.dart';
import '../../domain/entities/usuario.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/actualizar_perfil_usecase.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/recuperar_contrasena_usecase.dart';
import '../../domain/usecases/registrar_usuario_usecase.dart';

part 'auth_provider.g.dart';

/// Estado de autenticación global, expresado como `AsyncValue<Usuario?>`:
/// - `loading` → validando credenciales / recuperando sesión JWT.
/// - `data(null)` → sin sesión activa.
/// - `data(Usuario)` → sesión autenticada con token JWT vigente.
/// - `error` → la última operación falló (credenciales, validación, red).
@riverpod
class SesionAuth extends _$SesionAuth {
  AuthRepository get _repositorio => sl<AuthRepository>();
  LoginUseCase get _login => sl<LoginUseCase>();
  RegistrarUsuarioUseCase get _registrar => sl<RegistrarUsuarioUseCase>();
  RecuperarContrasenaUseCase get _recuperar => sl<RecuperarContrasenaUseCase>();
  ActualizarPerfilUseCase get _actualizarPerfil => sl<ActualizarPerfilUseCase>();

  @override
  FutureOr<Usuario?> build() {
    return _repositorio.obtenerSesionActual();
  }

  Future<void> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    state = const AsyncValue<Usuario?>.loading();
    state = await AsyncValue.guard(
      () => _login.ejecutar(nombreUsuario: nombreUsuario, contrasena: contrasena),
    );
    ref.invalidate(tokenSesionInfoProvider);
    ref.invalidate(existenUsuariosProvider);
  }

  Future<void> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    state = const AsyncValue<Usuario?>.loading();
    state = await AsyncValue.guard(
      () => _registrar.ejecutar(
        nombreCompleto: nombreCompleto,
        correo: correo,
        contrasena: contrasena,
        boleta: boleta,
        rol: rol,
        preguntaSeguridad: preguntaSeguridad,
        respuestaSeguridad: respuestaSeguridad,
      ),
    );
    ref.invalidate(tokenSesionInfoProvider);
    ref.invalidate(existenUsuariosProvider);
  }

  Future<Usuario> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  }) async {
    final Usuario actualizado = await _actualizarPerfil.ejecutar(
      nombreCompleto: nombreCompleto,
      correo: correo,
      boleta: boleta,
      avatarPath: avatarPath,
    );
    state = AsyncValue<Usuario?>.data(actualizado);
    return actualizado;
  }

  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    final String? error = ValidadoresAuth.validarContrasenaFuerte(nuevaContrasena);
    if (error != null) {
      throw ValidacionFailure(error);
    }
    await _repositorio.cambiarContrasena(
      contrasenaActual: contrasenaActual,
      nuevaContrasena: nuevaContrasena,
    );
  }

  Future<String> consultarPreguntaSeguridad(String correo) {
    return _recuperar.consultarPregunta(correo);
  }

  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) {
    return _recuperar.ejecutar(
      correo: correo,
      respuestaSeguridad: respuestaSeguridad,
      nuevaContrasena: nuevaContrasena,
    );
  }

  Future<void> cerrarSesion() async {
    state = const AsyncValue<Usuario?>.loading();
    state = await AsyncValue.guard(() async {
      await _repositorio.cerrarSesion();
      return null;
    });
    ref.invalidate(tokenSesionInfoProvider);
  }
}

/// Atajo para conocer si hay una sesión activa.
@riverpod
bool haySesionActiva(Ref ref) {
  final AsyncValue<Usuario?> sesion = ref.watch(sesionAuthProvider);
  return sesion.valueOrNull != null;
}

/// Metadatos del JWT vigente (almacenado en Android Keystore) para el perfil.
final FutureProvider<TokenInfo?> tokenSesionInfoProvider =
    FutureProvider<TokenInfo?>((Ref ref) {
  ref.watch(sesionAuthProvider);
  return sl<JwtTokenService>().inspeccionarTokenActual();
});

/// Indica si ya hay al menos una cuenta registrada en la base local.
final FutureProvider<bool> existenUsuariosProvider =
    FutureProvider<bool>((Ref ref) {
  ref.watch(sesionAuthProvider);
  return sl<AuthRepository>().existenUsuariosLocales();
});
