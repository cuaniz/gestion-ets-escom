import 'package:flutter/services.dart';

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
/// Si el canal nativo no existe (pruebas o plataformas sin implementación),
/// recurre automáticamente a memoria volátil para no interrumpir la ejecución.
class NativeSecureStorageService implements SecureStorageService {
  NativeSecureStorageService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel(_nombreCanal);

  static const String _nombreCanal = 'com.example.gestion_ets/secure_storage';

  final MethodChannel _canal;
  final Map<String, String> _respaldoMemoria = <String, String>{};

  @override
  Future<void> escribir(String llave, String valor) async {
    try {
      await _canal.invokeMethod<void>(
        'write',
        <String, String>{'key': llave, 'value': valor},
      );
    } on MissingPluginException {
      _respaldoMemoria[llave] = valor;
    } on PlatformException {
      _respaldoMemoria[llave] = valor;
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
      return _respaldoMemoria[llave];
    } on PlatformException {
      return _respaldoMemoria[llave];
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
    } on PlatformException {
      _respaldoMemoria.remove(llave);
    }
  }

  @override
  Future<void> limpiarTodo() async {
    try {
      await _canal.invokeMethod<void>('deleteAll');
    } on MissingPluginException {
      _respaldoMemoria.clear();
    } on PlatformException {
      _respaldoMemoria.clear();
    }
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
