import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

import '../error/exceptions.dart';

/// Contrato de almacenamiento cifrado para tokens JWT, llaves de firma locales
/// y datos sensibles de sesión.
///
/// En Android delega directamente al **Android Keystore (AES-256-GCM)**
/// expuesto mediante `MethodChannel` en `MainActivity.kt`, evitando guardar
/// secretos en texto plano dentro de `SharedPreferences`.
abstract interface class SecureStorageService {
  Future<void> escribir(String llave, String valor);

  Future<String?> leer(String llave);

  Future<void> eliminar(String llave);

  Future<void> limpiarTodo();
}

/// Implementación nativa respaldada por Android Keystore (`AES/GCM/NoPadding`).
///
/// Manejo de errores (sin fallos silenciosos):
/// - `MissingPluginException`: el canal nativo no existe (pruebas o una
///   plataforma distinta de Android). Se usa memoria volátil y se avisa en
///   consola una sola vez, porque esos datos se pierden al cerrar la app.
/// - `PlatformException` al **leer**: el valor ya no se puede descifrar (por
///   ejemplo, la llave del Keystore se invalidó). Se borra la entrada dañada
///   y se devuelve `null`, como si no existiera: el usuario vuelve a iniciar
///   sesión en lugar de quedar con una sesión a medias.
/// - `PlatformException` al **escribir o borrar**: se lanza
///   [CacheException] para que la pantalla muestre el error, en lugar de
///   fingir que la sesión se guardó o se cerró.
class NativeSecureStorageService implements SecureStorageService {
  NativeSecureStorageService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel(_nombreCanal);

  static const String _nombreCanal = 'com.example.gestion_ets/secure_storage';

  final MethodChannel _canal;
  final Map<String, String> _respaldoMemoria = <String, String>{};
  bool _avisoMemoriaMostrado = false;

  @override
  Future<void> escribir(String llave, String valor) async {
    try {
      await _canal.invokeMethod<void>(
        'write',
        <String, String>{'key': llave, 'value': valor},
      );
    } on MissingPluginException {
      _avisarUsoDeMemoria();
      _respaldoMemoria[llave] = valor;
    } on PlatformException catch (error) {
      throw CacheException(
        'No fue posible guardar datos de sesión de forma segura '
        '(${error.message ?? error.code})',
      );
    }
  }

  @override
  Future<String?> leer(String llave) async {
    try {
      return await _canal.invokeMethod<String>(
        'read',
        <String, String>{'key': llave},
      );
    } on MissingPluginException {
      _avisarUsoDeMemoria();
      return _respaldoMemoria[llave];
    } on PlatformException catch (error) {
      debugPrint(
        'Almacenamiento seguro: no se pudo descifrar "$llave" '
        '(${error.message ?? error.code}); se descarta.',
      );
      try {
        await _canal.invokeMethod<void>(
          'delete',
          <String, String>{'key': llave},
        );
      } on PlatformException {
        // Si tampoco se puede borrar, basta con tratarlo como inexistente.
      }
      return null;
    }
  }

  @override
  Future<void> eliminar(String llave) async {
    try {
      await _canal.invokeMethod<void>(
        'delete',
        <String, String>{'key': llave},
      );
    } on MissingPluginException {
      _respaldoMemoria.remove(llave);
    } on PlatformException catch (error) {
      throw CacheException(
        'No fue posible borrar datos de sesión (${error.message ?? error.code})',
      );
    }
  }

  @override
  Future<void> limpiarTodo() async {
    try {
      await _canal.invokeMethod<void>('deleteAll');
    } on MissingPluginException {
      _respaldoMemoria.clear();
    } on PlatformException catch (error) {
      throw CacheException(
        'No fue posible borrar datos de sesión (${error.message ?? error.code})',
      );
    }
  }

  void _avisarUsoDeMemoria() {
    if (_avisoMemoriaMostrado) return;
    _avisoMemoriaMostrado = true;
    debugPrint(
      'Almacenamiento seguro no disponible en esta plataforma: la sesión se '
      'guarda solo en memoria y se perderá al cerrar la app.',
    );
  }
}

/// Implementación en memoria para pruebas unitarias y de widgets.
class InMemorySecureStorageService implements SecureStorageService {
  final Map<String, String> _datos = <String, String>{};

  @override
  Future<void> escribir(String llave, String valor) async {
    _datos[llave] = valor;
  }

  @override
  Future<String?> leer(String llave) async => _datos[llave];

  @override
  Future<void> eliminar(String llave) async {
    _datos.remove(llave);
  }

  @override
  Future<void> limpiarTodo() async {
    _datos.clear();
  }
}
