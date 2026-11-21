/// Rol del usuario dentro del sistema de Gestión de ETS.
enum RolUsuario {
  estudiante,
  administrador,
  capturista;

  String get etiqueta => switch (this) {
        RolUsuario.estudiante => 'Estudiante',
        RolUsuario.administrador => 'Administrador',
        RolUsuario.capturista => 'Capturista',
      };

  /// Indica si la cuenta tiene permisos para acceder al Módulo Administrativo.
  bool get esAdministrativo =>
      this == RolUsuario.administrador || this == RolUsuario.capturista;
}

/// Entidad de dominio: usuario autenticado (estudiante, administrador o
/// capturista).
///
/// Nunca expone la contraseña ni respuestas de seguridad (ni siquiera su hash):
/// esos datos viven exclusivamente en la capa de datos / autenticación.
class Usuario {
  const Usuario({
    required this.id,
    required this.nombreUsuario,
    required this.nombreCompleto,
    required this.rol,
    this.correo = '',
    this.boleta = '',
    this.avatarPath = '',
    this.preguntaSeguridad = '',
  });

  final String id;
  final String nombreUsuario;
  final String nombreCompleto;
  final RolUsuario rol;
  final String correo;
  final String boleta;
  final String avatarPath;
  final String preguntaSeguridad;

  String get identificadorVisible =>
      correo.trim().isNotEmpty ? correo.trim() : nombreUsuario;

  Usuario copyWith({
    String? id,
    String? nombreUsuario,
    String? nombreCompleto,
    RolUsuario? rol,
    String? correo,
    String? boleta,
    String? avatarPath,
    String? preguntaSeguridad,
  }) {
    return Usuario(
      id: id ?? this.id,
      nombreUsuario: nombreUsuario ?? this.nombreUsuario,
      nombreCompleto: nombreCompleto ?? this.nombreCompleto,
      rol: rol ?? this.rol,
      correo: correo ?? this.correo,
      boleta: boleta ?? this.boleta,
      avatarPath: avatarPath ?? this.avatarPath,
      preguntaSeguridad: preguntaSeguridad ?? this.preguntaSeguridad,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Usuario &&
          other.id == id &&
          other.nombreUsuario == nombreUsuario &&
          other.nombreCompleto == nombreCompleto &&
          other.rol == rol &&
          other.correo == correo &&
          other.boleta == boleta &&
          other.avatarPath == avatarPath);

  @override
  int get hashCode => Object.hash(
        id,
        nombreUsuario,
        nombreCompleto,
        rol,
        correo,
        boleta,
        avatarPath,
      );

  @override
  String toString() => 'Usuario($identificadorVisible · ${rol.etiqueta})';
}
