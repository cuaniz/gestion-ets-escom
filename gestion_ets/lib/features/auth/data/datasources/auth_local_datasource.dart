import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/local/app_database.dart';
import '../../../../core/security/jwt_token_service.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../../../core/utils/password_hasher.dart';
import '../../domain/entities/usuario.dart';
import '../models/usuario_model.dart';

/// Abstracción del almacén local de cuentas registradas para desacoplar
/// `AuthLocalDataSource` de `sqflite` durante pruebas unitarias en VM.
abstract interface class UsuariosLocalStore {
  Future<void> insertar(UsuarioModel usuario);


  Future<void> actualizar(UsuarioModel usuario);

  Future<UsuarioModel?> buscarPorIdentificador(String identificador);

  Future<UsuarioModel?> buscarPorId(String id);

  Future<int> contar();

  /// Cuenta local vinculada a la cuenta de Firebase con ese UID.
  Future<UsuarioModel?> buscarPorUidNube(String uid);
}

/// Implementación en SQLite (`tabla usuarios`) respaldada por [AppDatabase].
class SqliteUsuariosStore implements UsuariosLocalStore {
  const SqliteUsuariosStore(this._baseDatos);

  final AppDatabase _baseDatos;

  @override
  Future<UsuarioModel?> buscarPorUidNube(String uid) async {
    if (uid.isEmpty) {
      return null;
    }
    final Database db = await _baseDatos.bd;
    final List<Map<String, Object?>> filas = await db.query(
      AppConstants.tableUsuarios,
      where: 'uid_nube = ?',
      whereArgs: <Object>[uid],
      limit: 1,
    );
    return filas.isEmpty ? null : UsuarioModel.fromMap(filas.first);
  }

  @override
  Future<void> insertar(UsuarioModel usuario) async {
    final Database db = await _baseDatos.bd;
    await db.insert(
      AppConstants.tableUsuarios,
      usuario.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> actualizar(UsuarioModel usuario) async {
    final Database db = await _baseDatos.bd;
    await db.update(
      AppConstants.tableUsuarios,
      usuario.toMap(),
      where: 'id = ?',
      whereArgs: <Object>[usuario.id],
    );
  }

  @override
  Future<UsuarioModel?> buscarPorIdentificador(String identificador) async {
    final Database db = await _baseDatos.bd;
    final String limpio = identificador.trim().toLowerCase();
    final List<Map<String, Object?>> filas = await db.query(
      AppConstants.tableUsuarios,
      where: 'LOWER(correo) = ? OR LOWER(nombre_usuario) = ?',
      whereArgs: <Object>[limpio, limpio],
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return UsuarioModel.fromMap(filas.first);
  }

  @override
  Future<UsuarioModel?> buscarPorId(String id) async {
    final Database db = await _baseDatos.bd;
    final List<Map<String, Object?>> filas = await db.query(
      AppConstants.tableUsuarios,
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );
    if (filas.isEmpty) {
      return null;
    }
    return UsuarioModel.fromMap(filas.first);
  }

  @override
  Future<int> contar() async {
    final Database db = await _baseDatos.bd;
    final List<Map<String, Object?>> resultado = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM ${AppConstants.tableUsuarios}',
    );
    return (resultado.first['total'] as num?)?.toInt() ?? 0;
  }
}

/// Implementación en memoria de [UsuariosLocalStore] para pruebas unitarias.
class InMemoryUsuariosStore implements UsuariosLocalStore {
  final Map<String, UsuarioModel> _porId = <String, UsuarioModel>{};

  @override
  Future<void> insertar(UsuarioModel usuario) async {
    _porId[usuario.id] = usuario;
  }

  @override
  Future<UsuarioModel?> buscarPorUidNube(String uid) async {
    if (uid.isEmpty) {
      return null;
    }
    for (final UsuarioModel u in _porId.values) {
      if (u.uidNube == uid) {
        return u;
      }
    }
    return null;
  }

  @override
  Future<void> actualizar(UsuarioModel usuario) async {
    _porId[usuario.id] = usuario;
  }

  @override
  Future<UsuarioModel?> buscarPorIdentificador(String identificador) async {
    final String limpio = identificador.trim().toLowerCase();
    for (final UsuarioModel u in _porId.values) {
      if (u.correo.toLowerCase() == limpio ||
          u.nombreUsuario.toLowerCase() == limpio) {
        return u;
      }
    }
    return null;
  }

  @override
  Future<UsuarioModel?> buscarPorId(String id) async => _porId[id];

  @override
  Future<int> contar() async => _porId.length;
}

/// Fuente de datos local de autenticación (offline-first y segura):
/// - Cuentas y hashes (`PBKDF2-HMAC-SHA256 + sal`) en SQLite ([UsuariosLocalStore]).
/// - Sesión activa y token **JWT** cifrados mediante [SecureStorageService]
///   (Android Keystore AES-256-GCM) y [JwtTokenService].
class AuthLocalDataSource {
  const AuthLocalDataSource({
    required UsuariosLocalStore store,
    required SecureStorageService secureStorage,
    required JwtTokenService jwtService,
  })  : _store = store,
        _secureStorage = secureStorage,
        _jwtService = jwtService;

  static const String _llaveSesionActiva = 'sesion_usuario_cifrada';

  final UsuariosLocalStore _store;
  final SecureStorageService _secureStorage;
  final JwtTokenService _jwtService;

  Future<void> guardarSesionYToken(
    UsuarioModel usuario, {
    String? tokenExterno,
  }) async {
    try {
      if (tokenExterno != null && tokenExterno.trim().isNotEmpty) {
        await _jwtService.guardarTokenExterno(tokenExterno);
      } else {
        await _jwtService.emitirTokenLocal(
          userId: usuario.id,
          correo: usuario.identificadorVisible,
          rol: usuario.rol.name,
        );
      }
      await _secureStorage.escribir(
        _llaveSesionActiva,
        jsonEncode(usuario.toJson()),
      );
    } on Exception {
      throw const CacheException('No fue posible guardar tu sesión segura');
    }
  }

  /// Restaura la sesión únicamente si el JWT almacenado sigue vigente.
  Future<UsuarioModel?> obtenerSesion() async {
    final String? tokenValido = await _jwtService.obtenerTokenValido();
    if (tokenValido == null) {
      await _secureStorage.eliminar(_llaveSesionActiva);
      return null;
    }

    final String? crudo = await _secureStorage.leer(_llaveSesionActiva);
    if (crudo == null || crudo.isEmpty) {
      return null;
    }
    try {
      final UsuarioModel sesion = UsuarioModel.fromJson(
        jsonDecode(crudo) as Map<String, dynamic>,
      );
      final UsuarioModel? enBd = await _store.buscarPorId(sesion.id);
      return enBd ?? sesion;
    } on FormatException {
      await cerrarSesion();
      return null;
    }
  }

  Future<void> cerrarSesion() async {
    await _jwtService.revocarToken();
    await _secureStorage.eliminar(_llaveSesionActiva);
  }

  /// Registra una nueva cuenta en SQLite con contraseña y respuesta de
  /// seguridad guardadas como hash con sal aleatoria (`PasswordHasher`).
  Future<UsuarioModel> registrarUsuarioLocal({
    required String nombreCompleto,
    required String correo,
    required String contrasenaPlana,
    String boleta = '',
    RolUsuario rol = RolUsuario.estudiante,
    required String preguntaSeguridad,
    required String respuestaSeguridad,
  }) async {
    final String correoNorm = correo.trim().toLowerCase();
    final UsuarioModel? existente =
        await _store.buscarPorIdentificador(correoNorm);
    if (existente != null) {
      throw const ServerException('Ya existe una cuenta registrada con ese correo');
    }
    // Solo la primera cuenta del dispositivo puede ser administrativa
    // (arranque inicial). Después, toda cuenta nueva es de estudiante.
    if (rol.esAdministrativo && await _store.contar() > 0) {
      throw const CredencialesInvalidasException(
        'Solo la primera cuenta del dispositivo puede ser administrativa',
      );
    }

    final String alias = correoNorm.contains('@')
        ? correoNorm.split('@').first
        : correoNorm;
    final UsuarioModel nuevo = UsuarioModel(
      id: 'usr-${DateTime.now().microsecondsSinceEpoch}',
      correo: correoNorm,
      nombreUsuario: alias,
      nombreCompleto: nombreCompleto.trim(),
      boleta: boleta.trim(),
      rol: rol,
      preguntaSeguridad: preguntaSeguridad.trim(),
      contrasenaEncriptada: await PasswordHasher.encriptar(contrasenaPlana),
      respuestaSeguridadHash: await PasswordHasher.encriptar(
        respuestaSeguridad.trim().toLowerCase(),
      ),
      creadoEn: DateTime.now().toUtc().toIso8601String(),
    );
    await _store.insertar(nuevo);
    return nuevo;
  }

  /// Guarda/actualiza en SQLite una cuenta validada en Firebase para permitir
  /// continuidad offline con su hash seguro, y devuelve la copia guardada.
  ///
  /// La cuenta local se busca primero por su vínculo con Firebase
  /// ([UsuarioModel.uidNube]), luego por id y por correo. Si ya existía,
  /// **conserva su `id` local** (Mis ETS y el seguimiento dependen de él);
  /// el rol, en cambio, siempre se toma de la nube.
  ///
  /// [respuestaSeguridad] se guarda (como hash) al registrar una cuenta, para
  /// poder recuperarla sin conexión.
  Future<UsuarioModel> respaldarUsuarioRemoto(
    UsuarioModel usuario,
    String contrasenaPlana, {
    String? respuestaSeguridad,
  }) async {
    final String? respuestaHash = respuestaSeguridad == null
        ? null
        : await PasswordHasher.encriptar(
            respuestaSeguridad.trim().toLowerCase(),
          );
    final String uid = usuario.uidNube.isNotEmpty ? usuario.uidNube : usuario.id;
    final UsuarioModel conHash = usuario.copyWith(
      uidNube: uid,
      contrasenaEncriptada: await PasswordHasher.encriptar(contrasenaPlana),
    );
    final UsuarioModel? existente = await _store.buscarPorUidNube(uid) ??
        await _store.buscarPorId(usuario.id) ??
        await _store.buscarPorIdentificador(usuario.identificadorVisible);
    if (existente == null) {
      final UsuarioModel nuevo =
          conHash.copyWith(respuestaSeguridadHash: respuestaHash);
      await _store.insertar(nuevo);
      return nuevo;
    }
    final UsuarioModel actualizado = conHash.copyWith(
      id: existente.id,
      nombreUsuario: existente.nombreUsuario,
      boleta: usuario.boleta.isNotEmpty ? usuario.boleta : existente.boleta,
      avatarPath: usuario.avatarPath.isNotEmpty
          ? usuario.avatarPath
          : existente.avatarPath,
      preguntaSeguridad: usuario.preguntaSeguridad.isNotEmpty
          ? usuario.preguntaSeguridad
          : existente.preguntaSeguridad,
      respuestaSeguridadHash: respuestaHash ?? existente.respuestaSeguridadHash,
      creadoEn: existente.creadoEn,
    );
    await _store.actualizar(actualizado);
    return actualizado;
  }

  /// Correo de la cuenta local con ese correo o nombre de usuario; `null` si
  /// no hay. Firebase solo acepta correos, así que un inicio de sesión con
  /// nombre de usuario necesita resolverlo primero.
  Future<String?> correoDeIdentificador(String identificador) async {
    final UsuarioModel? usuario =
        await _store.buscarPorIdentificador(identificador);
    return usuario == null || usuario.correo.isEmpty ? null : usuario.correo;
  }

  Future<UsuarioModel?> buscarPorId(String id) => _store.buscarPorId(id);

  /// Valida correo/usuario y contraseña contra el hash guardado en SQLite.
  Future<UsuarioModel?> validarCredencialesLocales(
    String identificador,
    String contrasenaPlana,
  ) async {
    final UsuarioModel? usuario =
        await _store.buscarPorIdentificador(identificador);
    if (usuario == null || usuario.contrasenaEncriptada.isEmpty) {
      return null;
    }
    final bool ok = await PasswordHasher.verificar(
      contrasenaPlana,
      usuario.contrasenaEncriptada,
    );
    if (!ok) {
      return null;
    }
    // Cuentas creadas con el formato anterior (un solo SHA-256): se vuelve a
    // calcular el hash con PBKDF2 aprovechando que se conoce la contraseña.
    if (PasswordHasher.necesitaActualizarse(usuario.contrasenaEncriptada)) {
      final UsuarioModel actualizado = usuario.copyWith(
        contrasenaEncriptada: await PasswordHasher.encriptar(contrasenaPlana),
      );
      await _store.actualizar(actualizado);
      return actualizado;
    }
    return usuario;
  }

  Future<String> obtenerPreguntaSeguridadLocal(String correo) async {
    final UsuarioModel? usuario = await _store.buscarPorIdentificador(correo);
    if (usuario == null) {
      throw const NotFoundException('No encontramos una cuenta con ese correo');
    }
    if (usuario.preguntaSeguridad.trim().isEmpty) {
      throw const ServerException(
        'Esta cuenta no tiene configurada una pregunta de seguridad',
      );
    }
    return usuario.preguntaSeguridad;
  }

  Future<void> recuperarContrasenaLocal({
    required String correo,
    required String respuestaSeguridad,
    required String nuevaContrasena,
  }) async {
    final UsuarioModel? usuario = await _store.buscarPorIdentificador(correo);
    if (usuario == null) {
      throw const NotFoundException('No encontramos una cuenta con ese correo');
    }
    final bool coincide = await PasswordHasher.verificar(
      respuestaSeguridad.trim().toLowerCase(),
      usuario.respuestaSeguridadHash,
    );
    if (!coincide) {
      throw const CredencialesInvalidasException(
        'La respuesta de seguridad no coincide',
      );
    }
    final UsuarioModel actualizado = usuario.copyWith(
      contrasenaEncriptada: await PasswordHasher.encriptar(nuevaContrasena),
    );
    await _store.actualizar(actualizado);
    await _jwtService.revocarToken();
  }

  Future<void> cambiarContrasenaLocal({
    required String userId,
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    final UsuarioModel? usuario = await _store.buscarPorId(userId);
    if (usuario == null) {
      throw const NotFoundException('No se encontró tu cuenta local');
    }
    final bool ok = await PasswordHasher.verificar(
      contrasenaActual,
      usuario.contrasenaEncriptada,
    );
    if (!ok) {
      throw const CredencialesInvalidasException(
        'La contraseña actual es incorrecta',
      );
    }
    await _store.actualizar(
      usuario.copyWith(
        contrasenaEncriptada: await PasswordHasher.encriptar(nuevaContrasena),
      ),
    );
  }

  Future<UsuarioModel> actualizarPerfilLocal({
    required String userId,
    required String nombreCompleto,
    required String correo,
    String boleta = '',
    String? avatarPath,
  }) async {
    final UsuarioModel? actual = await _store.buscarPorId(userId);
    if (actual == null) {
      throw const NotFoundException('No se encontró tu cuenta');
    }
    final String correoNorm = correo.trim().toLowerCase();
    if (correoNorm != actual.correo.toLowerCase()) {
      final UsuarioModel? ocupado =
          await _store.buscarPorIdentificador(correoNorm);
      if (ocupado != null && ocupado.id != actual.id) {
        throw const ServerException('Ese correo ya está en uso por otra cuenta');
      }
    }

    final UsuarioModel actualizado = actual.copyWith(
      nombreCompleto: nombreCompleto.trim(),
      correo: correoNorm,
      boleta: boleta.trim(),
      avatarPath: avatarPath ?? actual.avatarPath,
    );
    await _store.actualizar(actualizado);
    await _secureStorage.escribir(
      _llaveSesionActiva,
      jsonEncode(actualizado.toJson()),
    );
    return actualizado;
  }

  Future<int> contarUsuarios() => _store.contar();
}
