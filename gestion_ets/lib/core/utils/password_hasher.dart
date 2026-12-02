import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Hash de contraseñas con **PBKDF2-HMAC-SHA256** y sal aleatoria.
///
/// Importante: esto es un *hash* (irreversible), no una encriptación. La
/// contraseña nunca se guarda ni se transmite en texto plano; se guarda
/// `pbkdf2-sha256$<iteraciones>$<sal>$<hash>` y, al iniciar sesión, se vuelve
/// a calcular el hash con la misma sal e iteraciones para compararlo.
///
/// PBKDF2 repite el HMAC miles de veces a propósito: así, probar millones de
/// contraseñas por fuerza bruta se vuelve muy lento. El cálculo corre en un
/// `Isolate` aparte para que la interfaz no se congele mientras tanto.
///
/// También verifica el formato anterior (`sal:hash`, un solo SHA-256) para
/// no dejar fuera a las cuentas ya registradas; [necesitaActualizarse] indica
/// cuándo conviene volver a calcularlo con el formato nuevo.
abstract final class PasswordHasher {
  static const String _prefijo = 'pbkdf2-sha256';
  static const int iteraciones = 20000;
  static const int _longitudSal = 16;
  static const int _longitudHash = 32;

  /// Genera el valor a almacenar a partir de una contraseña en texto plano.
  static Future<String> encriptar(String contrasenaPlana) {
    final String sal = _generarSal();
    return Isolate.run(() {
      final String hash = _pbkdf2(contrasenaPlana, sal, iteraciones);
      return '$_prefijo\$$iteraciones\$$sal\$$hash';
    });
  }

  /// Compara una contraseña en texto plano contra el valor guardado.
  static Future<bool> verificar(
    String contrasenaPlana,
    String valorAlmacenado,
  ) async {
    final List<String> partes = valorAlmacenado.split(r'$');
    if (partes.length == 4 && partes.first == _prefijo) {
      final int? vueltas = int.tryParse(partes[1]);
      if (vueltas == null || vueltas <= 0) {
        return false;
      }
      final String sal = partes[2];
      final String hashGuardado = partes[3];
      final String hashCalculado =
          await Isolate.run(() => _pbkdf2(contrasenaPlana, sal, vueltas));
      return _compararEnTiempoConstante(hashCalculado, hashGuardado);
    }
    return _verificarFormatoAnterior(contrasenaPlana, valorAlmacenado);
  }

  /// `true` si el valor guardado usa un formato o parámetros anteriores y
  /// debe volver a calcularse (por ejemplo, tras un inicio de sesión exitoso).
  static bool necesitaActualizarse(String valorAlmacenado) {
    final List<String> partes = valorAlmacenado.split(r'$');
    return partes.length != 4 ||
        partes.first != _prefijo ||
        int.tryParse(partes[1]) != iteraciones;
  }

  /// Expone el cálculo PBKDF2 en hexadecimal solo para validarlo contra los
  /// vectores de prueba publicados.
  @visibleForTesting
  static String pbkdf2Hex(String contrasena, String sal, int vueltas) =>
      _derivar(contrasena, sal, vueltas)
          .map((int b) => b.toRadixString(16).padLeft(2, '0'))
          .join();

  static String _pbkdf2(String contrasena, String sal, int vueltas) =>
      base64UrlEncode(_derivar(contrasena, sal, vueltas));

  /// PBKDF2 (RFC 8018) con HMAC-SHA256. Como el hash pedido (32 bytes) cabe
  /// en un solo bloque de SHA-256, basta con calcular el bloque 1.
  static Uint8List _derivar(String contrasena, String sal, int vueltas) {
    final Hmac hmac = Hmac(sha256, utf8.encode(contrasena));
    final Uint8List bloque1 = Uint8List.fromList(
      <int>[...utf8.encode(sal), 0, 0, 0, 1],
    );
    List<int> u = hmac.convert(bloque1).bytes;
    final Uint8List resultado = Uint8List.fromList(u);
    for (int i = 1; i < vueltas; i++) {
      u = hmac.convert(u).bytes;
      for (int j = 0; j < _longitudHash; j++) {
        resultado[j] ^= u[j];
      }
    }
    return resultado;
  }

  /// Formato heredado: `sal:hash` con un solo SHA-256 de `sal::contraseña`.
  static bool _verificarFormatoAnterior(
    String contrasenaPlana,
    String valorAlmacenado,
  ) {
    final List<String> partes = valorAlmacenado.split(':');
    if (partes.length != 2) {
      return false;
    }
    final String sal = partes.first;
    final String hashGuardado = partes.last;
    final String hashCalculado =
        sha256.convert(utf8.encode('$sal::$contrasenaPlana')).toString();
    return _compararEnTiempoConstante(hashCalculado, hashGuardado);
  }

  static String _generarSal() {
    final Random aleatorio = Random.secure();
    final List<int> valores =
        List<int>.generate(_longitudSal, (_) => aleatorio.nextInt(256));
    return base64UrlEncode(valores);
  }

  static bool _compararEnTiempoConstante(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int diferencia = 0;
    for (int i = 0; i < a.length; i++) {
      diferencia |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diferencia == 0;
  }
}
