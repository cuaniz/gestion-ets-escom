import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/utils/corregir_mayusculas.dart';

void main() {
  test('pasa a mayúscula las letras con acento y la ñ de un nombre en '
      'mayúsculas', () {
    expect(corregirMayusculas('TONáHTIU ARTURO RAMíREZ ROMERO'),
        'TONÁHTIU ARTURO RAMÍREZ ROMERO');
    expect(corregirMayusculas('ULISES VéLEZ SALDAñA'), 'ULISES VÉLEZ SALDAÑA');
    expect(corregirMayusculas('JESúS GóMEZ-VáSQUEZ'), 'JESÚS GÓMEZ-VÁSQUEZ');
  });

  test('no cambia textos escritos normal ni los ya correctos', () {
    expect(corregirMayusculas('María José Ramírez de la Peña'),
        'María José Ramírez de la Peña');
    expect(corregirMayusculas('ÁLGEBRA LINEAL'), 'ÁLGEBRA LINEAL');
    expect(corregirMayusculas('JOSé de la CRUZ'), 'JOSÉ de la CRUZ');
    expect(corregirMayusculas('2105/LS2'), '2105/LS2');
    expect(corregirMayusculas(''), '');
  });

  test('no toca palabras con una sola mayúscula', () {
    expect(corregirMayusculas('Né Ló'), 'Né Ló');
  });
}
