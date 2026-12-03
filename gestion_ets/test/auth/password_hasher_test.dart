import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/utils/password_hasher.dart';

/// Módulo Administrativo · Autenticación: "Login seguro". Se verifica que la
/// contraseña nunca se guarde en claro, que la verificación funcione
/// (correcta/incorrecta) y que las cuentas con el formato anterior sigan
/// pudiendo iniciar sesión.
void main() {
  group('PasswordHasher', () {
    test(
        'guarda pbkdf2-sha256\$iteraciones\$sal\$hash sin exponer la contraseña',
        () async {
      final String almacenado = await PasswordHasher.encriptar('admin123');
      final List<String> partes = almacenado.split(r'$');

      expect(partes.length, 4);
      expect(partes.first, 'pbkdf2-sha256');
      expect(partes[1], '${PasswordHasher.iteraciones}');
      expect(almacenado.contains('admin123'), isFalse,
          reason: 'La contraseña en claro no debe aparecer');
      expect(PasswordHasher.necesitaActualizarse(almacenado), isFalse);
    });

    test('verifica correctamente la contraseña correcta', () async {
      final String almacenado = await PasswordHasher.encriptar('S3gura!');
      expect(await PasswordHasher.verificar('S3gura!', almacenado), isTrue);
    });

    test('rechaza una contraseña incorrecta', () async {
      final String almacenado = await PasswordHasher.encriptar('S3gura!');
      expect(await PasswordHasher.verificar('incorrecta', almacenado), isFalse);
    });

    test('usa sal aleatoria: la misma contraseña produce hashes distintos',
        () async {
      final String a = await PasswordHasher.encriptar('misma');
      final String b = await PasswordHasher.encriptar('misma');
      expect(a, isNot(equals(b)),
          reason:
              'Sin sal aleatoria el sistema sería vulnerable a rainbow tables');
      expect(await PasswordHasher.verificar('misma', a), isTrue);
      expect(await PasswordHasher.verificar('misma', b), isTrue);
    });

    test('un valor almacenado mal formado no truena y devuelve false',
        () async {
      expect(await PasswordHasher.verificar('x', 'sin-separadores'), isFalse);
      expect(await PasswordHasher.verificar('x', ''), isFalse);
      expect(
        await PasswordHasher.verificar('x', r'pbkdf2-sha256$no-numero$s$h'),
        isFalse,
      );
    });

    test('acepta el formato anterior sal:hash y pide actualizarlo', () async {
      const String sal = 'sal-anterior';
      final String hash =
          sha256.convert(utf8.encode('$sal::Antigua1')).toString();
      const String prefijo = '$sal:';
      final String anterior = '$prefijo$hash';

      expect(await PasswordHasher.verificar('Antigua1', anterior), isTrue);
      expect(await PasswordHasher.verificar('otra', anterior), isFalse);
      expect(PasswordHasher.necesitaActualizarse(anterior), isTrue);
    });

    test('coincide con el vector de prueba de PBKDF2-HMAC-SHA256', () {
      // RFC 7914 §11: P="passwd", S="salt", c=1, dkLen=64 → primeros 32 bytes.
      const String esperado =
          '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc';
      expect(PasswordHasher.pbkdf2Hex('passwd', 'salt', 1), esperado);
    });

    test('coincide con el vector de prueba con 80 000 iteraciones', () {
      // RFC 7914 §11: P="Password", S="NaCl", c=80000 → primeros 32 bytes.
      const String esperado =
          '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56';
      expect(PasswordHasher.pbkdf2Hex('Password', 'NaCl', 80000), esperado);
    });
  });
}
