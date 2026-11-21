import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';
import '../error/exceptions.dart';

/// Envoltura sobre [http.Client] que centraliza el consumo de la API REST,
/// verifica comunicación segura HTTPS, adjunta automáticamente el token JWT
/// (`Authorization: Bearer`) cuando existe sesión activa y traduce los errores
/// de red a las [Exception]s del dominio.
class ApiClient {
  ApiClient({
    http.Client? cliente,
    String? baseUrl,
    Future<String?> Function()? proveedorToken,
  })  : _cliente = cliente ?? http.Client(),
        _baseUrl = baseUrl ?? AppConstants.apiBaseUrl,
        _proveedorToken = proveedorToken;

  final http.Client _cliente;
  final String _baseUrl;
  final Future<String?> Function()? _proveedorToken;

  Future<dynamic> obtener(String endpoint, {Map<String, String>? parametros}) {
    final Uri uri = _construirUri(endpoint, parametros: parametros);
    return _ejecutar(() async {
      final Map<String, String> headers = await _encabezados();
      return _cliente.get(uri, headers: headers);
    });
  }

  Future<dynamic> publicar(String endpoint, {Object? cuerpo}) {
    final Uri uri = _construirUri(endpoint);
    return _ejecutar(() async {
      final Map<String, String> headers = await _encabezados();
      return _cliente.post(uri, headers: headers, body: jsonEncode(cuerpo));
    });
  }

  Future<dynamic> actualizar(String endpoint, {Object? cuerpo}) {
    final Uri uri = _construirUri(endpoint);
    return _ejecutar(() async {
      final Map<String, String> headers = await _encabezados();
      return _cliente.put(uri, headers: headers, body: jsonEncode(cuerpo));
    });
  }

  Future<dynamic> eliminar(String endpoint) {
    final Uri uri = _construirUri(endpoint);
    return _ejecutar(() async {
      final Map<String, String> headers = await _encabezados();
      return _cliente.delete(uri, headers: headers);
    });
  }

  Uri _construirUri(String endpoint, {Map<String, String>? parametros}) {
    final Uri uri = Uri.parse('$_baseUrl$endpoint')
        .replace(queryParameters: parametros);
    final bool esLocalhost = uri.host == 'localhost' || uri.host == '127.0.0.1';
    if (uri.scheme != 'https' && !esLocalhost) {
      throw const ServerException(
        'Por seguridad solo se permiten conexiones encriptadas HTTPS/TLS',
      );
    }
    return uri;
  }

  Future<Map<String, String>> _encabezados() async {
    final Map<String, String> headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    final String? token = await _proveedorToken?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Ejecuta la petición aplicando timeout y traduciendo códigos de estado /
  /// errores de bajo nivel a excepciones del dominio.
  Future<dynamic> _ejecutar(Future<http.Response> Function() peticion) async {
    try {
      final http.Response respuesta = await peticion().timeout(
        AppConstants.receiveTimeout,
        onTimeout: () => throw const TimeoutException(),
      );
      return _interpretar(respuesta);
    } on TimeoutException {
      rethrow;
    } on NotFoundException {
      rethrow;
    } on InternalServerErrorException {
      rethrow;
    } on CredencialesInvalidasException {
      rethrow;
    } on ServerException {
      rethrow;
    } on SocketException {
      throw const NoConnectionException();
    } on HandshakeException {
      throw const ServerException('No fue posible establecer una conexión segura');
    } on FormatException {
      throw const ServerException('El servidor devolvió una respuesta no válida');
    } on Exception catch (_) {
      throw const ServerException();
    }
  }

  dynamic _interpretar(http.Response respuesta) {
    final int codigo = respuesta.statusCode;
    final String cuerpo = respuesta.body;

    switch (codigo) {
      case >= 200 && < 300:
        if (cuerpo.isEmpty) {
          return null;
        }
        return jsonDecode(cuerpo);
      case 404:
        throw const NotFoundException();
      case 408:
        throw const TimeoutException();
      case >= 500:
        throw const InternalServerErrorException();
      case 401:
      case 403:
        throw const CredencialesInvalidasException(
          'No tienes permisos para realizar esta acción',
        );
      default:
        throw ServerException(_mensajeDeError(cuerpo, codigo));
    }
  }

  String _mensajeDeError(String cuerpo, int codigo) {
    try {
      final dynamic decodificado = jsonDecode(cuerpo);
      if (decodificado is Map<String, dynamic> && decodificado['mensaje'] is String) {
        return decodificado['mensaje'] as String;
      }
    } on FormatException {
      // El cuerpo no es JSON; se conserva el mensaje genérico.
    }
    return 'El servidor respondió con el código $codigo';
  }

  void cerrar() => _cliente.close();
}
