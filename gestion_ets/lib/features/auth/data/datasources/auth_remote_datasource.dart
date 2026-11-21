import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/usuario.dart';
import '../models/usuario_model.dart';

/// Respuesta remota de autenticación que incluye perfil de usuario y JWT.
class AuthRemoteResponse {
  const AuthRemoteResponse({required this.usuario, this.token});

  final UsuarioModel usuario;
  final String? token;
}

/// Fuente de datos remota: valida y sincroniza cuentas contra el backend vía
/// HTTPS con soporte de tokens JWT.
class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._cliente);

  final ApiClient _cliente;

  Future<AuthRemoteResponse> iniciarSesion({
    required String nombreUsuario,
    required String contrasena,
  }) async {
    final dynamic respuesta = await _cliente.publicar(
      AppConstants.endpointLogin,
      cuerpo: <String, dynamic>{
        'correo': nombreUsuario,
        'nombreUsuario': nombreUsuario,
        'contrasena': contrasena,
      },
    );
    return _parsearRespuesta(respuesta as Map<String, dynamic>);
  }

  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    final dynamic respuesta = await _cliente.publicar(
      AppConstants.endpointRegistro,
      cuerpo: <String, dynamic>{
        'nombreCompleto': nombreCompleto,
        'correo': correo,
        'contrasena': contrasena,
        'boleta': boleta,
        'rol': rol.name,
        'preguntaSeguridad': preguntaSeguridad,
        'respuestaSeguridad': respuestaSeguridad,
      },
    );
    return _parsearRespuesta(respuesta as Map<String, dynamic>);
  }

  Future<void> recuperarContrasena({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    await _cliente.publicar(
      AppConstants.endpointRecuperar,
      cuerpo: <String, dynamic>{
        'correo': correo,
        'respuestaSeguridad': respuestaSeguridad,
        'nuevaContrasena': nuevaContrasena,
      },
    );
  }

  Future<UsuarioModel> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
  }) async {
    final dynamic respuesta = await _cliente.actualizar(
      AppConstants.endpointPerfil,
      cuerpo: <String, dynamic>{
        'nombreCompleto': nombreCompleto,
        'correo': correo,
        'boleta': boleta,
      },
    );
    return UsuarioModel.fromJson(respuesta as Map<String, dynamic>);
  }

  AuthRemoteResponse _parsearRespuesta(Map<String, dynamic> mapa) {
    final String? token =
        (mapa['token'] ?? mapa['accessToken'] ?? mapa['jwt']) as String?;
    final Object? nodoUsuario = mapa['usuario'] ?? mapa['user'];
    final Map<String, dynamic> datosUsuario =
        nodoUsuario is Map<String, dynamic> ? nodoUsuario : mapa;
    return AuthRemoteResponse(
      usuario: UsuarioModel.fromJson(datosUsuario),
      token: token,
    );
  }
}
