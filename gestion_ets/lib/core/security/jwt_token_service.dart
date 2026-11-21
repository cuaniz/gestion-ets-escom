import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'secure_storage_service.dart';

/// Metadatos decodificados de un token JWT de sesión activa.
class TokenInfo {
  const TokenInfo({
    required this.token,
    required this.subject,
    required this.correo,
    required this.rol,
    required this.emitidoEn,
    required this.expiraEn,
    required this.esLocal,
  });

  final String token;
  final String subject;
  final String correo;
  final String rol;
  final DateTime emitidoEn;
  final DateTime expiraEn;
  final bool esLocal;

  bool get estaExpirado => DateTime.now().toUtc().isAfter(expiraEn);

  /// Vista previa segura (enmascarada) del JWT para diagnóstico en perfil.
  String get vistaPrevia {
    if (token.length <= 20) {
      return '***';
    }
    return '${token.substring(0, 12)}…${token.substring(token.length - 8)}';
  }
}

/// Servicio de gestión de **JWT (JSON Web Token · HS256)** respaldado por
/// [SecureStorageService] (Android Keystore).
///
/// - Cuando hay backend, almacena y adjunta el token JWT devuelto por el API.
/// - En modo *offline-first*, firma un JWT estándar (`header.payload.signature`)
///   con una clave aleatoria de 256 bits generada en el dispositivo y guardada
///   únicamente en el Keystore (cero llaves hardcoded en código fuente).
class JwtTokenService {
  const JwtTokenService(this._storage);

  static const String _llaveTokenAcceso = 'jwt_access_token';
  static const String _llaveSecretoLocal = 'jwt_local_signing_secret';
  static const Duration vigenciaPorDefecto = Duration(days: 7);

  final SecureStorageService _storage;

  /// Emite y guarda un JWT HS256 firmado con la llave segura del dispositivo.
  Future<TokenInfo> emitirTokenLocal({
    required String userId,
    required String correo,
    required String rol,
    Duration vigencia = vigenciaPorDefecto,
  }) async {
    final DateTime ahora = DateTime.now().toUtc();
    final DateTime expiracion = ahora.add(vigencia);

    final Map<String, dynamic> encabezado = <String, dynamic>{
      'alg': 'HS256',
      'typ': 'JWT',
    };
    final Map<String, dynamic> carga = <String, dynamic>{
      'sub': userId,
      'email': correo,
      'role': rol,
      'iss': 'gestion_ets_escom_local',
      'iat': ahora.millisecondsSinceEpoch ~/ 1000,
      'exp': expiracion.millisecondsSinceEpoch ~/ 1000,
    };

    final String headerB64 = _codificarSegmento(encabezado);
    final String payloadB64 = _codificarSegmento(carga);
    final String contenido = '$headerB64.$payloadB64';
    final String secreto = await _obtenerOCrearSecreto();
    final String firma = _firmarHs256(contenido, secreto);
    final String token = '$contenido.$firma';

    await _storage.escribir(_llaveTokenAcceso, token);
    return TokenInfo(
      token: token,
      subject: userId,
      correo: correo,
      rol: rol,
      emitidoEn: ahora,
      expiraEn: expiracion,
      esLocal: true,
    );
  }

  /// Guarda un JWT proveniente del backend remoto en almacenamiento cifrado.
  Future<void> guardarTokenExterno(String token) {
    return _storage.escribir(_llaveTokenAcceso, token.trim());
  }

  /// Devuelve el token JWT vigente o `null` si no existe, es inválido o expiró.
  Future<String?> obtenerTokenValido() async {
    final TokenInfo? info = await inspeccionarTokenActual();
    if (info == null || info.estaExpirado) {
      return null;
    }
    return info.token;
  }

  /// Decodifica y valida el JWT almacenado (integridad de firma si es local y
  /// vigencia temporal `exp`). Si expiró o fue alterado, lo revoca.
  Future<TokenInfo?> inspeccionarTokenActual() async {
    final String? token = await _storage.leer(_llaveTokenAcceso);
    if (token == null || token.trim().isEmpty) {
      return null;
    }
    final TokenInfo? info = await validarToken(token);
    if (info == null || info.estaExpirado) {
      await revocarToken();
      return null;
    }
    return info;
  }

  /// Valida la estructura, firma (para tokens locales) y fechas de un JWT.
  Future<TokenInfo?> validarToken(String token) async {
    final List<String> partes = token.split('.');
    if (partes.length != 3) {
      return null;
    }
    try {
      final Map<String, dynamic> carga = _decodificarSegmento(partes[1]);
      final bool esLocal = carga['iss'] == 'gestion_ets_escom_local';

      if (esLocal) {
        final String? secreto = await _storage.leer(_llaveSecretoLocal);
        if (secreto == null || secreto.isEmpty) {
          return null;
        }
        final String esperada = _firmarHs256('${partes[0]}.${partes[1]}', secreto);
        if (!_compararTiempoConstante(esperada, partes[2])) {
          return null;
        }
      }

      final int? expSegundos = (carga['exp'] as num?)?.toInt();
      final int? iatSegundos = (carga['iat'] as num?)?.toInt();
      if (expSegundos == null) {
        return null;
      }

      final DateTime emitidoEn = iatSegundos != null
          ? DateTime.fromMillisecondsSinceEpoch(iatSegundos * 1000, isUtc: true)
          : DateTime.now().toUtc();
      final DateTime expiraEn =
          DateTime.fromMillisecondsSinceEpoch(expSegundos * 1000, isUtc: true);

      return TokenInfo(
        token: token,
        subject: carga['sub']?.toString() ?? '',
        correo: carga['email']?.toString() ?? '',
        rol: carga['role']?.toString() ?? '',
        emitidoEn: emitidoEn,
        expiraEn: expiraEn,
        esLocal: esLocal,
      );
    } on Exception {
      return null;
    }
  }

  /// Revoca inmediatamente el token JWT almacenado (cierre de sesión seguro).
  Future<void> revocarToken() => _storage.eliminar(_llaveTokenAcceso);

  Future<String> _obtenerOCrearSecreto() async {
    final String? existente = await _storage.leer(_llaveSecretoLocal);
    if (existente != null && existente.isNotEmpty) {
      return existente;
    }
    final Random rng = Random.secure();
    final List<int> bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final String nuevo = base64UrlEncode(bytes).replaceAll('=', '');
    await _storage.escribir(_llaveSecretoLocal, nuevo);
    return nuevo;
  }

  String _codificarSegmento(Map<String, dynamic> mapa) {
    return base64UrlEncode(utf8.encode(jsonEncode(mapa))).replaceAll('=', '');
  }

  Map<String, dynamic> _decodificarSegmento(String segmento) {
    final String normalizado = base64Url.normalize(segmento);
    final String jsonCrudo = utf8.decode(base64Url.decode(normalizado));
    return jsonDecode(jsonCrudo) as Map<String, dynamic>;
  }

  String _firmarHs256(String contenido, String secreto) {
    final Hmac hmac = Hmac(sha256, utf8.encode(secreto));
    final Digest digest = hmac.convert(utf8.encode(contenido));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  bool _compararTiempoConstante(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
