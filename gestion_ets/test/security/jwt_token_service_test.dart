import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/security/jwt_token_service.dart';
import 'package:gestion_ets/core/security/secure_storage_service.dart';

void main() {
  late InMemorySecureStorageService storage;
  late JwtTokenService jwtService;

  setUp(() {
    storage = InMemorySecureStorageService();
    jwtService = JwtTokenService(storage);
  });

  group('JwtTokenService (HS256 + almacenamiento seguro)', () {
    test('emite un JWT de 3 segmentos verificable con claims correctos', () async {
      final TokenInfo emitido = await jwtService.emitirTokenLocal(
        userId: 'usr-42',
        correo: 'alumno@alumno.ipn.mx',
        rol: 'estudiante',
      );

      expect(emitido.token.split('.').length, 3);
      expect(emitido.estaExpirado, isFalse);
      expect(emitido.esLocal, isTrue);

      final TokenInfo? leido = await jwtService.inspeccionarTokenActual();
      expect(leido, isNotNull);
      expect(leido!.subject, 'usr-42');
      expect(leido.correo, 'alumno@alumno.ipn.mx');
      expect(leido.rol, 'estudiante');
    });

    test('rechaza tokens alterados (firma HS256 inválida)', () async {
      final TokenInfo emitido = await jwtService.emitirTokenLocal(
        userId: 'usr-99',
        correo: 'escom@ipn.mx',
        rol: 'administrador',
      );
      final List<String> partes = emitido.token.split('.');
      final String alterado = '${partes[0]}.${partes[1]}.firma_falsa_123';

      expect(await jwtService.validarToken(alterado), isNull);
    });

    test('revoca automáticamente tokens expirados', () async {
      await jwtService.emitirTokenLocal(
        userId: 'usr-exp',
        correo: 'exp@ipn.mx',
        rol: 'estudiante',
        vigencia: const Duration(seconds: -10),
      );

      expect(await jwtService.obtenerTokenValido(), isNull);
      expect(await jwtService.inspeccionarTokenActual(), isNull);
    });

    test('revocarToken invalida la sesión inmediatamente', () async {
      await jwtService.emitirTokenLocal(
        userId: 'usr-1',
        correo: 'u@ipn.mx',
        rol: 'estudiante',
      );
      expect(await jwtService.obtenerTokenValido(), isNotNull);

      await jwtService.revocarToken();
      expect(await jwtService.obtenerTokenValido(), isNull);
    });
  });
}
