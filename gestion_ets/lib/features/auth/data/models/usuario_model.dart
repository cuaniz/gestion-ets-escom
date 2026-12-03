import '../../domain/entities/usuario.dart';

/// Modelo de datos del usuario: extiende la entidad de dominio agregando los
/// hashes de credenciales ([contrasenaEncriptada] y [respuestaSeguridadHash],
/// formato `sal:hash` de `PasswordHasher`) que **nunca** se exponen hacia la UI.
class UsuarioModel extends Usuario {
  const UsuarioModel({
    required super.id,
    required super.nombreUsuario,
    required super.nombreCompleto,
    required super.rol,
    required this.contrasenaEncriptada,
    super.correo = '',
    super.boleta = '',
    super.avatarPath = '',
    super.preguntaSeguridad = '',
    this.respuestaSeguridadHash = '',
    this.creadoEn = '',
    this.uidNube = '',
  });

  /// Hash `sal:hash` generado por [PasswordHasher.encriptar].
  final String contrasenaEncriptada;

  /// Hash `sal:hash` de la respuesta de recuperación de contraseña.
  final String respuestaSeguridadHash;

  /// Marca de tiempo ISO-8601 de creación de la cuenta.
  final String creadoEn;

  /// UID de la cuenta en Firebase Authentication; vacío si la cuenta solo
  /// existe en este teléfono. Permite reconocer la cuenta aunque cambie de
  /// correo, sin cambiar su `id` local (del que dependen Mis ETS y el
  /// seguimiento guardados en el dispositivo).
  final String uidNube;

  factory UsuarioModel.fromJson(Map<String, dynamic> json) {
    final String correo = (json['correo'] as String? ?? json['email'] as String? ?? '').trim();
    final String usuario = (json['nombreUsuario'] as String? ?? '').trim();
    return UsuarioModel(
      id: json['id'].toString(),
      nombreUsuario: usuario.isNotEmpty ? usuario : correo,
      nombreCompleto: json['nombreCompleto'] as String? ?? '',
      rol: _rolDesdeTexto(json['rol'] as String?),
      correo: correo,
      boleta: json['boleta'] as String? ?? '',
      avatarPath: json['avatarPath'] as String? ?? '',
      preguntaSeguridad: json['preguntaSeguridad'] as String? ?? '',
      contrasenaEncriptada: json['contrasenaEncriptada'] as String? ?? '',
      respuestaSeguridadHash: json['respuestaSeguridadHash'] as String? ?? '',
      creadoEn: json['creadoEn'] as String? ?? '',
      uidNube: json['uidNube'] as String? ?? '',
    );
  }

  factory UsuarioModel.fromMap(Map<String, dynamic> map) {
    final String correo = (map['correo'] as String? ?? '').trim();
    final String usuario = (map['nombre_usuario'] as String? ?? '').trim();
    return UsuarioModel(
      id: map['id'].toString(),
      correo: correo,
      nombreUsuario: usuario.isNotEmpty ? usuario : correo,
      nombreCompleto: map['nombre_completo'] as String? ?? '',
      boleta: map['boleta'] as String? ?? '',
      rol: _rolDesdeTexto(map['rol'] as String?),
      avatarPath: map['avatar_path'] as String? ?? '',
      contrasenaEncriptada: map['contrasena_hash'] as String? ?? '',
      preguntaSeguridad: map['pregunta_seguridad'] as String? ?? '',
      respuestaSeguridadHash: map['respuesta_seguridad_hash'] as String? ?? '',
      creadoEn: map['creado_en'] as String? ?? '',
      uidNube: map['uid_nube'] as String? ?? '',
    );
  }

  /// Serialización para sesión cifrada o transporte (sin exponer hashes).
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'correo': correo,
      'nombreUsuario': nombreUsuario,
      'nombreCompleto': nombreCompleto,
      'boleta': boleta,
      'rol': rol.name,
      'avatarPath': avatarPath,
      'preguntaSeguridad': preguntaSeguridad,
      'creadoEn': creadoEn,
      'uidNube': uidNube,
    };
  }

  /// Serialización para persistencia en la tabla SQLite `usuarios`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'correo': correo.toLowerCase(),
      'nombre_usuario': nombreUsuario,
      'nombre_completo': nombreCompleto,
      'boleta': boleta,
      'rol': rol.name,
      'avatar_path': avatarPath,
      'contrasena_hash': contrasenaEncriptada,
      'pregunta_seguridad': preguntaSeguridad,
      'respuesta_seguridad_hash': respuestaSeguridadHash,
      'creado_en': creadoEn.isNotEmpty
          ? creadoEn
          : DateTime.now().toUtc().toIso8601String(),
      'uid_nube': uidNube,
    };
  }

  Usuario aEntidad() {
    return Usuario(
      id: id,
      nombreUsuario: nombreUsuario,
      nombreCompleto: nombreCompleto,
      rol: rol,
      correo: correo,
      boleta: boleta,
      avatarPath: avatarPath,
      preguntaSeguridad: preguntaSeguridad,
    );
  }

  @override
  UsuarioModel copyWith({
    String? id,
    String? nombreUsuario,
    String? nombreCompleto,
    RolUsuario? rol,
    String? correo,
    String? boleta,
    String? avatarPath,
    String? preguntaSeguridad,
    String? contrasenaEncriptada,
    String? respuestaSeguridadHash,
    String? creadoEn,
    String? uidNube,
  }) {
    return UsuarioModel(
      id: id ?? this.id,
      nombreUsuario: nombreUsuario ?? this.nombreUsuario,
      nombreCompleto: nombreCompleto ?? this.nombreCompleto,
      rol: rol ?? this.rol,
      correo: correo ?? this.correo,
      boleta: boleta ?? this.boleta,
      avatarPath: avatarPath ?? this.avatarPath,
      preguntaSeguridad: preguntaSeguridad ?? this.preguntaSeguridad,
      contrasenaEncriptada: contrasenaEncriptada ?? this.contrasenaEncriptada,
      respuestaSeguridadHash:
          respuestaSeguridadHash ?? this.respuestaSeguridadHash,
      creadoEn: creadoEn ?? this.creadoEn,
      uidNube: uidNube ?? this.uidNube,
    );
  }

  static RolUsuario _rolDesdeTexto(String? valor) {
    return RolUsuario.values.firstWhere(
      (RolUsuario rol) => rol.name == valor,
      orElse: () => RolUsuario.estudiante,
    );
  }
}
