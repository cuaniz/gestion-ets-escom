/// Crea el [AlmacenFirestore] a partir de las variables de entorno.
library;

import 'dart:convert';

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

import 'almacen_calendario.dart';

/// Proyecto de Firebase de la app.
const String proyectoPorDefecto = 'gestion-ets';

/// Variable con el JSON de la llave de la cuenta de servicio (en GitHub
/// Actions viene de un secreto del repositorio).
const String variableCuentaServicio = 'FIREBASE_SERVICE_ACCOUNT';

/// Variable que pone el emulador de Firestore, p. ej. `localhost:8080`.
const String variableEmulador = 'FIRESTORE_EMULATOR_HOST';

/// Conexión abierta; llama a [cerrar] al terminar.
class ConexionFirestore {
  ConexionFirestore._(this.almacen, this._cliente, this.descripcion);

  final AlmacenFirestore almacen;
  final http.Client _cliente;

  /// Para el registro de la ejecución, p. ej. `emulador localhost:8080`.
  final String descripcion;

  void cerrar() => _cliente.close();

  /// - Con `FIRESTORE_EMULATOR_HOST`: se conecta al emulador local.
  /// - Si no: usa la cuenta de servicio de `FIREBASE_SERVICE_ACCOUNT`.
  static Future<ConexionFirestore> desdeEntorno(
    Map<String, String> entorno,
  ) async {
    final String? emulador = entorno[variableEmulador];
    if (emulador != null && emulador.isNotEmpty) {
      final String proyecto = entorno['GCLOUD_PROJECT'] ?? proyectoPorDefecto;
      final http.Client cliente = _ClienteEmulador(http.Client());
      return ConexionFirestore._(
        AlmacenFirestore(
          cliente: cliente,
          proyecto: proyecto,
          servidor: Uri.parse('http://$emulador'),
        ),
        cliente,
        'emulador $emulador (proyecto $proyecto)',
      );
    }

    final String? llave = entorno[variableCuentaServicio];
    if (llave == null || llave.trim().isEmpty) {
      throw StateError(
        'Falta la variable $variableCuentaServicio con la llave JSON de la '
        'cuenta de servicio (o $variableEmulador para usar el emulador).',
      );
    }
    final Map<String, Object?> json = jsonDecode(llave) as Map<String, Object?>;
    final String proyecto = json['project_id'] as String? ?? proyectoPorDefecto;
    final AutoRefreshingAuthClient cliente = await clientViaServiceAccount(
      ServiceAccountCredentials.fromJson(json),
      const <String>['https://www.googleapis.com/auth/datastore'],
    );
    return ConexionFirestore._(
      AlmacenFirestore(cliente: cliente, proyecto: proyecto),
      cliente,
      'Firestore (proyecto $proyecto)',
    );
  }
}

/// El emulador acepta `Bearer owner` como si fuera una cuenta de servicio.
class _ClienteEmulador extends http.BaseClient {
  _ClienteEmulador(this._interno);

  final http.Client _interno;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer owner';
    return _interno.send(request);
  }

  @override
  void close() => _interno.close();
}
